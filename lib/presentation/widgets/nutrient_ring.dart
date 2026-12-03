import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/app_colors.dart';

/// Anillo de progreso de diámetro fijo ([size]) con el porcentaje consumido
/// respecto al objetivo en el centro. Si se supera el objetivo, el tramo
/// excedente se dibuja en el color de exceso de la paleta sobre el anillo y el porcentaje se pone rojo.
class NutrientRing extends StatelessWidget {
  final double consumed;
  final double target;
  final Color color;
  final double size;

  /// Grosor del trazo respecto al diámetro.
  final double strokeFraction;

  /// Estilo del porcentaje (por defecto, proporcional al tamaño).
  final TextStyle? percentStyle;

  const NutrientRing({
    super.key,
    required this.consumed,
    required this.target,
    required this.color,
    this.size = 64,
    this.strokeFraction = 0.09,
    this.percentStyle,
  });

  @override
  Widget build(BuildContext context) {
    final double progress = target > 0 ? consumed / target : 0;
    final bool over = target > 0 && consumed > target;
    final base =
        percentStyle ??
        TextStyle(fontSize: size * 0.22, fontWeight: FontWeight.w600);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _RingPainter(
          progress: progress,
          color: color,
          trackColor: color.withValues(alpha: 0.14),
          overColor: context.colores.anilloExceso,
          strokeFraction: strokeFraction,
        ),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(size * strokeFraction + 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                target > 0 ? '${(progress * 100).round()} %' : '—',
                style: base.copyWith(
                  color: over ? context.colores.anilloExceso : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color trackColor;
  final Color overColor;
  final double strokeFraction;

  _RingPainter({
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.overColor,
    required this.strokeFraction,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double stroke = size.shortestSide * strokeFraction;
    final Offset center = size.center(Offset.zero);
    final double radius = (size.shortestSide - stroke) / 2;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..isAntiAlias = true;

    // Pista de fondo (lo restante)
    paint.color = trackColor;
    canvas.drawCircle(center, radius, paint);

    const double startAngle = -math.pi / 2; // arranca arriba (12 en punto)

    // Tramo consumido (hasta el 100 %)
    final double baseSweep = 2 * math.pi * progress.clamp(0.0, 1.0);
    if (baseSweep > 0) {
      paint
        ..color = color
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, startAngle, baseSweep, false, paint);
    }

    // Sobreingesta: el excedente sobreescribe el tramo correspondiente en rojo
    if (progress > 1) {
      final double overSweep = 2 * math.pi * (progress - 1).clamp(0.0, 1.0);
      paint.color = overColor;
      canvas.drawArc(rect, startAngle, overSweep, false, paint);
    }
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.overColor != overColor ||
      oldDelegate.strokeFraction != strokeFraction;
}
