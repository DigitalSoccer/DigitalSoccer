import '../../core/session.dart';
import '../../data/league_data.dart';

/// Lo marcado para un jugador en la papeleta que se está llenando.
class DraftLine {
  /// Como el mockup, todos parten presentes.
  bool present = true;
  int goals = 0;
  bool yellow = false;
  bool red = false;

  /// Máximo de goles del botón: un toque suma uno y después de
  /// [maxGoals] vuelve a 0, como el mockup (`(g + 1) % 4`).
  static const int maxGoals = 3;

  void togglePresent() {
    present = !present;
    // Un ausente no puede tener goles ni tarjetas (lo exige el envío):
    // se borran al marcarlo ausente.
    if (!present) {
      goals = 0;
      yellow = false;
      red = false;
    }
  }

  void addGoal() => goals = (goals + 1) % (maxGoals + 1);

  ScoresheetLine toLine(String playerId) => ScoresheetLine(
        playerId: playerId,
        present: present,
        goals: present ? goals : 0,
        yellow: present && yellow,
        red: present && red,
      );
}

/// Papeleta a medio llenar de un partido. Vive en MEMORIA mientras la app
/// está abierta (en la sesión, [SessionController.saveDraft]): sobrevive a
/// salir de la papeleta y volver, y se borra al enviarla, al cerrar sesión
/// o al cambiar de perfil en "Ver la app como". No se guarda en el teléfono.
class ScoresheetDraft {
  final String matchId;
  int homeGoals = 0;
  int awayGoals = 0;

  /// Pestaña de equipo elegida (local o visita).
  bool showingAway = false;

  /// "Informe arbitral y conductas antirreglamentarias".
  String report = '';

  /// Mensaje del último envío que falló (`null` si no falló o se volvió a
  /// intentar). Va en el borrador para verlo al volver a abrir la papeleta
  /// si se salió mientras se enviaba.
  String? sendError;

  final Map<String, DraftLine> _lines = {};

  ScoresheetDraft(this.matchId);

  /// Clave del borrador de [matchId] en la sesión.
  static String keyOf(String matchId) => 'papeleta:$matchId';

  /// El borrador de [matchId] en la sesión; si no hay, uno nuevo (0 – 0,
  /// todos presentes) que queda guardado.
  static ScoresheetDraft of(SessionController session, String matchId) {
    final key = keyOf(matchId);
    final saved = session.draft<ScoresheetDraft>(key);
    if (saved != null) return saved;
    final draft = ScoresheetDraft(matchId);
    session.saveDraft(key, draft);
    return draft;
  }

  /// Lo marcado para un jugador (presente y sin goles ni tarjetas si aún no
  /// se tocó).
  DraftLine line(String playerId) =>
      _lines.putIfAbsent(playerId, DraftLine.new);

  /// La papeleta para enviar: [home] y [away] son los planteles de cada
  /// club, en el orden en que se muestran (por número).
  Scoresheet toScoresheet({
    required List<String> home,
    required List<String> away,
  }) =>
      Scoresheet(
        matchId: matchId,
        homeGoals: homeGoals,
        awayGoals: awayGoals,
        home: [for (final id in home) line(id).toLine(id)],
        away: [for (final id in away) line(id).toLine(id)],
        report: report,
      );
}
