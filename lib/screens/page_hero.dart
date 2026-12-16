import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/theme_mode.dart';
import 'brand.dart';

const Color kHeroGold = Color(0xFFF2B01E);

/// "elguduwis" -> "Elguduwis"
String titleCase(String s) => s.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).map((w) => w[0].toUpperCase() + w.substring(1)).join(' ');

class WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) {
    final p = Path()..lineTo(0, s.height - 22);
    p.quadraticBezierTo(s.width * 0.22, s.height + 4, s.width * 0.5, s.height - 12);
    p.quadraticBezierTo(s.width * 0.8, s.height - 28, s.width, s.height - 4);
    p.lineTo(s.width, 0);
    p.close();
    return p;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> old) => false;
}

/// Round glass button used in the purple header.
class HeroRound extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool dot;
  const HeroRound(this.icon, {super.key, required this.onTap, this.dot = false});

  @override
  Widget build(BuildContext context) => InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.13), border: Border.all(color: Colors.white.withValues(alpha: 0.22))),
          child: Stack(alignment: Alignment.center, children: [
            Icon(icon, color: Colors.white, size: 19),
            if (dot) Positioned(top: 7, right: 8, child: Container(width: 8, height: 8, decoration: BoxDecoration(color: const Color(0xFFFF4D5A), shape: BoxShape.circle, border: Border.all(color: const Color(0xFF3B1C98), width: 1.4)))),
          ]),
        ),
      );
}

/// Light / Dark / System switcher in the header. The icon shows the mode in use.
class HeroThemeSwitch extends ConsumerWidget {
  const HeroThemeSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    final icon = switch (mode) { ThemeMode.light => Icons.light_mode_rounded, ThemeMode.dark => Icons.dark_mode_rounded, _ => Icons.brightness_auto_rounded };
    return PopupMenuButton<ThemeMode>(
      tooltip: 'Appearance',
      position: PopupMenuPosition.under,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (m) => ref.read(themeModeProvider.notifier).set(m),
      itemBuilder: (_) => [
        for (final o in const [(ThemeMode.light, 'Light', Icons.light_mode_rounded), (ThemeMode.dark, 'Dark', Icons.dark_mode_rounded), (ThemeMode.system, 'System', Icons.brightness_auto_rounded)])
          PopupMenuItem<ThemeMode>(
            value: o.$1,
            child: Row(children: [
              Icon(o.$3, size: 20, color: mode == o.$1 ? const Color(0xFF5B3BCA) : null),
              const SizedBox(width: 12),
              Expanded(child: Text(o.$2, style: TextStyle(fontWeight: mode == o.$1 ? FontWeight.w700 : FontWeight.w400))),
              if (mode == o.$1) const Icon(Icons.check_rounded, size: 18, color: Color(0xFF5B3BCA)),
            ]),
          ),
      ],
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.13), border: Border.all(color: Colors.white.withValues(alpha: 0.22))),
        child: Icon(icon, color: Colors.white, size: 19),
      ),
    );
  }
}

/// Gold-ringed initials.
class HeroAvatar extends StatelessWidget {
  final String name;
  const HeroAvatar(this.name, {super.key});

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    final initials = parts.isEmpty ? 'SA' : (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
    return Container(
      width: 36,
      height: 36,
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFFFD25E), Color(0xFFE79A0B)])),
      child: Container(
        decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF3B1C98)),
        alignment: Alignment.center,
        child: Text(initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12)),
      ),
    );
  }
}

/// The purple header with a curved bottom edge: brand row on top, then a title block on the left and a 3D picture on the right.
/// Used by the home screen, Manage Schools and Create School so they look like one app.
class HeroHeader extends StatelessWidget {
  final bool back;
  final List<Widget> actions;
  final Widget text;
  final String? image; // null: text only, no picture
  final double height;
  final double imageWidth; // the picture is drawn at [height] tall; its width follows its shape, and the title block stops before it
  const HeroHeader({super.key, this.back = false, this.actions = const [], required this.text, this.image, this.height = 108, this.imageWidth = 160});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return ClipPath(
      clipper: WaveClipper(),
      child: Container(
        padding: EdgeInsets.fromLTRB(16, top + 10, 16, 30),
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A0E78), Color(0xFF4A25B8), Color(0xFF6A3FE0)]),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            height: 36,
            child: Row(children: [
              if (back) ...[
                InkWell(customBorder: const CircleBorder(), onTap: () => Navigator.of(context).maybePop(), child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.arrow_back, color: Colors.white, size: 22))),
                const SizedBox(width: 6),
              ],
              const LogoMark(height: 26, ink: Colors.white, gap: Color(0xFF3A1C9A)),
              const SizedBox(width: 6),
              const Text('Recordly', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.3)),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: Colors.white.withValues(alpha: 0.12), border: Border.all(color: kHeroGold.withValues(alpha: 0.9), width: 1.2)),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.workspace_premium, color: kHeroGold, size: 14),
                      SizedBox(width: 4),
                      Text('Super Admin', maxLines: 1, softWrap: false, style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
              ),
              const Spacer(),
              for (var i = 0; i < actions.length; i++) ...[if (i > 0) const SizedBox(width: 7), actions[i]],
            ]),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: height,
            child: Stack(children: [
              if (image != null) Positioned(right: 0, top: 0, bottom: 0, width: imageWidth, child: Image.asset(image!, fit: BoxFit.contain, alignment: Alignment.centerRight, filterQuality: FilterQuality.medium)),
              Positioned.fill(
                right: image == null ? 0 : imageWidth + 4,
                child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Container(width: 4, height: height * 0.62, decoration: BoxDecoration(color: kHeroGold, borderRadius: BorderRadius.circular(4))),
                  const SizedBox(width: 10),
                  Expanded(child: text),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Title + subtitle block for [HeroHeader].
class HeroTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  const HeroTitle(this.title, this.subtitle, {super.key});

  @override
  Widget build(BuildContext context) => Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title, maxLines: 1, style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w700, height: 1.15))),
        const SizedBox(height: 3),
        Text(subtitle, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 11.5, height: 1.3)),
      ]);
}

/// A whole page under the purple header: back arrow, brand row, title block and a 3D picture, then [child] fills the rest.
class HeroScaffold extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? image;
  final double imageWidth;
  final List<Widget> actions;
  final Widget child;
  const HeroScaffold({super.key, required this.title, required this.subtitle, this.image, this.imageWidth = 125, this.actions = const [], required this.child});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
        child: Scaffold(
          body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            HeroHeader(back: true, actions: actions, image: image, imageWidth: imageWidth, text: HeroTitle(title, subtitle)),
            // the header already clears the status bar, so a scrolling child must not add that gap again
            Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
          ]),
        ),
      );
}
