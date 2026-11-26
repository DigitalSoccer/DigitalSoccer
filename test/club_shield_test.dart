import 'dart:convert';
import 'dart:io';

import 'package:anfa_chiguayante/core/theme.dart';
import 'package:anfa_chiguayante/data/league_data.dart';
import 'package:anfa_chiguayante/shared/club_shield.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Escudo provisorio (`ClubShield`): las iniciales nunca se parten, ni con
/// letra grande.
void main() {
  final data = LeagueData.fromJson(
    jsonDecode(File('assets/data/sample_data.json').readAsStringSync())
        as Map<String, dynamic>,
  );

  Future<void> pump(
    WidgetTester tester,
    Club club,
    double size, {
    double scale = 1,
    FontWeight? weight,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: Center(
              child: ClubShield(club: club, size: size, initialsWeight: weight),
            ),
          ),
        ),
      ),
    );
  }

  for (final scale in const [1.0, 1.5, 2.0]) {
    for (final size in const [16.0, 26.0, 28.0, 60.0]) {
      testWidgets('letra $scale, escudo de ${size.toInt()}: iniciales '
          'enteras en una línea, dentro del círculo', (tester) async {
        for (final club in data.clubs) {
          await pump(tester, club, size, scale: scale);
          expect(tester.takeException(), isNull, reason: club.id);

          final text = find.text(club.initials);
          expect(text, findsOneWidget, reason: club.id);
          final paragraph = tester.renderObject<RenderParagraph>(text);
          expect(paragraph.didExceedMaxLines, isFalse, reason: club.id);
          // Todas las letras caben a lo ancho (no se cortan ni se parten).
          expect(
            paragraph.size.width,
            greaterThanOrEqualTo(
              paragraph.getMaxIntrinsicWidth(double.infinity) - 0.01,
            ),
            reason: club.id,
          );
          final lines = paragraph.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: club.initials.length),
          );
          expect({for (final b in lines) b.top}, hasLength(1),
              reason: club.id);
          // Lo que se ve queda dentro del escudo.
          final rect = tester.getRect(text);
          final shield = tester.getRect(find.byType(ClubShield));
          expect(rect.width, lessThanOrEqualTo(shield.width + 0.01),
              reason: club.id);
          expect(rect.height, lessThanOrEqualTo(shield.height + 0.01),
              reason: club.id);
        }
      });
    }
  }

  testWidgets('el peso se puede elegir sin cambiar el de los demás', (
    tester,
  ) async {
    final club = data.club('bo')!;
    FontWeight? weightOf() => tester
        .widget<Text>(find.text(club.initials))
        .style!
        .fontWeight;

    await pump(tester, club, 16);
    expect(weightOf(), FontWeight.w700);
    await pump(tester, club, 16, weight: AppText.profileClubInitialsWeight);
    expect(weightOf(), FontWeight.w800);
    await pump(tester, club, 60);
    expect(weightOf(), FontWeight.w800);
  });
}
