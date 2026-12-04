import 'package:flutter/material.dart';

/// Tells the animated widgets below it to play again (the home tabs bump this each time you open them).
class ReplayScope extends InheritedWidget {
  final int token;
  const ReplayScope({super.key, required this.token, required super.child});

  static int of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ReplayScope>()?.token ?? 0;

  @override
  bool updateShouldNotify(ReplayScope old) => old.token != token;
}

/// Fades and slides its child up when it appears. Items lower on the screen start a little later,
/// so a page of cards cascades in from the top. Plays again when a [ReplayScope] above it changes.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  const FadeSlideIn({super.key, required this.child});

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
  late final Animation<double> _a = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  int _token = -1;
  int _run = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final t = ReplayScope.of(context);
    if (t != _token) {
      _token = t;
      _play();
    }
  }

  void _play() {
    final run = ++_run;
    _c.value = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || run != _run) return;
      var delay = 0;
      final box = context.findRenderObject();
      if (box is RenderBox && box.hasSize && box.attached) {
        final dy = box.localToGlobal(Offset.zero).dy.clamp(0.0, 1400.0);
        delay = (dy / 1400 * 450).round();
      }
      await Future<void>.delayed(Duration(milliseconds: delay));
      if (mounted && run == _run) _c.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        child: widget.child,
        builder: (_, child) => Opacity(opacity: _a.value, child: Transform.translate(offset: Offset(0, 28 * (1 - _a.value)), child: child)),
      );
}

/// A Card that fades in when it appears (same look as Card, uses the theme's spacing).
class AppCard extends StatelessWidget {
  final Widget? child;
  final Color? color;
  final Clip? clipBehavior;
  final ShapeBorder? shape;
  const AppCard({super.key, this.child, this.color, this.clipBehavior, this.shape});

  @override
  Widget build(BuildContext context) => FadeSlideIn(child: Card(color: color, shape: shape, clipBehavior: clipBehavior, child: child));
}

/// Shows a text such as "NGN 1,250,000" counting up from zero the first time it appears.
class CountUpText extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const CountUpText(this.text, {super.key, this.style});

  static final _num = RegExp(r'\d[\d,]*');

  String _group(int v) => v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');

  @override
  Widget build(BuildContext context) {
    final m = _num.firstMatch(text);
    if (m == null) return Text(text, style: style);
    final raw = m.group(0)!.replaceAll(',', '');
    final target = int.tryParse(raw);
    if (target == null || target < 10 || raw.length > 12) return Text(text, style: style);
    final hasCommas = m.group(0)!.contains(',');
    return TweenAnimationBuilder<double>(
      key: ValueKey('$text-${ReplayScope.of(context)}'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, t, __) {
        final v = (target * t).round();
        final shown = hasCommas ? _group(v) : '$v';
        return Text(text.replaceRange(m.start, m.end, shown), style: style);
      },
    );
  }
}

/// A gently pulsing icon in a soft circle, used while something is being prepared.
class PulseIcon extends StatefulWidget {
  final IconData icon;
  final Color color;
  final double size;
  const PulseIcon({super.key, required this.icon, required this.color, this.size = 64});

  @override
  State<PulseIcon> createState() => _PulseIconState();
}

class _PulseIconState extends State<PulseIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = Curves.easeInOut.transform(_c.value);
          return SizedBox(
            width: widget.size * 1.6,
            height: widget.size * 1.6,
            child: Stack(alignment: Alignment.center, children: [
              Container(width: widget.size * (1.0 + 0.55 * t), height: widget.size * (1.0 + 0.55 * t), decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color.withValues(alpha: 0.16 * (1 - t) + 0.05))),
              Container(width: widget.size, height: widget.size, decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color.withValues(alpha: 0.18)), child: Icon(widget.icon, color: widget.color, size: widget.size * 0.5)),
            ]),
          );
        },
      );
}

/// Pops its child in with a springy scale (used when something succeeds).
class PopIn extends StatelessWidget {
  final Widget child;
  const PopIn({super.key, required this.child});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 650),
        curve: Curves.elasticOut,
        builder: (_, t, c) => Transform.scale(scale: t.clamp(0.0, 1.2), child: c),
        child: child,
      );
}
