import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/league_data.dart';

/// Sesión del ingreso SIMULADO: no hay autenticación real; las cuentas de
/// prueba vienen de los datos de muestra.
/// TODO(asociación): acceso real con RUT y clave (y acceso del turno).
class Session {
  /// `null` = visitante.
  final UserAccount? account;

  /// Club elegido (el del visitante o el de la cuenta).
  final String? clubId;

  /// "Ver la app como" (modo demostración del mockup); `null` = el perfil
  /// propio de la cuenta.
  final Profile? viewAs;

  /// La cuenta se suscribió en esta sesión con el pago SIMULADO de la
  /// pantalla Suscripción (no se cobra nada). Vive solo en la sesión
  /// simulada del teléfono: nunca se escribe en los datos de muestra, y al
  /// cerrar sesión se pierde.
  /// TODO(decisión): si la suscripción simulada sobrevive al cierre de
  /// sesión (hoy no: así la demostración se puede repetir).
  final bool paidSubscription;

  const Session({
    this.account,
    this.clubId,
    this.viewAs,
    this.paidSubscription = false,
  });

  bool get isVisitor => account == null;

  /// Perfil con el que se arma la app (Más, accesos del turno y admin).
  Profile get profile => viewAs ?? account?.profile ?? Profile.visitor;

  /// El jugador de la cuenta tiene la suscripción activa: la de los datos
  /// o la pagada (simulada) en esta sesión ([paidSubscription]). En "Ver la
  /// app como" Suscriptor (modo demostración) se ve como suscrito; con Turno
  /// o Administrador vale el estado real de la cuenta.
  /// TODO(decisión): suscripción en el modo demostración.
  bool get hasSubscription =>
      viewAs == Profile.subscriber ||
      (account?.subscribed ?? false) ||
      paidSubscription;

  /// La misma cuenta con otro club, otro "ver como" o la suscripción pagada.
  Session _copyWith({
    required String? clubId,
    required Profile? viewAs,
    bool? paid,
  }) => Session(
    account: account,
    clubId: clubId,
    viewAs: viewAs,
    paidSubscription: paid ?? paidSubscription,
  );
}

class SessionController extends ChangeNotifier {
  static const _kind = 'session_kind';
  static const _rut = 'session_rut';
  static const _club = 'session_club';
  static const _view = 'session_view';
  static const _paid = 'session_paid_subscription';

  Session? _session;
  bool _loaded = false;

  /// Identidad de la sesión actual: cambia al entrar, al salir y al
  /// recuperarla del teléfono (no al cambiar de club ni de "ver como"). Un
  /// pago queda ligado a la sesión en que empezó: si se cierra sesión (o se
  /// cierra y se vuelve a entrar con la misma cuenta) mientras se procesa,
  /// no marca la nueva.
  int _sessionId = 0;

  /// Sesión cuyo pago de la suscripción está en curso (`null`: ninguno).
  int? _paymentSession;

  /// Borradores de la sesión, en MEMORIA (nunca en el teléfono): hoy, las
  /// papeletas digitales a medio llenar, por partido. Se borran al entrar,
  /// al salir, al cambiar de perfil en "Ver la app como" y al reiniciar la
  /// demostración ([_clearDrafts], [discardDrafts]).
  final Map<String, Object> _drafts = {};

  /// `null` mientras no se ingresa (se muestra la pantalla de ingreso).
  Session? get session => _session;
  bool get loaded => _loaded;

  /// Hay un pago de la suscripción en curso para la sesión actual. Vive
  /// aquí y no en la pantalla, así una pantalla de Suscripción abierta de
  /// nuevo mientras se procesa muestra "Procesando pago…" y no vuelve a
  /// cobrar.
  bool get subscribing =>
      _paymentSession != null && _paymentSession == _sessionId;

  /// Borrador guardado con [key] (p. ej. el de una papeleta), o `null`.
  T? draft<T extends Object>(String key) {
    final value = _drafts[key];
    return value is T ? value : null;
  }

  /// Guarda un borrador en memoria hasta que se descarte, se cierre sesión
  /// o se cambie de perfil. No avisa a quienes escuchan la sesión.
  void saveDraft(String key, Object draft) => _drafts[key] = draft;

  /// Descarta el borrador de [key] (p. ej. al enviar la papeleta).
  void discardDraft(String key) => _drafts.remove(key);

  /// Descarta todos los borradores de la sesión (p. ej. "Reiniciar
  /// demostración" en Más). No avisa a quienes escuchan la sesión.
  void discardDrafts() => _clearDrafts();

  void _clearDrafts() => _drafts.clear();

  /// Recupera la sesión guardada en el teléfono.
  Future<void> restore(LeagueData data) async {
    _sessionId++;
    _clearDrafts();
    final prefs = await SharedPreferences.getInstance();
    final kind = prefs.getString(_kind);
    final clubId = prefs.getString(_club);
    final view = Profile.values
        .where((p) => p.name == prefs.getString(_view))
        .firstOrNull;

    if (kind == 'visitor') {
      _session = Session(clubId: data.club(clubId)?.id);
    } else if (kind == 'account') {
      final account = data.users
          .where((u) => u.rut == prefs.getString(_rut))
          .firstOrNull;
      if (account != null) {
        _session = Session(
          account: account,
          clubId: data.club(clubId ?? account.clubId)?.id,
          viewAs: view,
          paidSubscription: prefs.getBool(_paid) ?? false,
        );
      }
    }
    _loaded = true;
    notifyListeners();
  }

  /// RUT sin puntos, guion ni espacios, en minúsculas.
  static String normalizeRut(String rut) =>
      rut.replaceAll(RegExp(r'[.\-\s]'), '').toLowerCase();

  /// Ingreso simulado con una cuenta de prueba. Devuelve `false` si el RUT
  /// o la clave no coinciden.
  Future<bool> login(LeagueData data, String rut, String password) async {
    final account = data.users
        .where((u) =>
            normalizeRut(u.rut) == normalizeRut(rut) && u.password == password)
        .firstOrNull;
    if (account == null) return false;

    _sessionId++;
    _clearDrafts();
    _session = Session(account: account, clubId: account.clubId);
    await persist();
    notifyListeners();
    return true;
  }

  /// Entra sin cuenta; el visitante puede elegir su club (o ninguno).
  Future<void> enterAsVisitor(String? clubId) async {
    _sessionId++;
    _clearDrafts();
    _session = Session(clubId: clubId);
    await persist();
    notifyListeners();
  }

  Future<void> setClub(String? clubId) async {
    final s = _session;
    if (s == null) return;
    _session = s._copyWith(clubId: clubId, viewAs: s.viewAs);
    await persist();
    notifyListeners();
  }

  /// "Ver la app como" (solo cuentas): cambia el perfil con que se arma la
  /// app sin cambiar de cuenta.
  Future<void> viewAs(Profile profile) async {
    final s = _session;
    if (s == null || s.isVisitor) return;
    // Otro perfil: los borradores del anterior se descartan.
    if (profile != s.profile) _clearDrafts();
    _session = s._copyWith(clubId: s.clubId, viewAs: profile);
    await persist();
    notifyListeners();
  }

  /// Paga la suscripción de la cuenta con [pay] (el pago SIMULADO de la
  /// pantalla Suscripción) y, si se completa, la deja activa **solo en la
  /// sesión del teléfono**, nunca en los datos de muestra.
  ///
  /// Devuelve si el pago se completó, o `null` si no se intentó: sin cuenta,
  /// ya suscrita o con otro pago en curso en esta sesión (así no se cobra
  /// dos veces, aunque se abra otra pantalla de Suscripción).
  ///
  /// El pago queda ligado a la sesión en que empezó: si mientras se procesa
  /// se cierra sesión o se entra de nuevo (aun con la misma cuenta), no
  /// marca la sesión nueva. Si no se puede guardar en el teléfono, la
  /// suscripción queda activa solo en memoria (hasta cerrar la app); el
  /// estado "en curso" se termina siempre.
  Future<bool?> subscribe(Future<bool> Function() pay) async {
    final s = _session;
    if (s == null || s.account == null || s.hasSubscription || subscribing) {
      return null;
    }
    final id = _sessionId;
    _paymentSession = id;
    notifyListeners();

    var paid = false;
    try {
      try {
        paid = await pay();
      } catch (_) {
        paid = false;
      }
      final current = _session;
      if (paid && id == _sessionId && current != null) {
        _session = current._copyWith(
          clubId: current.clubId,
          viewAs: current.viewAs,
          paid: true,
        );
        try {
          await persist();
        } catch (_) {
          // Queda activa en memoria (ver arriba).
        }
      }
    } finally {
      if (_paymentSession == id) _paymentSession = null;
      notifyListeners();
    }
    return paid;
  }

  Future<void> logout() async {
    _sessionId++;
    _clearDrafts();
    _session = null;
    final prefs = await SharedPreferences.getInstance();
    for (final key in [_kind, _rut, _club, _view, _paid]) {
      await prefs.remove(key);
    }
    notifyListeners();
  }

  /// Guarda la sesión en el teléfono. Las pruebas lo reemplazan en una
  /// subclase para simular un guardado que falla.
  @protected
  Future<void> persist() async {
    final s = _session;
    final prefs = await SharedPreferences.getInstance();
    if (s == null) return;
    await prefs.setString(_kind, s.isVisitor ? 'visitor' : 'account');
    if (s.account != null) {
      await prefs.setString(_rut, s.account!.rut);
    } else {
      await prefs.remove(_rut);
    }
    if (s.clubId != null) {
      await prefs.setString(_club, s.clubId!);
    } else {
      await prefs.remove(_club);
    }
    if (s.viewAs != null) {
      await prefs.setString(_view, s.viewAs!.name);
    } else {
      await prefs.remove(_view);
    }
    if (s.paidSubscription) {
      await prefs.setBool(_paid, true);
    } else {
      await prefs.remove(_paid);
    }
  }
}

/// Da acceso a la sesión desde cualquier pantalla.
class SessionScope extends InheritedNotifier<SessionController> {
  const SessionScope({
    super.key,
    required SessionController controller,
    required super.child,
  }) : super(notifier: controller);

  static SessionController of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<SessionScope>()!
      .notifier!;
}
