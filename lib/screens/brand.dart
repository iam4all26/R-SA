import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/theme.dart';

/// The Recordly mark (tall bar, three pills, tick badge), drawn in code so it
/// stays sharp at any size and follows light/dark.
class LogoMark extends StatelessWidget {
  final double height;
  final Color? ink; // override the dark/light colour, e.g. white on the purple header
  final Color? gap; // colour of the ring around the tick badge (the page colour behind the mark)
  const LogoMark({super.key, this.height = 48, this.ink, this.gap});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: height * 0.84,
      height: height,
      child: CustomPaint(
        painter: _MarkPainter(ink ?? (dark ? const Color(0xFFEDEAFB) : const Color(0xFF0B1030)), gap ?? Theme.of(context).scaffoldBackgroundColor),
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  final Color ink;
  final Color gapColor;
  _MarkPainter(this.ink, this.gapColor);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final inkPaint = Paint()..color = ink;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w * 0.37, h * 0.97), Radius.circular(w * 0.16)), inkPaint);
    final blue = Paint()
      ..shader = const LinearGradient(colors: [Color(0xFF2F8BFF), Color(0xFF1E6BFF)]).createShader(Rect.fromLTWH(0, 0, w, h));
    final x = w * 0.415, pw = w * 0.585;
    for (final y in [0.09, 0.35, 0.62]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, h * y, pw, h * 0.15), Radius.circular(h * 0.075)), blue);
    }
    final c = Offset(w * 0.745, h * 0.80);
    final r = w * 0.25;
    canvas.drawCircle(c, r + w * 0.035, Paint()..color = gapColor);
    canvas.drawCircle(c, r, inkPaint);
    final tick = Path()
      ..moveTo(c.dx - r * 0.42, c.dy + r * 0.02)
      ..lineTo(c.dx - r * 0.1, c.dy + r * 0.34)
      ..lineTo(c.dx + r * 0.46, c.dy - r * 0.32);
    canvas.drawPath(
      tick,
      Paint()
        ..color = const Color(0xFF2F8BFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MarkPainter old) => old.ink != ink || old.gapColor != gapColor;
}

/// "Recordly" in bold ink with a blue ".ng".
class Wordmark extends StatelessWidget {
  final double size;
  const Wordmark({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: 'Recordly', style: TextStyle(color: ink)),
        const TextSpan(text: '.ng', style: TextStyle(color: kBrandBlue)),
      ]),
      style: TextStyle(fontFamily: 'Poppins', fontSize: size, fontWeight: FontWeight.w500, letterSpacing: -0.5),
    );
  }
}

/// The purple "Super Admin" pill with a crown.
class SaPill extends StatelessWidget {
  final bool large;
  const SaPill({super.key, this.large = false});

  @override
  Widget build(BuildContext context) {
    final f = large ? 1.0 : 0.62;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 22 * f, vertical: 9 * f),
      decoration: BoxDecoration(gradient: kSaGradient, borderRadius: BorderRadius.circular(40), border: large ? Border.all(color: const Color(0xFFFFC21C), width: 1.6) : null),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (large) ...[const Icon(Icons.workspace_premium, color: Colors.white, size: 24), const SizedBox(width: 8)],
        Text('Super Admin', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 20 * f, fontFamily: 'Poppins')),
      ]),
    );
  }
}

/// Purple gradient button used for the main action of a screen.
class GradButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;
  const GradButton({super.key, required this.label, this.icon, this.onPressed, this.busy = false});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return Opacity(
      opacity: enabled || busy ? 1 : 0.55,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: 54,
          decoration: BoxDecoration(gradient: kSaGradient, borderRadius: BorderRadius.circular(14)),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: enabled ? onPressed : null,
            child: Center(
              child: busy
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      if (icon != null) ...[Icon(icon, color: Colors.white, size: 22), const SizedBox(width: 8)],
                      Text(label, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w500)),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Soft purple waves along the bottom of the splash and login screens.
class WavePainter extends CustomPainter {
  final bool dark;
  WavePainter(this.dark);

  @override
  void paint(Canvas canvas, Size s) {
    Path wave(double top, double amp, double phase) {
      final p = Path()..moveTo(0, s.height);
      for (double x = 0; x <= s.width; x += 4) {
        p.lineTo(x, top + amp * math.sin(x / s.width * 2 * math.pi + phase));
      }
      return p..lineTo(s.width, s.height)..close();
    }

    canvas.drawPath(wave(s.height * 0.35, 14, 0.5), Paint()..color = kSaPurple2.withValues(alpha: dark ? 0.25 : 0.28));
    canvas.drawPath(
      wave(s.height * 0.55, 12, 2.2),
      Paint()..shader = const LinearGradient(colors: [kSaPurple2, kSaPurple], begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(Offset.zero & s),
    );
  }

  @override
  bool shouldRepaint(covariant WavePainter old) => old.dark != dark;
}

class Waves extends StatelessWidget {
  final double height;
  const Waves({super.key, this.height = 170});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(painter: WavePainter(Theme.of(context).brightness == Brightness.dark)),
      );
}

/// A small laptop showing a chart, drawn on the login screen.
class LaptopArt extends StatelessWidget {
  const LaptopArt({super.key});

  @override
  Widget build(BuildContext context) => SizedBox(width: 150, height: 96, child: CustomPaint(painter: _LaptopPainter()));
}

class _LaptopPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final screen = RRect.fromRectAndRadius(Rect.fromLTWH(s.width * 0.1, 0, s.width * 0.8, s.height * 0.78), const Radius.circular(8));
    canvas.drawRRect(screen, Paint()..color = const Color(0xFF3B2A8F));
    canvas.drawRRect(RRect.fromRectAndRadius(screen.outerRect.deflate(5), const Radius.circular(5)), Paint()..color = const Color(0xFFF2EEFF));
    final base = RRect.fromRectAndRadius(Rect.fromLTWH(0, s.height * 0.78, s.width, s.height * 0.12), const Radius.circular(6));
    canvas.drawRRect(base, Paint()..color = const Color(0xFFC9BDF5));
    final bars = [0.25, 0.45, 0.35, 0.6, 0.8];
    final inner = screen.outerRect.deflate(14);
    final bw = inner.width / (bars.length * 2 - 1);
    for (var i = 0; i < bars.length; i++) {
      final bh = inner.height * bars[i];
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(inner.left + i * 2 * bw, inner.bottom - bh, bw, bh), const Radius.circular(3)),
        Paint()..color = i == bars.length - 1 ? kSaPurple : kSaPurple2.withValues(alpha: 0.55),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
