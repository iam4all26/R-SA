import 'package:flutter/material.dart';
import 'brand.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Stack(children: [
        const Positioned(left: 0, right: 0, bottom: 0, child: Waves(height: 240)),
        SafeArea(
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const LogoMark(height: 120),
              const SizedBox(height: 14),
              const Wordmark(size: 44),
              const SizedBox(height: 14),
              const SaPill(large: true),
              const SizedBox(height: 16),
              Text('Platform Command Center', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: cs.onSurface)),
              const SizedBox(height: 90),
            ]),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 110,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(width: 28, height: 6, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 6),
            Container(width: 12, height: 6, decoration: BoxDecoration(color: Colors.white54, borderRadius: BorderRadius.circular(3))),
          ]),
        ),
      ]),
    );
  }
}
