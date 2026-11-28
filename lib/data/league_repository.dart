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

  /// Valida la papeleta de [matchId] (la asociación, desde el panel de la
  /// liga; sin confirmación). Termina cuando quedó validada: el partido
  /// pasa de "por validar" a finalizado, la tabla, las estadísticas y las
  /// suspensiones lo cuentan, y [latest] avisa con los datos nuevos. Falla
  /// con [ScoresheetRejected] (mensaje para mostrar) si no se puede validar
  /// (ver [LeagueData.checkValidation]) o si ya se está validando ese
  /// partido.
  Future<void> validateScoresheet(String matchId);

  /// Partidos cuya papeleta se está validando; avisa al empezar y al
  /// terminar cada validación (también si falla).
  ValueListenable<Set<String>> get validatingScoresheets;

  /// "Reiniciar demostración" (solo con datos de ejemplo, ver
  /// `kUsingSampleData`): borra lo cargado desde el teléfono (papeletas
  /// enviadas y validadas) y vuelve a los datos del archivo; [latest] avisa
  /// con los datos limpios. Espera antes a los envíos y validaciones en
  /// curso (también a los que empiecen mientras espera), para que ninguno
  /// reaparezca después. Si no se pudo borrar del teléfono, la memoria
  /// queda limpia igual pero termina con error (lo guardado volvería al
  /// reabrir la app).
  Future<void> resetDemo();
}

/// Datos de MUESTRA (DUMMY) desde `assets/data/sample_data.json`, más las
/// papeletas enviadas y validadas desde este teléfono.
///
/// El envío y la validación de papeletas son SIMULADOS: no hay backend; la
/// papeleta enviada y los partidos validados se guardan en el teléfono
/// (SharedPreferences, nunca en el archivo de datos) y se vuelven a
/// aplicar sobre los datos del archivo en cada [load]: primero las
/// papeletas y luego las validaciones. Si no se puede guardar, queda
/// aplicado solo en memoria hasta cerrar la app (como la suscripción
/// simulada).
/// TODO(asociación): envío y validación reales (con la API oficial).
class SampleLeagueRepository implements LeagueRepository {
  final AssetBundle bundle;

  SampleLeagueRepository([AssetBundle? bundle]) : bundle = bundle ?? rootBundle;

  /// Clave en el teléfono de las papeletas enviadas (lista de JSON).
  static const String storageKey = 'ligasur.papeletas';

  /// Clave en el teléfono de los partidos validados (lista de ids, en el
  /// orden en que se validaron).
  static const String validationsKey = 'ligasur.validaciones';

  /// Cuánto dura el envío simulado (el estado "enviando" de la pantalla).
  /// La validación simulada usa la misma demora.
  /// TODO(decisión): el mockup no dibuja el estado intermedio (ni del envío
  /// ni de la validación, que en el mockup cambia al instante).
  static const Duration defaultSendingTime = Duration(milliseconds: 800);

  static Duration _sendingTime = defaultSendingTime;

  /// La demora del envío y de la validación simulados que se usa.
  static Duration get sendingTime => _sendingTime;

  /// Cambia la demora del envío y de la validación en las pruebas (p. ej.
  /// `Duration.zero`); `null` vuelve a [defaultSendingTime].
  @visibleForTesting
  static void overrideSendingTimeForTesting(Duration? time) =>
      _sendingTime = time ?? defaultSendingTime;

  final _latest = ValueNotifier<LeagueData?>(null);
  final _submitting = ValueNotifier<Set<String>>(const {});
  final _submissions = <String, Future<void>>{};
  final _validating = ValueNotifier<Set<String>>(const {});
  final _validations = <String, Future<void>>{};

  /// Papeletas enviadas desde el teléfono (guardadas y de esta sesión), por
  /// partido.
  final _sheets = <String, Scoresheet>{};

  /// Partidos validados desde el teléfono (guardados y de esta sesión), en
  /// el orden en que se validaron.
  final _validated = <String>{};

  /// Cambia al borrar en [resetDemo] (ver [load]).
  var _resets = 0;

  LeagueData? get _data => _latest.value;

  @override
  ValueListenable<LeagueData?> get latest => _latest;

  @override
  ValueListenable<Set<String>> get submittingScoresheets => _submitting;

  @override
  ValueListenable<Set<String>> get validatingScoresheets => _validating;

  @override
  Future<LeagueData> load() async {
    final resets = _resets;
    final text = await bundle.loadString(kSampleDataAsset);
    var data = LeagueData.fromJson(jsonDecode(text) as Map<String, dynamic>);
    final saved = await _readSaved();
    final savedValidations = await _readSavedValidations();
    // Si mientras tanto se reinició la demostración, lo leído ya se borró.
    // Las de esta sesión (que quizá no se pudieron guardar) mandan.
    if (resets == _resets) {
      _sheets.addAll({...saved, ..._sheets});
      final validated = {...savedValidations, ..._validated};
      _validated
        ..clear()
        ..addAll(validated);
    }
    for (final sheet in [..._sheets.values]) {
      try {
        data = data.withScoresheet(sheet);
      } on ScoresheetRejected {
        // Ya no calza con los datos del archivo (p. ej. se regeneró): se
        // descarta (no se vuelve a guardar) y el partido queda como viene.
        _sheets.remove(sheet.matchId);
      }
    }
    // Después de las papeletas: una validación puede ser de una enviada
    // desde el teléfono.
    for (final id in [..._validated]) {
      try {
        data = data.withValidation(id);
      } on ScoresheetRejected {
        // Ya no está por validar (p. ej. se regeneró el archivo o se
        // descartó su papeleta): se descarta igual que una papeleta.
        _validated.remove(id);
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
    // Los envíos y validaciones en curso terminan primero (bien o mal),
    // también los que empiecen mientras se espera: si no, alguno volvería a
    // guardar su papeleta o su validación después del reinicio.
    while (_submissions.isNotEmpty || _validations.isNotEmpty) {
      await Future.wait([
        for (final f in [..._submissions.values, ..._validations.values])
          f.catchError((Object _) {}),
      ]);
    }
    // Antes y después de borrar: una carga que se cruce con el borrado no
    // vuelve a traer lo que leyó del teléfono (ver [load]).
    _resets++;
    _sheets.clear();
    _validated.clear();
    Object? storageError;
    StackTrace? storageStack;
    // Las papeletas y las validaciones, aunque una de las dos falle.
    for (final key in [storageKey, validationsKey]) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(key);
      } catch (e, s) {
        storageError ??= e;
        storageStack ??= s;
      }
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

  @override
  Future<void> validateScoresheet(String matchId) {
    if (_validations.containsKey(matchId)) {
      return Future.error(const ScoresheetRejected(
          'La papeleta de este partido ya se está validando.'));
    }
    final future = _validate(matchId);
    _validations[matchId] = future;
    _validating.value = {..._validating.value, matchId};
    future.whenComplete(() {
      if (identical(_validations[matchId], future)) {
        _validations.remove(matchId);
      }
      _validating.value = {..._validating.value}..remove(matchId);
    }).ignore();
    return future;
  }

  Future<void> _validate(String matchId) async {
    // Se revisa al empezar (para avisar de inmediato) y al terminar.
    (_data ?? await load()).checkValidation(matchId);
    if (_sendingTime > Duration.zero) await Future<void>.delayed(_sendingTime);
    final current = _data ?? await load();
    // Se aplica y publica sin esperas de por medio (como el envío): dos
    // validaciones simultáneas no se pisan.
    _latest.value = current.withValidation(matchId);
    _validated.add(matchId);
    await _saveValidations();
  }

  Future<List<String>> _readSavedValidations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(validationsKey) ?? const [];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _saveValidations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(validationsKey, [..._validated]);
    } catch (_) {
      // Sin guardar: queda validada en memoria hasta cerrar la app.
    }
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
