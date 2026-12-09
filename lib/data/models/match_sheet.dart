import 'scoresheet.dart';

/// Etapa 6.1: base de la NUEVA papeleta del turno (pasos Titulares y
/// suplentes, Firmas, Partido y Cierre de la maqueta "nuevas pantallas del
/// turno"). Solo datos y reglas: las pantallas llegan en las etapas 6.2 a
/// 6.6 y, mientras tanto, la Papeleta digital de la etapa 4 sigue igual.
///
/// La papeleta guarda el partido como una LISTA DE HECHOS ([MatchFact]:
/// "gol del 9", "amarilla al 5"), no como contadores: así un hecho mal
/// anotado se cambia de jugador o se quita, y el marcador, las tarjetas y
/// quién está en cancha se recalculan solos. Todo se puede corregir hasta
/// enviar ([SheetStatus.editable]); después, solo si la asociación la
/// devuelve ([SheetStatus.returned]). Cada cambio queda en [MatchSheet.history].
///
/// Es un valor inmutable: cada operación devuelve una papeleta nueva o
/// lanza [ScoresheetRejected] con un mensaje que se puede mostrar tal cual.
/// Se guarda en el teléfono a cada cambio con `MatchSheetStore`.

/// Lado del partido.
enum Side {
  home,
  away;

  Side get other => this == home ? away : home;

  static Side parse(String value) =>
      value == 'visita' ? Side.away : Side.home;

  String get code => this == home ? 'local' : 'visita';
}

/// Cómo entra un jugador a la papeleta (paso "Titulares y suplentes").
enum LineupRole {
  starter,
  substitute;

  String get code => this == starter ? 'titular' : 'suplente';

  static LineupRole parse(String value) =>
      value == 'suplente' ? substitute : starter;
}

/// En qué va la papeleta.
enum SheetStatus {
  /// Armando titulares y firmas; aún no empieza el partido.
  draft('borrador'),

  /// El partido empezó: se anotan goles, tarjetas y cambios.
  inPlay('enJuego'),

  /// Terminó el partido: resumen, informe y firmas de cierre.
  closed('cerrada'),

  /// Enviada (o en cola para enviarse cuando haya señal). Solo lectura.
  sent('enviada'),

  /// La asociación la devolvió para corregir: se edita y se reenvía.
  /// TODO(asociación): cómo se pide y quién autoriza devolverla.
  returned('devuelta'),

  /// Validada por la asociación. Solo lectura.
  validated('validada');

  final String code;
  const SheetStatus(this.code);

  /// Se puede cambiar (hasta enviar, o si la asociación la devolvió).
  bool get editable => this != sent && this != validated;

  static SheetStatus parse(String value) =>
      values.where((s) => s.code == value).firstOrNull ?? draft;
}

/// Quién firma el cierre de la papeleta (paso "Cierre y envío", etapa 6.6).
/// TODO(asociación): qué firmas de cierre son obligatorias y si firman
/// también los delegados (la maqueta muestra turno y árbitro).
enum ClosingSigner {
  turno('turno'),
  referee('arbitro');

  final String code;
  const ClosingSigner(this.code);

  static ClosingSigner? parse(String value) =>
      values.where((s) => s.code == value).firstOrNull;
}

/// Firma dibujada con el dedo o un lápiz táctil. Se guarda el TRAZO (no una
/// imagen): cada línea es una lista de puntos `x, y` en una grilla de 0 a
/// [scale], así se puede dibujar de nuevo a cualquier tamaño (en la lista,
/// en el PDF) y pesa poco.
class Signature {
  /// Tamaño de la grilla de los puntos (0 a 1000 en cada eje).
  static const int scale = 1000;

  /// Puntos mínimos para aceptar una firma ("Falta la firma." si son
  /// menos): evita un toque suelto o un punto.
  static const int minPoints = 8;

  /// Líneas del trazo; cada una con sus puntos como `[x0, y0, x1, y1, …]`.
  final List<List<int>> strokes;

  /// Hora del teléfono al firmar.
  final DateTime signedAt;

  /// Firmó después de empezar el partido ("firmó atrasado").
  final bool late;

  Signature({
    required List<List<int>> strokes,
    required this.signedAt,
    this.late = false,
  }) : strokes = List.unmodifiable([for (final s in strokes) List<int>.unmodifiable(s)]);

  /// Cantidad de puntos del trazo.
  int get pointCount => strokes.fold(0, (sum, s) => sum + s.length ~/ 2);

  /// Tiene trazo suficiente para contar como firma.
  bool get isEnough => pointCount >= minPoints;

  factory Signature.fromJson(Map<String, dynamic> json) => Signature(
        strokes: [
          for (final s in json['trazos'] as List) [for (final v in s as List) v as int],
        ],
        signedAt: DateTime.parse(json['hora'] as String),
        late: json['atrasado'] as bool? ?? false,
      );

  Map<String, Object> toJson() => {
        'trazos': strokes,
        'hora': signedAt.toIso8601String(),
        if (late) 'atrasado': true,
      };
}

/// Un jugador anotado en la papeleta: titular o suplente, con su número de
/// camiseta del día y su firma.
class LineupEntry {
  final String playerId;
  final Side side;
  final LineupRole role;

  /// Número de camiseta del día (se escribe al firmar). `null` si aún no.
  final int? shirt;

  /// `null` si aún no firma (o se anuló su firma).
  final Signature? signature;

  const LineupEntry({
    required this.playerId,
    required this.side,
    required this.role,
    this.shirt,
    this.signature,
  });

  bool get signed => signature != null;

  LineupEntry copyWith({
    LineupRole? role,
    int? shirt,
    Signature? signature,
    bool clearSignature = false,
  }) =>
      LineupEntry(
        playerId: playerId,
        side: side,
        role: role ?? this.role,
        shirt: shirt ?? this.shirt,
        signature: clearSignature ? null : signature ?? this.signature,
      );

  factory LineupEntry.fromJson(Map<String, dynamic> json) => LineupEntry(
        playerId: json['jugador'] as String,
        side: Side.parse(json['lado'] as String),
        role: LineupRole.parse(json['rol'] as String),
        shirt: json['camiseta'] as int?,
        signature: json['firma'] == null
            ? null
            : Signature.fromJson(json['firma'] as Map<String, dynamic>),
      );

  Map<String, Object> toJson() => {
        'jugador': playerId,
        'lado': side.code,
        'rol': role.code,
        if (shirt case final n?) 'camiseta': n,
        if (signature case final s?) 'firma': s.toJson(),
      };
}

/// Tipo de hecho del partido.
enum FactKind {
  /// Gol del jugador para su equipo.
  goal('gol'),

  /// Gol en contra: lo hace el jugador, suma al rival y no cuenta como gol
  /// suyo.
  ownGoal('golEnContra'),

  /// Gol del equipo sin saber quién lo hizo (se puede asignar después con
  /// "Cambiar jugador").
  unknownGoal('golSinIdentificar'),

  yellow('amarilla'),
  red('roja'),

  /// Cambio: sale [MatchFact.playerId], entra [MatchFact.playerInId].
  substitution('cambio');

  final String code;
  const FactKind(this.code);

  static FactKind parse(String value) =>
      values.firstWhere((k) => k.code == value);
}

/// Un hecho del partido ("Registro del partido").
class MatchFact {
  /// Único dentro de la papeleta; no se reutiliza al quitar un hecho.
  final int id;
  final FactKind kind;
  final Side side;

  /// Quién lo hizo (o quién sale, en un cambio). `null` solo en
  /// [FactKind.unknownGoal].
  final String? playerId;

  /// Quién entra, solo en [FactKind.substitution].
  final String? playerInId;

  /// Minuto, opcional. TODO(decisión): si el minuto se pide desde el inicio.
  final int? minute;

  const MatchFact({
    required this.id,
    required this.kind,
    required this.side,
    this.playerId,
    this.playerInId,
    this.minute,
  });

  bool get isGoal =>
      kind == FactKind.goal ||
      kind == FactKind.ownGoal ||
      kind == FactKind.unknownGoal;

  /// Equipo al que suma, si es gol (el rival en un gol en contra).
  Side? get scoringSide => switch (kind) {
        FactKind.goal || FactKind.unknownGoal => side,
        FactKind.ownGoal => side.other,
        _ => null,
      };

  MatchFact withPlayer(String? playerId) => MatchFact(
        id: id,
        kind: playerId != null && kind == FactKind.unknownGoal
            ? FactKind.goal
            : kind,
        side: side,
        playerId: playerId,
        playerInId: playerInId,
        minute: minute,
      );

  factory MatchFact.fromJson(Map<String, dynamic> json) => MatchFact(
        id: json['id'] as int,
        kind: FactKind.parse(json['tipo'] as String),
        side: Side.parse(json['lado'] as String),
        playerId: json['jugador'] as String?,
        playerInId: json['entra'] as String?,
        minute: json['minuto'] as int?,
      );

  Map<String, Object> toJson() => {
        'id': id,
        'tipo': kind.code,
        'lado': side.code,
        if (playerId case final p?) 'jugador': p,
        if (playerInId case final p?) 'entra': p,
        if (minute case final m?) 'minuto': m,
      };
}

/// Una línea del historial de correcciones (lo ve la asociación al
/// validar).
class HistoryEntry {
  final DateTime at;
  final String text;

  const HistoryEntry(this.at, this.text);

  factory HistoryEntry.fromJson(Map<String, dynamic> json) =>
      HistoryEntry(DateTime.parse(json['hora'] as String), json['texto'] as String);

  Map<String, Object> toJson() => {'hora': at.toIso8601String(), 'texto': text};
}

/// Estado de un jugador en cancha en un momento del partido.
class _Field {
  final Set<String> on = {};
  final Set<String> out = {};
  final Set<String> entered = {};
  final Map<String, int> yellows = {};
  final Set<String> sentOff = {};
}

/// La nueva papeleta de un partido.
class MatchSheet {
  /// Titulares por equipo como máximo.
  static const int maxStarters = 11;

  /// Mínimo de jugadores para jugar; con menos se ofrece "Partido no
  /// jugado". TODO(asociación): mínimo del reglamento (por defecto 7).
  static const int minPlayers = 7;

  final String matchId;
  final SheetStatus status;

  /// Jugadores anotados (titulares y suplentes de ambos equipos), en el
  /// orden en que se anotaron.
  final List<LineupEntry> lineup;

  /// Hechos del partido, en el orden en que pasaron.
  final List<MatchFact> facts;

  /// "Informe del partido" (texto libre).
  final String report;

  /// Historial de lo que se hizo y corrigió, en orden.
  final List<HistoryEntry> history;

  /// Próximo id de hecho.
  final int nextFactId;

  /// Firmas de cierre (turno y árbitro), en el paso "Cierre y envío".
  final Map<ClosingSigner, Signature> closingSignatures;

  MatchSheet({
    required this.matchId,
    this.status = SheetStatus.draft,
    List<LineupEntry> lineup = const [],
    List<MatchFact> facts = const [],
    this.report = '',
    List<HistoryEntry> history = const [],
    this.nextFactId = 1,
    Map<ClosingSigner, Signature> closingSignatures = const {},
  })  : lineup = List.unmodifiable(lineup),
        facts = List.unmodifiable(facts),
        history = List.unmodifiable(history),
        closingSignatures = Map.unmodifiable(closingSignatures);

  MatchSheet _copy({
    SheetStatus? status,
    List<LineupEntry>? lineup,
    List<MatchFact>? facts,
    String? report,
    int? nextFactId,
    Map<ClosingSigner, Signature>? closingSignatures,
    required DateTime at,
    required String note,
  }) =>
      MatchSheet(
        matchId: matchId,
        status: status ?? this.status,
        lineup: lineup ?? this.lineup,
        facts: facts ?? this.facts,
        report: report ?? this.report,
        history: [...history, HistoryEntry(at, note)],
        nextFactId: nextFactId ?? this.nextFactId,
        closingSignatures: closingSignatures ?? this.closingSignatures,
      );

  // ---------------------------------------------------------------------
  // Consultas
  // ---------------------------------------------------------------------

  LineupEntry? entryOf(String playerId) =>
      lineup.where((e) => e.playerId == playerId).firstOrNull;

  List<LineupEntry> lineupOf(Side side, [LineupRole? role]) => [
        for (final e in lineup)
          if (e.side == side && (role == null || e.role == role)) e,
      ];

  int startersOf(Side side) => lineupOf(side, LineupRole.starter).length;

  /// Firmaron / anotados, de ambos equipos.
  int get signedCount => lineup.where((e) => e.signed).length;

  MatchFact? factOf(int id) => facts.where((f) => f.id == id).firstOrNull;

  /// Goles de cada equipo, calculados desde los hechos.
  ({int home, int away}) get score {
    var home = 0;
    var away = 0;
    for (final f in facts) {
      switch (f.scoringSide) {
        case Side.home:
          home++;
        case Side.away:
          away++;
        case null:
          break;
      }
    }
    return (home: home, away: away);
  }

  /// Repite los hechos en orden. Devuelve quién está en cancha al final y
  /// los hechos que no calzan (jugador que no estaba en cancha en ese
  /// momento, p. ej. después de quitar un cambio).
  (_Field, Set<int>) _replay() {
    final field = _Field();
    for (final e in lineup) {
      if (e.role == LineupRole.starter) field.on.add(e.playerId);
    }
    final review = <int>{};
    for (final f in facts) {
      final p = f.playerId;
      if (p != null && !field.on.contains(p)) review.add(f.id);
      switch (f.kind) {
        case FactKind.yellow:
          if (p == null) break;
          final n = (field.yellows[p] ?? 0) + 1;
          field.yellows[p] = n;
          if (n >= 2) {
            field.sentOff.add(p);
            field.on.remove(p);
          }
        case FactKind.red:
          if (p == null) break;
          field.sentOff.add(p);
          field.on.remove(p);
        case FactKind.substitution:
          final inId = f.playerInId;
          if (inId == null ||
              field.on.contains(inId) ||
              field.out.contains(inId) ||
              field.sentOff.contains(inId)) {
            review.add(f.id);
          }
          if (p != null) {
            field.on.remove(p);
            field.out.add(p);
          }
          if (inId != null) {
            field.on.add(inId);
            field.entered.add(inId);
          }
        case FactKind.goal || FactKind.ownGoal || FactKind.unknownGoal:
          break;
      }
    }
    return (field, review);
  }

  /// Jugadores en cancha ahora (titulares, más los que entraron, menos los
  /// que salieron o fueron expulsados).
  Set<String> get onField => _replay().$1.on;

  /// Hechos que hay que revisar porque su jugador no estaba en cancha en
  /// ese momento (p. ej. se quitó el cambio por el que entró).
  Set<int> get factsToReview => _replay().$2;

  /// Expulsado: roja directa o dos amarillas (la segunda amarilla cuenta
  /// como roja sola, no se anota aparte).
  bool sentOff(String playerId) => _replay().$1.sentOff.contains(playerId);

  int yellowsOf(String playerId) => facts
      .where((f) => f.kind == FactKind.yellow && f.playerId == playerId)
      .length;

  int goalsOf(String playerId) => facts
      .where((f) => f.kind == FactKind.goal && f.playerId == playerId)
      .length;

  // ---------------------------------------------------------------------
  // Operaciones
  // ---------------------------------------------------------------------

  void _checkEditable() {
    if (!status.editable) {
      throw const ScoresheetRejected(
          'La papeleta ya se envió: solo la asociación puede devolverla para corregir.');
    }
  }

  LineupEntry _entry(String playerId) {
    final e = entryOf(playerId);
    if (e == null) {
      throw const ScoresheetRejected('Ese jugador no está en la papeleta.');
    }
    return e;
  }

  /// Paso "Titulares y suplentes": anota a [playerId] de [side] como
  /// [role], o lo saca de la papeleta con `null`. Antes de empezar se
  /// cambia libremente; después solo se puede agregar un suplente (un
  /// atrasado).
  MatchSheet setRole(String playerId, Side side, LineupRole? role,
      {required DateTime at}) {
    _checkEditable();
    final current = entryOf(playerId);
    if (current != null && current.side != side) {
      throw const ScoresheetRejected('Ese jugador ya está en el otro equipo.');
    }
    if (current?.role == role) return this;
    if (status != SheetStatus.draft &&
        !(current == null && role == LineupRole.substitute)) {
      throw const ScoresheetRejected(
          'El partido ya empezó: los titulares no se cambian; usa Cambio.');
    }
    if (role == null) {
      if (current!.signed) {
        throw const ScoresheetRejected(
            'Ese jugador ya firmó: anula su firma primero.');
      }
      return _copy(
        lineup: [for (final e in lineup) if (e.playerId != playerId) e],
        at: at,
        note: 'Quitó a $playerId de la papeleta.',
      );
    }
    if (role == LineupRole.starter && startersOf(side) >= maxStarters) {
      throw const ScoresheetRejected(
          'Ya hay 11 titulares. Pasa uno a suplente primero.');
    }
    final updated = current == null
        ? [...lineup, LineupEntry(playerId: playerId, side: side, role: role)]
        : [
            for (final e in lineup)
              e.playerId == playerId ? e.copyWith(role: role) : e,
          ];
    return _copy(
      lineup: updated,
      at: at,
      note: 'Anotó a $playerId como ${role.code}.',
    );
  }

  void _checkShirt(String playerId, int shirt) {
    if (shirt < 1 || shirt > 99) {
      throw const ScoresheetRejected(
          'El número de camiseta va del 1 al 99.');
    }
    final side = _entry(playerId).side;
    final taken = lineup.where((e) =>
        e.side == side && e.playerId != playerId && e.shirt == shirt);
    if (taken.isNotEmpty) {
      throw ScoresheetRejected(
          'El $shirt ya lo tiene otro jugador de este equipo.');
    }
  }

  /// Paso "Firmas": el jugador escribe su número de camiseta y firma.
  /// Después de empezar el partido queda como "firmó atrasado".
  /// TODO(asociación): hasta cuándo puede firmar un atrasado (por defecto,
  /// lo controla la pantalla: hasta el entretiempo).
  MatchSheet sign(String playerId,
      {required int shirt,
      required List<List<int>> strokes,
      required DateTime at}) {
    _checkEditable();
    final e = _entry(playerId);
    if (e.signed) {
      throw const ScoresheetRejected(
          'Ese jugador ya firmó: anula su firma para firmar de nuevo.');
    }
    _checkShirt(playerId, shirt);
    final signature = Signature(
      strokes: strokes,
      signedAt: at,
      late: status != SheetStatus.draft,
    );
    if (!signature.isEnough) {
      throw const ScoresheetRejected('Falta la firma.');
    }
    return _copy(
      lineup: [
        for (final x in lineup)
          x.playerId == playerId
              ? x.copyWith(shirt: shirt, signature: signature)
              : x,
      ],
      at: at,
      note: signature.late
          ? 'Firmó $playerId (atrasado) con el $shirt.'
          : 'Firmó $playerId con el $shirt.',
    );
  }

  /// Anula la firma de [playerId] (firmó otro en su nombre, firma mal
  /// hecha…). Queda en el historial.
  MatchSheet voidSignature(String playerId, {required DateTime at}) {
    _checkEditable();
    final e = _entry(playerId);
    if (!e.signed) return this;
    return _copy(
      lineup: [
        for (final x in lineup)
          x.playerId == playerId ? x.copyWith(clearSignature: true) : x,
      ],
      at: at,
      note: 'Anuló la firma de $playerId.',
    );
  }

  /// Cambia el número de camiseta (p. ej. cambió de camiseta por sangre).
  MatchSheet changeShirt(String playerId, int shirt, {required DateTime at}) {
    _checkEditable();
    final e = _entry(playerId);
    if (e.shirt == shirt) return this;
    _checkShirt(playerId, shirt);
    return _copy(
      lineup: [
        for (final x in lineup)
          x.playerId == playerId ? x.copyWith(shirt: shirt) : x,
      ],
      at: at,
      note: 'Cambió la camiseta de $playerId del ${e.shirt ?? '–'} al $shirt.',
    );
  }

  /// Empieza el partido: desde aquí se anotan hechos.
  MatchSheet start({required DateTime at}) {
    _checkEditable();
    if (status != SheetStatus.draft) return this;
    return _copy(status: SheetStatus.inPlay, at: at, note: 'Empezó el partido.');
  }

  /// Terminó el partido (paso "Cierre").
  MatchSheet close({required DateTime at}) {
    _checkEditable();
    if (status != SheetStatus.inPlay) {
      throw const ScoresheetRejected('El partido aún no empieza.');
    }
    return _copy(status: SheetStatus.closed, at: at, note: 'Cerró el partido.');
  }

  /// "Volver al partido" desde el cierre, para corregir.
  MatchSheet reopen({required DateTime at}) {
    _checkEditable();
    if (status != SheetStatus.closed && status != SheetStatus.returned) {
      return this;
    }
    return _copy(
        status: SheetStatus.inPlay, at: at, note: 'Volvió al partido para corregir.');
  }

  /// Anota un hecho. [playerId] es quien lo hace (quien sale, en un
  /// cambio); en un cambio, [playerInId] es quien entra.
  MatchSheet addFact(FactKind kind, Side side,
      {String? playerId, String? playerInId, int? minute, required DateTime at}) {
    _checkEditable();
    if (status != SheetStatus.inPlay) {
      throw const ScoresheetRejected(
          'Los goles y tarjetas se anotan con el partido en juego.');
    }
    final field = _replay().$1;
    if (kind == FactKind.unknownGoal) {
      playerId = null;
    } else {
      if (playerId == null) {
        throw const ScoresheetRejected('Elige el jugador.');
      }
      final e = _entry(playerId);
      if (e.side != side) {
        throw const ScoresheetRejected('Ese jugador es del otro equipo.');
      }
      if (!field.on.contains(playerId)) {
        throw ScoresheetRejected(field.sentOff.contains(playerId)
            ? 'Ese jugador fue expulsado.'
            : 'Ese jugador no está en cancha.');
      }
    }
    if (kind == FactKind.substitution) {
      final inId = playerInId;
      final inEntry = inId == null ? null : entryOf(inId);
      if (inEntry == null ||
          inEntry.side != side ||
          inEntry.role != LineupRole.substitute) {
        throw const ScoresheetRejected('Elige un suplente de este equipo.');
      }
      if (!inEntry.signed) {
        throw const ScoresheetRejected('Ese suplente aún no firma.');
      }
      // TODO(asociación): reingreso (por defecto no se permite).
      if (field.entered.contains(inId) || field.out.contains(inId)) {
        throw const ScoresheetRejected('Ese suplente ya entró.');
      }
    } else {
      playerInId = null;
    }
    final fact = MatchFact(
      id: nextFactId,
      kind: kind,
      side: side,
      playerId: playerId,
      playerInId: playerInId,
      minute: minute,
    );
    var note = 'Anotó ${kind.code} de ${side.code}'
        '${playerId == null ? '' : ' ($playerId)'}'
        '${playerInId == null ? '' : ' por $playerInId'}.';
    if (kind == FactKind.yellow && (field.yellows[playerId] ?? 0) == 1) {
      note = '$note Segunda amarilla: queda expulsado.';
    }
    return _copy(
      facts: [...facts, fact],
      nextFactId: nextFactId + 1,
      at: at,
      note: note,
    );
  }

  /// "Cambiar jugador" en el Registro del partido: el hecho pasa a
  /// [playerId] (del mismo equipo). Un gol sin identificar pasa a ser gol
  /// del jugador. No sirve para cambios (se quitan y se anotan de nuevo).
  MatchSheet changeFactPlayer(int factId, String playerId,
      {required DateTime at}) {
    _checkEditable();
    final f = factOf(factId);
    if (f == null) {
      throw const ScoresheetRejected('Ese hecho ya no está en el registro.');
    }
    if (f.kind == FactKind.substitution) {
      throw const ScoresheetRejected(
          'Un cambio no se edita: quítalo y anótalo de nuevo.');
    }
    final e = _entry(playerId);
    if (e.side != f.side) {
      throw const ScoresheetRejected('Ese jugador es del otro equipo.');
    }
    if (f.playerId == playerId) return this;
    return _copy(
      facts: [for (final x in facts) x.id == factId ? x.withPlayer(playerId) : x],
      at: at,
      note: 'Corrigió ${f.kind.code}: de ${f.playerId ?? 'sin identificar'} a $playerId.',
    );
  }

  /// "Quitar" en el Registro del partido (gol anulado, anotado por error…).
  /// Si era un cambio, los hechos posteriores de quien entró quedan en
  /// [factsToReview].
  MatchSheet removeFact(int factId, {required DateTime at}) {
    _checkEditable();
    final f = factOf(factId);
    if (f == null) return this;
    return _copy(
      facts: [for (final x in facts) if (x.id != factId) x],
      at: at,
      note: 'Quitó ${f.kind.code} de ${f.side.code}'
          '${f.playerId == null ? '' : ' (${f.playerId})'}.',
    );
  }

  /// "Deshacer": quita el último hecho anotado.
  MatchSheet undoLastFact({required DateTime at}) =>
      facts.isEmpty ? this : removeFact(facts.last.id, at: at);

  /// Cambia el informe. No queda en el historial (es texto libre).
  MatchSheet withReport(String report) {
    _checkEditable();
    return MatchSheet(
      matchId: matchId,
      status: status,
      lineup: lineup,
      facts: facts,
      report: report,
      history: history,
      nextFactId: nextFactId,
      closingSignatures: closingSignatures,
    );
  }

  /// Firma de cierre de [who] (turno o árbitro), con el partido cerrado.
  MatchSheet signClosing(ClosingSigner who,
      {required List<List<int>> strokes, required DateTime at}) {
    _checkEditable();
    if (status != SheetStatus.closed && status != SheetStatus.returned) {
      throw const ScoresheetRejected(
          'Las firmas de cierre van después de terminar el partido.');
    }
    final signature = Signature(strokes: strokes, signedAt: at);
    if (!signature.isEnough) {
      throw const ScoresheetRejected('Falta la firma.');
    }
    return _copy(
      closingSignatures: {...closingSignatures, who: signature},
      at: at,
      note: 'Firmó el cierre: ${who.code}.',
    );
  }

  /// Anula la firma de cierre de [who] (queda en el historial).
  MatchSheet clearClosing(ClosingSigner who, {required DateTime at}) {
    _checkEditable();
    if (!closingSignatures.containsKey(who)) return this;
    return _copy(
      closingSignatures: {
        for (final e in closingSignatures.entries)
          if (e.key != who) e.key: e.value,
      },
      at: at,
      note: 'Anuló la firma de cierre: ${who.code}.',
    );
  }

  /// Queda enviada (o en cola). Desde aquí es solo lectura.
  MatchSheet markSent({required DateTime at}) {
    _checkEditable();
    if (status != SheetStatus.closed) {
      throw const ScoresheetRejected('Cierra el partido antes de enviar.');
    }
    return _copy(status: SheetStatus.sent, at: at, note: 'Envió la papeleta.');
  }

  /// La papeleta para el envío y la validación de hoy (etapa 4): presentes
  /// son los titulares y los suplentes que entraron, con sus goles (los
  /// goles en contra no cuentan como goles del jugador) y tarjetas (dos
  /// amarillas cuentan como roja). El marcador sale de los hechos.
  Scoresheet toScoresheet() {
    final (field, _) = _replay();
    ScoresheetLine line(LineupEntry e) {
      final present =
          e.role == LineupRole.starter || field.entered.contains(e.playerId);
      final yellows = field.yellows[e.playerId] ?? 0;
      return ScoresheetLine(
        playerId: e.playerId,
        present: present,
        goals: present ? goalsOf(e.playerId) : 0,
        yellow: present && yellows > 0,
        red: present && field.sentOff.contains(e.playerId),
      );
    }

    final s = score;
    return Scoresheet(
      matchId: matchId,
      homeGoals: s.home,
      awayGoals: s.away,
      home: [for (final e in lineupOf(Side.home)) line(e)],
      away: [for (final e in lineupOf(Side.away)) line(e)],
      report: report,
    );
  }

  factory MatchSheet.fromJson(Map<String, dynamic> json) => MatchSheet(
        matchId: json['partido'] as String,
        status: SheetStatus.parse(json['estado'] as String? ?? ''),
        lineup: [
          for (final e in json['alineacion'] as List? ?? [])
            LineupEntry.fromJson(e as Map<String, dynamic>),
        ],
        facts: [
          for (final f in json['hechos'] as List? ?? [])
            MatchFact.fromJson(f as Map<String, dynamic>),
        ],
        report: json['informe'] as String? ?? '',
        history: [
          for (final h in json['historial'] as List? ?? [])
            HistoryEntry.fromJson(h as Map<String, dynamic>),
        ],
        nextFactId: json['siguienteHecho'] as int? ?? 1,
        closingSignatures: {
          for (final e
              in (json['firmasCierre'] as Map<String, dynamic>? ?? {}).entries)
            if (ClosingSigner.parse(e.key) case final who?)
              who: Signature.fromJson(e.value as Map<String, dynamic>),
        },
      );

  Map<String, Object> toJson() => {
        'partido': matchId,
        'estado': status.code,
        'alineacion': [for (final e in lineup) e.toJson()],
        'hechos': [for (final f in facts) f.toJson()],
        if (report.isNotEmpty) 'informe': report,
        'historial': [for (final h in history) h.toJson()],
        'siguienteHecho': nextFactId,
        if (closingSignatures.isNotEmpty)
          'firmasCierre': {
            for (final e in closingSignatures.entries) e.key.code: e.value.toJson(),
          },
      };
}
