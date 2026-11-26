import 'package:flutter/material.dart';

import '../../data/league_data.dart';
import '../../shared/coming_soon.dart';

/// Abre el detalle de un club. Es el ÚNICO punto de navegación al detalle
/// (desde Clasificación y, más adelante, Equipos).
///
/// TEMPORAL: el detalle del club se construye más adelante; mientras tanto
/// abre el marcador. Al construirlo se reemplaza solo esta función.
/// TODO(decisión): si se abre dentro de la pestaña Equipos (el mockup "Club"
/// tiene Equipos activa) o sobre la pestaña desde donde se toca.
void openClubDetail(BuildContext context, Club club) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const ComingSoon(title: 'Club', stage: 3, pushed: true),
    ),
  );
}
