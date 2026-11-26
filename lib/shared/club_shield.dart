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

  const ClubShield({
    super.key,
    required this.club,
    this.size = 26,
    this.ringColor,
    this.ringWidth = 2,
    this.initialsSize,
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
        child: Text(
          club.initials,
          maxLines: 1,
          style: AppText.shieldInitials(context, size, fontSize: initialsSize),
        ),
      ),
    );
  }
}
