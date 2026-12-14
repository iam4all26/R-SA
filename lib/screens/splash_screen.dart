import 'package:flutter/material.dart';
import 'brand.dart';
import 'corner_wave.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Stack(children: [
        const Positioned(left: 0, right: 0, bottom: 0, child: Waves(height: 200)),
        const Positioned(right: 0, top: 0, child: CornerWave(right: true)),
        SafeArea(
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const LogoMark(height: 104),
              const SizedBox(height: 12),
              const Wordmark(size: 38),
              const SizedBox(height: 14),
              const SaPill(large: true),
              const SizedBox(height: 14),
              Text('Platform Command Center', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
              const SizedBox(height: 26),
              // laptop and school from the 3D pictures, standing together as in the mock-up
              SizedBox(
                width: 300,
                height: 170,
                child: Stack(children: [
                  Positioned(right: 0, bottom: 0, width: 150, child: Image.asset('assets/images/school_3d.png', fit: BoxFit.contain)),
                  Positioned(left: 0, bottom: 0, width: 220, child: Image.asset('assets/images/hero_3d.png', fit: BoxFit.contain)),
                ]),
              ),
              const SizedBox(height: 70),
            ]),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 70,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(width: 28, height: 6, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 6),
            Container(width: 6, height: 6, decoration: const BoxDecoration(color: Colors.white54, shape: BoxShape.circle)),
            const SizedBox(width: 6),
            Container(width: 6, height: 6, decoration: const BoxDecoration(color: Colors.white54, shape: BoxShape.circle)),
          ]),
        ),
      ]),
    );
  }
}
