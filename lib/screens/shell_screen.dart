import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/data.dart';
import '../core/theme.dart';
import 'catalog.dart';
import 'more_screen.dart';
import 'overview_screen.dart';
import 'pending_screen.dart';
import 'quick_actions.dart';
import 'revenue_screen.dart';
import 'routes.dart';
import 'schools_screen.dart';
import 'widgets.dart';

class ShellScreen extends ConsumerStatefulWidget {
  const ShellScreen({super.key});

  @override
  ConsumerState<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends ConsumerState<ShellScreen> {
  int _index = 0;

  final List<int> _replay = [1, 0, 0, 0]; // bumped each time a tab is opened so its cards animate again

  void go(int i) => setState(() {
        _index = i;
        _replay[i]++;
      });

  // After any page closes, reload the overview so the pending and error-log indicators are current.
  void _openItem(SaItem it) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => screenFor(it)))
      .then((_) => ref.invalidate(overviewProvider));

  void _openPending() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PendingScreen())).then((_) => ref.invalidate(overviewProvider));

  void _showPending(Map<String, dynamic>? d) {
    final p = d == null ? const <String, dynamic>{} : Map<String, dynamic>.from(d['pending'] as Map);
    int n(String k) => (p[k] as num?)?.toInt() ?? 0;
    final el = d != null && d['error_log'] is Map ? Map<String, dynamic>.from(d['error_log'] as Map) : const <String, dynamic>{};
    final errNew = (el['new'] as num?)?.toInt() ?? 0;
    final errFatal = (el['fatal'] as num?)?.toInt() ?? 0;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Notifications', style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w500)),
            const SizedBox(height: 12),
            if (errNew > 0) ...[
              _row(Icons.bug_report_outlined, '$errNew new error(s) in the log${errFatal > 0 ? ' ($errFatal fatal)' : ''}'),
              OutlinedButton(onPressed: () { Navigator.pop(c); _openItem(const SaItem('Error Log', 'Read errors by school, then clear the log', Icons.bug_report_outlined)); }, child: const Text('Open Error Log')),
              const SizedBox(height: 8),
            ],
            if (n('total') == 0 && errNew == 0)
              const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Nothing is waiting for you.'))
            else if (n('total') > 0) ...[
              if (n('signups') > 0) _row(Icons.person_add_alt_1_outlined, '${n('signups')} school signup(s) waiting for approval'),
              if (n('renewals') > 0) _row(Icons.autorenew, '${n('renewals')} renewal(s) waiting for approval'),
              if (n('sms') > 0) _row(Icons.sms_outlined, '${n('sms')} SMS purchase(s) waiting'),
              const SizedBox(height: 10),
              FilledButton(onPressed: () { Navigator.pop(c); _openPending(); }, child: const Text('Review pending items')),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _row(IconData icon, String text) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [AccentIcon(icon, color: kPurpleAccent, size: 38), const SizedBox(width: 12), Expanded(child: Text(text))]),
      );

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(overviewProvider(6)).valueOrNull;
    final pending = (data == null) ? 0 : ((data['pending'] as Map)['total'] as num?)?.toInt() ?? 0;
    final errNew = (data == null || data['error_log'] is! Map) ? 0 : ((data['error_log'] as Map)['new'] as num?)?.toInt() ?? 0;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final pages = <Widget>[
      OverviewScreen(
        onGo: go,
        onOpen: _openItem,
        onPending: _openPending,
        onBell: () => _showPending(data),
        onSearch: () => showToolSearch(context, onOpen: _openItem, onPending: _openPending),
      ),
      SchoolsScreen(
        onAdd: () => _openItem(saGroups['Schools & Plans']![0]),
        onBell: () => _showPending(data),
        onSearch: () => showToolSearch(context, onOpen: _openItem, onPending: _openPending),
        alert: pending > 0 || errNew > 0,
      ),
      const RevenueScreen(),
      MoreScreen(onOpen: _openItem),
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // the home header is dark purple, so its status bar icons are white; other tabs follow the theme
      value: (_index <= 1 || dark) ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent) : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        appBar: _index <= 1
            ? null
            : brandBar(
                context,
                back: false,
                showBrand: false,
                title: const ['', 'Manage Schools', 'Revenue', 'More'][_index],
                bell: IconButton(
                  onPressed: () => _showPending(data),
                  icon: Badge(isLabelVisible: pending > 0 || errNew > 0, smallSize: 9, child: const Icon(Icons.notifications_none_rounded, size: 24)),
                ),
              ),
        body: IndexedStack(index: _index, children: [for (var i = 0; i < pages.length; i++) ReplayScope(token: _replay[i], child: pages[i])]),
        bottomNavigationBar: _NavBar(
          index: _index,
          onGo: go,
          onCenter: () => showQuickActions(context, onOpen: _openItem, onPending: _openPending, pending: pending, errors: errNew),
        ),
      ),
    );
  }
}

/// Floating bottom bar: two tabs, the Quick Actions button in the middle, two tabs.
class _NavBar extends StatelessWidget {
  final int index;
  final void Function(int) onGo;
  final VoidCallback onCenter;
  const _NavBar({required this.index, required this.onGo, required this.onCenter});

  Widget _item(BuildContext context, int i, IconData icon, IconData onIcon, String label) {
    final cs = Theme.of(context).colorScheme;
    final on = index == i;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onGo(i),
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: on ? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7B52EE), Color(0xFF4A25B8)]) : null,
              boxShadow: on ? [BoxShadow(color: kSaPurple.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))] : null,
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(on ? onIcon : icon, size: 21, color: on ? Colors.white : cs.onSurfaceVariant),
              const SizedBox(height: 2),
              // one line, scaled down if a phone is narrow, so a word is never cut in two
              FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, softWrap: false, style: TextStyle(fontSize: 10, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? Colors.white : cs.onSurfaceVariant))),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final bottom = MediaQuery.of(context).padding.bottom;
    const barH = 62.0;
    const btn = 54.0;
    return SizedBox(
      height: barH + 34 + bottom,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: 14,
          right: 14,
          bottom: 10 + bottom,
          height: barH,
          child: Container(
            decoration: BoxDecoration(
              color: dark ? cs.surfaceContainerHigh : Colors.white,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: dark ? cs.outlineVariant.withValues(alpha: 0.4) : const Color(0xFFE9E5FA)),
              boxShadow: [BoxShadow(color: (dark ? Colors.black : kSaPurple).withValues(alpha: dark ? 0.4 : 0.14), blurRadius: 22, offset: const Offset(0, 9))],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(children: [
              _item(context, 0, Icons.home_outlined, Icons.home_rounded, 'Overview'),
              _item(context, 1, Icons.apartment_outlined, Icons.apartment_rounded, 'Schools'),
              const SizedBox(width: 66),
              _item(context, 2, Icons.bar_chart_outlined, Icons.bar_chart_rounded, 'Revenue'),
              _item(context, 3, Icons.grid_view_outlined, Icons.grid_view_rounded, 'More'),
            ]),
          ),
        ),
        Positioned(
          bottom: 10 + bottom + barH - btn * 0.55,
          left: 0,
          right: 0,
          child: Center(
            child: GestureDetector(
              onTap: onCenter,
              child: Container(
                width: btn,
                height: btn,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFD25E), Color(0xFFE79A0B)]),
                  boxShadow: [BoxShadow(color: const Color(0xFFF2A100).withValues(alpha: 0.4), blurRadius: 14, offset: const Offset(0, 5)), BoxShadow(color: kSaPurple.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 8))],
                ),
                child: Container(
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF8A5CF6), Color(0xFF4A25B8)])),
                  child: const Icon(Icons.add_rounded, color: Colors.white, size: 30),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

const Color kPurpleAccent = Color(0xFF5B2BD8);
