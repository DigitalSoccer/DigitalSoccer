import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/league_data.dart';
import '../../data/league_scope.dart';
import '../../shared/club_shield.dart';
import '../../shared/empty_notice.dart';
import '../../shared/fitted_name.dart';
import '../../shared/focus_outline.dart';
import '../../shared/text_search.dart';
import '../club/club_route.dart';
import '../inicio/inicio_page.dart';
import '../shell/shell_actions.dart';

/// "Buscar equipo" de Partidos y Clasificación: lleva a la pestaña Equipos
/// con el buscador enfocado.
///
/// Necesita la navegación principal (`MainShell`): el buscador vive en su
/// pestaña Equipos. Fuera de ella (una pantalla sola) es un error de uso: lo
/// marca un assert en desarrollo y, si llegara a pasar en la app, se avisa
/// en el registro y no se hace nada.
void openTeamSearch(BuildContext context) {
  final shell = ShellActions.maybeOf(context);
  assert(shell != null, 'openTeamSearch necesita MainShell (pestaña Equipos).');
  if (shell == null) {
    debugPrint('openTeamSearch: sin MainShell; "Buscar equipo" no hace nada.');
    return;
  }
  shell.searchTeams();
}

/// Pestaña Equipos (mockup "Equipos", aprobado sin cambios): título con la
/// cantidad de clubes, buscador y grilla de dos columnas con el escudo y el
/// nombre de cada club. Tocar un club abre su detalle (`openClubDetail`).
///
/// Los clubes son datos REALES y ya vienen cargados (`LeagueScope`): no hay
/// consulta aparte, así que no hay esqueleto ni error de carga.
class EquiposPage extends StatefulWidget {
  /// Foco del buscador; la navegación principal lo enfoca desde "Buscar
  /// equipo". Si no se entrega, la pantalla usa uno propio.
  final FocusNode? searchFocus;

  const EquiposPage({super.key, this.searchFocus});

  /// Ancho máximo del contenido en pantallas anchas (igual que Inicio).
  static const double maxContentWidth = InicioPage.maxContentWidth;

  /// Clubes en orden alfabético (el del mockup) que coinciden con [query]
  /// en su nombre o en su nombre completo ("Bernardo" encuentra a "Bdo.
  /// O'Higgins"), sin distinguir mayúsculas, tildes, puntuación ni espacios
  /// (ver `matchesSearch`).
  static List<Club> filter(Iterable<Club> clubs, String query) {
    final sorted = [...clubs]
      ..sort((a, b) => foldForSearch(a.name).compareTo(foldForSearch(b.name)));
    return [
      for (final c in sorted)
        if (matchesSearch(c.name, query) || matchesSearch(c.fullName, query)) c,
    ];
  }

  /// "17 clubes" (el total de la liga, aunque se esté buscando).
  static String countLabel(int count) =>
      count == 1 ? '1 club' : '$count clubes';

  @override
  State<EquiposPage> createState() => _EquiposPageState();
}

class _EquiposPageState extends State<EquiposPage> {
  final _query = TextEditingController();
  FocusNode? _ownFocus;

  FocusNode get _focus => widget.searchFocus ?? (_ownFocus ??= FocusNode());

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
    _ownFocus?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = LeagueScope.of(context);
    final clubs = EquiposPage.filter(data.clubs, _query.text);

    final Widget content;
    if (data.clubs.isEmpty) {
      // TODO(decisión): el mockup no dibuja una liga sin clubes; texto
      // mínimo.
      content = const EmptyNotice(
        icon: Icons.shield_outlined,
        title: 'Aún no hay clubes',
      );
    } else if (clubs.isEmpty) {
      // TODO(decisión): el mockup no dibuja la búsqueda sin resultados;
      // texto mínimo, con el diseño del aviso vacío de la tabla.
      content = EmptyNotice(
        key: const ValueKey('equipos-sin-resultados'),
        icon: Icons.search_rounded,
        title: 'Sin resultados',
        body: 'Ningún club coincide con "${_query.text.trim()}".',
      );
    } else {
      content = _ClubGrid(
        clubs: clubs,
        onTap: (club) => openClubDetail(context, club),
      );
    }

    return Column(
      children: [
        _Header(count: data.clubs.length, query: _query, focusNode: _focus),
        Expanded(
          child: ListView(
            key: const PageStorageKey('equipos'),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(
              top: AppSpacing.card,
              bottom: AppSpacing.xxl,
            ),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: EquiposPage.maxContentWidth,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.screen,
                    ),
                    child: content,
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

// ---------------------------------------------------------------------------
// Cabecera.

/// Cabecera fija blanca: "Equipos", la cantidad de clubes y el buscador.
class _Header extends StatelessWidget {
  final int count;
  final TextEditingController query;
  final FocusNode focusNode;

  const _Header({
    required this.count,
    required this.query,
    required this.focusNode,
  });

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
        padding: EdgeInsets.fromLTRB(
          AppSpacing.xl,
          AppSpacing.lg + top,
          AppSpacing.xl,
          AppSpacing.card,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: EquiposPage.maxContentWidth - 2 * AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    // Una palabra: con letra grande en pantallas angostas se
                    // achica en vez de partirse.
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            'Equipos',
                            maxLines: 1,
                            style: AppText.headerTitle(context),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      EquiposPage.countLabel(count),
                      key: const ValueKey('equipos-total'),
                      maxLines: 1,
                      style: AppText.headerCount(context),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _SearchField(query: query, focusNode: focusNode),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Buscador "Buscar club": fondo como la pantalla, borde de 1,5, lupa a la
/// izquierda. Busca mientras se escribe.
class _SearchField extends StatelessWidget {
  final TextEditingController query;
  final FocusNode focusNode;

  const _SearchField({required this.query, required this.focusNode});

  /// Ancho de la lupa con su margen: el texto empieza a 42 dentro del borde
  /// de 1,5 (`padding-left: 42px`, 43,5 desde afuera); Material 3 agrega
  /// `AppSizes.inputPrefixGap` entre la lupa y el texto.
  static const double _prefixWidth =
      AppSizes.searchBorder + AppSpacing.searchIndent - AppSizes.inputPrefixGap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Radio y borde vienen del tema. Con el foco, el borde no cambia y se
    // agrega el contorno por fuera, como en el mockup.
    final border = Theme.of(context).inputDecorationTheme.enabledBorder;
    return FocusOutline(
      focusNode: focusNode,
      radius: AppRadius.md,
      child: TextField(
        key: const ValueKey('equipos-buscador'),
        controller: query,
        focusNode: focusNode,
        autocorrect: false,
        textInputAction: TextInputAction.search,
        textAlignVertical: TextAlignVertical.center,
        style: AppText.searchField(context),
        onSubmitted: (_) => focusNode.unfocus(),
        decoration: InputDecoration(
          hintText: 'Buscar club',
          hintStyle: AppText.searchField(context, color: c.textFaint),
          fillColor: c.background,
          constraints: const BoxConstraints(minHeight: AppSizes.searchField),
          contentPadding: const EdgeInsetsDirectional.only(end: AppSpacing.lg),
          prefixIcon: Padding(
            padding: const EdgeInsetsDirectional.only(
              start: AppSpacing.card,
              end: _prefixWidth - AppSpacing.card - AppSizes.searchIcon,
            ),
            child: Icon(
              Icons.search_rounded,
              size: AppSizes.searchIcon,
              color: c.textMuted,
            ),
          ),
          prefixIconConstraints: const BoxConstraints(
            minWidth: _prefixWidth,
            minHeight: AppSizes.searchField,
          ),
          focusedBorder: border,
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Grilla de clubes.

/// Dos columnas con 10 de separación; las tarjetas de una fila miden lo
/// mismo de alto (como la grilla CSS del mockup).
class _ClubGrid extends StatelessWidget {
  final List<Club> clubs;
  final ValueChanged<Club> onTap;

  const _ClubGrid({required this.clubs, required this.onTap});

  static const int _columns = 2;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth =
            (constraints.maxWidth - (_columns - 1) * AppSpacing.gap) / _columns;
        final nameWidth =
            cardWidth - 2 * AppSizes.cardBorder - 2 * AppSpacing.gap;
        // El nombre se mide con el estilo efectivo (heredado más el propio).
        final nameStyle = DefaultTextStyle.of(
          context,
        ).style.merge(AppText.teamName(context));
        final scaler = MediaQuery.textScalerOf(context);

        Widget cell(int i) => i < clubs.length
            ? _ClubCard(
                key: ValueKey('equipo-${clubs[i].id}'),
                club: clubs[i],
                nameSize: fittedNameSize(
                  clubs[i].name,
                  nameStyle,
                  scaler,
                  nameWidth,
                ),
                onTap: () => onTap(clubs[i]),
              )
            : const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < clubs.length; i += _columns) ...[
              if (i > 0) const SizedBox(height: AppSpacing.gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < _columns; j++) ...[
                      if (j > 0) const SizedBox(width: AppSpacing.gap),
                      Expanded(child: cell(i + j)),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Tarjeta de un club: escudo de 60 y nombre centrado.
class _ClubCard extends StatelessWidget {
  final Club club;
  final double nameSize;
  final VoidCallback onTap;

  const _ClubCard({
    super.key,
    required this.club,
    required this.nameSize,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: club.name,
      excludeSemantics: true,
      child: Material(
        color: c.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(color: c.border, width: AppSizes.cardBorder),
        ),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSizes.teamCardMinHeight,
            ),
            child: Padding(
              // El relleno del mockup va por dentro del borde.
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.gap + AppSizes.cardBorder,
                AppSpacing.teamCardTop + AppSizes.cardBorder,
                AppSpacing.gap + AppSizes.cardBorder,
                AppSpacing.card + AppSizes.cardBorder,
              ),
              child: Column(
                children: [
                  ClubShield(
                    club: club,
                    size: AppSizes.teamShield,
                    initialsSize: AppText.teamInitialsSize,
                  ),
                  const SizedBox(height: AppSpacing.gap),
                  Text(
                    club.name,
                    textAlign: TextAlign.center,
                    style: AppText.teamName(context, size: nameSize),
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
