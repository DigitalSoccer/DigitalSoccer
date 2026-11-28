import 'dart:ui';

/// Club de la asociación. Nombre, iniciales y color son datos REALES (mockup
/// aprobado); los escudos son iniciales de color hasta tener los oficiales.
/// TODO(asociación): escudos oficiales.
class Club {
  final String id;

  /// Nombre corto que usa la app ("Bdo. O'Higgins").
  final String name;

  /// Nombre completo para la ficha ("Bernardo O'Higgins").
  final String fullName;
  final String initials;
  final Color color;

  /// Cancha habitual (por confirmar).
  final String field;

  /// Redes sociales: opcionales por club (DUMMY, URL ficticias en
  /// example.com). Se muestran solo las que existen; ver [socialLinks].
  /// TODO(decisión): definir si el detalle muestra redes sociales; hoy
  /// opcionales por club, solo si existen.
  final String? facebook;
  final String? instagram;

  /// Inscripción inicial pendiente de pago (DUMMY: campo `inscripcion:
  /// "pendiente"` del archivo de muestra; sin el campo, al día). Ver
  /// `LeagueData.clubsWithPendingInscription`.
  final bool inscriptionPending;

  /// Series en que el club tiene equipo.
  final List<String> seriesIds;

  const Club({
    required this.id,
    required this.name,
    required this.fullName,
    required this.initials,
    required this.color,
    required this.field,
    this.facebook,
    this.instagram,
    this.inscriptionPending = false,
    this.seriesIds = const [],
  });

  /// Redes del club en el orden del mockup "Club" (Facebook, Instagram);
  /// vacía si no tiene ninguna.
  List<SocialLink> get socialLinks => [
        if (facebook case final url?) SocialLink(SocialNetwork.facebook, url),
        if (instagram case final url?) SocialLink(SocialNetwork.instagram, url),
      ];

  bool get hasSocial => socialLinks.isNotEmpty;

  factory Club.fromJson(Map<String, dynamic> json) {
    final social = json['redes'] as Map<String, dynamic>?;
    String? link(String key) {
      final url = (social?[key] as String?)?.trim();
      return url == null || url.isEmpty ? null : url;
    }

    return Club(
      id: json['id'] as String,
      name: json['nombre'] as String,
      fullName: json['nombreCompleto'] as String? ?? json['nombre'] as String,
      initials: json['iniciales'] as String,
      color: parseHexColor(json['color'] as String),
      field: json['cancha'] as String? ?? '',
      facebook: link('facebook'),
      instagram: link('instagram'),
      inscriptionPending: json['inscripcion'] == 'pendiente',
      seriesIds: [for (final s in json['series'] as List? ?? []) s as String],
    );
  }
}

/// Redes que dibuja el mockup "Club".
enum SocialNetwork {
  facebook('Facebook'),
  instagram('Instagram');

  /// Texto del botón en el detalle del equipo.
  final String label;

  const SocialNetwork(this.label);
}

/// Enlace a una red social de un club (DUMMY en los datos de muestra).
class SocialLink {
  final SocialNetwork network;
  final String url;

  const SocialLink(this.network, this.url);

  String get label => network.label;
}

/// "#RRGGBB" -> Color.
Color parseHexColor(String hex) =>
    Color(int.parse(hex.replaceFirst('#', ''), radix: 16) | 0xFF000000);
