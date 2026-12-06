import 'package:flutter/material.dart';

import '../../core/session.dart';
import '../../data/league_data.dart';
import '../../data/league_repository.dart';
import '../../data/league_scope.dart';
import '../papeleta/papeleta_page.dart';
import '../shell/shell_actions.dart';
import 'titulares_page.dart';
import 'turno_page.dart';

/// Abre "Papeletas de la fecha" (mockup "Turno"). Es el ÚNICO punto de
/// navegación a la pantalla: Más → "Panel del turno" (perfil Turno y
/// administrador).
///
/// Se abre siempre dentro de la pestaña Más: el mockup "Turno" tiene Más
/// activa en la barra y su "Volver" lleva a Más (como Noticias y
/// Reglamento). La barra inferior sigue a la vista.
void openTurno(BuildContext context) {
  final route = MaterialPageRoute<void>(builder: (_) => const TurnoPage());
  final shell = ShellActions.maybeOf(context);
  if (shell != null) {
    shell.openInMore(route);
  } else {
    Navigator.of(context).push(route);
  }
}

/// Abre la papeleta digital de un partido (mockup "Papeleta"). Es el ÚNICO
/// punto de navegación a ella, desde las tarjetas de "Papeletas de la
/// fecha".
///
/// El mockup no tiene barra inferior (abajo va la barra de envío): se abre
/// a pantalla completa, sobre la barra (navegador raíz). "Volver" regresa a
/// la lista del turno, con Más activa, que ya muestra el estado nuevo tras
/// enviar.
void openScoresheet(BuildContext context, String matchId) {
  final repository = LeagueScope.repositoryOf(context);
  final data = LeagueScope.of(context);
  final session = SessionScope.of(context);
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => SessionScope(
        controller: session,
        child: _LeagueBridge(
          repository: repository,
          initial: data,
          child: PapeletaPage(matchId: matchId),
        ),
      ),
    ),
  );
}

/// Abre la NUEVA papeleta del turno (etapa 6.3) en su paso actual. Por
/// ahora solo existe el paso 1, "Titulares y suplentes"; los pasos 2 a 4
/// llegan en las etapas 6.4 a 6.6. Se abre a pantalla completa (la maqueta
/// no tiene barra inferior); "Partidos" vuelve a la lista del turno.
void openLineup(BuildContext context, String matchId) {
  final repository = LeagueScope.repositoryOf(context);
  final data = LeagueScope.of(context);
  final session = SessionScope.of(context);
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => SessionScope(
        controller: session,
        child: _LeagueBridge(
          repository: repository,
          initial: data,
          child: TitularesPage(matchId: matchId),
        ),
      ),
    ),
  );
}

/// El navegador raíz queda por encima de `LeagueLoader`: la papeleta recibe
/// los mismos datos (y los nuevos, al enviar) del repositorio. La sesión se
/// vuelve a entregar por si quien abre la papeleta la recibe por debajo del
/// navegador raíz (en la app está por encima y es la misma).
class _LeagueBridge extends StatelessWidget {
  final LeagueRepository repository;
  final LeagueData initial;
  final Widget child;

  const _LeagueBridge({
    required this.repository,
    required this.initial,
    required this.child,
  });

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<LeagueData?>(
        valueListenable: repository.latest,
        builder: (context, latest, child) => LeagueScope(
          data: latest ?? initial,
          repository: repository,
          child: child!,
        ),
        child: child,
      );
}
