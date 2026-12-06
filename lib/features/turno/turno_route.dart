import 'package:flutter/material.dart';

import '../../core/session.dart';
import '../../data/league_data.dart';
import '../../data/league_repository.dart';
import '../../data/league_scope.dart';
import '../papeleta/papeleta_page.dart';
import '../shell/shell_actions.dart';
import '../../data/match_sheet_store.dart';
import '../../data/models/match_sheet.dart';
import 'firmar_page.dart';
import 'firmas_page.dart';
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

/// Abre la NUEVA papeleta del turno en su paso actual, a pantalla
/// completa (la maqueta no tiene barra inferior). Siempre abre "Titulares
/// y suplentes" (etapa 6.3); si ya hay firmas, o ambos equipos tienen sus
/// 11 titulares, abre encima "Firmas" (etapa 6.4), así "‹ Titulares"
/// vuelve al paso anterior. Los pasos Partido y Cierre llegan en las
/// etapas 6.5 y 6.6.
void openLineup(BuildContext context, String matchId) {
  _pushStep(context, TitularesPage(matchId: matchId));
  final sheet = MatchSheetScope.maybeOf(context)?.sheetOf(matchId);
  if (sheet != null && _readyToSign(sheet)) {
    _pushStep(context, FirmasPage(matchId: matchId));
  }
}

bool _readyToSign(MatchSheet sheet) =>
    sheet.signedCount > 0 ||
    Side.values.every((s) => sheet.startersOf(s) >= MatchSheet.maxStarters);

/// "Siguiente: Firmas" desde Titulares y suplentes (etapa 6.4).
void openSignatures(BuildContext context, String matchId) =>
    _pushStep(context, FirmasPage(matchId: matchId));

/// "Firmar" de un jugador en Firmas: la pantalla para firmar, de lado.
void openSign(BuildContext context, String matchId, String playerId) =>
    _pushStep(context, FirmarPage(matchId: matchId, playerId: playerId));

/// Cierra los pasos de la nueva papeleta y vuelve a Partidos de la fecha.
void closeSheetSteps(BuildContext context) => Navigator.of(
  context,
  rootNavigator: true,
).popUntil((route) => route.isFirst);

/// Abre un paso de la nueva papeleta sobre la barra inferior (navegador
/// raíz), con los datos de la liga y la sesión de quien lo abre.
void _pushStep(BuildContext context, Widget page) {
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
          child: page,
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
  Widget build(BuildContext context) => ValueListenableBuilder<LeagueData?>(
    valueListenable: repository.latest,
    builder: (context, latest, child) => LeagueScope(
      data: latest ?? initial,
      repository: repository,
      child: child!,
    ),
    child: child,
  );
}
