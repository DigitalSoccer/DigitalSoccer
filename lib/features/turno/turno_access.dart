import '../../core/session.dart';
import '../../data/league_data.dart';

/// Con qué rol se ven las papeletas de la fecha.
enum ScoresheetRole {
  /// Perfil Turno (la cuenta turno o "Ver la app como" Turno).
  turno,

  /// Administrador: ve las papeletas en solo lectura (las valida desde el
  /// "Panel de la liga", `lib/features/admin/`).
  admin,

  /// Visitante, jugador o suscriptor: no tienen "Panel del turno" en Más.
  none,
}

/// Quién llena las papeletas de la fecha en carga: el club con el que se
/// actúa y si puede editar. Es la ÚNICA regla de acceso, la usan "Papeletas
/// de la fecha" y la papeleta digital.
///
/// - **Cuenta turno** (perfil Turno): actúa con el club de la cuenta; edita
///   solo si ese club está en turno en la fecha en carga
///   ([LeagueData.canFillScoresheets]). Si no lo está, ve en solo lectura.
/// - **"Ver la app como" Turno** con otra cuenta (modo demostración): actúa
///   como el club en turno de la fecha en carga, así la demostración
///   funciona.
/// - **Administrador**: solo lectura.
/// - Los demás perfiles: solo lectura (no llegan a la pantalla).
///
/// TODO(asociación): acceso del turno (hoy, el club que descansa en la
/// fecha en carga).
class ScoresheetAccess {
  final ScoresheetRole role;

  /// Club con el que se actúa (`null`: ninguno, p. ej. el administrador o
  /// una fecha sin turno asignado).
  final String? clubId;

  /// Puede llenar y enviar las papeletas de la fecha en carga.
  final bool canEdit;

  const ScoresheetAccess({
    required this.role,
    required this.clubId,
    required this.canEdit,
  });

  static ScoresheetAccess of(Session? session, LeagueData data) {
    final profile = session?.profile ?? Profile.visitor;
    switch (profile) {
      case Profile.turno:
        final account = session?.account;
        final clubId = account?.profile == Profile.turno
            ? account?.clubId
            // Modo demostración: el club en turno de la fecha en carga.
            : data.round(data.currentRound)?.turnoClubId;
        return ScoresheetAccess(
          role: ScoresheetRole.turno,
          clubId: clubId,
          canEdit: data.canFillScoresheets(clubId, data.currentRound),
        );
      case Profile.admin:
        return const ScoresheetAccess(
          role: ScoresheetRole.admin,
          clubId: null,
          canEdit: false,
        );
      case Profile.visitor || Profile.player || Profile.subscriber:
        return const ScoresheetAccess(
          role: ScoresheetRole.none,
          clubId: null,
          canEdit: false,
        );
    }
  }

  /// Perfil Turno cuyo club no está en turno en la fecha en carga: ve la
  /// lista en solo lectura, con un aviso. Sin club (demostración en una
  /// fecha aún sin turno) no hay aviso: la cabecera ya dice "Por asignar".
  bool get outOfTurn =>
      role == ScoresheetRole.turno && !canEdit && clubId != null;

  /// Puede llenar la papeleta de [match]: puede editar y el partido espera
  /// su papeleta ([LeagueData.canSubmitScoresheet]).
  bool canFill(LeagueData data, Match match) =>
      canEdit && data.canSubmitScoresheet(match.id);

  /// Si la tarjeta de [match] abre la papeleta:
  ///
  /// - suspendido: nunca (no lleva papeleta);
  /// - enviada (por validar o validada): sí, en solo lectura para todos;
  /// - pendiente: solo quien puede llenarla.
  ///
  /// TODO(decisión): el administrador (y el turno fuera de turno) no abren
  /// las pendientes, que aún no tienen nada que mostrar.
  bool canOpen(LeagueData data, Match match) => switch (match.status) {
        MatchStatus.suspended || MatchStatus.scheduled => false,
        MatchStatus.pendingValidation || MatchStatus.finished => true,
        MatchStatus.pendingReport => canFill(data, match),
      };
}
