import 'package:flutter/material.dart';

/// Purple and gold sweep in a top corner, as in the mock-ups.
class CornerWave extends StatelessWidget {
  /// true: mirrored into the top-right corner
  final bool right;
  const CornerWave({super.key, this.right = false});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.of(context).size.width;
    final art = CustomPaint(size: Size(w * 0.62, 120), painter: _TopWavePainter());
    return IgnorePointer(child: right ? Transform.flip(flipX: true, child: art) : art);
  }
}

class _TopWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    Path band(double drop, double bulge) => Path()
      ..moveTo(0, 0)
      ..lineTo(s.width, 0)
      ..cubicTo(s.width * 0.78, drop * 0.25 + bulge, s.width * 0.35, drop * 0.55, 0, drop)
      ..close();
    canvas.drawPath(band(s.height, 8), Paint()..color = const Color(0xFFFFC21C));
    canvas.drawPath(band(s.height * 0.86, 4), Paint()..color = const Color(0xFFE6DDFB));
    canvas.drawPath(band(s.height * 0.74, 0), Paint()..shader = const LinearGradient(colors: [Color(0xFF3A1C9A), Color(0xFF6A3FE0)]).createShader(Offset.zero & s));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
