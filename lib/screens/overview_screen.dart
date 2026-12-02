import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

final overviewProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final d = await ref.read(sessionProvider.notifier).call('GET', 'overview');
  return Map<String, dynamic>.from(d as Map);
});

class OverviewScreen extends ConsumerWidget {
  final void Function(int) onGo;
  const OverviewScreen({super.key, required this.onGo});

  String _greeting() {
    final h = DateTime.now().hour;
    return h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(sessionProvider.select((s) => s.name));
    final async = ref.watch(overviewProvider);
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(overviewProvider);
          try {
            await ref.read(overviewProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            Text('${_greeting()}${name.isEmpty ? '' : ', $name'}',
                style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('Here is how Recordly is doing today.', style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
            const SizedBox(height: 16),
            async.when(
              loading: () => const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load the overview.', onRetry: () => ref.invalidate(overviewProvider)),
              data: (d) => _Body(d: d, onGo: onGo),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  final Map<String, dynamic> d;
  final void Function(int) onGo;
  const _Body({required this.d, required this.onGo});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final schools = Map<String, dynamic>.from(d['schools'] as Map);
    final pending = Map<String, dynamic>.from(d['pending'] as Map);
    final revenue = Map<String, dynamic>.from(d['revenue'] as Map);
    final growth = (d['growth'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final recent = (d['recent_schools'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final pendingTotal = _i(pending['total']);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            const Icon(Icons.check_circle, color: Color(0xFF1E9E6A)),
            const SizedBox(width: 10),
            Expanded(child: Text('Platform status', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
            const StatusChip('All systems running', Color(0xFF1E9E6A)),
          ]),
        ),
      ),
      const SizedBox(height: 12),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 2.1,
        children: [
          StatCard(icon: Icons.apartment, label: 'Total schools', value: '${_i(schools['total'])}', color: accentAt(0), onTap: () => onGo(1)),
          StatCard(icon: Icons.verified_outlined, label: 'Active schools', value: '${_i(schools['active'])}', color: accentAt(1), onTap: () => onGo(1)),
          StatCard(icon: Icons.payments_outlined, label: 'Revenue this month', value: naira(_d(revenue['month'])), color: accentAt(2), onTap: () => onGo(2)),
          StatCard(icon: Icons.pending_actions_outlined, label: 'Pending actions', value: '$pendingTotal', color: accentAt(3), onTap: () => onGo(2)),
        ],
      ),
      const SectionTitle('School growth'),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          child: SizedBox(height: 150, child: CustomPaint(painter: _GrowthPainter(growth, cs.primary, cs.onSurfaceVariant, cs.outlineVariant), size: Size.infinite)),
        ),
      ),
      const SectionTitle('Quick actions'),
      Row(children: [
        Expanded(child: _Quick(icon: Icons.apartment_outlined, label: 'Schools', color: accentAt(0), onTap: () => onGo(1))),
        const SizedBox(width: 10),
        Expanded(child: _Quick(icon: Icons.payments_outlined, label: 'Revenue', color: accentAt(2), onTap: () => onGo(2))),
        const SizedBox(width: 10),
        Expanded(child: _Quick(icon: Icons.grid_view_rounded, label: 'More', color: accentAt(4), onTap: () => onGo(3))),
      ]),
      const SectionTitle('Recent schools'),
      if (recent.isEmpty)
        Card(child: Padding(padding: const EdgeInsets.all(16), child: Text('No schools yet.', style: TextStyle(color: cs.onSurfaceVariant))))
      else
        for (var i = 0; i < recent.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                leading: AccentIcon(Icons.school_outlined, color: accentAt(i), size: 42),
                title: Text(recent[i]['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${recent[i]['subdomain']}.recordly.ng', maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: StatusChip(
                  recent[i]['trial'] == true ? 'Trial' : _cap(recent[i]['status'].toString()),
                  recent[i]['status'] == 'active' ? const Color(0xFF1E9E6A) : const Color(0xFFE8890C),
                ),
              ),
            ),
          ),
    ]);
  }

  static String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _Quick extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const _Quick({required this.icon, required this.label, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AccentIcon(icon, color: color),
              const SizedBox(height: 8),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}

class _GrowthPainter extends CustomPainter {
  final List<Map<String, dynamic>> data;
  final Color line;
  final Color text;
  final Color grid;
  _GrowthPainter(this.data, this.line, this.text, this.grid);

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    const bottom = 20.0;
    final h = size.height - bottom;
    final maxV = math.max(1, data.map((e) => _i(e['count'])).reduce(math.max));
    final stepX = data.length > 1 ? size.width / (data.length - 1) : 0.0;
    final gridPaint = Paint()..color = grid..strokeWidth = 1;
    for (var g = 0; g <= 2; g++) {
      final y = h * g / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    final pts = <Offset>[];
    for (var i = 0; i < data.length; i++) {
      final x = data.length > 1 ? i * stepX : size.width / 2;
      final y = h - (h - 8) * _i(data[i]['count']) / maxV;
      pts.add(Offset(x, y));
    }
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    final fill = Path.from(path)..lineTo(pts.last.dx, h)..lineTo(pts.first.dx, h)..close();
    canvas.drawPath(fill, Paint()..color = line.withValues(alpha: 0.12));
    canvas.drawPath(path, Paint()..color = line..style = PaintingStyle.stroke..strokeWidth = 3..strokeJoin = StrokeJoin.round);
    for (var i = 0; i < pts.length; i++) {
      canvas.drawCircle(pts[i], 4, Paint()..color = line);
      final tp = TextPainter(
        text: TextSpan(text: '${data[i]['label']}', style: TextStyle(fontSize: 11, color: text, fontFamily: 'Inter')),
        textDirection: TextDirection.ltr,
      )..layout();
      final dx = (pts[i].dx - tp.width / 2).clamp(0.0, size.width - tp.width);
      tp.paint(canvas, Offset(dx, size.height - tp.height));
    }
  }

  @override
  bool shouldRepaint(covariant _GrowthPainter old) => old.data != data || old.line != line;
}
