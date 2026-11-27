/// Línea de la papeleta para un jugador (mockup "Papeleta": ASIST., GOLES,
/// AMAR. y ROJA). DUMMY en los datos de muestra.
class ScoresheetLine {
  final String playerId;

  /// Asistió al partido (queda en la alineación).
  final bool present;

  /// Goles que marcó (para su equipo).
  final int goals;

  /// Vio tarjeta amarilla.
  final bool yellow;

  /// Vio tarjeta roja.
  final bool red;

  const ScoresheetLine({
    required this.playerId,
    this.present = true,
    this.goals = 0,
    this.yellow = false,
    this.red = false,
  });

  /// Tiene goles o tarjetas.
  bool get hasEvents => goals > 0 || yellow || red;

  factory ScoresheetLine.fromJson(Map<String, dynamic> json) => ScoresheetLine(
        playerId: json['jugador'] as String,
        present: json['presente'] as bool? ?? true,
        goals: json['goles'] as int? ?? 0,
        yellow: json['amarilla'] as bool? ?? false,
        red: json['roja'] as bool? ?? false,
      );

  Map<String, Object> toJson() => {
        'jugador': playerId,
        'presente': present,
        'goles': goals,
        'amarilla': yellow,
        'roja': red,
      };

  @override
  bool operator ==(Object other) =>
      other is ScoresheetLine &&
      other.playerId == playerId &&
      other.present == present &&
      other.goals == goals &&
      other.yellow == yellow &&
      other.red == red;

  @override
  int get hashCode => Object.hash(playerId, present, goals, yellow, red);
}

/// Papeleta digital de un partido: la llena el club en turno con el
/// marcador final, la asistencia, los goles y las tarjetas de cada jugador,
/// y el informe arbitral. No registra minutos.
///
/// Al enviarla (`LeagueRepository.submitScoresheet`) el partido queda "por
/// validar" (`MatchStatus.pendingValidation`) y en solo lectura; no cuenta en
/// la tabla, las estadísticas ni las suspensiones hasta que la asociación lo
/// valide. En los datos de muestra el envío es SIMULADO: se guarda en el
/// teléfono, nunca en el archivo de datos ni en un servidor.
class Scoresheet {
  final String matchId;
  final int homeGoals;
  final int awayGoals;

  /// Jugadores del local y de la visita, en el orden en que se muestran. Un
  /// jugador que no está en la lista cuenta como ausente.
  final List<ScoresheetLine> home;
  final List<ScoresheetLine> away;

  /// "Informe arbitral y conductas antirreglamentarias" (texto libre,
  /// opcional). `null` si no se escribió nada.
  final String? report;

  /// Cuándo se envió. `null` si no se sabe: las papeletas que ya vienen en
  /// los datos (p. ej. la "por validar" del archivo de muestra) se arman
  /// desde el partido, que no guarda la hora de envío.
  final DateTime? sentAt;

  Scoresheet({
    required this.matchId,
    required this.homeGoals,
    required this.awayGoals,
    List<ScoresheetLine> home = const [],
    List<ScoresheetLine> away = const [],
    String? report,
    this.sentAt,
  })  : home = List.unmodifiable(home),
        away = List.unmodifiable(away),
        report = (report == null || report.trim().isEmpty) ? null : report;

  /// Todas las líneas: primero el local y luego la visita.
  List<ScoresheetLine> get lines => [...home, ...away];

  /// Línea de un jugador, o `null` si no está en la papeleta.
  ScoresheetLine? lineOf(String playerId) =>
      lines.where((l) => l.playerId == playerId).firstOrNull;

  /// Jugadores presentes de cada lado, en el orden de la papeleta.
  List<String> get homePresent => [for (final l in home) if (l.present) l.playerId];
  List<String> get awayPresent => [for (final l in away) if (l.present) l.playerId];

  factory Scoresheet.fromJson(Map<String, dynamic> json) {
    List<ScoresheetLine> lines(String key) => [
          for (final l in json[key] as List? ?? [])
            ScoresheetLine.fromJson(l as Map<String, dynamic>),
        ];
    final sent = json['enviada'] as String?;
    return Scoresheet(
      matchId: json['partido'] as String,
      homeGoals: json['golesLocal'] as int,
      awayGoals: json['golesVisita'] as int,
      home: lines('local'),
      away: lines('visita'),
      report: json['informe'] as String?,
      sentAt: sent == null ? null : DateTime.parse(sent),
    );
  }

  Map<String, Object> toJson() => {
        'partido': matchId,
        'golesLocal': homeGoals,
        'golesVisita': awayGoals,
        'local': [for (final l in home) l.toJson()],
        'visita': [for (final l in away) l.toJson()],
        if (report case final text?) 'informe': text,
        if (sentAt case final at?) 'enviada': at.toIso8601String(),
      };
}

/// Una papeleta que no se puede enviar (partido suspendido, ya enviado, de
/// otra fecha, datos que no calzan…). [message] se puede mostrar tal cual.
class ScoresheetRejected implements Exception {
  final String message;

  const ScoresheetRejected(this.message);

  @override
  String toString() => 'ScoresheetRejected: $message';
}

/// Avance de carga de las papeletas de una serie en una fecha (mockup
/// "Turno": "Avance de carga N de M"). Se CALCULA desde los partidos.
class ScoresheetProgress {
  /// Papeletas enviadas (por validar o ya validadas).
  final int sent;

  /// Partidos que se pueden llenar: todos menos los suspendidos.
  final int total;

  const ScoresheetProgress({required this.sent, required this.total});

  bool get complete => sent >= total;

  /// De 0 a 1, para la barra; 0 si no hay partidos que llenar.
  double get fraction => total == 0 ? 0 : sent / total;

  @override
  bool operator ==(Object other) =>
      other is ScoresheetProgress && other.sent == sent && other.total == total;

  @override
  int get hashCode => Object.hash(sent, total);

  @override
  String toString() => '$sent de $total';
}
