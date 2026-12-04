import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'catalog.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

class OverviewScreen extends ConsumerStatefulWidget {
  final void Function(int) onGo;
  final void Function(SaItem) onOpen;
  final VoidCallback onPending;
  const OverviewScreen({super.key, required this.onGo, required this.onOpen, required this.onPending});

  @override
  ConsumerState<OverviewScreen> createState() => _OverviewScreenState();
}

class _OverviewScreenState extends ConsumerState<OverviewScreen> {
  int _months = 6;

  String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning,' : (h < 17 ? 'Good afternoon,' : 'Good evening,');
  }

  @override
  Widget build(BuildContext context) {
    final name = ref.watch(sessionProvider.select((s) => s.name));
    final async = ref.watch(overviewProvider(_months));
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(overviewProvider(_months));
        try {
          await ref.read(overviewProvider(_months).future);
        } catch (_) {}
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_greeting(), style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w500, height: 1.15)),
                Text(name.isEmpty ? 'Super Admin' : name, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w500, height: 1.15)),
                const SizedBox(height: 4),
                Text('Platform Command Center', style: t.bodySmall?.copyWith(color: cs.onSurface.withValues(alpha: 0.8))),
              ]),
            ),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(gradient: kSaGradient, borderRadius: BorderRadius.circular(16)),
              child: const Icon(Icons.workspace_premium, color: Colors.white, size: 30),
            ),
          ]),
          const SizedBox(height: 14),
          _StatusRow(online: async.hasValue, failed: async.hasError, onTap: () => ref.invalidate(overviewProvider(_months))),
          const SizedBox(height: 12),
          async.when(
            loading: () => const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator())),
            error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load the overview.', onRetry: () => ref.invalidate(overviewProvider(_months))),
            data: (d) => _Body(d: d, months: _months, onMonths: (m) => setState(() => _months = m), onGo: widget.onGo, onOpen: widget.onOpen, onPending: widget.onPending),
          ),
        ],
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  final bool online;
  final bool failed;
  final VoidCallback onTap;
  const _StatusRow({required this.online, required this.failed, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = failed ? const Color(0xFFD64B4B) : const Color(0xFF1E9E6A);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: color.withValues(alpha: dark ? 0.18 : 0.12),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(children: [
            Icon(Icons.circle, size: 11, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(TextSpan(children: [
                const TextSpan(text: 'Platform Status: '),
                TextSpan(text: failed ? 'Unreachable' : (online ? 'Online' : 'Checking...'), style: TextStyle(color: color)),
              ]), style: const TextStyle(fontWeight: FontWeight.w500)),
            ),
            Icon(Icons.arrow_forward, size: 20, color: Theme.of(context).colorScheme.onSurface),
          ]),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  final Map<String, dynamic> d;
  final int months;
  final void Function(int) onMonths;
  final void Function(int) onGo;
  final void Function(SaItem) onOpen;
  final VoidCallback onPending;
  const _Body({required this.d, required this.months, required this.onMonths, required this.onGo, required this.onOpen, required this.onPending});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final schools = Map<String, dynamic>.from(d['schools'] as Map);
    final pending = Map<String, dynamic>.from(d['pending'] as Map);
    final revenue = Map<String, dynamic>.from(d['revenue'] as Map);
    final growth = (d['growth'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.15,
        children: [
          _Stat(icon: Icons.apartment, color: kSaPurple, label: 'Total Schools', value: '${_i(schools['total'])}', onTap: () => onGo(1)),
          _Stat(icon: Icons.check_circle, color: const Color(0xFF1E9E6A), label: 'Active Schools', value: '${_i(schools['active'])}', onTap: () => onGo(1)),
          _Stat(icon: Icons.toll_outlined, color: const Color(0xFFF2A100), label: 'Revenue (This Month)', value: naira(_d(revenue['month'])), onTap: () => onGo(2)),
          _Stat(icon: Icons.warning_amber_rounded, color: const Color(0xFFE5484D), label: 'Pending Actions', value: '${_i(pending['total'])}', onTap: onPending),
        ],
      ),
      const SizedBox(height: 12),
      AppCard(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.stacked_bar_chart, color: cs.primary, size: 20),
              const SizedBox(width: 8),
              const Expanded(child: Text('Registration Growth', style: TextStyle(fontWeight: FontWeight.w500))),
              PopupMenuButton<int>(
                initialValue: months,
                onSelected: onMonths,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 6, child: Text('Last 6 months')),
                  PopupMenuItem(value: 12, child: Text('Last 12 months')),
                ],
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(months == 12 ? 'Last 12 months' : 'Last 6 months', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  Icon(Icons.keyboard_arrow_down, size: 18, color: cs.onSurfaceVariant),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            SizedBox(height: 120, child: CustomPaint(painter: _GrowthPainter(growth, cs.primary, cs.onSurfaceVariant), size: Size.infinite)),
          ]),
        ),
      ),
      const SectionTitle('Quick Actions'),
      Row(children: [
        Expanded(child: _Quick(icon: Icons.add_business_outlined, label: 'Add School', onTap: () => onOpen(saGroups['Schools & Plans']![0]))),
        const SizedBox(width: 8),
        Expanded(child: _Quick(icon: Icons.how_to_reg_outlined, label: 'Pending Signups', onTap: onPending)),
        const SizedBox(width: 8),
        Expanded(child: _Quick(icon: Icons.send_outlined, label: 'Broadcast SMS', onTap: () => onOpen(saGroups['SMS']![2]))),
        const SizedBox(width: 8),
        Expanded(child: _Quick(icon: Icons.settings_outlined, label: 'System Settings', onTap: () => onOpen(saGroups['System Control']![3]))),
      ]),
    ]);
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final VoidCallback onTap;
  const _Stat({required this.icon, required this.color, required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AppCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(width: 10),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, maxLines: 2, style: TextStyle(fontSize: 11.5, height: 1.15, color: cs.onSurface.withValues(alpha: 0.85))),
                const SizedBox(height: 2),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w500))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Quick extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Quick({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => AppCard(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 14, 4, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary, size: 28),
              const SizedBox(height: 8),
              Text(label, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11.5, height: 1.15)),
            ]),
          ),
        ),
      );
}

class _GrowthPainter extends CustomPainter {
  final List<Map<String, dynamic>> data;
  final Color line;
  final Color text;
  _GrowthPainter(this.data, this.line, this.text);

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    const bottom = 18.0;
    final h = size.height - bottom;
    final maxV = math.max(1, data.map((e) => _i(e['count'])).reduce(math.max));
    final n = data.length;
    final pts = <Offset>[
      for (var i = 0; i < n; i++)
        Offset(n > 1 ? 6 + i * (size.width - 12) / (n - 1) : size.width / 2, h - 6 - (h - 14) * _i(data[i]['count']) / maxV),
    ];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      final mx = (a.dx + b.dx) / 2;
      path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    final fill = Path.from(path)..lineTo(pts.last.dx, h)..lineTo(pts.first.dx, h)..close();
    canvas.drawPath(
      fill,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [line.withValues(alpha: 0.28), line.withValues(alpha: 0.02)]).createShader(Rect.fromLTWH(0, 0, size.width, h)),
    );
    canvas.drawPath(path, Paint()..color = line..style = PaintingStyle.stroke..strokeWidth = 2.5..strokeCap = StrokeCap.round);
    final step = n > 7 ? 2 : 1;
    for (var i = 0; i < n; i++) {
      canvas.drawCircle(pts[i], 3.5, Paint()..color = line);
      if (i % step != 0) continue;
      final tp = TextPainter(
        text: TextSpan(text: '${data[i]['label']}', style: TextStyle(fontSize: 10.5, color: text, fontFamily: 'Poppins')),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.drawn(tp, pts[i], size);
    }
  }

  @override
  bool shouldRepaint(covariant _GrowthPainter old) => old.data != data || old.line != line;
}

extension on Canvas {
  void drawn(TextPainter tp, Offset p, Size size) {
    final dx = (p.dx - tp.width / 2).clamp(0.0, size.width - tp.width);
    tp.paint(this, Offset(dx, size.height - tp.height));
  }
}
