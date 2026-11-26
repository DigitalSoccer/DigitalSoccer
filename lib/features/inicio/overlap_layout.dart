import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Coloca [card] debajo de [header] subiéndola [overlap] píxeles sobre él
/// (el `margin-top` negativo del mockup: la tarjeta "Próximo partido" se
/// monta sobre la cabecera negra). El alto total es el del encabezado menos
/// la superposición más el de la tarjeta, así no queda espacio vacío.
class OverlapLayout extends MultiChildRenderObjectWidget {
  final double overlap;

  OverlapLayout({
    super.key,
    required Widget header,
    required Widget card,
    required this.overlap,
  }) : super(children: [header, card]);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderOverlapLayout(overlap);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderOverlapLayout renderObject,
  ) {
    renderObject.overlap = overlap;
  }
}

class _OverlapParentData extends ContainerBoxParentData<RenderBox> {}

/// Render de [OverlapLayout].
class RenderOverlapLayout extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _OverlapParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _OverlapParentData> {
  RenderOverlapLayout(this._overlap);

  double _overlap;
  set overlap(double value) {
    if (value == _overlap) return;
    _overlap = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _OverlapParentData) {
      child.parentData = _OverlapParentData();
    }
  }

  @override
  void performLayout() {
    final header = firstChild!;
    final card = childAfter(header)!;
    final width = constraints.maxWidth;
    final childConstraints = BoxConstraints.tightFor(width: width);

    header.layout(childConstraints, parentUsesSize: true);
    card.layout(childConstraints, parentUsesSize: true);

    final cardTop = header.size.height - _overlap;
    (header.parentData! as _OverlapParentData).offset = Offset.zero;
    (card.parentData! as _OverlapParentData).offset = Offset(0, cardTop);

    size = constraints.constrain(Size(width, cardTop + card.size.height));
  }

  // Tamaños sin hacer el layout (los pide, p. ej., IntrinsicHeight).
  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final header = firstChild!;
    final card = childAfter(header)!;
    final width = constraints.maxWidth;
    final childConstraints = BoxConstraints.tightFor(width: width);
    final height = header.getDryLayout(childConstraints).height -
        _overlap +
        card.getDryLayout(childConstraints).height;
    return constraints.constrain(Size(width, height));
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      firstChild!.getMinIntrinsicHeight(width) -
      _overlap +
      childAfter(firstChild!)!.getMinIntrinsicHeight(width);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      firstChild!.getMaxIntrinsicHeight(width) -
      _overlap +
      childAfter(firstChild!)!.getMaxIntrinsicHeight(width);

  @override
  double computeMinIntrinsicWidth(double height) {
    final header = firstChild!;
    final card = childAfter(header)!;
    final a = header.getMinIntrinsicWidth(height);
    final b = card.getMinIntrinsicWidth(height);
    return a > b ? a : b;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    final header = firstChild!;
    final card = childAfter(header)!;
    final a = header.getMaxIntrinsicWidth(height);
    final b = card.getMaxIntrinsicWidth(height);
    return a > b ? a : b;
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
