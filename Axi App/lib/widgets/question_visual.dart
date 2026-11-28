import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/brand.dart';

String describeQuestionVisual(Map<String, dynamic> v) {
  final parts = v['parts'], marked = v['shaded'];
  return switch (v['theme']) {
    'pizza' =>
      'Dibujo: una pizza partida en $parts rebanadas iguales; $marked tienen champiñones.',
    'pastel' =>
      'Dibujo: un pastel partido en $parts rebanadas iguales; $marked tienen fresas.',
    'chocolate' =>
      'Dibujo: una barra de chocolate de $parts cuadritos iguales; se comieron $marked.',
    _ =>
      'Dibujo: un entero dividido en $parts partes iguales, con $marked partes pintadas.',
  };
}

class QuestionVisual extends StatelessWidget {
  const QuestionVisual({super.key, required this.visual});
  final Map<String, dynamic> visual;
  @override
  Widget build(BuildContext context) {
    final parts = (visual['parts'] as num?)?.toInt() ?? 0;
    final marked = (visual['shaded'] as num?)?.toInt() ?? -1;
    if (parts < 2 ||
        parts > 12 ||
        marked < 0 ||
        marked > parts ||
        !['fraction_bar', 'fraction_circle'].contains(visual['type'])) {
      return const SizedBox.shrink();
    }
    final circle = visual['type'] == 'fraction_circle';
    return Semantics(
      label: describeQuestionVisual(visual),
      image: true,
      child: Center(
        child: SizedBox(
          width: circle ? 170 : 300,
          height: circle ? 170 : 66,
          child: CustomPaint(
            painter: _FractionPainter(
              parts,
              marked,
              '${visual['theme'] ?? 'plain'}',
              circle,
            ),
          ),
        ),
      ),
    );
  }
}

class _FractionPainter extends CustomPainter {
  _FractionPainter(this.parts, this.marked, this.theme, this.circle);
  final int parts, marked;
  final String theme;
  final bool circle;
  final ink = Paint()
    ..color = AxiColors.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2;
  @override
  void paint(Canvas canvas, Size size) {
    if (circle) {
      final center = size.center(Offset.zero),
          radius = size.shortestSide / 2 - 4;
      final fill = Paint()
        ..color = theme == 'pizza'
            ? const Color(0xFFFFE49A)
            : const Color(0xFFF8DAE5);
      canvas.drawCircle(center, radius, fill);
      canvas.drawCircle(center, radius, ink);
      canvas.drawCircle(center, radius - 9, ink..strokeWidth = 1);
      ink.strokeWidth = 2;
      for (var i = 0; i < parts; i++) {
        final a = -math.pi / 2 + i * 2 * math.pi / parts;
        canvas.drawLine(
          center,
          center + Offset(math.cos(a), math.sin(a)) * radius,
          ink,
        );
        if (i < marked) {
          final middle = a + math.pi / parts;
          final p =
              center +
              Offset(math.cos(middle), math.sin(middle)) * radius * .59;
          if (theme == 'pizza') {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(
                  center: p + const Offset(0, 4),
                  width: 5,
                  height: 11,
                ),
                const Radius.circular(1),
              ),
              Paint()..color = const Color(0xFFF8F1E5),
            );
            canvas.drawArc(
              Rect.fromCenter(center: p, width: 18, height: 14),
              math.pi,
              math.pi,
              true,
              Paint()..color = const Color(0xFF9D795E),
            );
            canvas.drawArc(
              Rect.fromCenter(center: p, width: 18, height: 14),
              math.pi,
              math.pi,
              false,
              ink,
            );
          } else {
            final strawberry = Path()
              ..moveTo(p.dx - 7, p.dy - 5)
              ..quadraticBezierTo(p.dx, p.dy - 11, p.dx + 7, p.dy - 5)
              ..quadraticBezierTo(p.dx + 6, p.dy + 4, p.dx, p.dy + 9)
              ..quadraticBezierTo(p.dx - 7, p.dy + 2, p.dx - 7, p.dy - 5);
            canvas.drawPath(
              strawberry,
              Paint()..color = const Color(0xFFEA6B81),
            );
            canvas.drawPath(strawberry, ink);
            canvas.drawLine(
              p + const Offset(-4, -7),
              p + const Offset(4, -7),
              Paint()
                ..color = const Color(0xFF4C9870)
                ..strokeWidth = 3,
            );
            for (final offset in [
              const Offset(-2, -1),
              const Offset(3, 1),
              const Offset(0, 4),
            ]) {
              canvas.drawCircle(p + offset, .8, Paint()..color = Colors.white);
            }
          }
        }
      }
      return;
    }
    final cell = (size.width - 4) / parts;
    for (var i = 0; i < parts; i++) {
      final rect = Rect.fromLTWH(2 + i * cell + 2, 8, cell - 4, 48);
      if (theme == 'chocolate') {
        if (i < marked) {
          final dotted = Paint()
            ..color = AxiColors.ink
            ..strokeWidth = 1.3;
          for (var x = rect.left; x < rect.right; x += 8) {
            canvas.drawLine(
              Offset(x, rect.top),
              Offset(math.min(x + 4, rect.right), rect.top),
              dotted,
            );
            canvas.drawLine(
              Offset(x, rect.bottom),
              Offset(math.min(x + 4, rect.right), rect.bottom),
              dotted,
            );
          }
          for (var y = rect.top; y < rect.bottom; y += 8) {
            canvas.drawLine(
              Offset(rect.left, y),
              Offset(rect.left, math.min(y + 4, rect.bottom)),
              dotted,
            );
            canvas.drawLine(
              Offset(rect.right, y),
              Offset(rect.right, math.min(y + 4, rect.bottom)),
              dotted,
            );
          }
        } else {
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(5)),
            Paint()..color = const Color(0xFF855037),
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect, const Radius.circular(5)),
            ink,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(rect.deflate(5), const Radius.circular(3)),
            Paint()
              ..color = const Color(0xFFD4AC88)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          );
        }
      } else {
        canvas.drawRect(
          rect,
          Paint()..color = i < marked ? AxiColors.coral : Colors.white,
        );
        canvas.drawRect(rect, ink);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FractionPainter old) =>
      old.parts != parts ||
      old.marked != marked ||
      old.theme != theme ||
      old.circle != circle;
}
