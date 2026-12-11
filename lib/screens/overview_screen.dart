import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'catalog.dart';
import 'routes.dart';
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

    final smsAlert = d['sms_alert'] is Map ? Map<String, dynamic>.from(d['sms_alert'] as Map) : const <String, dynamic>{};
    final errLog = d['error_log'] is Map ? Map<String, dynamic>.from(d['error_log'] as Map) : const <String, dynamic>{};
    final errNew = _i(errLog['new']);
    final errFatal = _i(errLog['fatal']);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (errNew > 0)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onOpen(const SaItem('Error Log', 'Read errors by school, then clear the log', Icons.bug_report_outlined)),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: kSaPurple.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14), border: Border.all(color: kSaPurple)),
              child: Row(children: [
                const Icon(Icons.bug_report_outlined, color: kSaPurple),
                const SizedBox(width: 10),
                Expanded(child: Text('$errNew new error(s) in the log${errFatal > 0 ? ' ($errFatal fatal)' : ''}. Tap to read them.', style: const TextStyle(fontSize: 13))),
                const Icon(Icons.chevron_right),
              ]),
            ),
          ),
        ),
      if (smsAlert['low'] == true)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => onOpen(const SaItem('SMS Reseller Store', 'SMS wallet and sales', Icons.sms_outlined)),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFE5484D).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE5484D))),
              child: Row(children: [
                const Icon(Icons.warning_amber_rounded, color: Color(0xFFE5484D)),
                const SizedBox(width: 10),
                Expanded(child: Text('SMS wallet is low: ${naira(_d(smsAlert['balance']))} left (limit ${naira(_d(smsAlert['limit']))}). Tap to open the SMS store.', style: const TextStyle(fontSize: 13))),
                const Icon(Icons.chevron_right),
              ]),
            ),
          ),
        ),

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
      _Shortcuts(onOpen: onOpen, onPending: onPending, pending: _i(pending['total']), errors: errNew),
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


/// Tools the owner can pin to the home page so they are one tap away. Saved on the phone.
const String _kShortcutsPref = 'home_shortcuts_v1';
const String _kPendingShortcut = 'Pending Signups';
const List<String> _kDefaultShortcuts = ['Create School', _kPendingShortcut, 'SMS Reseller Store', 'Broadcast System', 'Subscription Plans', 'Trial Codes', 'App Versions', 'Global Settings'];

class ShortcutsNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => ref.read(prefsProvider).getStringList(_kShortcutsPref) ?? _kDefaultShortcuts;

  Future<void> set(List<String> v) async {
    state = v;
    await ref.read(prefsProvider).setStringList(_kShortcutsPref, v);
  }
}

final shortcutsProvider = NotifierProvider<ShortcutsNotifier, List<String>>(ShortcutsNotifier.new);

/// Every tool that can be pinned: the Pending Signups page plus all built pages from the catalog.
List<SaItem> _pinnable() => [
      const SaItem(_kPendingShortcut, 'New registrations and renewals', Icons.how_to_reg_outlined),
      for (final g in saGroups.values) ...g,
    ];

class _Shortcuts extends ConsumerWidget {
  final void Function(SaItem) onOpen;
  final VoidCallback onPending;
  final int pending;
  final int errors;
  const _Shortcuts({required this.onOpen, required this.onPending, required this.pending, this.errors = 0});

  Future<void> _customize(BuildContext context, WidgetRef ref) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => Consumer(builder: (c, ref, _) {
        final chosen = ref.watch(shortcutsProvider);
        final all = _pinnable().where((e) => e.title == _kPendingShortcut || builtTitles.contains(e.title)).toList();
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.8),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Row(children: [
                  const Expanded(child: Text('Home shortcuts', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500))),
                  TextButton(onPressed: () => ref.read(shortcutsProvider.notifier).set(_kDefaultShortcuts), child: const Text('Reset')),
                ]),
              ),
              Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 6), child: Text('Switch on the tools you open most. ${chosen.length} pinned.', style: TextStyle(fontSize: 13, color: Theme.of(c).colorScheme.onSurfaceVariant))),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final it in all)
                    SwitchListTile(
                      secondary: Icon(it.icon, color: Theme.of(c).colorScheme.primary),
                      title: Text(it.title, style: const TextStyle(fontWeight: FontWeight.w500)),
                      value: chosen.contains(it.title),
                      onChanged: (on) {
                        final next = [...chosen]..remove(it.title);
                        if (on) next.add(it.title);
                        // keep the catalog order so the grid stays tidy
                        final order = all.map((e) => e.title).toList();
                        next.sort((a, b) => order.indexOf(a).compareTo(order.indexOf(b)));
                        ref.read(shortcutsProvider.notifier).set(next);
                      },
                    ),
                ]),
              ),
            ]),
          ),
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final chosen = ref.watch(shortcutsProvider);
    final byTitle = {for (final e in _pinnable()) e.title: e};
    final items = [for (final t in chosen) if (byTitle[t] != null) byTitle[t]!];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 0, 6),
        child: Row(children: [
          Expanded(child: Text('Shortcuts', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500))),
          TextButton.icon(onPressed: () => _customize(context, ref), icon: const Icon(Icons.tune, size: 18), label: const Text('Customize')),
        ]),
      ),
      if (items.isEmpty)
        AppCard(child: Padding(padding: const EdgeInsets.all(18), child: Center(child: Text('No shortcuts yet. Tap Customize to pin your tools.', style: TextStyle(color: cs.onSurfaceVariant)))))
      else
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.82,
          children: [
            for (final it in items)
              AppCard(
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => it.title == _kPendingShortcut ? onPending() : onOpen(it),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Badge(isLabelVisible: (it.title == _kPendingShortcut && pending > 0) || (it.title == 'Error Log' && errors > 0), label: Text(it.title == 'Error Log' ? '$errors' : '$pending'), child: Icon(it.icon, color: cs.primary, size: 28)),
                      const SizedBox(height: 8),
                      Text(it.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11, height: 1.15)),
                    ]),
                  ),
                ),
              ),
          ],
        ),
    ]);
  }
}
