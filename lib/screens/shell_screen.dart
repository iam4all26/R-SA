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
  DateTime? _lastBack;

  // Back never leaves the app from another tab: it goes to Home first. On Home, press back twice to exit.
  void _onBack() {
    if (_index != 0) {
      go(0);
      return;
    }
    final now = DateTime.now();
    if (_lastBack != null && now.difference(_lastBack!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastBack = now;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Press back again to exit'), duration: Duration(seconds: 2)));
  }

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
      RevenueScreen(onBell: () => _showPending(data), alert: pending > 0 || errNew > 0),
      MoreScreen(onOpen: _openItem, onBell: () => _showPending(data), alert: pending > 0 || errNew > 0),
    ];
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
      // the home header is dark purple, so its status bar icons are white; other tabs follow the theme
      // every tab now has a dark purple header, so the status bar icons are white
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: IndexedStack(index: _index, children: [for (var i = 0; i < pages.length; i++) ReplayScope(token: _replay[i], child: pages[i])]),
        bottomNavigationBar: _NavBar(
          index: _index,
          onGo: go,
          onCenter: () => showQuickActions(context, onOpen: _openItem, onPending: _openPending, pending: pending, errors: errNew),
        ),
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
              Icon(on ? onIcon : icon, size: 21, color: on ? Colors.white : cs.primary),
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
    const btn = 46.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(14, 0, 14, 10 + bottom),
      child: Container(
        height: barH,
        padding: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: dark ? cs.surfaceContainerHigh : Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: dark ? cs.outlineVariant.withValues(alpha: 0.4) : const Color(0xFFE9E5FA)),
          boxShadow: [BoxShadow(color: (dark ? Colors.black : kSaPurple).withValues(alpha: dark ? 0.4 : 0.14), blurRadius: 22, offset: const Offset(0, 9))],
        ),
        child: Row(children: [
          _item(context, 0, Icons.home_outlined, Icons.home_rounded, 'Overview'),
          _item(context, 1, Icons.apartment_outlined, Icons.apartment_rounded, 'Schools'),
          // the Quick Actions button sits inside the bar, in the middle slot
          Expanded(
            child: Center(
              child: GestureDetector(
                onTap: onCenter,
                child: Container(
                  width: btn,
                  height: btn,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFFD25E), Color(0xFFE79A0B)]),
                    boxShadow: [BoxShadow(color: kSaPurple.withValues(alpha: 0.28), blurRadius: 10, offset: const Offset(0, 4))],
                  ),
                  child: Container(
                    decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF8A5CF6), Color(0xFF4A25B8)])),
                    child: const Icon(Icons.add_rounded, color: Colors.white, size: 26),
                  ),
                ),
              ),
            ),
          ),
          _item(context, 2, Icons.bar_chart_outlined, Icons.bar_chart_rounded, 'Revenue'),
          _item(context, 3, Icons.grid_view_outlined, Icons.grid_view_rounded, 'More'),
        ]),
      ),
    );
  }
}

const Color kPurpleAccent = Color(0xFF5B2BD8);
