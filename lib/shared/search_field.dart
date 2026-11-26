import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'focus_outline.dart';

/// Buscador de los mockups ("Buscar club" de Equipos, "Buscar en el
/// reglamento"): 48 de alto, fondo como la pantalla, borde de 1,5, lupa a
/// la izquierda y texto desde 42. Busca mientras se escribe; con el foco el
/// borde no cambia y se suma el contorno por fuera ([FocusOutline]).
class SearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;

  /// Indicación del campo; también es lo que anuncia el lector de pantalla.
  final String hintText;

  /// Clave del campo de texto (para las pruebas).
  final Key? fieldKey;

  const SearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    this.fieldKey,
  });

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
        key: fieldKey,
        controller: controller,
        focusNode: focusNode,
        autocorrect: false,
        textInputAction: TextInputAction.search,
        textAlignVertical: TextAlignVertical.center,
        style: AppText.searchField(context),
        onSubmitted: (_) => focusNode.unfocus(),
        decoration: InputDecoration(
          hintText: hintText,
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
