import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../shared/empty_notice.dart';
import '../../shared/error_notice.dart';
import '../../shared/header_back_button.dart';
import '../../shared/pill_chips.dart';
import '../../shared/skeleton.dart';
import '../inicio/inicio_page.dart';

/// "Noticias y anuncios" (mockup "Noticias", aprobado sin cambios: "Chips
/// variados, Eventos y Anuncios"): cabecera blanca con "Volver", chips Todo,
/// Noticias, Anuncios y Eventos, tarjetas con el afiche (degradado, etiqueta
/// y título), el título y el resumen, y el pie del mockup.
///
/// Se abre con `openNews` (dentro de la pestaña Más). Las noticias se piden
/// al repositorio (`LeagueRepository.news`) por chip: con los datos de
/// muestra llegan al instante; con la API oficial, mientras llegan se ve el
/// esqueleto (o el error, con "Reintentar"). Una respuesta que llega
/// después de cambiar de chip se descarta.
class NoticiasPage extends StatefulWidget {
  const NoticiasPage({super.key});

  static const String title = 'Noticias y anuncios';

  /// Ancho máximo del contenido en pantallas anchas (igual que Inicio).
  static const double maxContentWidth = InicioPage.maxContentWidth;

  /// Chips del mockup y el tipo que deja cada uno (`null`: todos).
  static const List<(String, NewsType?)> filters = [
    ('Todo', null),
    ('Noticias', NewsType.news),
    ('Anuncios', NewsType.announcement),
    ('Eventos', NewsType.event),
  ];

  /// Pie de la lista (texto del mockup).
  static const String footer =
      'Los afiches y avisos los publica la directiva desde su panel.';

  /// Error de carga.
  /// TODO(decisión): el mockup no dibuja el error; texto mínimo, con el
  /// aviso de error de toda la app (`ErrorNotice`).
  static const String loadError = 'No pudimos cargar las noticias.';

  /// Etiqueta sobre el afiche según el tipo ("EVENTO" y "ANUNCIO" son las
  /// del mockup; "NOTICIA" sigue el mismo criterio). También la usa Inicio,
  /// donde el mockup pone una etiqueta libre por noticia ("SELECCIONES",
  /// "A BENEFICIO"…); los datos solo traen el tipo.
  /// TODO(decisión): etiqueta "NOTICIA" para el tipo noticia (el mockup no
  /// la muestra) y, si se quiere igual que Inicio en el mockup, agregar una
  /// etiqueta libre a las noticias.
  static String tag(NewsType type) => switch (type) {
        NewsType.news => 'NOTICIA',
        NewsType.announcement => 'ANUNCIO',
        NewsType.event => 'EVENTO',
      };

  /// Aviso sin publicaciones: en general (Todo) o en el chip elegido. El
  /// mockup, con el chip vacío, solo deja el pie.
  /// TODO(decisión): textos mínimos del aviso vacío.
  static String emptyTitle(NewsType? type) => switch (type) {
        null => 'Aún no hay noticias ni anuncios',
        NewsType.news => 'Aún no hay noticias',
        NewsType.announcement => 'Aún no hay anuncios',
        NewsType.event => 'Aún no hay eventos',
      };

  @override
  State<NoticiasPage> createState() => _NoticiasPageState();
}

enum _Status { loading, ready, error }

class _NoticiasPageState extends State<NoticiasPage> {
  NewsType? _type;
  _Status _status = _Status.loading;
  List<NewsItem> _items = const [];
  int _request = 0;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _load();
  }

  /// Pide las publicaciones del chip elegido. Si llegan al instante (datos
  /// en memoria) no pasa por el esqueleto. Una respuesta que llega después
  /// de cambiar de chip se descarta.
  void _load() {
    final id = ++_request;
    var sync = true;
    void apply(VoidCallback change) {
      if (!mounted || id != _request) return;
      sync ? change() : setState(change);
    }

    _status = _Status.loading;
    try {
      LeagueScope.repositoryOf(context).news(_type).then(
            (items) => apply(() {
              _items = items;
              _status = _Status.ready;
            }),
            onError: (Object _) => apply(() => _status = _Status.error),
          );
    } catch (_) {
      // Un error al pedir (antes de tener la respuesta) también se avisa.
      _status = _Status.error;
    }
    sync = false;
  }

  void _select(String label) {
    final type = NoticiasPage.filters.firstWhere((f) => f.$1 == label).$2;
    if (type == _type) return;
    setState(() {
      _type = type;
      _load();
    });
  }

  void _retry() => setState(_load);

  @override
  Widget build(BuildContext context) {
    final selected = NoticiasPage.filters.firstWhere((f) => f.$2 == _type).$1;

    final Widget content = switch (_status) {
      _Status.loading => const _NewsSkeleton(),
      _Status.error =>
        ErrorNotice(message: NoticiasPage.loadError, onRetry: _retry),
      _Status.ready => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_items.isEmpty)
              EmptyNotice(
                icon: Icons.newspaper_outlined,
                title: NoticiasPage.emptyTitle(_type),
              )
            else
              for (var i = 0; i < _items.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.card),
                _NewsCard(
                  key: ValueKey('noticia-${_items[i].id}'),
                  item: _items[i],
                ),
              ],
            const SizedBox(height: AppSpacing.card),
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.xs),
              child: Text(
                NoticiasPage.footer,
                textAlign: TextAlign.center,
                style: AppText.body(context),
              ),
            ),
          ],
        ),
    };

    return Scaffold(
      body: Column(
        children: [
          _Header(selected: selected, onSelect: _select),
          Expanded(
            child: ListView(
              key: const PageStorageKey('noticias'),
              padding: const EdgeInsets.only(
                  top: AppSpacing.card, bottom: AppSpacing.xxl),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                        maxWidth: NoticiasPage.maxContentWidth),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.screen),
                      child: content,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Cabecera blanca fija: "Volver", el título y los chips.
class _Header extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onSelect;

  const _Header({required this.selected, required this.onSelect});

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
        padding: EdgeInsets.only(top: AppSpacing.sm + top, bottom: AppSpacing.md),
        child: Center(
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: NoticiasPage.maxContentWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Row(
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
                            NoticiasPage.title,
                            style: AppText.subpageTitle(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.tight),
                PillChips(
                  options: [for (final f in NoticiasPage.filters) f.$1],
                  selected: selected,
                  onSelected: onSelect,
                  padding: const EdgeInsets.fromLTRB(
                      AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.hairline),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tarjeta de una publicación: el afiche (degradado del tono, etiqueta y
/// título grande), el título y el resumen.
///
/// TODO(decisión): el mockup no dibuja el detalle de una noticia (la
/// tarjeta enlaza a "#"), así que tocarla no hace nada.
class _NewsCard extends StatelessWidget {
  final NewsItem item;

  const _NewsCard({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surface,
          border: Border.all(
              color: c.newsCardBorder, width: AppSizes.cardBorder),
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        // El borde va por fuera del afiche, como en el mockup.
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.cardBorder),
          child: ClipRRect(
            borderRadius:
                BorderRadius.circular(AppRadius.xl - AppSizes.cardBorder),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Poster(item: item),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.lg,
                      AppSpacing.card, AppSpacing.lg, AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(item.title, style: AppText.newsTitle(context)),
                      if (item.summary.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.tight),
                        Text(item.summary, style: AppText.newsBody(context)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Afiche: degradado del tono con la etiqueta arriba y el título grande
/// abajo. Mide 170 de alto como el mockup; con letra grande crece lo
/// necesario en vez de desbordarse.
class _Poster extends StatelessWidget {
  final NewsItem item;

  const _Poster({required this.item});

  @override
  Widget build(BuildContext context) {
    final (start, end, onTone) = AppNewsTones.of(item.tone);
    final (tagBackground, tagText) = AppNewsTones.tag(context, item.tone);

    return Container(
      constraints: const BoxConstraints(minHeight: AppSizes.newsImage),
      padding: const EdgeInsets.all(AppSpacing.card),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [start, end],
        ),
      ),
      // La columna mide lo que pida su contenido, como mínimo el alto del
      // afiche, y reparte el sobrante: la etiqueta arriba y el título abajo.
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.gap, vertical: AppSpacing.xs),
              decoration: BoxDecoration(
                color: tagBackground,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                NoticiasPage.tag(item.type),
                style: AppText.newsTag(context, color: tagText),
              ),
            ),
            // Separación mínima si el título grande ocupa todo el afiche.
            const SizedBox(height: AppSpacing.md),
            // El título grande repite el de la tarjeta: el lector de
            // pantalla lo lee una sola vez.
            ExcludeSemantics(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                    maxWidth: AppSizes.newsPosterMaxWidth),
                child: Text(
                  item.title,
                  style: AppText.newsPoster(context, color: onTone),
                ),
              ),
            ),
          ],
        ),
    );
  }
}

// ---------------------------------------------------------------------------
// Esqueleto y error.

/// Esqueleto de la lista: tarjetas con el afiche, el título y el resumen.
class _NewsSkeleton extends StatelessWidget {
  const _NewsSkeleton();

  static const int _cards = 3;

  /// Ancho de la línea del título, como fracción de la tarjeta.
  static const double _titleWidth = 0.7;

  @override
  Widget build(BuildContext context) {
    final titleHeight = AppText.newsTitle(context).fontSize!;
    final bodyHeight = AppText.newsBody(context).fontSize!;
    return Skeleton(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _cards; i++) ...[
            if (i > 0) const SizedBox(height: AppSpacing.card),
            const SkeletonBox(
                height: AppSizes.newsImage, radius: AppRadius.xl),
            const SizedBox(height: AppSpacing.card),
            FractionallySizedBox(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: _titleWidth,
              child: SkeletonBox(height: titleHeight),
            ),
            const SizedBox(height: AppSpacing.sm),
            SkeletonBox(height: bodyHeight),
          ],
        ],
      ),
    );
  }
}

