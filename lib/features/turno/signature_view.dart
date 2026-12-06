import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../data/models/match_sheet.dart';

/// Etapa 6.4: dibujo de una firma guardada como trazo ([Signature]): cada
/// línea es una lista `x0, y0, x1, y1, …` en una grilla de 0 a
/// [Signature.scale] en cada eje, que se estira al tamaño del recuadro.
/// La usan el recuadro para firmar ([SignaturePad]) y la miniatura de la
/// lista de Firmas ([SignatureThumb]).
class SignaturePainter extends CustomPainter {
  final List<List<int>> strokes;
  final Color color;
  final double strokeWidth;

  /// Línea punteada "firme sobre la línea" (solo en el recuadro).
  final Color? baseline;

  const SignaturePainter({
    required this.strokes,
    required this.color,
    required this.strokeWidth,
    this.baseline,
  });

  /// Altura de la línea punteada, como fracción del recuadro (185 de 240
  /// en la maqueta).
  static const double baselineAt = 185 / 240;

  /// Margen de la línea punteada a cada lado (30 de 534).
  static const double baselineInset = 30 / 534;

  @override
  void paint(Canvas canvas, Size size) {
    final line = baseline;
    if (line != null) {
      final paint = Paint()
        ..color = line
        ..strokeWidth = AppSizes.signBaseline;
      final y = size.height * baselineAt;
      var x = size.width * baselineInset;
      final end = size.width * (1 - baselineInset);
      while (x < end) {
        final to = (x + AppSizes.signBaselineDash).clamp(x, end);
        canvas.drawLine(Offset(x, y), Offset(to, y), paint);
        x = to + AppSizes.signBaselineGap;
      }
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    const scale = Signature.scale;
    for (final s in strokes) {
      if (s.length < 2) continue;
      Offset at(int i) =>
          Offset(s[i] * size.width / scale, s[i + 1] * size.height / scale);
      if (s.length == 2) {
        canvas.drawCircle(
          at(0),
          strokeWidth / 2,
          paint..style = PaintingStyle.fill,
        );
        paint.style = PaintingStyle.stroke;
        continue;
      }
      final path = Path()..moveTo(at(0).dx, at(0).dy);
      for (var i = 2; i + 1 < s.length; i += 2) {
        path.lineTo(at(i).dx, at(i).dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(SignaturePainter old) =>
      old.strokes != strokes ||
      old.color != color ||
      old.strokeWidth != strokeWidth ||
      old.baseline != baseline;
}

/// Miniatura de la firma en la lista (72×32, tinta azul).
class SignatureThumb extends StatelessWidget {
  final Signature signature;

  const SignatureThumb({super.key, required this.signature});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Firma',
    image: true,
    child: SizedBox(
      width: AppSizes.signatureThumbWidth,
      height: AppSizes.signatureThumbHeight,
      child: CustomPaint(
        painter: SignaturePainter(
          strokes: signature.strokes,
          color: context.colors.signThumbInk,
          strokeWidth: AppSizes.signThumbStroke,
        ),
      ),
    ),
  );
}

/// Recuadro blanco para firmar con el dedo o un lápiz táctil. Avisa el
/// trazo completo a cada cambio ([onChanged]); "Borrar" lo maneja quien lo
/// usa, pasando `strokes` vacío.
class SignaturePad extends StatefulWidget {
  final List<List<int>> strokes;
  final ValueChanged<List<List<int>>> onChanged;
  final String hint;

  const SignaturePad({
    super.key,
    required this.strokes,
    required this.onChanged,
    required this.hint,
  });

  @override
  State<SignaturePad> createState() => _SignaturePadState();
}

class _SignaturePadState extends State<SignaturePad> {
  /// Trazo en curso. Se lleva aquí (no solo en [SignaturePad.strokes])
  /// porque llegan varios movimientos del dedo entre un cuadro y otro,
  /// antes de que quien usa el recuadro lo vuelva a dibujar.
  late List<List<int>> _strokes = [
    for (final s in widget.strokes) [...s],
  ];

  /// Lo último que se avisó: si llega otro trazo (p. ej. "Borrar"), manda.
  List<List<int>>? _sent;

  @override
  void didUpdateWidget(SignaturePad old) {
    super.didUpdateWidget(old);
    if (!identical(widget.strokes, _sent)) {
      _strokes = [
        for (final s in widget.strokes) [...s],
      ];
    }
  }

  void _emit() {
    final out = [for (final s in _strokes) List<int>.of(s)];
    _sent = out;
    widget.onChanged(out);
  }

  List<int> _point(Offset local, Size size) {
    const scale = Signature.scale;
    int axis(double v, double max) => (v / max * scale).round().clamp(0, scale);
    return [axis(local.dx, size.width), axis(local.dy, size.height)];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      label: 'Recuadro para firmar',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: ColoredBox(
          color: c.signPaper,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final size = constraints.biggest;
              // Los puntos llegan por `Listener`; el reconocedor "ansioso"
              // gana la arena al primer toque, así la lista o la pantalla
              // no se desplazan mientras el jugador firma.
              return RawGestureDetector(
                behavior: HitTestBehavior.opaque,
                gestures: {
                  EagerGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        EagerGestureRecognizer
                      >(EagerGestureRecognizer.new, (_) {}),
                },
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    _strokes.add(_point(e.localPosition, size));
                    _emit();
                  },
                  onPointerMove: (e) {
                    if (_strokes.isEmpty) return;
                    _strokes.last.addAll(_point(e.localPosition, size));
                    _emit();
                  },
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(
                          painter: SignaturePainter(
                            strokes: widget.strokes,
                            color: c.signInk,
                            strokeWidth: AppSizes.signStroke,
                            baseline: c.borderStrong,
                          ),
                        ),
                      ),
                      if (widget.strokes.isEmpty)
                        PositionedDirectional(
                          start: size.width * SignaturePainter.baselineInset,
                          top:
                              size.height * SignaturePainter.baselineAt +
                              AppSpacing.gap,
                          child: ExcludeSemantics(
                            child: Text(
                              widget.hint,
                              style: AppText.firmarPadHint(context),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
