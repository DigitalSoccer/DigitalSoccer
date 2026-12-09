import 'package:flutter/material.dart';

/// Tema Liga SUR: amarillo #FFC700 y negro #111111, Montserrat. Todos los
/// colores y tamaños de la app salen de aquí (nada repartido por pantalla).
///
/// Los valores claros son los del mockup aprobado; los oscuros se derivan de
/// la marca (fondo casi negro, acentos amarillos) y están por validar.

abstract final class AppFonts {
  static const String family = 'Montserrat';
}

/// Colores del tema activo: `context.colors.x`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  /// Amarillo de la marca y el texto que va encima.
  final Color brand;
  final Color onBrand;

  /// Amarillo suave: círculos de íconos, etiqueta de fecha.
  final Color brandSoft;

  /// Borde de una tarjeta en amarillo suave ("Del líder" en el detalle del
  /// equipo: `#F0DC8A`).
  final Color brandSoftBorder;

  /// Fondo de la pantalla y superficies (tarjetas).
  final Color background;
  final Color surface;

  /// Superficie apagada: pista del selector segmentado, celdas.
  final Color surfaceMuted;

  final Color border;
  final Color borderStrong;
  final Color divider;

  final Color text;
  final Color textMuted;
  final Color textFaint;

  /// Cifras secundarias entre el texto y el apagado: V, E y D de la tabla
  /// de posiciones (`#3B3A37` en el mockup).
  final Color textSoft;

  /// Elemento invertido: chip elegido, botón negro, encabezado de tabla.
  final Color inverse;
  final Color onInverse;

  /// Cabecera negra con franjas amarillas y encabezado negro de la tabla de
  /// posiciones (en oscuro sigue negro, para que "PTS" en amarillo se lea).
  final Color header;
  final Color onHeader;
  final Color onHeaderMuted;
  final Color headerLine;

  /// Línea inferior de la cabecera negra ([StripedHeader]), dibujada por
  /// dentro (no cambia las medidas). En claro es transparente: la cabecera
  /// `#111111` ya contrasta con el fondo, como el mockup. En oscuro la
  /// cabecera sigue negra (así el encabezado de la tabla y el texto encima
  /// no cambian), pero casi no se distinguía del fondo (`#050505` sobre
  /// `#0F0F0E`, 1,06:1); la línea marca dónde termina, con el mismo gris de
  /// los bordes de las tarjetas en oscuro ([raisedBorder]).
  final Color headerEdge;

  /// Borde de los botones sobre la cabecera negra (redes del club:
  /// `#5C5A53`). La cabecera sigue negra en oscuro, así que no cambia.
  final Color onHeaderBorder;

  /// Fila de mi equipo en tablas.
  final Color ownTeam;

  final Color danger;
  final Color cardYellow;
  final Color cardRed;

  /// Azul y dorado de la insignia ANFA del ingreso.
  final Color anfaBlue;
  final Color anfaGold;

  final Color shadow;

  /// Tarjeta negra sobre el fondo ("Turno de la fecha", píldora
  /// "Suspendido"). En oscuro lleva borde para distinguirse del fondo y de
  /// las tarjetas.
  final Color blackCard;
  final Color blackCardBorder;

  /// Esqueleto de carga: bloque y brillo que lo recorre.
  final Color skeleton;
  final Color skeletonHighlight;

  /// Texto sobre el color de un club (iniciales del escudo).
  final Color onClub;

  /// Fondo del avatar genérico del perfil de jugador (`#F0EEE8`).
  final Color avatar;

  /// Borde de una tarjeta montada sobre la cabecera (tarjeta del jugador,
  /// "Próximo partido" de Inicio). En claro es transparente (el mockup no
  /// lo tiene; la sombra basta); en oscuro separa la tarjeta del fondo. Se
  /// dibuja por fuera, sin cambiar las medidas.
  final Color raisedBorder;

  /// Cuadro de una fecha en la asistencia bloqueada (sin suscripción): se
  /// ve gris aun con la atenuación de [AppOpacity.locked].
  final Color lockedBox;

  /// Borde de una tarjeta de noticia (Noticias y anuncios, Inicio). En claro
  /// es el de las tarjetas del mockup ([border]); en oscuro se aclara, porque
  /// el afiche de tono oscuro (`#111111`) se confundiría con el fondo.
  final Color newsCardBorder;

  /// Verde de "listo" (etapa 6.3: "Titulares 11 de 11" completo): borde
  /// [ok] sobre el fondo [okSoft] (maqueta del turno, `#2E7D32`/`#E5F4E4`).
  final Color ok;
  final Color okSoft;

  /// Firma dibujada (etapa 6.4): el recuadro y el campo del número son
  /// blancos como el papel en ambos modos ([signPaper]), con tinta azul
  /// ([signInk]); la miniatura en la lista usa [signThumbInk], que se lee
  /// también sobre las tarjetas oscuras.
  final Color signPaper;
  final Color signInk;
  final Color signThumbInk;

  const AppColors({
    required this.brand,
    required this.onBrand,
    required this.brandSoft,
    required this.brandSoftBorder,
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.borderStrong,
    required this.divider,
    required this.text,
    required this.textMuted,
    required this.textFaint,
    required this.textSoft,
    required this.inverse,
    required this.onInverse,
    required this.header,
    required this.onHeader,
    required this.onHeaderMuted,
    required this.headerLine,
    required this.headerEdge,
    required this.onHeaderBorder,
    required this.ownTeam,
    required this.danger,
    required this.cardYellow,
    required this.cardRed,
    required this.anfaBlue,
    required this.anfaGold,
    required this.shadow,
    required this.blackCard,
    required this.blackCardBorder,
    required this.skeleton,
    required this.skeletonHighlight,
    required this.onClub,
    required this.avatar,
    required this.raisedBorder,
    required this.lockedBox,
    required this.newsCardBorder,
    required this.ok,
    required this.okSoft,
    required this.signPaper,
    required this.signInk,
    required this.signThumbInk,
  });

  static const light = AppColors(
    brand: Color(0xFFFFC700),
    onBrand: Color(0xFF111111),
    brandSoft: Color(0xFFFFF3C2),
    brandSoftBorder: Color(0xFFF0DC8A),
    background: Color(0xFFF5F4F0),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFE8E6DF),
    border: Color(0xFFE8E6DF),
    borderStrong: Color(0xFFD2CFC6),
    divider: Color(0xFFF0EEE8),
    text: Color(0xFF111111),
    textMuted: Color(0xFF5C5A53),
    textFaint: Color(0xFF7A776F),
    textSoft: Color(0xFF3B3A37),
    inverse: Color(0xFF111111),
    onInverse: Color(0xFFFFFFFF),
    header: Color(0xFF111111),
    onHeader: Color(0xFFFFFFFF),
    onHeaderMuted: Color(0xFFD9D6CE),
    headerLine: Color(0xFF3B3A37),
    headerEdge: Color(0x00000000),
    onHeaderBorder: Color(0xFF5C5A53),
    ownTeam: Color(0xFFFFF3C2),
    danger: Color(0xFFC62828),
    cardYellow: Color(0xFFFFC700),
    cardRed: Color(0xFFC62828),
    anfaBlue: Color(0xFF1B2A7A),
    anfaGold: Color(0xFFFFE27A),
    shadow: Color(0x1A111111),
    blackCard: Color(0xFF111111),
    blackCardBorder: Color(0xFF111111),
    skeleton: Color(0xFFE8E6DF),
    skeletonHighlight: Color(0xFFF7F6F2),
    onClub: Color(0xFFFFFFFF),
    avatar: Color(0xFFF0EEE8),
    raisedBorder: Color(0x00000000),
    lockedBox: Color(0xFF7A776F),
    newsCardBorder: Color(0xFFE8E6DF),
    ok: Color(0xFF2E7D32),
    okSoft: Color(0xFFE5F4E4),
    signPaper: Color(0xFFFFFFFF),
    signInk: Color(0xFF1B2A7A),
    signThumbInk: Color(0xFF1B2A7A),
  );

  static const dark = AppColors(
    brand: Color(0xFFFFC700),
    onBrand: Color(0xFF111111),
    brandSoft: Color(0xFF3A3110),
    brandSoftBorder: Color(0xFF5E4F1C),
    background: Color(0xFF0F0F0E),
    surface: Color(0xFF221F1B),
    surfaceMuted: Color(0xFF2F2C27),
    border: Color(0xFF36332D),
    borderStrong: Color(0xFF4A4842),
    divider: Color(0xFF2B2924),
    text: Color(0xFFF5F4F0),
    textMuted: Color(0xFFB4B0A5),
    textFaint: Color(0xFF8E8A80),
    textSoft: Color(0xFFD9D6CE),
    inverse: Color(0xFFF5F4F0),
    onInverse: Color(0xFF111111),
    header: Color(0xFF050505),
    onHeader: Color(0xFFFFFFFF),
    onHeaderMuted: Color(0xFFD9D6CE),
    headerLine: Color(0xFF3B3A37),
    headerEdge: Color(0xFF6B675E),
    onHeaderBorder: Color(0xFF5C5A53),
    ownTeam: Color(0xFF3A3110),
    danger: Color(0xFFFF7A7A),
    cardYellow: Color(0xFFFFC700),
    cardRed: Color(0xFFE53935),
    anfaBlue: Color(0xFF2A3C9E),
    anfaGold: Color(0xFFFFE27A),
    shadow: Color(0x66000000),
    blackCard: Color(0xFF000000),
    blackCardBorder: Color(0xFF75716A),
    skeleton: Color(0xFF2F2C27),
    skeletonHighlight: Color(0xFF47433C),
    onClub: Color(0xFFFFFFFF),
    avatar: Color(0xFF2F2C27),
    raisedBorder: Color(0xFF6B675E),
    lockedBox: Color(0xFF8E8A80),
    newsCardBorder: Color(0xFF6B675E),
    ok: Color(0xFF66BB6A),
    okSoft: Color(0xFF1B3A1D),
    signPaper: Color(0xFFFFFFFF),
    signInk: Color(0xFF1B2A7A),
    signThumbInk: Color(0xFFA9B8FF),
  );

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>() ?? light;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      brand: l(brand, other.brand),
      onBrand: l(onBrand, other.onBrand),
      brandSoft: l(brandSoft, other.brandSoft),
      brandSoftBorder: l(brandSoftBorder, other.brandSoftBorder),
      background: l(background, other.background),
      surface: l(surface, other.surface),
      surfaceMuted: l(surfaceMuted, other.surfaceMuted),
      border: l(border, other.border),
      borderStrong: l(borderStrong, other.borderStrong),
      divider: l(divider, other.divider),
      text: l(text, other.text),
      textMuted: l(textMuted, other.textMuted),
      textFaint: l(textFaint, other.textFaint),
      textSoft: l(textSoft, other.textSoft),
      inverse: l(inverse, other.inverse),
      onInverse: l(onInverse, other.onInverse),
      header: l(header, other.header),
      onHeader: l(onHeader, other.onHeader),
      onHeaderMuted: l(onHeaderMuted, other.onHeaderMuted),
      headerLine: l(headerLine, other.headerLine),
      headerEdge: l(headerEdge, other.headerEdge),
      onHeaderBorder: l(onHeaderBorder, other.onHeaderBorder),
      ownTeam: l(ownTeam, other.ownTeam),
      danger: l(danger, other.danger),
      cardYellow: l(cardYellow, other.cardYellow),
      cardRed: l(cardRed, other.cardRed),
      anfaBlue: l(anfaBlue, other.anfaBlue),
      anfaGold: l(anfaGold, other.anfaGold),
      shadow: l(shadow, other.shadow),
      blackCard: l(blackCard, other.blackCard),
      blackCardBorder: l(blackCardBorder, other.blackCardBorder),
      skeleton: l(skeleton, other.skeleton),
      skeletonHighlight: l(skeletonHighlight, other.skeletonHighlight),
      onClub: l(onClub, other.onClub),
      avatar: l(avatar, other.avatar),
      raisedBorder: l(raisedBorder, other.raisedBorder),
      lockedBox: l(lockedBox, other.lockedBox),
      newsCardBorder: l(newsCardBorder, other.newsCardBorder),
      ok: l(ok, other.ok),
      okSoft: l(okSoft, other.okSoft),
      signPaper: l(signPaper, other.signPaper),
      signInk: l(signInk, other.signInk),
      signThumbInk: l(signThumbInk, other.signThumbInk),
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors => AppColors.of(this);
}

/// Fondos degradados (135°) de las tarjetas de noticias según su `tono`. Los
/// tonos azul, violeta y oscuro son los del mockup; el amarillo no aparece
/// en el mockup y se deriva de la marca (texto oscuro encima). Iguales en
/// modo claro y oscuro.
abstract final class AppNewsTones {
  static const _white = Color(0xFFFFFFFF);

  /// (inicio, fin, texto encima).
  static (Color, Color, Color) of(String tone) => switch (tone) {
        'azul' => (const Color(0xFF1B2A7A), const Color(0xFF3B5BDB), _white),
        'violeta' => (const Color(0xFF6D28D9), const Color(0xFFA78BFA), _white),
        'amarillo' => (
            const Color(0xFFFFC700),
            const Color(0xFFFFE27A),
            const Color(0xFF111111)
          ),
        _ => (const Color(0xFF111111), const Color(0xFF57534E), _white),
      };

  /// Etiqueta de la tarjeta ("EVENTO", "ANUNCIO"): (fondo, texto). En el
  /// mockup va en amarillo con texto negro sobre los tonos azul, violeta y
  /// oscuro. Sobre el tono amarillo (que no está en el mockup) se
  /// invierte, negra con texto amarillo, para que se vea. Salen del tema
  /// (`brand` y `onBrand`, iguales en claro y oscuro).
  /// TODO(decisión): etiqueta sobre el tono amarillo.
  static (Color, Color) tag(BuildContext context, String tone) {
    final c = context.colors;
    return switch (tone) {
      'amarillo' => (c.onBrand, c.brand),
      _ => (c.brand, c.onBrand),
    };
  }
}

/// Espaciados del mockup (márgenes de pantalla de 16 y 20).
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double screen = 16;
  static const double xl = 20;
  static const double xxl = 24;

  /// Separación entre elementos de una tarjeta o fila (`gap: 10px`).
  static const double gap = 10;

  /// Relleno interior de las tarjetas de partido y de turno (14).
  static const double card = 14;

  /// Separación mínima: línea de apoyo bajo un nombre (`margin-top: 2px`).
  static const double hairline = 2;

  /// Separación chica (6): relleno de las tarjetas de lista del detalle del
  /// partido, cifra junto a su ícono, bajo el título de una alineación.
  static const double tight = 6;

  /// Relleno inferior de la cabecera del detalle del partido (26).
  static const double headerBottom = 26;

  /// Margen superior de los avisos de pantalla (vacío, error).
  static const double xxxl = 32;

  /// Margen superior del aviso de tabla vacía (`margin-top: 40px`).
  static const double emptyTop = 40;

  /// Relleno superior de la tarjeta de un club en Equipos (18).
  static const double teamCardTop = 18;

  /// Relleno izquierdo del buscador, donde va la lupa (42).
  static const double searchIndent = 42;

  /// Relleno inferior de la cabecera del detalle del equipo (22).
  static const double clubHeaderBottom = 22;

  /// Insignia "Suspendido": relleno lateral (9) y separación entre el ícono
  /// y el texto (`gap: 5px`).
  static const double badgeX = 9;
  static const double badgeGap = 5;

  /// Relleno lateral de un chip de serie (`padding: 0 16px`).
  static const double chipX = 16;

  /// Perfil de jugador: relleno inferior de la cabecera negra (70) y cuánto
  /// sube la tarjeta del jugador sobre ella (`margin-top: -58px`).
  static const double profileHeaderBottom = 70;
  static const double profileOverlap = 58;

  /// Relleno superior de la tarjeta del jugador (18).
  static const double profileCardTop = 18;

  /// Píldora de la serie del jugador: relleno (`padding: 3px 9px`).
  static const double seriePillX = 9;
  static const double seriePillY = 3;

  /// Bajo la cifra de una tarjeta del perfil (`margin-top: 5px`).
  static const double statLabelTop = 5;

  /// Sobre la sección "Noticias y anuncios" de Inicio (`padding-top: 22px`).
  static const double homeNewsTop = 22;

  /// Reglamento: relleno de la fila de un documento (`padding: 0 16px`) y
  /// separación entre filas (`gap: 10px`), las del mockup.
  static const double documentX = lg;
  static const double documentGap = gap;

  /// Etiqueta "Datos de ejemplo": relleno de la píldora (10 a los lados, 4
  /// arriba y abajo) y margen sobre y bajo ella dentro de su franja.
  static const double sampleBadgeX = 10;
  static const double sampleBadgeY = 4;
  static const double sampleBadgeMargin = 4;

  /// Suscripción: relleno inferior de la cabecera negra (90) y cuánto sube
  /// la tarjeta del plan sobre ella (`margin-top: -64px`).
  static const double subscriptionHeaderBottom = 90;
  static const double subscriptionOverlap = 64;

  /// Tarjeta del plan: relleno (`padding: 20px 18px 18px 18px`).
  static const double planCardTop = 20;
  static const double planCardX = 18;

  /// Bajo la última sección de Suscripción (`padding-bottom: 28px`).
  static const double subscriptionBottom = 28;

  /// Papeletas de la fecha: relleno inferior de la cabecera negra
  /// (`padding: 12px 20px 22px 12px`, como la del detalle del equipo).
  static const double turnoHeaderBottom = clubHeaderBottom;

  /// Etiqueta de estado de una papeleta ("Enviada", "Pendiente",
  /// "Suspendido"): relleno (`padding: 5px 10px`).
  static const double statusTagX = 10;
  static const double statusTagY = 5;

  /// Papeleta digital: sobre "Alineación y tarjetas" y el informe
  /// (`padding: 18px 16px 0 16px`).
  static const double scoresheetSectionTop = 18;

  /// Panel de la liga: relleno inferior de la cabecera negra (`padding:
  /// 12px 20px 22px 12px`, como la del turno), sobre la primera sección
  /// (`padding: 18px 16px 0`) y entre las demás (`padding: 20px 16px 0`);
  /// bajo el título de cada una (`margin: 0 0 10px`).
  static const double panelHeaderBottom = clubHeaderBottom;
  static const double panelFirstSectionTop = 18;
  static const double panelSectionTop = xl;
  static const double panelTitleBottom = gap;

  /// Cifras de la cabecera del panel: sobre ellas (`margin-top: 16px`),
  /// relleno de cada caja (`padding: 10px 12px`) y bajo la cifra
  /// (`margin-top: 4px`).
  static const double panelStatsTop = lg;
  static const double panelStatX = md;
  static const double panelStatY = gap;
  static const double panelStatLabelTop = xs;

  /// Fila de la tarjeta-lista del panel (`padding: 14px 16px`) y sobre sus
  /// botones (`margin-top: 10px`).
  static const double panelRowX = lg;
  static const double panelRowY = card;
  static const double panelButtonsTop = gap;

  /// Tarjeta de "Gestión" (`padding: 14px`) y bajo su título
  /// (`margin-top: 3px`).
  static const double panelTile = card;
  static const double panelTileSubTop = 3;
}

/// Opacidades del mockup.
abstract final class AppOpacity {
  /// Fila de un club sin resultados en la tabla (`opacity: 0.55`).
  static const double dimmed = 0.55;

  /// Asistencia y beneficios del perfil de un jugador sin suscripción
  /// (bloqueados). No está en el mockup; se usa la misma atenuación.
  /// TODO(decisión): cómo se ve lo bloqueado sin suscripción.
  static const double locked = dimmed;

  /// Fondo de la etiqueta "Datos de ejemplo" (el color invertido, al 85 %).
  static const double sampleBadge = 0.85;

  /// Jugador ausente en la papeleta digital (`opacity: 0.5`).
  static const double absent = 0.5;
}

/// Tamaños fijos del mockup (alto mínimo de filas, anchos de columnas,
/// íconos y escudos grandes).
abstract final class AppSizes {
  /// Objetivo táctil mínimo de botones redondos y pestañas (44×44).
  static const double touchTarget = 44;

  /// Flecha "volver" sobre la cabecera negra (el glifo de Material es más
  /// chico que el SVG del mockup).
  static const double backIcon = 30;

  /// Escudo de la cabecera del detalle del partido.
  static const double matchShield = 60;

  /// Alto mínimo de una fila del resumen del partido.
  static const double eventRow = 56;

  /// Columna del minuto en el resumen del partido.
  static const double minuteColumn = 36;

  /// Alto mínimo de una fila de alineación.
  static const double lineupRow = 34;

  /// Columna del número de camiseta en las alineaciones.
  static const double numberColumn = 18;

  /// Hueco reservado para la marca (gol o tarjeta) de un jugador en las
  /// alineaciones, aunque no tenga ninguna.
  static const double lineupMark = 10;

  /// Alto de la barra inferior (con letra grande crece lo necesario).
  static const double navBar = 72;

  /// Píldora amarilla de la pestaña activa y su ícono.
  static const double navPillWidth = 52;
  static const double navPillHeight = 30;
  static const double navIcon = 22;

  /// Separación entre la píldora y la etiqueta de la pestaña (`gap: 3px`).
  static const double navLabelGap = 3;

  /// Tabla de posiciones: alto mínimo del encabezado y de cada fila.
  static const double tableHead = 40;
  static const double tableRow = 48;

  /// Tabla de posiciones: columnas de posición, V/E/D y puntos, y escudo.
  static const double tablePosition = 24;
  static const double tableStat = 26;
  static const double tablePoints = 36;
  static const double tableShield = 26;

  /// Columnas de V/E/D y de puntos en filas compactas (pantallas más
  /// angostas que la del mockup): caben dos y tres cifras.
  static const double tableStatCompact = 22;
  static const double tablePointsCompact = 30;

  /// Ancho de la tabla en el teléfono del mockup (390 − 2 × 16); en una
  /// más angosta las filas se compactan para dejar sitio al nombre del club.
  static const double tableCompactBelow = 358;

  /// Ícono de un aviso de error de carga.
  static const double noticeIcon = 40;

  /// Borde de 1 px de las tarjetas (`border: 1px solid`).
  static const double cardBorder = 1;

  /// Borde amarillo de la tarjeta de un partido con papeleta en curso
  /// (Partidos de la fecha, etapa 6.2).
  static const double turnoActiveBorder = 2;

  /// Titulares y suplentes (etapa 6.3, maqueta del turno): botones
  /// "Titular"/"Suplente" de 48 de alto (82 de ancho mínimo), borde de 2
  /// en las filas, el contador y los botones, y "Siguiente" de 60.
  static const double lineupRoleButton = 48;
  static const double lineupRoleMinWidth = 82;
  static const double lineupBorder = 2;
  static const double lineupNextButton = 60;
  static const double lineupStepBar = 6;

  /// Firmas (etapa 6.4): botón "Firmar" (104×52), cuadro del número de
  /// camiseta (44), miniatura de la firma (72×32), barra de avance (12).
  static const double signButtonMinWidth = 104;
  static const double signButton = 52;
  static const double shirtBox = 44;
  static const double signatureThumbWidth = 72;
  static const double signatureThumbHeight = 32;
  static const double signaturesBar = 12;

  /// Firmar (etapa 6.4, de lado): columna izquierda de 250, campo del número
  /// de camiseta (120×64, borde 3), recuadro de firma (240 de alto),
  /// botones Borrar / Listo (58) y trazo de la firma (4 en el recuadro, 2
  /// en la miniatura).
  static const double signSidePanel = 250;
  static const double shirtFieldWidth = 120;
  static const double shirtFieldHeight = 64;
  static const double shirtFieldBorder = 3;
  static const double signPad = 240;
  static const double signPadButton = 58;
  static const double signStroke = 4;
  static const double signThumbStroke = 2;
  static const double signBaseline = 2;
  static const double signBaselineDash = 8;
  static const double signBaselineGap = 6;

  /// Partido (etapa 6.5): números como botones (56 de alto, borde 3), la
  /// tarjeta dibujada al lado del número (10×14), botones Gol / Amarilla /
  /// Roja / Cambio (58) y "Deshacer" (48).
  static const double numberButton = 56;
  static const double numberButtonBorder = 3;
  static const double bookingMarkWidth = 10;
  static const double bookingMarkHeight = 14;
  static const double actionButton = 58;
  static const double undoButton = 48;
  static const double toastIcon = 28;

  /// Cierre y envío (etapa 6.6): alto de "Enviar papeleta" (60) y de
  /// "Revisar" / "Sí, enviar" (56), y alto mínimo del informe (76).
  static const double sendButton = 60;
  static const double confirmButton = 56;
  static const double reportField = 76;

  /// Círculo del ícono de un aviso vacío y el ícono.
  static const double emptyCircle = 56;
  static const double emptyIcon = 26;

  /// Borde punteado de un aviso vacío: largo de cada trazo y separación.
  static const double dash = 4;
  static const double dashGap = 3;

  /// Tarjeta de un club en Equipos: alto mínimo y escudo.
  static const double teamCardMinHeight = 124;
  static const double teamShield = 60;

  /// Buscador (Equipos): alto mínimo, borde de 1,5 y lupa (a 14 del borde).
  static const double searchField = 48;
  static const double searchBorder = 1.5;
  static const double searchIcon = 18;

  /// Separación que Material 3 pone entre el ícono inicial de un campo de
  /// texto y el texto (`InputDecorator`); se descuenta para que el texto
  /// quede donde lo pone el mockup.
  static const double inputPrefixGap = 4;

  /// Contorno de foco de los campos del mockup (`outline: 2px solid #111;
  /// outline-offset: 1px`): por fuera del borde, sin ocupar espacio.
  static const double focusOutline = 2;
  static const double focusOutlineOffset = 1;

  /// Escudo de la cabecera del detalle del equipo y su anillo amarillo
  /// (`box-shadow: 0 0 0 3px #FFC700`).
  static const double clubShield = 76;
  static const double clubShieldRing = 3;

  /// Botón de una red social sobre la cabecera del club (`min-height: 36px`).
  static const double socialButton = 36;

  /// Fila de un jugador del plantel: alto mínimo y círculo del número.
  static const double playerRow = 52;
  static const double playerNumber = 30;

  /// Flecha de una fila que abre otra pantalla (el glifo de Material es más
  /// chico que el SVG de 16 del mockup).
  static const double rowChevron = 20;

  /// Ícono de la insignia "Suspendido" (SVG de 12 en el mockup).
  static const double badgeIcon = 13;

  /// Chip de serie: alto mínimo (`min-height: 40px`) y borde de 1,5.
  static const double chip = 40;
  static const double chipBorder = 1.5;

  /// Botón amarillo principal del mockup (`height: 56px`: "Iniciar
  /// sesión", "Suscribirme por $1.000", "Enviar papeleta") y botón de
  /// contorno (52).
  static const double filledButton = 56;
  static const double outlinedButton = 52;

  /// Avatar genérico del perfil de jugador (84, anillo amarillo de 3 e
  /// ícono de 40).
  static const double avatar = 84;
  static const double avatarRing = 3;
  static const double avatarIcon = 40;

  /// Escudo junto al nombre del club en el perfil de jugador.
  static const double profileClubShield = 16;

  /// Ícono del aviso "Suspendido la próxima fecha" (20).
  static const double suspensionIcon = 20;

  /// Cuadro de una fecha en la asistencia (hasta 28 de ancho, 28 de alto,
  /// borde de 2 si no asistió) y muestra de la leyenda (12).
  static const double attendanceBox = 28;
  static const double attendanceBorder = 2;
  static const double legendSwatch = 12;

  /// Fila de un beneficio: alto mínimo (66), círculo (40) e ícono (20).
  static const double benefitRow = 66;
  static const double benefitCircle = 40;
  static const double benefitIcon = 20;

  /// Candado de la asistencia bloqueada sin suscripción (no está en el
  /// mockup; del tamaño del ícono de un beneficio).
  static const double lockIcon = benefitIcon;

  /// Afiche de una tarjeta de "Noticias y anuncios": alto (170; con letra
  /// grande crece lo necesario) y ancho máximo del texto encima (260).
  static const double newsImage = 170;
  static const double newsPosterMaxWidth = 260;

  /// Tarjeta de noticia de Inicio: ancho (220) y alto del afiche (96).
  static const double homeNewsCard = 220;
  static const double homeNewsImage = 96;

  /// Reglamento: círculo amarillo de la tarjeta negra (44, ícono 22), fila
  /// de un documento (alto mínimo 68), su cuadro amarillo suave (40, ícono
  /// 20) y la flecha de descarga (20).
  static const double rulesHeroCircle = 44;
  static const double rulesHeroIcon = 22;
  static const double documentRow = 68;
  static const double documentIconBox = 40;
  static const double documentIcon = 20;
  static const double downloadIcon = 20;

  /// Suscripción: círculo amarillo de cada beneficio (24, visto de 14), caja
  /// del medio de pago (alto mínimo 60, borde punteado de 1,5, ícono de 22),
  /// círculo de "Suscripción activa" (36, visto de 18).
  static const double perkCheck = 24;
  static const double perkCheckIcon = 14;
  static const double paymentMethodBox = 60;
  static const double paymentMethodBorder = 1.5;
  static const double paymentMethodIcon = 22;
  static const double activeCheck = 36;
  static const double activeCheckIcon = 18;

  /// Trazo de esos ticks, en unidades del `viewBox` de 24 del SVG
  /// (`stroke-width`): 3,2 en los beneficios y 3 en "Suscripción activa"
  /// (ver `CheckMark`).
  static const double perkCheckStroke = 3.2;
  static const double activeCheckStroke = 3;

  /// Aviso "Pago simulado" (no está en el mockup): ícono de 16.
  static const double simulationIcon = 16;

  /// Indicador de "procesando" dentro del botón amarillo (20, trazo 2,4).
  static const double buttonProgress = 20;
  static const double buttonProgressStroke = 2.4;

  /// Indicador de "procesando" en un botón de texto ("Reiniciando…" de
  /// Más), del alto de su ícono.
  static const double textButtonProgress = 18;

  /// Papeletas de la fecha: alto mínimo de la tarjeta de un partido (68),
  /// columna de la hora y el día (50; con letra grande crece), barra del
  /// "Avance de carga" (8 de alto), borde de la etiqueta "Pendiente" (1,5)
  /// e ícono del aviso amarillo (18).
  static const double scoresheetRow = 68;
  static const double scoresheetTimeColumn = 50;
  static const double progressBar = 8;
  static const double statusTagBorder = 1.5;
  static const double infoNoticeIcon = 18;

  /// Ícono del aviso bajado 1 px para alinearlo con la primera línea
  /// (`margin-top: 1px`).
  static const double infoNoticeIconTop = 1;

  /// Lo más ancha que puede ser la etiqueta de estado de una papeleta,
  /// como fracción de la fila: en pantallas angostas o con letra grande se
  /// achica para dejar sitio a los clubes (en la del mockup no llega).
  static const double statusTagMaxFraction = 0.36;

  /// Papeleta digital: escudos de la cabecera (48, anillo blanco de 2) y
  /// columna de cada club (96).
  static const double scoresheetShield = 48;
  static const double scoresheetShieldRing = 2;
  static const double scoresheetTeamColumn = 96;

  /// Botones − y + del marcador final (44) y borde del − (1,5).
  static const double scoreStepper = touchTarget;
  static const double scoreStepperBorder = 1.5;

  /// Alineación y tarjetas: alto del encabezado (28) y de cada fila (48),
  /// columna del número (22), botones (40, borde de 1,5), tick de la
  /// asistencia (18, trazo 3) y tarjeta dibujada (14×19, borde de 1).
  static const double lineupHead = 28;
  static const double lineupPlayerRow = 48;
  static const double scoresheetNumberColumn = 22;
  static const double lineupButton = 40;
  static const double lineupButtonBorder = 1.5;
  static const double lineupCheck = 18;
  static const double lineupCheckStroke = 3;
  static const double bookingWidth = 14;
  static const double bookingHeight = 19;
  static const double bookingBorder = 1;

  /// Informe arbitral: borde de 1,5 (`rows="3"`: tres líneas).
  static const double reportBorder = 1.5;
  static const int reportLines = 3;

  /// Barra "Papeleta enviada": alto mínimo (56, el del botón) y tick (22,
  /// trazo 3).
  static const double sentBar = filledButton;
  static const double sentCheck = 22;
  static const double sentCheckStroke = 3;

  /// Panel de la liga: botones "Revisar" y "Validar" (`min-height: 44px`;
  /// borde de "Revisar" de 1,5), círculo del ícono de una tarjeta de
  /// "Gestión" (38) con su ícono (20) y alto mínimo de la tarjeta (104).
  /// El escudo de un club con la inscripción pendiente usa el mismo
  /// círculo de 38.
  static const double panelButton = touchTarget;
  static const double panelButtonBorder = 1.5;
  static const double panelTileCircle = 38;
  static const double panelTileIcon = 20;
  static const double panelTileMinHeight = 104;
}

/// Radios del mockup.
abstract final class AppRadius {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 16;
  static const double xl = 20;

  /// Tarjetas destacadas ("Hazte suscriptor", menú de Más).
  static const double card = 18;
  static const double pill = 999;

  /// Píldora amarilla de la pestaña activa (52×30).
  static const double navPill = 15;

  /// Insignia amarilla del líder en la tabla de posiciones.
  static const double badge = 8;

  /// Tarjeta amarilla o roja dibujada en el resumen y las alineaciones del
  /// partido (`border-radius: 2px`).
  static const double booking = 2;

  /// Tarjeta del jugador sobre la cabecera del perfil (22).
  static const double profileCard = 22;

  /// Píldora de la serie del jugador (9).
  static const double seriePill = 9;

  /// Cuadro de una fecha en la asistencia (8) y muestra de la leyenda (4).
  static const double attendanceBox = 8;
  static const double legendSwatch = 4;

  /// Cuadro del ícono de un documento del reglamento (`border-radius:
  /// 12px`).
  static const double iconBox = 12;

  /// Tarjeta del plan de Suscripción sobre la cabecera (22, como la del
  /// jugador).
  static const double planCard = profileCard;

  /// Barra del "Avance de carga" (`border-radius: 4px`).
  static const double progressBar = 4;

  /// Selector segmentado de "Ver la app como": pista (16) y opción (12).
  static const double segmentedTrack = lg;
  static const double segmentedOption = 12;

  /// Pestañas de equipo de la papeleta: pista (14) y pestaña (11).
  static const double scoresheetTabs = md;
  static const double scoresheetTab = 11;

  /// Botones de la alineación de la papeleta (12).
  static const double lineupButton = iconBox;

  /// Panel de la liga: cajas de las cifras de la cabecera (14), botones
  /// "Revisar" y "Validar" (12) y tarjetas de "Gestión" (16). La
  /// tarjeta-lista de las papeletas usa [card] (18).
  static const double panelStat = md;
  static const double panelButton = iconBox;
  static const double panelTile = lg;
}

/// Bordes que no están en el mockup claro y separan en oscuro.
abstract final class AppBorders {
  /// Tarjeta montada sobre la cabecera ([AppColors.raisedBorder]): 1 px
  /// por fuera, así no cambia las medidas; en claro es transparente.
  static Border raised(BuildContext context) => Border.all(
        color: context.colors.raisedBorder,
        width: AppSizes.cardBorder,
        strokeAlign: BorderSide.strokeAlignOutside,
      );

  /// Borde de la tarjeta negra: solo en oscuro ([AppColors.blackCardBorder],
  /// por fuera, para separarla del fondo; el relleno interior sigue siendo
  /// el del mockup). En claro no lleva borde, así mide lo del mockup (358 de
  /// ancho a 390 px).
  static Border blackCard(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? Border.all(
              color: context.colors.blackCardBorder,
              width: AppSizes.cardBorder,
              strokeAlign: BorderSide.strokeAlignOutside,
            )
          : const Border();
}

/// Sombras del mockup.
abstract final class AppShadows {
  /// Tarjeta montada sobre la cabecera: `0 6px 20px rgba(17,17,17,.10)`.
  static List<BoxShadow> raised(BuildContext context) => [
        BoxShadow(
          color: context.colors.shadow,
          blurRadius: 20,
          offset: const Offset(0, 6),
        ),
      ];
}

/// Estilos de texto del mockup (Montserrat). Los tamaños son los del HTML.
abstract final class AppText {
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  /// Interlineado normal de Montserrat (ascendente + descendente = 1,219),
  /// el que usa el navegador cuando el mockup no fija `line-height`. Se
  /// escribe explícito para que el alto no dependa de la letra disponible.
  static const double normalLineHeight = 1.22;

  /// Título de pantalla (26/800).
  static TextStyle title(BuildContext context, {Color? color}) => TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 26,
        fontWeight: FontWeight.w800,
        height: 1.15,
        color: color ?? context.colors.text,
      );

  /// Título de la cabecera blanca con chips de serie (Partidos,
  /// Clasificación): 26/800 con el interlineado normal del `h1` del mockup.
  static TextStyle headerTitle(BuildContext context) =>
      title(context).copyWith(height: normalLineHeight);

  /// Título de sección (18/800).
  static TextStyle section(BuildContext context, {Color? color}) => TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: color ?? context.colors.text,
      );

  /// Etiqueta en mayúsculas espaciadas (11/700), p. ej. "PRÓXIMO PARTIDO".
  static TextStyle eyebrow(BuildContext context, {Color? color}) => TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
        color: color ?? context.colors.textMuted,
      );

  /// Etiqueta de tarjeta pequeña (11/700, espaciado 0,08em), p. ej.
  /// "TARJETAS" y "ÁRBITRO" en el detalle del partido.
  static TextStyle cardEyebrow(BuildContext context, {Color? color}) =>
      eyebrow(context, color: color).copyWith(letterSpacing: 0.88);

  /// Texto destacado de filas (14/700).
  static TextStyle strong(BuildContext context, {double size = 14, Color? color}) =>
      TextStyle(
        fontFamily: AppFonts.family,
        fontSize: size,
        fontWeight: FontWeight.w700,
        color: color ?? context.colors.text,
      );

  /// Texto secundario (12/600).
  static TextStyle muted(BuildContext context, {double size = 12, Color? color}) =>
      TextStyle(
        fontFamily: AppFonts.family,
        fontSize: size,
        fontWeight: FontWeight.w600,
        color: color ?? context.colors.textMuted,
      );

  /// Texto de apoyo en peso medio (500), p. ej. "Descansa y anota los
  /// resultados". [height] para los párrafos (`line-height: 1.5`).
  static TextStyle body(
    BuildContext context, {
    double size = 12,
    Color? color,
    double? height,
  }) =>
      TextStyle(
        fontFamily: AppFonts.family,
        fontSize: size,
        fontWeight: FontWeight.w500,
        height: height,
        color: color ?? context.colors.textMuted,
      );

  /// Altura de línea de los párrafos del mockup (`line-height: 1.5`).
  static const double paragraph = 1.5;

  /// Encabezado de la tabla de posiciones (11/700, espaciado 0,06em).
  static TextStyle tableHead(BuildContext context, {Color? color}) => TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.66,
        color: color ?? context.colors.onHeader,
      );

  /// Cifras V, E y D de la tabla de posiciones (13/600, tabulares).
  static TextStyle tableStat(BuildContext context) => TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: context.colors.textSoft,
        fontFeatures: tabular,
      );

  /// Posición en la tabla (14/800, tabulares, interlineado normal: la
  /// insignia amarilla del líder mide lo mismo que en el mockup).
  static TextStyle tablePosition(BuildContext context, {Color? color}) =>
      TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 14,
        fontWeight: FontWeight.w800,
        height: normalLineHeight,
        color: color ?? context.colors.text,
        fontFeatures: tabular,
      );

  /// Puntos en la tabla (15/800, tabulares, interlineado normal).
  static TextStyle tablePoints(BuildContext context) => TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 15,
        fontWeight: FontWeight.w800,
        height: normalLineHeight,
        color: context.colors.text,
        fontFeatures: tabular,
      );

  /// Tamaño del nombre del club en la tabla (13/700); si una palabra no
  /// cabe se achica como mucho al 70 %.
  static const double tableNameSize = 13;

  /// Nombre del club en la tabla, del tamaño ya ajustado.
  static TextStyle tableName(BuildContext context,
          {double size = tableNameSize}) =>
      strong(context, size: size);

  /// Cantidad de clubes junto al título de Equipos (12/700).
  static TextStyle headerCount(BuildContext context) =>
      strong(context, size: 12, color: context.colors.textMuted);

  /// Texto del buscador (14/600) y su indicación ("Buscar club"), del mismo
  /// tamaño y peso, apagada.
  static TextStyle searchField(BuildContext context, {Color? color}) =>
      TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: color ?? context.colors.text,
      );

  /// Tamaño del nombre del club en su tarjeta de Equipos (13/700,
  /// interlineado 1,25); si una palabra no cabe se achica como mucho al 70 %.
  static const double teamNameSize = 13;

  /// Nombre del club en su tarjeta de Equipos, del tamaño ya ajustado.
  static TextStyle teamName(BuildContext context,
          {double size = teamNameSize}) =>
      strong(context, size: size).copyWith(height: 1.25);

  /// Iniciales del escudo de 60 en la tarjeta de Equipos (19/800; el de la
  /// cabecera del partido, del mismo tamaño, va a 18).
  static const double teamInitialsSize = 19;

  /// Tamaño del nombre completo del club en su cabecera (22/800,
  /// interlineado 1,15); si una palabra no cabe se achica como mucho al
  /// 70 %.
  static const double clubNameSize = 22;

  /// Nombre completo del club en su cabecera, del tamaño ya ajustado.
  static TextStyle clubName(BuildContext context,
          {double size = clubNameSize}) =>
      heavy(context, size: size, height: 1.15, color: context.colors.onHeader);

  /// Iniciales del escudo de 76 en la cabecera del club (26/800).
  static const double clubInitialsSize = 26;

  /// Cifra de una tarjeta del detalle del equipo (26/800, interlineado 1,
  /// tabulares), p. ej. "4°", "36" y "−13".
  static TextStyle statValue(BuildContext context) =>
      number(context).copyWith(height: 1);

  /// Rótulo bajo la cifra de una tarjeta (11/600), p. ej. "Posición".
  static TextStyle statLabel(BuildContext context, {Color? color}) =>
      muted(context, size: 11, color: color);

  /// Texto de un botón de red social sobre la cabecera negra (12/700,
  /// blanco), p. ej. "Facebook".
  static TextStyle socialButton(BuildContext context) =>
      strong(context, size: 12, color: context.colors.onHeader);

  /// Número de camiseta en el círculo de una fila del plantel (12/800).
  static TextStyle playerNumber(BuildContext context) =>
      heavy(context, size: 12);

  /// Insignia "Suspendido" del plantel (11/800, amarilla).
  static TextStyle badge(BuildContext context) =>
      heavy(context, size: 11, color: context.colors.brand);

  /// Título de un aviso vacío (16/800), p. ej. "Aún no hay tabla para esta
  /// serie".
  static TextStyle emptyTitle(BuildContext context) =>
      heavy(context, size: 16);

  /// Texto de un aviso vacío (13/500, interlineado 1,5).
  static TextStyle emptyBody(BuildContext context) =>
      body(context, size: 13, height: paragraph);

  /// Píldora de la serie del jugador (11/800, espaciado 0,08em, sobre el
  /// amarillo), p. ej. "S. SENIOR".
  static TextStyle seriePill(BuildContext context) => heavy(
        context,
        size: 11,
        letterSpacing: 0.88,
        color: context.colors.onBrand,
      );

  /// Tamaño del nombre del jugador en su perfil (24/800, interlineado 1,1);
  /// si una palabra no cabe se achica como mucho al 70 %.
  static const double playerNameSize = 24;

  /// Nombre del jugador en su perfil, del tamaño ya ajustado.
  static TextStyle playerName(BuildContext context,
          {double size = playerNameSize}) =>
      heavy(context, size: size, height: 1.1);

  /// Iniciales del escudo de 16 junto al club del jugador (7/800).
  static const double profileClubInitialsSize = 7;
  static const FontWeight profileClubInitialsWeight = FontWeight.w800;

  /// Aviso "Suspendido la próxima fecha" sobre negro (13/700, blanco).
  static TextStyle suspensionNotice(BuildContext context) =>
      strong(context, size: 13, color: context.colors.onHeader);

  /// Cifra de una tarjeta del perfil de jugador (24/800, interlineado 1,
  /// tabulares), p. ej. "12" partidos. [scale] (hasta 1) la achica junto
  /// con las otras tres cuando la más ancha no cabe.
  static TextStyle profileStatValue(BuildContext context,
          {double scale = 1}) =>
      number(context, size: 24 * scale).copyWith(height: 1);

  /// Rótulo bajo la cifra del perfil de jugador (10/700, espaciado 0,04em),
  /// p. ej. "AMARILLAS". [scale] como en [profileStatValue] (el espaciado
  /// se achica con la letra).
  static TextStyle profileStatLabel(BuildContext context,
          {double scale = 1}) =>
      TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 10 * scale,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.4 * scale,
        color: context.colors.textMuted,
      );

  /// Título de una sección del perfil de jugador (16/800), p. ej.
  /// "Asistencia" y "Beneficios de tu suscripción".
  static TextStyle profileSection(BuildContext context) =>
      heavy(context, size: 16);

  /// Conteo de la asistencia (13/800), p. ej. "8 de 10 fechas".
  static TextStyle attendanceCount(BuildContext context) =>
      heavy(context, size: 13);

  /// Fecha bajo su cuadro de asistencia (9/700), p. ej. "F3".
  static TextStyle attendanceRound(BuildContext context) =>
      strong(context, size: 9, color: context.colors.textMuted);

  /// Leyenda de la asistencia (11/600), p. ej. "Asistió".
  static TextStyle legend(BuildContext context) =>
      muted(context, size: 11, color: context.colors.textSoft);

  /// Título de una tarjeta de noticia de Inicio (14/700, interlineado 1,3).
  static TextStyle homeNewsTitle(BuildContext context) =>
      strong(context).copyWith(height: 1.3);

  /// Mensaje de un aviso de error de carga (15/700), p. ej. "No pudimos
  /// cargar la tabla.".
  static TextStyle errorMessage(BuildContext context) =>
      strong(context, size: 15);

  /// Título de una pantalla abierta con "Volver" sobre la cabecera blanca
  /// (22/800, interlineado normal del `h1`), p. ej. "Noticias y anuncios".
  static TextStyle subpageTitle(BuildContext context) =>
      heavy(context, size: 22, height: normalLineHeight);

  /// Etiqueta sobre el afiche de una noticia (11/800, espaciado 0,08em),
  /// p. ej. "EVENTO". [color] según el tono ([AppNewsTones.tag]).
  static TextStyle newsTag(BuildContext context, {required Color color}) =>
      heavy(context, size: 11, letterSpacing: 0.88, color: color);

  /// Texto grande sobre el afiche de una noticia (22/800, interlineado
  /// 1,15). [color] según el tono ([AppNewsTones.of]).
  static TextStyle newsPoster(BuildContext context, {required Color color}) =>
      heavy(context, size: 22, height: 1.15, color: color);

  /// Título de una noticia bajo el afiche (16/800, interlineado 1,3).
  static TextStyle newsTitle(BuildContext context) =>
      heavy(context, size: 16, height: 1.3);

  /// Resumen de una noticia (13/500, interlineado 1,45, apagado).
  static TextStyle newsBody(BuildContext context) =>
      body(context, size: 13, height: 1.45);

  /// Título de la tarjeta negra del reglamento (15/800, blanco):
  /// "Reglamento Caupolicán Chiguayante".
  static TextStyle rulesHeroTitle(BuildContext context) =>
      heavy(context,
          size: 15, height: normalLineHeight, color: context.colors.onHeader);

  /// Texto de la tarjeta negra del reglamento (12/500, interlineado 1,4).
  static TextStyle rulesHeroBody(BuildContext context) => body(context,
      height: 1.4, color: context.colors.onHeaderMuted);

  /// Nombre de un documento del reglamento (15/700), p. ej. "Juveniles".
  static TextStyle documentTitle(BuildContext context) =>
      strong(context, size: 15).copyWith(height: normalLineHeight);

  /// "Actualizado el 12 sep 2019" bajo el nombre del documento (12/600).
  static TextStyle documentDate(BuildContext context) =>
      muted(context).copyWith(height: normalLineHeight);

  /// Título grande sobre la cabecera negra de Suscripción (28/800,
  /// interlineado 1,15, blanco): "Juega con tu perfil completo".
  static TextStyle heroTitle(BuildContext context) =>
      heavy(context, size: 28, height: 1.15, color: context.colors.onHeader);

  /// Nombre del plan (14/800): "Suscripción de jugador".
  static TextStyle planTitle(BuildContext context) => heavy(context, size: 14);

  /// Línea bajo el nombre del plan (12/500): "Un pago por jugador".
  static TextStyle planSubtitle(BuildContext context) => body(context);

  /// Precio del plan (36/800, interlineado 1, tabulares): "$1.000".
  static TextStyle planPrice(BuildContext context) =>
      number(context, size: 36).copyWith(height: 1);

  /// Un beneficio de la lista del plan (14/600): "Acceso a premios e
  /// incentivos".
  static TextStyle perk(BuildContext context) =>
      muted(context, size: 14, color: context.colors.text);

  /// Texto de la caja del medio de pago (14/600, apagado).
  static TextStyle paymentMethod(BuildContext context) =>
      muted(context, size: 14);

  /// Nota bajo el botón (12/500, apagada): "Tu aporte financia la
  /// plataforma de la liga.".
  static TextStyle subscriptionNote(BuildContext context) => body(context);

  /// Aviso "Pago simulado: no se cobra nada." (12/700). No está en el
  /// mockup; va en el color del texto para que se lea.
  static TextStyle simulationNotice(BuildContext context) =>
      strong(context, size: 12);

  /// "Suscripción activa" sobre la tarjeta negra (15/800, blanco) y su
  /// línea de apoyo (12/500).
  static TextStyle activeTitle(BuildContext context) =>
      heavy(context, color: context.colors.onHeader);
  static TextStyle activeBody(BuildContext context) =>
      body(context, color: context.colors.onHeaderMuted);

  /// Botón de contorno con el texto del mockup (15/800): "Ver mi perfil".
  static TextStyle secondaryButton(BuildContext context) =>
      heavy(context);

  /// Papeletas de la fecha: "Club en turno: A. Prat" bajo el título
  /// (13/500, sobre la cabecera negra).
  static TextStyle turnoClub(BuildContext context) =>
      body(context, size: 13, color: context.colors.onHeaderMuted);

  /// "Avance de carga" y "1 de 7" sobre la cabecera negra (12/700, blanco).
  static TextStyle progressLabel(BuildContext context) =>
      strong(context, size: 12, color: context.colors.onHeader);

  /// Hora de un partido en su tarjeta de papeleta (14/800, tabulares).
  static TextStyle scoresheetTime(BuildContext context) =>
      number(context, size: 14).copyWith(height: normalLineHeight);

  /// Día bajo la hora ("SÁB", "DOM"; 10/700, apagado).
  static TextStyle scoresheetDay(BuildContext context) =>
      strong(context, size: 10, color: context.colors.textMuted);

  /// Tamaño del nombre de un club en la tarjeta de papeleta (14/700); si
  /// una palabra no cabe se achica como mucho al 70 %.
  static const double scoresheetTeamSize = 14;

  /// Nombre de un club en la tarjeta de papeleta, del tamaño ya ajustado.
  static TextStyle scoresheetTeam(BuildContext context,
          {double size = scoresheetTeamSize}) =>
      strong(context, size: size).copyWith(height: normalLineHeight);

  /// En qué paso va la papeleta, bajo los clubes de su tarjeta (etapa 6.2;
  /// 14/600, secundario): "Sin empezar", "Paso 2 de 4: faltan 4 firmas".
  static TextStyle turnoStep(BuildContext context) =>
      strong(context, size: 14, color: context.colors.textSoft)
          .copyWith(fontWeight: FontWeight.w600, height: 1.35);

  /// Aviso "Lista para usar sin señal" de Partidos de la fecha (etapa 6.2):
  /// título 16/700 y detalle 14/500.
  static TextStyle turnoReadyTitle(BuildContext context) =>
      strong(context, size: 16).copyWith(height: 1.3);
  static TextStyle turnoReadyBody(BuildContext context) =>
      body(context, size: 14, color: context.colors.textSoft)
          .copyWith(height: 1.4);

  /// Titulares y suplentes (etapa 6.3, letra grande para adultos mayores):
  /// "PASO 1 DE 4 · …" (14/700), título (26/800), indicación (17/500),
  /// contadores (16/700), nombre del jugador (18/700), "Suspendido en esta
  /// fecha" (15/700, rojo), botones Titular/Suplente (15/700), aviso (15/600)
  /// y "Siguiente: Firmas" (19/800). Las pestañas de equipo usan
  /// [segmentedOption], como la papeleta.
  static TextStyle titularesEyebrow(BuildContext context) =>
      strong(context, size: 14, color: context.colors.brand)
          .copyWith(letterSpacing: 1, height: 1.3);
  static TextStyle titularesTitle(BuildContext context) =>
      heavy(context, size: 26, color: context.colors.onHeader)
          .copyWith(height: 1.15);
  static TextStyle titularesIntro(BuildContext context) =>
      body(context, size: 17, color: context.colors.textSoft)
          .copyWith(height: 1.35);
  static TextStyle titularesCount(BuildContext context) =>
      strong(context, size: 16).copyWith(height: 1.3);
  static TextStyle titularesName(BuildContext context) =>
      strong(context, size: 18).copyWith(height: 1.2);
  static TextStyle titularesSuspended(BuildContext context) =>
      strong(context, size: 15, color: context.colors.danger)
          .copyWith(height: 1.3);
  static TextStyle titularesRole(BuildContext context, {required Color color}) =>
      strong(context, size: 15, color: color);
  static TextStyle titularesNotice(BuildContext context) =>
      strong(context, size: 15, color: context.colors.textSoft)
          .copyWith(fontWeight: FontWeight.w600, height: 1.35);
  /// Aviso sobre el botón "Siguiente" de un paso ("Faltan 4 firmas. …";
  /// 15/500).
  static TextStyle stepFooterNotice(BuildContext context) =>
      body(context, size: 15, color: context.colors.textSoft)
          .copyWith(height: 1.35);

  /// Firmas (etapa 6.4): avance "18 de 22 jugadores firmaron" (18/700),
  /// estado bajo el nombre ("Titular · falta firmar", 15/600 apagado;
  /// "Firmó 15:38", 15/700 verde), nombre de quien firmó (17/700), número
  /// de camiseta en su cuadro negro (20/800, amarillo) y "Firmar" (18/800).
  static TextStyle firmasProgress(BuildContext context) =>
      strong(context, size: 18).copyWith(height: 1.3);
  static TextStyle firmasPending(BuildContext context) =>
      strong(context, size: 15, color: context.colors.textMuted)
          .copyWith(fontWeight: FontWeight.w600, height: 1.3);
  static TextStyle firmasSigned(BuildContext context) =>
      strong(context, size: 15, color: context.colors.ok).copyWith(height: 1.3);
  static TextStyle firmasName(BuildContext context) =>
      strong(context, size: 17).copyWith(height: 1.2);
  static TextStyle firmasShirt(BuildContext context) =>
      heavy(context, size: 20, color: context.colors.brand);
  static TextStyle firmasSign(BuildContext context) =>
      heavy(context, size: 18, color: context.colors.onBrand);

  /// Firmar (etapa 6.4, fondo negro): nombre (28/800), "Número de
  /// camiseta" (17/600), el número (34/800), la indicación (15/500),
  /// "Firme aquí" (16/600), "Borrar" (19/700) y "Listo, firmé" (20/800).
  static TextStyle firmarName(BuildContext context) =>
      heavy(context, size: 28, color: context.colors.onHeader)
          .copyWith(height: 1.15);
  static TextStyle firmarLabel(BuildContext context) =>
      strong(context, size: 17, color: context.colors.onHeaderMuted)
          .copyWith(fontWeight: FontWeight.w600);
  static TextStyle firmarShirt(BuildContext context) =>
      heavy(context, size: 34, color: context.colors.onBrand);
  static TextStyle firmarHint(BuildContext context) =>
      body(context, size: 15, color: context.colors.onHeaderMuted)
          .copyWith(height: 1.35);
  static TextStyle firmarPadHint(BuildContext context) =>
      strong(context, size: 16, color: context.colors.textFaint)
          .copyWith(fontWeight: FontWeight.w600);
  static TextStyle firmarClear(BuildContext context) =>
      strong(context, size: 19, color: context.colors.onHeader);
  static TextStyle firmarDone(BuildContext context) =>
      heavy(context, size: 20, color: context.colors.onBrand);

  /// Partido (etapa 6.5): clubes sobre la cabecera (18/700), marcador
  /// (36/800, amarillo), número del jugador (24/800), goles "+1" (13/800,
  /// verde), "N° 9 · Nombre" (18/700), botones de acción (19/800), aviso
  /// tras anotar (18/700), indicación (18/600) y "Deshacer" (17/700).
  static TextStyle partidoTeam(BuildContext context) =>
      strong(context, size: 18, color: context.colors.onHeader)
          .copyWith(height: 1.2);
  static TextStyle partidoScore(BuildContext context) =>
      heavy(context, size: 36, color: context.colors.brand)
          .copyWith(fontFeatures: tabular, height: 1.15);
  static TextStyle partidoNumber(BuildContext context) =>
      heavy(context, size: 24).copyWith(fontFeatures: tabular);
  static TextStyle partidoGoals(BuildContext context) =>
      heavy(context, size: 13, color: context.colors.ok);
  static TextStyle partidoSelected(BuildContext context) =>
      strong(context, size: 18).copyWith(height: 1.25);
  static TextStyle partidoAction(BuildContext context,
          {required Color color}) =>
      heavy(context, size: 19, color: color);
  static TextStyle partidoToast(BuildContext context) =>
      strong(context, size: 18).copyWith(height: 1.3);
  static TextStyle partidoHint(BuildContext context) =>
      strong(context, size: 18, color: context.colors.textSoft)
          .copyWith(fontWeight: FontWeight.w600, height: 1.35);
  static TextStyle partidoUndo(BuildContext context) =>
      strong(context, size: 17);

  /// Cierre y envío (etapa 6.6): "RESULTADO FINAL" (15/700 apagado),
  /// equipos (18/700), marcador (34/800), resumen (16/500), títulos de
  /// sección (18/700), texto del informe (17/500), la pregunta de envío
  /// (17/600), "Papeleta enviada" (18/800 amarillo) y su detalle (15/500).
  static TextStyle cierreEyebrow(BuildContext context) =>
      strong(context, size: 15, color: context.colors.textSoft);
  static TextStyle cierreTeam(BuildContext context) =>
      strong(context, size: 18).copyWith(height: 1.2);
  static TextStyle cierreScore(BuildContext context) =>
      heavy(context, size: 34).copyWith(fontFeatures: tabular, height: 1.15);
  static TextStyle cierreSummary(BuildContext context) =>
      body(context, size: 16, color: context.colors.textSoft)
          .copyWith(height: 1.45);
  static TextStyle cierreSection(BuildContext context) =>
      strong(context, size: 18);
  static TextStyle cierreReport(BuildContext context) =>
      body(context, size: 17, color: context.colors.text);
  static TextStyle cierreQuestion(BuildContext context) =>
      strong(context, size: 17).copyWith(fontWeight: FontWeight.w600, height: 1.35);
  static TextStyle cierreSentTitle(BuildContext context) =>
      heavy(context, size: 18, color: context.colors.brand);
  static TextStyle cierreSentBody(BuildContext context) =>
      body(context, size: 15, color: context.colors.onHeader)
          .copyWith(height: 1.3);
  static TextStyle cierreLink(BuildContext context, {Color? color}) =>
      strong(context, size: 16, color: color).copyWith(
        decoration: TextDecoration.underline,
        decorationColor: color ?? context.colors.text,
      );

  /// "Ver como papel" (etapa 6.6): títulos (16/800), filas (14/500) y
  /// notas (13/500).
  static TextStyle papelTitle(BuildContext context) =>
      heavy(context, size: 16, color: context.colors.signInk);
  static TextStyle papelRow(BuildContext context) =>
      body(context, size: 14, color: context.colors.signInk)
          .copyWith(height: 1.3);
  static TextStyle papelNote(BuildContext context) =>
      body(context, size: 13, color: context.colors.textSoft)
          .copyWith(height: 1.3);

  static TextStyle titularesNext(BuildContext context) =>
      heavy(context, size: 19, color: context.colors.onBrand);

  /// Etiqueta de estado de una papeleta (11/800): "Enviada", "Pendiente",
  /// "Suspendido". [color] según el estado.
  static TextStyle statusTag(BuildContext context, {required Color color}) =>
      heavy(context, size: 11, color: color);

  /// Aviso sobre el amarillo suave (12/600, interlineado 1,45): "Puedes
  /// cargar sin señal; …".
  static TextStyle infoNotice(BuildContext context) =>
      muted(context, color: context.colors.text).copyWith(height: 1.45);

  /// Opción del selector segmentado (13/700): "Ver la app como" y las
  /// pestañas de equipo de la papeleta. [color] según si está elegida.
  static TextStyle segmentedOption(BuildContext context,
          {required Color color}) =>
      strong(context, size: 13, color: color)
          .copyWith(height: normalLineHeight);

  /// Papeleta digital: "Papeleta digital · Fecha 6" (13/700, blanco).
  static TextStyle scoresheetTitle(BuildContext context) =>
      strong(context, size: 13, color: context.colors.onHeader)
          .copyWith(height: normalLineHeight);

  /// Tamaño del nombre de un club en la cabecera de la papeleta (12/700);
  /// si una palabra no cabe se achica como mucho al 70 %.
  static const double scoresheetHeaderTeamSize = 12;

  /// Nombre de un club en la cabecera de la papeleta, del tamaño ajustado.
  static TextStyle scoresheetHeaderTeam(BuildContext context,
          {double size = scoresheetHeaderTeamSize}) =>
      strong(context, size: size, color: context.colors.onHeader)
          .copyWith(height: normalLineHeight);

  /// Iniciales del escudo de 48 de la cabecera de la papeleta (15/800).
  static const double scoresheetInitialsSize = 15;

  /// Marcador grande de la cabecera de la papeleta (38/800, interlineado
  /// 1, tabulares, blanco).
  static TextStyle scoresheetScore(BuildContext context) =>
      number(context, size: 38, color: context.colors.onHeader)
          .copyWith(height: 1);

  /// "Sáb 24 oct · 16:00" bajo el marcador (11/600, sobre la cabecera).
  static TextStyle scoresheetDate(BuildContext context) =>
      muted(context, size: 11, color: context.colors.onHeaderMuted)
          .copyWith(height: normalLineHeight);

  /// "MARCADOR FINAL" (11/700, espaciado 0,1em) y los rótulos "ÁRBITRO" y
  /// "TURNO" (espaciado 0,08em) con su valor (14/700), con el interlineado
  /// normal del mockup.
  static TextStyle scoresheetEyebrow(BuildContext context) =>
      eyebrow(context).copyWith(height: normalLineHeight);
  static TextStyle scoresheetCardTitle(BuildContext context) =>
      cardEyebrow(context).copyWith(height: normalLineHeight);
  static TextStyle scoresheetCardValue(BuildContext context) =>
      strong(context).copyWith(height: normalLineHeight);

  /// Signo de los botones − y + del marcador final (22/800, interlineado 1).
  static TextStyle stepperSign(BuildContext context, {required Color color}) =>
      heavy(context, size: 22, height: 1, color: color);

  /// Cifra del marcador final entre − y + (26/800, tabulares).
  static TextStyle stepperValue(BuildContext context) => number(context);

  /// Títulos de la papeleta (16/800): "Alineación y tarjetas" e "Informe
  /// arbitral y conductas antirreglamentarias".
  static TextStyle scoresheetSection(BuildContext context) =>
      heavy(context, size: 16, height: normalLineHeight);

  /// "11 de 11 presentes" (12/700, apagado).
  static TextStyle presentCount(BuildContext context) =>
      headerCount(context).copyWith(height: normalLineHeight);

  /// Encabezado de la alineación (10/700, espaciado 0,06em): "ASIST.",
  /// "GOLES", "AMAR.", "ROJA". [scale] (hasta 1) los achica a los cuatro
  /// juntos cuando el más ancho no cabe en su columna.
  static TextStyle lineupHead(BuildContext context, {double scale = 1}) =>
      TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 10 * scale,
        fontWeight: FontWeight.w700,
        height: normalLineHeight,
        letterSpacing: 0.6 * scale,
        color: context.colors.textMuted,
      );

  /// Número de camiseta en la alineación de la papeleta (12/800, apagado).
  static TextStyle lineupNumber(BuildContext context) =>
      number(context, size: 12, color: context.colors.textMuted);

  /// Tamaño del nombre del jugador en la papeleta (13/700); si una palabra
  /// no cabe se achica como mucho al 70 %.
  static const double lineupNameSize = 13;

  /// Nombre del jugador en la papeleta, del tamaño ya ajustado.
  static TextStyle lineupName(BuildContext context,
          {double size = lineupNameSize}) =>
      strong(context, size: size).copyWith(height: normalLineHeight);

  /// Plantel vacío en la alineación (13/500, apagado): "Sin jugadores
  /// inscritos".
  static TextStyle lineupEmpty(BuildContext context) =>
      body(context, size: 13, height: normalLineHeight);

  /// Goles en su botón (14/800, tabulares). [color] según si tiene goles.
  static TextStyle lineupGoals(BuildContext context, {required Color color}) =>
      number(context, size: 14, color: color);

  /// Texto del informe arbitral (14/500) y su indicación, apagada.
  static TextStyle reportField(BuildContext context, {Color? color}) =>
      body(context,
          size: 14,
          color: color ?? context.colors.text,
          height: normalLineHeight);

  /// Barra "Papeleta enviada": título (14/800, blanco), línea de apoyo
  /// (11/500) y "Volver" (13/800, amarillo).
  static TextStyle sentTitle(BuildContext context) =>
      heavy(context,
          size: 14, height: normalLineHeight, color: context.colors.onHeader);
  static TextStyle sentBody(BuildContext context) =>
      body(context,
          size: 11,
          height: normalLineHeight,
          color: context.colors.onHeaderMuted);
  static TextStyle sentAction(BuildContext context) => heavy(context,
      size: 13, height: normalLineHeight, color: context.colors.brand);

  /// Diálogo de confirmación (no está en el mockup): título (18/800) y
  /// texto (14/500, interlineado 1,5).
  static TextStyle dialogTitle(BuildContext context) => section(context);
  static TextStyle dialogBody(BuildContext context) => body(context,
      size: 14, height: paragraph, color: context.colors.text);

  /// Panel de la liga: cifra de la cabecera (26/800, interlineado 1,
  /// tabulares) y su rótulo (11/600 gris claro; "Por validar" 11/700 sobre
  /// el amarillo).
  static TextStyle panelStatValue(BuildContext context, {Color? color}) =>
      number(context, color: color ?? context.colors.onHeader)
          .copyWith(height: 1);
  static TextStyle panelStatLabel(BuildContext context) =>
      muted(context, size: 11, color: context.colors.onHeaderMuted)
          .copyWith(height: normalLineHeight);
  static TextStyle panelPendingLabel(BuildContext context) =>
      strong(context, size: 11, color: context.colors.onBrand)
          .copyWith(height: normalLineHeight);

  /// Título de una sección del panel (16/800): "Papeletas de la fecha 6",
  /// "Gestión".
  static TextStyle panelSection(BuildContext context) =>
      heavy(context, size: 16, height: normalLineHeight);

  /// Fila de la tarjeta-lista del panel: título (14/800; "El Valle –
  /// Magallanes", el nombre de un club, "Fecha 31"; si una palabra no cabe
  /// se achica como mucho al 70 %), marcador (15/800, tabulares) y línea
  /// de apoyo (12/500, apagada).
  static const double panelRowTitleSize = 14;
  static TextStyle panelRowTitle(BuildContext context,
          {double size = panelRowTitleSize}) =>
      heavy(context, size: size, height: normalLineHeight);
  static TextStyle panelScore(BuildContext context) =>
      number(context, size: 15).copyWith(height: normalLineHeight);
  static TextStyle panelRowMeta(BuildContext context) =>
      body(context, height: normalLineHeight);

  /// Botones "Revisar" y "Validar" (13/800). [color] según el estado.
  static TextStyle panelButton(BuildContext context, {Color? color}) =>
      heavy(context, size: 13, height: normalLineHeight, color: color);

  /// Tarjeta de "Gestión": título (14/800, interlineado 1,2) y subtítulo
  /// (11/500, apagado, interlineado 1,3), del tamaño ya ajustado (si una
  /// palabra no cabe se achica como mucho al 70 %).
  static const double panelTileTitleSize = 14;
  static const double panelTileSubSize = 11;
  static TextStyle panelTileTitle(BuildContext context,
          {double size = panelTileTitleSize}) =>
      heavy(context, size: size, height: 1.2);
  static TextStyle panelTileSub(BuildContext context,
          {double size = panelTileSubSize}) =>
      body(context, size: size, height: 1.3);

  /// Error junto a un botón (13/700, en el color de peligro): p. ej. el
  /// rechazo del envío de la papeleta.
  static TextStyle inlineError(BuildContext context) =>
      strong(context, size: 13, color: context.colors.danger);

  /// Etiqueta "Datos de ejemplo" (11/700, espaciado 0,4, sobre el color
  /// invertido). Sin subrayado: va sobre la app, fuera de un `Material`.
  static TextStyle sampleBadge(BuildContext context) => TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        height: normalLineHeight,
        letterSpacing: 0.4,
        color: context.colors.onInverse,
        decoration: TextDecoration.none,
      );

  /// Texto en extra negrita (800) de tamaño libre: nombres en cabeceras,
  /// títulos de tarjetas, etiquetas sobre imágenes.
  static TextStyle heavy(
    BuildContext context, {
    double size = 15,
    Color? color,
    double? height,
    double letterSpacing = 0,
  }) =>
      TextStyle(
        fontFamily: AppFonts.family,
        fontSize: size,
        fontWeight: FontWeight.w800,
        height: height,
        letterSpacing: letterSpacing,
        color: color ?? context.colors.text,
      );

  /// Altura de línea del rótulo de día (fija: la cabecera de día tiene un
  /// alto calculado).
  static const double dayLabelHeight = 1.25;
  static const double dayLabelSize = 12;

  /// Rótulo de día en mayúsculas (12/800, espaciado 0,08em), p. ej.
  /// "SÁBADO 14 DE NOVIEMBRE".
  static TextStyle dayLabel(BuildContext context, {Color? color}) => TextStyle(
        fontFamily: AppFonts.family,
        fontSize: dayLabelSize,
        fontWeight: FontWeight.w800,
        height: dayLabelHeight,
        letterSpacing: 0.96,
        color: color ?? context.colors.textMuted,
      );

  /// Texto de un chip (13/700).
  static TextStyle chip(BuildContext context, {Color? color}) =>
      strong(context, size: 13, color: color);

  /// Etiqueta de la barra inferior (11; 800 la activa, 600 las demás).
  static TextStyle navLabel(BuildContext context, {required bool active}) =>
      TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 11,
        fontWeight: active ? FontWeight.w800 : FontWeight.w600,
        color: active ? context.colors.text : context.colors.textMuted,
      );

  /// Iniciales del escudo según su tamaño (valores del mockup: 26 → 9,
  /// 28–32 → 10, ambas 700; 44 → 15/800, 52 → 16/800, 60 → 18/800).
  /// [fontSize] cuando el mockup usa otro tamaño para ese escudo (p. ej.
  /// [teamInitialsSize]).
  /// [fontWeight] cuando el mockup usa otro peso (el escudo de 16 del
  /// perfil de jugador va a 7/800).
  static TextStyle shieldInitials(BuildContext context, double size,
          {double? fontSize, FontWeight? fontWeight}) =>
      TextStyle(
        fontFamily: AppFonts.family,
        fontSize: fontSize ?? shieldInitialsSize(size),
        fontWeight: fontWeight ??
            (size <= 32 ? FontWeight.w700 : FontWeight.w800),
        height: 1,
        color: context.colors.onClub,
      );

  static double shieldInitialsSize(double size) {
    if (size <= 32) return size <= 26 ? (size * 0.35).roundToDouble() : 10;
    // 44 → 15; 52 → 16; 60 → 18.
    return (size * (size >= 48 ? 0.3 : 0.34)).roundToDouble();
  }

  /// Enlace de texto (13/800), subrayado si se indica.
  static TextStyle link(BuildContext context, {bool underline = false}) {
    final color = context.colors.text;
    return TextStyle(
      fontFamily: AppFonts.family,
      fontSize: 13,
      fontWeight: FontWeight.w800,
      color: color,
      decoration: underline ? TextDecoration.underline : null,
      decorationColor: color,
    );
  }

  /// Marcador del detalle del partido (46/800, altura 1, espaciado 0,02em),
  /// con números tabulares.
  static TextStyle score(BuildContext context, {Color? color}) => TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 46,
        fontWeight: FontWeight.w800,
        height: 1,
        letterSpacing: 0.92,
        color: color ?? context.colors.text,
        fontFeatures: tabular,
      );

  /// Cifras grandes (marcadores, posiciones, horas), con números tabulares.
  static TextStyle number(BuildContext context, {double size = 26, Color? color}) =>
      TextStyle(
        fontFamily: AppFonts.family,
        fontSize: size,
        fontWeight: FontWeight.w800,
        height: 1.05,
        color: color ?? context.colors.text,
        fontFeatures: tabular,
      );
}

ThemeData buildAppTheme([Brightness brightness = Brightness.light]) {
  final c = brightness == Brightness.dark ? AppColors.dark : AppColors.light;

  final scheme = ColorScheme.fromSeed(
    seedColor: c.brand,
    brightness: brightness,
  ).copyWith(
    primary: c.inverse,
    onPrimary: c.onInverse,
    secondary: c.brand,
    onSecondary: c.onBrand,
    surface: c.surface,
    onSurface: c.text,
    error: c.danger,
    outline: c.borderStrong,
    outlineVariant: c.border,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: AppFonts.family,
    scaffoldBackgroundColor: c.background,
    extensions: [c],
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: AppFonts.family,
      bodyColor: c.text,
      displayColor: c.text,
    ),
    dividerTheme: DividerThemeData(color: c.divider, space: 1, thickness: 1),
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      foregroundColor: c.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: AppFonts.family,
        fontSize: 26,
        fontWeight: FontWeight.w800,
        color: c.text,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.brand,
        foregroundColor: c.onBrand,
        disabledBackgroundColor: c.surfaceMuted,
        // El secundario (no el tenue) para que el texto deshabilitado, p. ej.
        // "Procesando pago…", se lea con 4,5:1 o más en claro y en oscuro.
        disabledForegroundColor: c.textMuted,
        minimumSize: const Size(64, AppSizes.filledButton),
        textStyle: const TextStyle(
          fontFamily: AppFonts.family,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.text,
        minimumSize: const Size(64, AppSizes.outlinedButton),
        side: BorderSide(color: c.inverse, width: 1.5),
        textStyle: const TextStyle(
          fontFamily: AppFonts.family,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.text,
        minimumSize: const Size(44, 44),
        textStyle: const TextStyle(
          fontFamily: AppFonts.family,
          fontSize: 13,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      hintStyle: TextStyle(color: c.textFaint, fontWeight: FontWeight.w500),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: c.borderStrong, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: c.borderStrong, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: c.danger, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: BorderSide(color: c.text, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.inverse,
      contentTextStyle: TextStyle(
        fontFamily: AppFonts.family,
        color: c.onInverse,
        fontWeight: FontWeight.w600,
      ),
      behavior: SnackBarBehavior.floating,
    ),
  );
}
