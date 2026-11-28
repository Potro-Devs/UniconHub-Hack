import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Native recreation of the supplied Mascot.jsx geometry, in its 200 × 200 view box.
class Mascot extends StatelessWidget {
  const Mascot({
    super.key,
    this.size = 120,
    this.mood = 'feliz',
    this.color = 'rosa',
  });
  final double size;
  final String mood, color;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Mascota Axi, $mood',
    image: true,
    child: SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _AxiPainter(color, mood)),
    ),
  );
}

class _AxiPainter extends CustomPainter {
  _AxiPainter(this.variant, this.mood);
  final String variant, mood;
  static const palettes = {
    'rosa': [
      Color(0xFFF5B4D0),
      Color(0xFFFFE1EC),
      Color(0xFFE96F9B),
      Color(0xFFD34578),
      Color(0xFFE88FB7),
      Color(0xFFF194A3),
    ],
    'azul': [
      Color(0xFF9BD6EC),
      Color(0xFFDDF4FC),
      Color(0xFF629BE0),
      Color(0xFF456CC8),
      Color(0xFF80C0E0),
      Color(0xFFF4B0AA),
    ],
    'amarillo': [
      Color(0xFFF7DE85),
      Color(0xFFFFF4CF),
      Color(0xFFECA14D),
      Color(0xFFD7823A),
      Color(0xFFE9C859),
      Color(0xFFF6B49B),
    ],
    'lila': [
      Color(0xFFD7BAEB),
      Color(0xFFF0E2FA),
      Color(0xFFBD68BA),
      Color(0xFFA84B9D),
      Color(0xFFC696E0),
      Color(0xFFEFA4BF),
    ],
  };
  @override
  void paint(Canvas canvas, Size size) {
    final p = palettes[variant] ?? palettes['rosa']!;
    canvas.scale(size.width / 200, size.height / 200);
    final ink = const Color(0xFF18203A);
    void oval(
      double x,
      double y,
      double w,
      double h,
      Color c, {
      double rotate = 0,
    }) {
      canvas.save();
      canvas.translate(x + w / 2, y + h / 2);
      canvas.rotate(rotate * math.pi / 180);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        Paint()..color = c,
      );
      canvas.restore();
    }

    void gill(double x, double y, double w, double rotation, bool left) {
      canvas.save();
      canvas.translate(x + w / 2, y + 9);
      canvas.rotate(rotation * math.pi / 180);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: w, height: 18),
          const Radius.circular(9),
        ),
        Paint()..color = p[2],
      );
      canvas.drawCircle(
        Offset(left ? -w / 2 + 9 : w / 2 - 9, 0),
        9,
        Paint()..color = p[3],
      );
      canvas.restore();
    }

    oval(120, 150, 62, 24, p[0], rotate: -22);
    oval(66, 176, 24, 14, p[0]);
    oval(110, 176, 24, 14, p[0]);
    oval(60, 128, 80, 58, p[0]);
    oval(76, 144, 48, 36, p[1]);
    if (mood != 'celebra') {
      oval(48, 146, 26, 16, p[0], rotate: 35);
      oval(126, 146, 26, 16, p[0], rotate: mood == 'pista' ? -65 : -35);
    }
    gill(4, 46, 56, 28, true);
    gill(0, 79, 58, 0, true);
    gill(4, 112, 56, -28, true);
    gill(140, 46, 56, -28, false);
    gill(142, 79, 58, 0, false);
    gill(140, 112, 56, 28, false);
    final head = Path()
      ..moveTo(100, 40)
      ..cubicTo(145, 40, 166, 60, 166, 99)
      ..cubicTo(166, 132, 140, 150, 100, 150)
      ..cubicTo(60, 150, 34, 132, 34, 99)
      ..cubicTo(34, 60, 55, 40, 100, 40);
    canvas.drawPath(head, Paint()..color = p[0]);
    oval(56, 58, 26, 13, Colors.white.withValues(alpha: .55), rotate: -24);
    oval(89, 50, 7, 7, p[4]);
    oval(101, 45, 5, 5, p[4]);
    oval(111, 51, 7, 7, p[4]);
    if (mood == 'celebra') {
      for (final x in [67.0, 107.0]) {
        final arc = Path()
          ..moveTo(x, 98)
          ..quadraticBezierTo(x + 13, 77, x + 26, 98);
        canvas.drawPath(
          arc,
          Paint()
            ..color = ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round,
        );
      }
    } else if (mood == 'calma') {
      oval(69, 90, 22, 10, ink);
      oval(109, 90, 22, 10, ink);
    } else {
      for (final x in [69.0, 109.0]) {
        oval(x, 80, 22, 25, ink);
        oval(x + (mood == 'pista' ? 11 : 4), 84, 8, 8, Colors.white);
        oval(x + 13, 95, 4, 4, Colors.white);
      }
    }
    oval(50, 110, 24, 13, p[5]);
    oval(126, 110, 24, 13, p[5]);
    if (mood == 'pista') {
      canvas.drawCircle(
        const Offset(100, 115),
        6,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
      oval(146, 62, 7, 7, const Color(0xFFF9DF7B));
      oval(154, 44, 10, 10, const Color(0xFFF9DF7B));
      oval(155, 3, 44, 44, const Color(0xFFFFF0B8));
      oval(162, 10, 30, 30, const Color(0xFFF9DF7B));
    } else if (mood == 'celebra') {
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          const Rect.fromLTWH(85, 105, 30, 20),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
          bottomLeft: const Radius.circular(15),
          bottomRight: const Radius.circular(15),
        ),
        Paint()..color = ink,
      );
      oval(92, 116, 16, 9, p[3]);
      oval(20, 122, 32, 17, p[0], rotate: -40);
      oval(148, 122, 32, 17, p[0], rotate: 40);
      for (final xy in [const Offset(17, 27), const Offset(182, 34)]) {
        canvas.save();
        canvas.translate(xy.dx, xy.dy);
        canvas.rotate(math.pi / 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-6, -6, 12, 12),
            const Radius.circular(2),
          ),
          Paint()..color = const Color(0xFFFFD86F),
        );
        canvas.restore();
      }
    } else {
      final mouth = Path()
        ..moveTo(89, 109)
        ..cubicTo(89, 122, 111, 122, 111, 109);
      canvas.drawPath(
        mouth,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AxiPainter old) =>
      old.variant != variant || old.mood != mood;
}
