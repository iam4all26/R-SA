import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'catalog.dart';
import 'quick_actions.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

const Color _gold = Color(0xFFF2B01E);
const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _mons = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

Color _cardColor(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? Theme.of(c).colorScheme.surfaceContainerHigh : Colors.white;

BoxDecoration _cardDeco(BuildContext c, {double radius = 20}) {
  final dark = Theme.of(c).brightness == Brightness.dark;
  return BoxDecoration(
    color: _cardColor(c),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: dark ? Theme.of(c).colorScheme.outlineVariant.withValues(alpha: 0.4) : const Color(0xFFE9E5FA)),
    boxShadow: dark ? null : [BoxShadow(color: kSaPurple.withValues(alpha: 0.08), blurRadius: 18, offset: const Offset(0, 8))],
  );
}

class OverviewScreen extends ConsumerStatefulWidget {
  final void Function(int) onGo;
  final void Function(SaItem) onOpen;
  final VoidCallback onPending;
  final VoidCallback onBell;
  final VoidCallback onSearch;
  const OverviewScreen({super.key, required this.onGo, required this.onOpen, required this.onPending, required this.onBell, required this.onSearch});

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
    final d = async.valueOrNull;
    final pending = d == null ? 0 : _i((d['pending'] as Map)['total']);
    final errNew = (d == null || d['error_log'] is! Map) ? 0 : _i((d['error_log'] as Map)['new']);

    return RefreshIndicator(
      edgeOffset: MediaQuery.of(context).padding.top + 40,
      onRefresh: () async {
        ref.invalidate(overviewProvider(_months));
        try {
          await ref.read(overviewProvider(_months).future);
        } catch (_) {}
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          _Header(
            greeting: _greeting(),
            name: name.isEmpty ? 'Super Admin' : name,
            alert: pending > 0 || errNew > 0,
            onBell: widget.onBell,
            onSearch: widget.onSearch,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _StatusCard(online: async.hasValue, failed: async.hasError, onTap: () => ref.invalidate(overviewProvider(_months))),
              const SizedBox(height: 12),
              async.when(
                loading: () => const Padding(padding: EdgeInsets.only(top: 70), child: Center(child: CircularProgressIndicator())),
                error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load the overview.', onRetry: () => ref.invalidate(overviewProvider(_months))),
                data: (d) => _Body(d: d, months: _months, onMonths: (m) => setState(() => _months = m), onGo: widget.onGo, onOpen: widget.onOpen, onPending: widget.onPending),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------- header

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) {
    final p = Path()..lineTo(0, s.height - 26);
    p.quadraticBezierTo(s.width * 0.22, s.height + 6, s.width * 0.5, s.height - 14);
    p.quadraticBezierTo(s.width * 0.8, s.height - 34, s.width, s.height - 6);
    p.lineTo(s.width, 0);
    p.close();
    return p;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> old) => false;
}

class _Header extends StatelessWidget {
  final String greeting;
  final String name;
  final bool alert;
  final VoidCallback onBell;
  final VoidCallback onSearch;
  const _Header({required this.greeting, required this.name, required this.alert, required this.onBell, required this.onSearch});

  Widget _round(IconData icon, VoidCallback onTap, {bool dot = false}) => InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.13), border: Border.all(color: Colors.white.withValues(alpha: 0.22))),
          child: Stack(alignment: Alignment.center, children: [
            Icon(icon, color: Colors.white, size: 21),
            if (dot) Positioned(top: 8, right: 9, child: Container(width: 9, height: 9, decoration: BoxDecoration(color: const Color(0xFFFF4D5A), shape: BoxShape.circle, border: Border.all(color: const Color(0xFF3B1C98), width: 1.5)))),
          ]),
        ),
      );

  String get _initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'SA';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        padding: EdgeInsets.fromLTRB(16, top + 12, 16, 46),
        decoration: const BoxDecoration(
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A0E78), Color(0xFF4A25B8), Color(0xFF6A3FE0)]),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const LogoMark(height: 30, ink: Colors.white, gap: Color(0xFF3A1C9A)),
            const SizedBox(width: 8),
            const Text('Recordly', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: Colors.white.withValues(alpha: 0.12),
                  border: Border.all(color: _gold.withValues(alpha: 0.9), width: 1.2),
                ),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.workspace_premium, color: _gold, size: 14),
                  SizedBox(width: 4),
                  Flexible(child: Text('Super Admin', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600))),
                ]),
              ),
            ),
            const Spacer(),
            _round(Icons.search_rounded, onSearch),
            const SizedBox(width: 8),
            _round(Icons.notifications_none_rounded, onBell, dot: alert),
            const SizedBox(width: 8),
            Container(
              width: 40,
              height: 40,
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFFFD25E), Color(0xFFE79A0B)])),
              child: Container(
                decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF3B1C98)),
                alignment: Alignment.center,
                child: Text(_initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          SizedBox(
            height: 118,
            child: Stack(children: [
              Positioned(
                right: -14,
                top: -2,
                bottom: -2,
                child: Image.asset('assets/images/hero_3d.png', fit: BoxFit.contain, filterQuality: FilterQuality.medium),
              ),
              Positioned.fill(
                right: 168,
                child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Container(width: 4, height: 68, decoration: BoxDecoration(color: _gold, borderRadius: BorderRadius.circular(4))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(greeting, style: const TextStyle(color: Colors.white, fontSize: 18, height: 1.15)),
                      const SizedBox(height: 1),
                      FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(name, style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w700, height: 1.15))),
                      const SizedBox(height: 3),
                      Text('Platform Command Center', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withValues(alpha: 0.82), fontSize: 11.5)),
                    ]),
                  ),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------- status

class _StatusCard extends StatelessWidget {
  final bool online;
  final bool failed;
  final VoidCallback onTap;
  const _StatusCard({required this.online, required this.failed, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = failed ? const Color(0xFFD64B4B) : const Color(0xFF1E9E6A);
    final n = DateTime.now();
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: _cardDeco(context, radius: 18),
        child: Row(children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle, boxShadow: [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 6)])),
          const SizedBox(width: 8),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'Platform Status: '),
                TextSpan(text: failed ? 'Unreachable' : (online ? 'Online' : 'Checking...'), style: TextStyle(color: color, fontWeight: FontWeight.w700)),
              ]),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500),
            ),
          ),
          Container(width: 1, height: 22, color: cs.outlineVariant),
          const SizedBox(width: 10),
          Icon(Icons.calendar_month_outlined, size: 18, color: cs.primary),
          const SizedBox(width: 6),
          Text('${_days[n.weekday - 1]}, ${_mons[n.month - 1]} ${n.day}, ${n.year}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------- body

class _Body extends ConsumerWidget {
  final Map<String, dynamic> d;
  final int months;
  final void Function(int) onMonths;
  final void Function(int) onGo;
  final void Function(SaItem) onOpen;
  final VoidCallback onPending;
  const _Body({required this.d, required this.months, required this.onMonths, required this.onGo, required this.onOpen, required this.onPending});

  Widget _banner(BuildContext context, {required IconData icon, required Color color, required String title, required String sub, required VoidCallback onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(colors: [color.withValues(alpha: 0.16), color.withValues(alpha: 0.07)]),
            border: Border.all(color: color.withValues(alpha: 0.55)),
          ),
          child: Row(children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(width: 11),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.25)),
                Text(sub, style: TextStyle(fontSize: 11.5, height: 1.25, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final schools = Map<String, dynamic>.from(d['schools'] as Map);
    final pending = Map<String, dynamic>.from(d['pending'] as Map);
    final revenue = Map<String, dynamic>.from(d['revenue'] as Map);
    final growth = (d['growth'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final smsAlert = d['sms_alert'] is Map ? Map<String, dynamic>.from(d['sms_alert'] as Map) : const <String, dynamic>{};
    final errLog = d['error_log'] is Map ? Map<String, dynamic>.from(d['error_log'] as Map) : const <String, dynamic>{};
    final errNew = _i(errLog['new']);
    final errFatal = _i(errLog['fatal']);
    final total = _i(schools['total']);
    final active = _i(schools['active']);
    final newThisMonth = growth.isEmpty ? 0 : _i(growth.last['count']);
    final pct = total > 0 ? (active * 100 / total).round() : 0;
    final pendingN = _i(pending['total']);
    final chosen = ref.watch(shortcutsProvider);
    final items = pinnedItems(chosen);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (errNew > 0)
        _banner(context,
            icon: Icons.bug_report_outlined,
            color: kSaPurple2,
            title: '$errNew new error(s) in the log${errFatal > 0 ? ' ($errFatal fatal)' : ''}.',
            sub: 'Tap to read them.',
            onTap: () => onOpen(const SaItem('Error Log', 'Read errors by school, then clear the log', Icons.bug_report_outlined))),
      if (smsAlert['low'] == true)
        _banner(context,
            icon: Icons.warning_amber_rounded,
            color: const Color(0xFFE5484D),
            title: 'SMS wallet is low: ${naira(_d(smsAlert['balance']))} left (limit ${naira(_d(smsAlert['limit']))}).',
            sub: 'Tap to open the SMS store.',
            onTap: () => onOpen(const SaItem('SMS Reseller Store', 'SMS wallet and sales', Icons.sms_outlined))),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 1.95,
        children: [
          _Stat(icon: Icons.apartment_rounded, color: kSaPurple, label: 'Total Schools', value: '$total', chip: newThisMonth > 0 ? '+$newThisMonth new' : null, onTap: () => onGo(1)),
          _Stat(icon: Icons.verified_user_rounded, color: const Color(0xFF1E9E6A), label: 'Active Schools', value: '$active', chip: total > 0 ? '$pct% active' : null, onTap: () => onGo(1)),
          _Stat(icon: Icons.account_balance_wallet_rounded, color: const Color(0xFFF2A100), label: 'Revenue (This Month)', value: naira(_d(revenue['month'])), onTap: () => onGo(2)),
          _Stat(icon: Icons.notifications_active_rounded, color: const Color(0xFFE5484D), label: 'Pending Actions', value: '$pendingN', chip: pendingN > 0 ? 'Review' : 'All clear', chipGood: pendingN == 0, onTap: onPending),
        ],
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        decoration: _cardDeco(context),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Tile3D(Icons.stacked_bar_chart_rounded, color: kSaPurple, size: 28),
            const SizedBox(width: 9),
            const Expanded(child: Text('Registration Growth', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
            PopupMenuButton<int>(
              initialValue: months,
              onSelected: onMonths,
              itemBuilder: (_) => const [PopupMenuItem(value: 6, child: Text('Last 6 months')), PopupMenuItem(value: 12, child: Text('Last 12 months'))],
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), border: Border.all(color: cs.outlineVariant)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(months == 12 ? 'Last 12 months' : 'Last 6 months', style: const TextStyle(fontSize: 11)),
                  const Icon(Icons.keyboard_arrow_down, size: 16),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          SizedBox(height: 150, child: CustomPaint(painter: _GrowthPainter(growth, kSaPurple, cs.onSurfaceVariant, cs.outlineVariant, _cardColor(context)), size: Size.infinite)),
        ]),
      ),
      const SizedBox(height: 18),
      Row(children: [
        const Icon(Icons.bolt_rounded, color: _gold, size: 24),
        const SizedBox(width: 4),
        const Expanded(child: Text('Quick Actions', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700))),
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => showCustomizeShortcuts(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Row(children: [
              Icon(Icons.tune_rounded, size: 17, color: cs.primary),
              const SizedBox(width: 4),
              Text('Customize', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: cs.primary)),
            ]),
          ),
        ),
      ]),
      const SizedBox(height: 10),
      if (items.isEmpty)
        Container(padding: const EdgeInsets.all(18), decoration: _cardDeco(context), child: Center(child: Text('No quick actions yet. Tap Customize to pin your tools.', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5))))
      else
        ToolGrid(
          items: items,
          badge: (it) => it.title == kPendingShortcut ? pendingN : (it.title == 'Error Log' ? errNew : 0),
          onTap: (it) => it.title == kPendingShortcut ? onPending() : onOpen(it),
          last: ToolTile(item: const SaItem('More Tools', '', Icons.apps_rounded), onTap: () => onGo(3)),
        ),
    ]);
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String? chip;
  final bool chipGood;
  final VoidCallback onTap;
  const _Stat({required this.icon, required this.color, required this.label, required this.value, required this.onTap, this.chip, this.chipGood = true});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final chipColor = chipGood ? const Color(0xFF1E9E6A) : const Color(0xFFE5484D);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(11, 10, 10, 10),
        decoration: _cardDeco(context),
        child: Row(children: [
          Tile3D(icon, color: color, size: 46),
          const SizedBox(width: 10),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.15))),
              Text(label, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, height: 1.2, color: cs.onSurfaceVariant)),
              if (chip != null) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: chipColor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                  child: Text(chip!, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: chipColor)),
                ),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------------------------- chart

class _GrowthPainter extends CustomPainter {
  final List<Map<String, dynamic>> data;
  final Color line;
  final Color text;
  final Color grid;
  final Color bg;
  _GrowthPainter(this.data, this.line, this.text, this.grid, this.bg);

  void _label(Canvas canvas, String s, Offset at, {bool right = false, bool center = false, TextStyle? style}) {
    final tp = TextPainter(text: TextSpan(text: s, style: style ?? TextStyle(fontSize: 10, color: text, fontFamily: 'Poppins')), textDirection: TextDirection.ltr)..layout();
    canvas.save();
    canvas.translate(right ? at.dx - tp.width : (center ? at.dx - tp.width / 2 : at.dx), at.dy - tp.height / 2);
    tp.paint(canvas, Offset.zero);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    const left = 30.0, bottom = 20.0, top = 32.0;
    final h = size.height - bottom - top;
    final w = size.width - left - 8;
    final maxRaw = data.map((e) => _i(e['count'])).reduce(math.max);
    final step = maxRaw <= 4 ? 1 : (maxRaw <= 20 ? 5 : (maxRaw <= 100 ? 25 : 50));
    final maxV = math.max(step * 2, ((maxRaw + step - 1) ~/ step) * step);
    final gridPaint = Paint()..color = grid.withValues(alpha: 0.5)..strokeWidth = 1;
    final ticks = (maxV / step).round();
    for (var t = 0; t <= ticks; t++) {
      final y = top + h - h * (t * step) / maxV;
      canvas.drawLine(Offset(left, y), Offset(size.width, y), gridPaint);
      _label(canvas, '${t * step}', Offset(left - 6, y), right: true);
    }
    final n = data.length;
    final pts = <Offset>[
      for (var i = 0; i < n; i++) Offset(n > 1 ? left + 8 + i * (w - 16) / (n - 1) : left + w / 2, top + h - h * _i(data[i]['count']) / maxV),
    ];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      final mx = (a.dx + b.dx) / 2;
      path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    final fill = Path.from(path)..lineTo(pts.last.dx, top + h)..lineTo(pts.first.dx, top + h)..close();
    canvas.drawPath(
      fill,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [line.withValues(alpha: 0.30), line.withValues(alpha: 0.02)]).createShader(Rect.fromLTWH(0, top, size.width, h)),
    );
    canvas.drawPath(path, Paint()..color = line..style = PaintingStyle.stroke..strokeWidth = 2.6..strokeCap = StrokeCap.round);
    var peak = 0;
    for (var i = 0; i < n; i++) {
      if (_i(data[i]['count']) > _i(data[peak]['count'])) peak = i;
    }
    for (var i = 0; i < n; i++) {
      canvas.drawCircle(pts[i], 4.2, Paint()..color = bg);
      canvas.drawCircle(pts[i], 4.2, Paint()..color = line..style = PaintingStyle.stroke..strokeWidth = 2);
    }
    // value bubble on the highest month
    if (_i(data[peak]['count']) > 0) {
      final label = '${_i(data[peak]['count'])}';
      final tp = TextPainter(text: TextSpan(text: label, style: const TextStyle(fontSize: 10.5, color: Colors.white, fontWeight: FontWeight.w700, fontFamily: 'Poppins')), textDirection: TextDirection.ltr)..layout();
      final bw = tp.width + 16, bh = 20.0;
      final cx = pts[peak].dx.clamp(left + bw / 2, size.width - bw / 2);
      final rect = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx, pts[peak].dy - 18), width: bw, height: bh), const Radius.circular(8));
      canvas.drawRRect(rect, Paint()..color = const Color(0xFF3B1C98));
      tp.paint(canvas, Offset(cx - tp.width / 2, pts[peak].dy - 18 - tp.height / 2));
    }
    final every = n > 7 ? 2 : 1;
    for (var i = 0; i < n; i++) {
      if (i % every != 0) continue;
      _label(canvas, '${data[i]['label']}', Offset(pts[i].dx.clamp(left + 8, size.width - 12), size.height - 8), center: true);
    }
  }

  @override
  bool shouldRepaint(covariant _GrowthPainter old) => old.data != data || old.line != line || old.bg != bg;
}
