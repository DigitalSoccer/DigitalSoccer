import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';
import 'league_data.dart';

/// Acceso a los datos de la liga. Las pantallas solo conocen esta interfaz:
/// hoy la implementa el archivo de muestra; mañana, una API HTTPS con los
/// datos oficiales (la app nunca se conecta directo a la base de datos).
abstract interface class LeagueRepository {
  Future<LeagueData> load();

  /// Los últimos datos cargados (`null` mientras no hay), y aviso cuando
  /// cambian: p. ej. al enviar una papeleta. `LeagueLoader` lo escucha y
  /// entrega los datos nuevos a toda la app sin volver a cargar.
  ValueListenable<LeagueData?> get latest;

  /// Fixture de una serie en una fecha (ver [LeagueData.fixture]). Con la
  /// API oficial se pide por fecha; mientras llega, Partidos muestra el
  /// esqueleto.
  Future<List<Match>> fixture(int round, String serieId);

  /// Tabla de posiciones de una serie, CALCULADA desde los resultados (ver
  /// [LeagueData.standings]). Mientras llega, Clasificación muestra el
  /// esqueleto.
  Future<List<StandingRow>> standings(String serieId);

  /// Noticias, anuncios y eventos, de la más nueva a la más antigua; [type]
  /// deja solo las de ese tipo (ver [LeagueData.newsOf]). Mientras llegan,
  /// "Noticias y anuncios" muestra el esqueleto.
  Future<List<NewsItem>> news([NewsType? type]);

  /// Envía la papeleta del turno. Termina cuando quedó enviada: el partido
  /// pasa a "por validar" y [latest] avisa con los datos nuevos. Falla con
  /// [ScoresheetRejected] (mensaje para mostrar) si no se puede enviar: ver
  /// [LeagueData.checkScoresheet], o si ya hay un envío en curso de ese
  /// partido.
  Future<void> submitScoresheet(Scoresheet sheet);

  /// El envío en curso de la papeleta de [matchId], para esperarlo (p. ej.
  /// al volver a abrir la papeleta mientras se envía), o `null` si no hay.
  Future<void>? scoresheetSubmission(String matchId);

  /// Partidos cuya papeleta se está enviando; avisa al empezar y al
  /// terminar cada envío (también si falla).
  ValueListenable<Set<String>> get submittingScoresheets;

  /// "Reiniciar demostración" (solo con datos de ejemplo, ver
  /// `kUsingSampleData`): borra lo cargado desde el teléfono (papeletas
  /// enviadas y validadas) y vuelve a los datos del archivo; [latest] avisa
  /// con los datos limpios. Espera antes a los envíos en curso (también a
  /// los que empiecen mientras espera), para que ninguno reaparezca
  /// después. Si no se pudo borrar del teléfono, la memoria queda limpia
  /// igual pero termina con error (lo guardado volvería al reabrir la app).
  Future<void> resetDemo();
}

/// Datos de MUESTRA (DUMMY) desde `assets/data/sample_data.json`, más las
/// papeletas enviadas desde este teléfono.
///
/// El envío de papeletas es SIMULADO: no hay backend; la papeleta se guarda
/// en el teléfono (SharedPreferences, nunca en el archivo de datos) y se
/// vuelve a aplicar sobre los datos del archivo en cada [load]. Si no se
/// puede guardar, queda aplicada solo en memoria hasta cerrar la app (como
/// la suscripción simulada).
/// TODO(asociación): envío y validación reales (con la API oficial).
class SampleLeagueRepository implements LeagueRepository {
  final AssetBundle bundle;

  SampleLeagueRepository([AssetBundle? bundle]) : bundle = bundle ?? rootBundle;

  /// Clave en el teléfono de las papeletas enviadas (lista de JSON).
  static const String storageKey = 'ligasur.papeletas';

  /// Cuánto dura el envío simulado (el estado "enviando" de la pantalla).
  /// TODO(decisión): el mockup no dibuja el estado intermedio.
  static const Duration defaultSendingTime = Duration(milliseconds: 800);

  static Duration _sendingTime = defaultSendingTime;

  /// La demora del envío simulado que se usa.
  static Duration get sendingTime => _sendingTime;

  /// Cambia la demora del envío en las pruebas (p. ej. `Duration.zero`);
  /// `null` vuelve a [defaultSendingTime].
  @visibleForTesting
  static void overrideSendingTimeForTesting(Duration? time) =>
      _sendingTime = time ?? defaultSendingTime;

  final _latest = ValueNotifier<LeagueData?>(null);
  final _submitting = ValueNotifier<Set<String>>(const {});
  final _submissions = <String, Future<void>>{};

  /// Papeletas enviadas desde el teléfono (guardadas y de esta sesión), por
  /// partido.
  final _sheets = <String, Scoresheet>{};

  /// Cambia al borrar en [resetDemo] (ver [load]).
  var _resets = 0;

  LeagueData? get _data => _latest.value;

  @override
  ValueListenable<LeagueData?> get latest => _latest;

  @override
  ValueListenable<Set<String>> get submittingScoresheets => _submitting;

  @override
  Future<LeagueData> load() async {
    final resets = _resets;
    final text = await bundle.loadString(kSampleDataAsset);
    var data = LeagueData.fromJson(jsonDecode(text) as Map<String, dynamic>);
    final saved = await _readSaved();
    // Si mientras tanto se reinició la demostración, lo leído ya se borró.
    // Las de esta sesión (que quizá no se pudieron guardar) mandan.
    if (resets == _resets) _sheets.addAll({...saved, ..._sheets});
    for (final sheet in [..._sheets.values]) {
      try {
        data = data.withScoresheet(sheet);
      } on ScoresheetRejected {
        // Ya no calza con los datos del archivo (p. ej. se regeneró): se
        // descarta (no se vuelve a guardar) y el partido queda como viene.
        _sheets.remove(sheet.matchId);
      }
    }
    _latest.value = data;
    return data;
  }

  /// Desde la memoria: si los datos ya se cargaron, responde al instante
  /// (sin pasar por el esqueleto).
  @override
  Future<List<Match>> fixture(int round, String serieId) {
    final data = _data;
    if (data != null) return SynchronousFuture(data.fixture(round, serieId));
    return load().then((d) => d.fixture(round, serieId));
  }

  /// Desde la memoria, igual que [fixture].
  @override
  Future<List<StandingRow>> standings(String serieId) {
    final data = _data;
    if (data != null) return SynchronousFuture(data.standings(serieId));
    return load().then((d) => d.standings(serieId));
  }

  /// Desde la memoria, igual que [fixture].
  @override
  Future<List<NewsItem>> news([NewsType? type]) {
    final data = _data;
    if (data != null) return SynchronousFuture(data.newsOf(type));
    return load().then((d) => d.newsOf(type));
  }

  @override
  Future<void>? scoresheetSubmission(String matchId) => _submissions[matchId];

  @override
  Future<void> resetDemo() async {
    // Los envíos en curso terminan primero (bien o mal), también los que
    // empiecen mientras se espera: si no, alguno volvería a guardar su
    // papeleta después del reinicio.
    while (_submissions.isNotEmpty) {
      await Future.wait([
        for (final f in [..._submissions.values]) f.catchError((Object _) {}),
      ]);
    }
    // Antes y después de borrar: una carga que se cruce con el borrado no
    // vuelve a traer lo que leyó del teléfono (ver [load]).
    _resets++;
    _sheets.clear();
    Object? storageError;
    StackTrace? storageStack;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(storageKey);
    } catch (e, s) {
      storageError = e;
      storageStack = s;
    }
    _resets++;
    await load();
    // Queda limpio en memoria, pero lo guardado volvería al abrir de nuevo
    // la app: se avisa (Más muestra que no se pudo reiniciar).
    if (storageError != null) {
      Error.throwWithStackTrace(storageError, storageStack!);
    }
  }

  @override
  Future<void> submitScoresheet(Scoresheet sheet) {
    final id = sheet.matchId;
    if (_submissions.containsKey(id)) {
      return Future.error(const ScoresheetRejected(
          'La papeleta de este partido ya se está enviando.'));
    }
    final future = _send(sheet);
    _submissions[id] = future;
    _submitting.value = {..._submitting.value, id};
    future.whenComplete(() {
      if (identical(_submissions[id], future)) _submissions.remove(id);
      _submitting.value = {..._submitting.value}..remove(id);
    }).ignore();
    return future;
  }

  Future<void> _send(Scoresheet sheet) async {
    // Se revisa al empezar (para avisar de inmediato) y al terminar.
    (_data ?? await load()).checkScoresheet(sheet);
    if (_sendingTime > Duration.zero) await Future<void>.delayed(_sendingTime);
    final sent = sheet.sentAt != null
        ? sheet
        : Scoresheet(
            matchId: sheet.matchId,
            homeGoals: sheet.homeGoals,
            awayGoals: sheet.awayGoals,
            home: sheet.home,
            away: sheet.away,
            report: sheet.report,
            sentAt: DateTime.now(),
          );
    final current = _data ?? await load();
    // Se aplica y publica sin esperas de por medio, así dos envíos
    // simultáneos de partidos distintos no se pisan: cada uno parte de los
    // datos que ya incluyen al otro.
    _latest.value = current.withScoresheet(sent);
    _sheets[sent.matchId] = sent;
    await _save();
  }

  Future<Map<String, Scoresheet>> _readSaved() async {
    final List<String> saved;
    try {
      final prefs = await SharedPreferences.getInstance();
      saved = prefs.getStringList(storageKey) ?? const [];
    } catch (_) {
      return const {};
    }
    final sheets = <String, Scoresheet>{};
    for (final text in saved) {
      try {
        final sheet =
            Scoresheet.fromJson(jsonDecode(text) as Map<String, dynamic>);
        sheets[sheet.matchId] = sheet;
      } catch (_) {
        // Una guardada ilegible se descarta.
      }
    }
    return sheets;
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(storageKey, [
        for (final s in _sheets.values) jsonEncode(s.toJson()),
      ]);
    } catch (_) {
      // Sin guardar: queda aplicada en memoria hasta cerrar la app.
    }
  }
}
