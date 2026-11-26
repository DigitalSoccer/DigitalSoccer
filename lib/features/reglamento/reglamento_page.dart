import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../shared/date_format.dart';
import '../../shared/empty_notice.dart';
import '../../shared/external_link.dart';
import '../../shared/header_back_button.dart';
import '../../shared/search_field.dart';
import '../../shared/text_search.dart';
import '../inicio/inicio_page.dart';

/// "Reglamento" (mockup "Reglamento", aprobado sin cambios: "Buscador,
/// Descargable de reglamentos"): cabecera blanca con "Volver", el título y
/// el buscador; tarjeta negra "Reglamento Caupolicán Chiguayante" y la lista
/// de documentos con su fecha de actualización y la flecha de descarga.
///
/// Se abre con `openRules` (dentro de la pestaña Más). Los documentos ya
/// vienen cargados con la liga (`LeagueScope`, sección `documentos` del
/// archivo de muestra): no hay consulta aparte, así que no hay esqueleto ni
/// error de carga propios (como Equipos).
///
/// Tocar un documento abre su archivo fuera de la app (navegador o visor de
/// PDF) con el lanzador compartido (`openExternal`, `lib/shared/`); la app
/// no descarga ni genera nada.
/// TODO(asociación): documentos oficiales por recibir. Hoy las URL son de
/// ejemplo (dummy, `example.com`); cuando lleguen, solo cambian los datos.
class ReglamentoPage extends StatelessWidget {
  const ReglamentoPage({super.key});

  static const String title = 'Reglamento';

  /// Indicación del buscador (texto del mockup).
  static const String searchHint = 'Buscar en el reglamento';

  /// Tarjeta negra (textos del mockup).
  static const String heroTitle = 'Reglamento Caupolicán Chiguayante';
  static const String heroBody =
      'Una versión por serie, siempre la vigente y a mano.';

  /// Ancho máximo del contenido en pantallas anchas (igual que Inicio).
  static const double maxContentWidth = InicioPage.maxContentWidth;

  /// Aviso si el archivo no se puede abrir (mismo texto que las redes del
  /// club).
  /// TODO(decisión): el mockup no dibuja el error; texto mínimo.
  static const String openError = 'No pudimos abrir el enlace.';

  /// Aviso al tocar un documento que aún no tiene archivo.
  /// TODO(decisión): el mockup no dibuja un documento sin archivo; la fila
  /// se ve igual y al tocarla se avisa con texto mínimo.
  static const String unavailable = 'Este documento aún no está disponible.';

  /// Lista sin documentos: título y una línea de apoyo, como los demás
  /// avisos vacíos.
  /// TODO(decisión): el mockup no dibuja un reglamento vacío; texto mínimo.
  static const String emptyTitle = 'Aún no hay documentos';
  static const String emptyBody =
      'Aquí aparecerán los reglamentos de la liga.';

  /// Búsqueda sin resultados.
  /// TODO(decisión): el mockup no la dibuja; texto mínimo, con el diseño
  /// del aviso vacío (como Equipos).
  static const String noResultsTitle = 'Sin resultados';
  static String noResultsBody(String query) =>
      'Ningún documento coincide con "${query.trim()}".';

  /// "Actualizado el 15 mar 2019".
  static String updatedLabel(RuleDocument d) =>
      'Actualizado el ${dayMonthYear(d.updated)}';

  /// Documentos que coinciden con [query] en su título, en el orden del
  /// archivo, sin distinguir mayúsculas, tildes, puntuación ni espacios
  /// (ver `matchesSearch`): "senior" encuentra "Senior" y "S. Senior".
  /// TODO(decisión): hoy se busca solo por el título; para buscar por tema
  /// ("tarjeta roja" → "Campeonato") harían falta palabras clave por
  /// documento en los datos.
  static List<RuleDocument> filter(
          Iterable<RuleDocument> documents, String query) =>
      [for (final d in documents) if (matchesSearch(d.title, query)) d];

  @override
  Widget build(BuildContext context) => const Scaffold(body: _RulesBody());
}

class _RulesBody extends StatefulWidget {
  const _RulesBody();

  @override
  State<_RulesBody> createState() => _RulesBodyState();
}

class _RulesBodyState extends State<_RulesBody> {
  final _query = TextEditingController();
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _query.addListener(_onQuery);
  }

  void _onQuery() => setState(() {});

  @override
  void dispose() {
    _query
      ..removeListener(_onQuery)
      ..dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Abre el archivo con el lanzador compartido (`openExternal`); sin
  /// archivo, solo avisa.
  Future<void> _open(RuleDocument document) async {
    if (!document.hasFile) {
      showNotice(
          ScaffoldMessenger.maybeOf(context), ReglamentoPage.unavailable);
      return;
    }
    await openExternal(context, document.url!, ReglamentoPage.openError);
  }

  @override
  Widget build(BuildContext context) {
    final documents = LeagueScope.of(context).documents;
    final shown = ReglamentoPage.filter(documents, _query.text);

    final Widget list;
    if (documents.isEmpty) {
      list = const EmptyNotice(
        key: ValueKey('reglamento-vacio'),
        icon: Icons.description_outlined,
        title: ReglamentoPage.emptyTitle,
        body: ReglamentoPage.emptyBody,
        top: AppSpacing.lg,
      );
    } else if (shown.isEmpty) {
      list = EmptyNotice(
        key: const ValueKey('reglamento-sin-resultados'),
        icon: Icons.search_rounded,
        title: ReglamentoPage.noResultsTitle,
        body: ReglamentoPage.noResultsBody(_query.text),
        top: AppSpacing.lg,
      );
    } else {
      list = Padding(
        padding: const EdgeInsets.only(top: AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < shown.length; i++) ...[
              if (i > 0) const SizedBox(height: AppSpacing.documentGap),
              _DocumentRow(
                key: ValueKey('documento-${shown[i].id}'),
                document: shown[i],
                onTap: () => _open(shown[i]),
              ),
            ],
          ],
        ),
      );
    }

    return Column(
      children: [
        _Header(query: _query, focusNode: _focus),
        Expanded(
          child: ListView(
            key: const PageStorageKey('reglamento'),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(
                top: AppSpacing.lg, bottom: AppSpacing.xxl),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                      maxWidth: ReglamentoPage.maxContentWidth),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.screen),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [const _HeroCard(), list],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Cabecera blanca fija: "Volver", el título y el buscador.
class _Header extends StatelessWidget {
  final TextEditingController query;
  final FocusNode focusNode;

  const _Header({required this.query, required this.focusNode});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final top = MediaQuery.paddingOf(context).top;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.border)),
      ),
      child: Padding(
        // `padding: 8px 20px 14px 12px`.
        padding: EdgeInsets.only(
            top: AppSpacing.sm + top, bottom: AppSpacing.card),
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: ReglamentoPage.maxContentWidth),
            child: Padding(
              padding: const EdgeInsets.only(
                  left: AppSpacing.md, right: AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      HeaderBackButton(
                        label: 'Volver',
                        color: c.text,
                        onTap: () => Navigator.of(context).maybePop(),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            ReglamentoPage.title,
                            style: AppText.subpageTitle(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  // `margin: 8px 0 0 8px`: alineado con el título.
                  Padding(
                    padding: const EdgeInsets.only(left: AppSpacing.sm),
                    child: SearchField(
                      fieldKey: const ValueKey('reglamento-buscador'),
                      controller: query,
                      focusNode: focusNode,
                      hintText: ReglamentoPage.searchHint,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta negra "Reglamento Caupolicán Chiguayante" con el libro en el
/// círculo amarillo. En oscuro lleva el borde de las tarjetas negras, por
/// fuera (el relleno sigue siendo el del mockup).
class _HeroCard extends StatelessWidget {
  const _HeroCard();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      key: const ValueKey('reglamento-portada'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: c.blackCard,
        border: AppBorders.blackCard(context),
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          Container(
            width: AppSizes.rulesHeroCircle,
            height: AppSizes.rulesHeroCircle,
            decoration: BoxDecoration(color: c.brand, shape: BoxShape.circle),
            child: Icon(
              Icons.book_outlined,
              size: AppSizes.rulesHeroIcon,
              color: c.onBrand,
            ),
          ),
          const SizedBox(width: AppSpacing.card),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ReglamentoPage.heroTitle,
                    style: AppText.rulesHeroTitle(context)),
                const SizedBox(height: AppSpacing.hairline),
                Text(ReglamentoPage.heroBody,
                    style: AppText.rulesHeroBody(context)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Fila de un documento: cuadro amarillo suave con el documento, el nombre,
/// "Actualizado el …" y la flecha de descarga.
class _DocumentRow extends StatelessWidget {
  final RuleDocument document;
  final VoidCallback onTap;

  const _DocumentRow({super.key, required this.document, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final updated = ReglamentoPage.updatedLabel(document);
    // TODO(decisión): un documento sin archivo se ve igual (el mockup no lo
    // dibuja); el lector de pantalla anuncia que aún no está disponible.
    final action = document.hasFile ? 'Descargar' : 'Aún no disponible';

    return Semantics(
      button: true,
      label: '${document.title}. $updated. $action',
      excludeSemantics: true,
      // La acción de toque va aquí: `excludeSemantics` descarta la del hijo.
      onTap: onTap,
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          side: BorderSide(color: c.border, width: AppSizes.cardBorder),
        ),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(minHeight: AppSizes.documentRow),
            child: Padding(
              // `padding: 0 16px` por dentro del borde; el relleno vertical
              // solo se nota con letra grande (con la normal manda el alto
              // mínimo de 68).
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.documentX + AppSizes.cardBorder,
                vertical: AppSpacing.md,
              ),
              child: Row(
                children: [
                  Container(
                    width: AppSizes.documentIconBox,
                    height: AppSizes.documentIconBox,
                    decoration: BoxDecoration(
                      color: c.brandSoft,
                      borderRadius: BorderRadius.circular(AppRadius.iconBox),
                    ),
                    child: Icon(
                      Icons.description_outlined,
                      size: AppSizes.documentIcon,
                      color: c.text,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.card),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(document.title,
                            style: AppText.documentTitle(context)),
                        const SizedBox(height: AppSpacing.hairline),
                        Text(updated, style: AppText.documentDate(context)),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.card),
                  Icon(
                    Icons.download_outlined,
                    size: AppSizes.downloadIcon,
                    color: c.text,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
