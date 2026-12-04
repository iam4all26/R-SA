import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/data.dart';
import 'catalog.dart';
import 'more_screen.dart';
import 'overview_screen.dart';
import 'pending_screen.dart';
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

  void _openItem(SaItem it) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => screenFor(it)),
      );

  void _openPending() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PendingScreen()));

  void _showPending(Map<String, dynamic>? d) {
    final p = d == null ? const <String, dynamic>{} : Map<String, dynamic>.from(d['pending'] as Map);
    int n(String k) => (p[k] as num?)?.toInt() ?? 0;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Notifications', style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w500)),
            const SizedBox(height: 12),
            if (n('total') == 0)
              const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Nothing is waiting for you.'))
            else ...[
              if (n('signups') > 0) _row(Icons.person_add_alt_1_outlined, '${n('signups')} school signup(s) waiting for approval'),
              if (n('renewals') > 0) _row(Icons.autorenew, '${n('renewals')} renewal(s) waiting for approval'),
              if (n('sms') > 0) _row(Icons.sms_outlined, '${n('sms')} SMS purchase(s) waiting'),
              if (n('signups') + n('renewals') > 0) ...[
                const SizedBox(height: 10),
                FilledButton(onPressed: () { Navigator.pop(c); _openPending(); }, child: const Text('Review pending signups')),
              ],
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
    final pages = <Widget>[
      OverviewScreen(onGo: go, onOpen: _openItem, onPending: _openPending),
      SchoolsScreen(onAdd: () => _openItem(saGroups['Schools & Plans']![0])),
      const RevenueScreen(),
      MoreScreen(onOpen: _openItem),
    ];
    return Scaffold(
      appBar: brandBar(
        context,
        back: false,
        showBrand: _index == 0,
        title: const ['', 'Manage Schools', 'Revenue', 'More'][_index],
        bell: IconButton(
          onPressed: () => _showPending(data),
          icon: Badge(isLabelVisible: pending > 0, smallSize: 9, child: const Icon(Icons.notifications_none_rounded, size: 26)),
        ),
      ),
      body: IndexedStack(index: _index, children: [for (var i = 0; i < pages.length; i++) ReplayScope(token: _replay[i], child: pages[i])]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: go,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Overview'),
          NavigationDestination(icon: Icon(Icons.apartment_outlined), selectedIcon: Icon(Icons.apartment), label: 'Schools'),
          NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart_rounded), label: 'Revenue'),
          NavigationDestination(icon: Icon(Icons.grid_view_outlined), selectedIcon: Icon(Icons.grid_view_rounded), label: 'More'),
        ],
      ),
    );
  }
}

const Color kPurpleAccent = Color(0xFF5B2BD8);
