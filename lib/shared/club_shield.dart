import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/models/club.dart';

/// Escudo provisorio: círculo del color del club con sus iniciales.
/// TODO(asociación): reemplazar por los escudos oficiales cuando lleguen.
class ClubShield extends StatelessWidget {
  final Club club;
  final double size;

  /// Anillo alrededor (blanco sobre la cabecera negra, amarillo en fichas).
  /// Por fuera del círculo y sin ocupar espacio, como el
  /// `box-shadow: 0 0 0 2px` del mockup.
  final Color? ringColor;
  final double ringWidth;

  /// Tamaño de las iniciales cuando el mockup no usa el de [size] (ver
  /// `AppText.shieldInitials`).
  final double? initialsSize;

  /// Peso de las iniciales cuando el mockup no usa el de [size].
  final FontWeight? initialsWeight;

  const ClubShield({
    super.key,
    required this.club,
    this.size = 26,
    this.ringColor,
    this.ringWidth = 2,
    this.initialsSize,
    this.initialsWeight,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Escudo de ${club.name}',
      excludeSemantics: true,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: club.color,
          shape: BoxShape.circle,
          boxShadow: ringColor == null
              ? null
              : [BoxShadow(color: ringColor!, spreadRadius: ringWidth)],
        ),
        // Las iniciales nunca se parten: con letra grande se achican para
        // caber en el círculo (el escudo es un gráfico; el lector ya anuncia
        // "Escudo de …").
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            club.initials,
            maxLines: 1,
            softWrap: false,
            style: AppText.shieldInitials(
              context,
              size,
              fontSize: initialsSize,
              fontWeight: initialsWeight,
            ),
          ),
        ),
      ),
    );
  }
}
