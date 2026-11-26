import 'package:flutter/material.dart';

import '../core/theme.dart';

class AppNavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;

  const AppNavItem(this.icon, this.selectedIcon, this.label);
}

/// Barra inferior del mockup: 72 de alto, la pestaña activa con una píldora
/// amarilla de 52×30 detrás del ícono y la etiqueta en negrita.
///
/// Con letra grande del teléfono la etiqueta sigue en una línea (si no cabe
/// a lo ancho, se achica lo justo) y la barra crece lo necesario en alto.
class AppBottomNav extends StatelessWidget {
  final List<AppNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  const AppBottomNav({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.navBar),
          child: IntrinsicHeight(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.tight),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(child: _item(context, i)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(BuildContext context, int index) {
    final c = context.colors;
    final item = items[index];
    final active = index == selectedIndex;

    return Semantics(
      button: true,
      selected: active,
      label: item.label,
      excludeSemantics: true,
      // La acción de toque va aquí: `excludeSemantics` descarta la del hijo.
      onTap: () => onSelected(index),
      child: InkWell(
        onTap: () => onSelected(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: AppSizes.navPillWidth,
              height: AppSizes.navPillHeight,
              decoration: BoxDecoration(
                // La inactiva es el mismo amarillo transparente (se anima).
                color: active ? c.brand : c.brand.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(AppRadius.navPill),
              ),
              child: Icon(
                active ? item.selectedIcon : item.icon,
                size: AppSizes.navIcon,
                color: active ? c.onBrand : c.textMuted,
              ),
            ),
            const SizedBox(height: AppSizes.navLabelGap),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                item.label,
                maxLines: 1,
                softWrap: false,
                style: AppText.navLabel(context, active: active),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
