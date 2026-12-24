import 'dart:math';

import 'package:flutter/material.dart';

import 'meekz_theme.dart';

/// The friendly character that guides children through the tap games: an
/// original round purple critter with two antennae, drawn in code (no
/// image files, no package). [happy] closes its eyes in a smile, used on
/// the stars screen.
class MeekzBuddy extends StatelessWidget {
  const MeekzBuddy({super.key, this.size = 88, this.happy = false});

  final double size;
  final bool happy;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _BuddyPainter(happy: happy)),
    );
  }
}

class _BuddyPainter extends CustomPainter {
  const _BuddyPainter({required this.happy});

  final bool happy;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = Offset(size.width / 2, size.height * 0.58);
    final r = s * 0.38;

    // Antennae with round yellow tips.
    final stalk = Paint()
      ..color = MeekzColors.primaryDark
      ..strokeWidth = s * 0.035
      ..strokeCap = StrokeCap.round;
    final tip = Paint()..color = const Color(0xFFFFC94D);
    for (final side in [-1.0, 1.0]) {
      final base = c + Offset(side * r * 0.45, -r * 0.8);
      final end = c + Offset(side * r * 0.75, -r * 1.35);
      canvas.drawLine(base, end, stalk);
      canvas.drawCircle(end, s * 0.055, tip);
    }

    // Body with a soft highlight.
    final body = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.45),
        radius: 1.0,
        colors: const [Color(0xFFB36FC2), MeekzColors.primary],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, body);

    // Tummy.
    canvas.drawOval(
      Rect.fromCenter(
          center: c + Offset(0, r * 0.45), width: r * 1.1, height: r * 0.75),
      Paint()..color = const Color(0xFFE9C9F0),
    );

    // Eyes.
    final eyeY = c.dy - r * 0.18;
    for (final side in [-1.0, 1.0]) {
      final eye = Offset(c.dx + side * r * 0.36, eyeY);
      if (happy) {
        final arc = Paint()
          ..color = MeekzColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = s * 0.035
          ..strokeCap = StrokeCap.round;
        canvas.drawArc(Rect.fromCircle(center: eye, radius: r * 0.15), pi,
            pi, false, arc);
      } else {
        canvas.drawCircle(eye, r * 0.2, Paint()..color = Colors.white);
        canvas.drawCircle(eye + Offset(r * 0.03, r * 0.03), r * 0.11,
            Paint()..color = MeekzColors.ink);
        canvas.drawCircle(eye + Offset(-r * 0.02, -r * 0.04), r * 0.04,
            Paint()..color = Colors.white);
      }
    }

    // Cheeks.
    final cheek = Paint()..color = const Color(0x66FF8FA3);
    for (final side in [-1.0, 1.0]) {
      canvas.drawCircle(
          Offset(c.dx + side * r * 0.62, eyeY + r * 0.3), r * 0.12, cheek);
    }

    // Smile.
    final mouth = Paint()
      ..color = MeekzColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.032
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCenter(
          center: Offset(c.dx, eyeY + r * 0.22),
          width: r * (happy ? 0.55 : 0.4),
          height: r * (happy ? 0.45 : 0.3)),
      0.15 * pi,
      0.7 * pi,
      false,
      mouth,
    );
  }

  @override
  bool shouldRepaint(_BuddyPainter oldDelegate) => oldDelegate.happy != happy;
}
