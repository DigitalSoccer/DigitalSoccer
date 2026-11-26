enum NewsType { news, announcement, event }

/// Noticia, anuncio o evento (los publica la directiva).
class NewsItem {
  final String id;
  final NewsType type;
  final String title;
  final String summary;
  final DateTime date;

  /// Fondo de la tarjeta: azul, violeta, oscuro o amarillo.
  final String tone;

  const NewsItem({
    required this.id,
    required this.type,
    required this.title,
    required this.summary,
    required this.date,
    required this.tone,
  });

  factory NewsItem.fromJson(Map<String, dynamic> json) => NewsItem(
        id: json['id'] as String,
        type: switch (json['tipo']) {
          'evento' => NewsType.event,
          'anuncio' => NewsType.announcement,
          _ => NewsType.news,
        },
        title: json['titulo'] as String,
        summary: json['resumen'] as String? ?? '',
        date: DateTime.parse(json['fecha'] as String),
        tone: json['tono'] as String? ?? 'oscuro',
      );
}

/// Documento del reglamento.
class RuleDocument {
  final String id;
  final String title;
  final DateTime updated;

  /// Archivo del documento: opcional (DUMMY, URL ficticia en example.com).
  /// `null` si aún no hay archivo.
  /// TODO(asociación): documentos oficiales por recibir.
  final String? url;

  const RuleDocument({
    required this.id,
    required this.title,
    required this.updated,
    this.url,
  });

  /// Tiene archivo: una URL vacía o con solo espacios cuenta como sin
  /// archivo, también si el objeto se arma directo (sin `fromJson`).
  bool get hasFile => url?.trim().isNotEmpty ?? false;

  factory RuleDocument.fromJson(Map<String, dynamic> json) {
    final url = (json['url'] as String?)?.trim();
    return RuleDocument(
      id: json['id'] as String,
      title: json['titulo'] as String,
      updated: DateTime.parse(json['actualizado'] as String),
      url: url == null || url.isEmpty ? null : url,
    );
  }
}

/// Perfiles de la app. El visitante no tiene cuenta.
enum Profile { visitor, player, subscriber, turno, admin }

/// Cuenta de PRUEBA para el ingreso simulado (no hay autenticación real).
/// TODO(asociación): acceso real (RUT y clave) y acceso del turno.
class UserAccount {
  final String rut;
  final String password;
  final String name;
  final Profile profile;
  final String? playerId;
  final String? clubId;

  /// Suscripción del jugador de la cuenta ($1.000, pago simulado), separada
  /// del perfil: un turno que es jugador puede tenerla o no. DUMMY. Si el
  /// archivo no la trae, se deduce del perfil (solo el suscriptor la tiene).
  final bool subscribed;

  const UserAccount({
    required this.rut,
    required this.password,
    required this.name,
    required this.profile,
    this.playerId,
    this.clubId,
    this.subscribed = false,
  });

  factory UserAccount.fromJson(Map<String, dynamic> json) {
    final profile = switch (json['perfil']) {
      'suscriptor' => Profile.subscriber,
      'turno' => Profile.turno,
      'admin' => Profile.admin,
      _ => Profile.player,
    };
    return UserAccount(
      rut: json['rut'] as String,
      password: json['clave'] as String,
      name: json['nombre'] as String,
      profile: profile,
      playerId: json['jugador'] as String?,
      clubId: json['club'] as String?,
      subscribed: switch (json['suscripcion']) {
        'activa' => true,
        String() => false,
        _ => profile == Profile.subscriber,
      },
    );
  }
}

/// Beneficio de la suscripción de jugador (DUMMY). Una sola lista para las
/// dos pantallas que los muestran:
/// - Suscripción: todos, con [summary] (una línea).
/// - Perfil de jugador: los que tienen [inProfile], con [title], [detail] e
///   [icon].
/// TODO(decisión): beneficios definitivos de la suscripción por confirmar.
class Benefit {
  final String id;

  /// Texto de una línea (mockup Suscripción).
  final String summary;

  /// Nombre del ícono: persona, calendario, corazon o trofeo. La pantalla
  /// lo traduce a su ícono.
  final String icon;

  /// Se muestra en "Beneficios de tu suscripción" del perfil de jugador.
  final bool inProfile;

  /// Título y detalle del perfil de jugador (solo si [inProfile]).
  final String? title;
  final String? detail;

  const Benefit({
    required this.id,
    required this.summary,
    required this.icon,
    this.inProfile = false,
    this.title,
    this.detail,
  });

  factory Benefit.fromJson(Map<String, dynamic> json) => Benefit(
        id: json['id'] as String,
        summary: json['resumen'] as String,
        icon: json['icono'] as String? ?? '',
        inProfile: json['enPerfil'] as bool? ?? false,
        title: json['titulo'] as String?,
        detail: json['detalle'] as String?,
      );
}
