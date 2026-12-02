import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'brand.dart';
import 'catalog.dart';
import 'more_screen.dart';
import 'overview_screen.dart';
import 'widgets.dart';

class ShellScreen extends ConsumerStatefulWidget {
  const ShellScreen({super.key});

  @override
  ConsumerState<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends ConsumerState<ShellScreen> {
  int _index = 0;

  void go(int i) => setState(() => _index = i);

  void _openItem(SaItem it) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ComingSoonScreen(title: it.title, subtitle: it.sub, icon: it.icon)),
      );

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
            Text('Notifications', style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            if (n('total') == 0)
              const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Nothing is waiting for you.'))
            else ...[
              if (n('signups') > 0) _row(Icons.person_add_alt_1_outlined, '${n('signups')} school signup(s) waiting for approval'),
              if (n('renewals') > 0) _row(Icons.autorenew, '${n('renewals')} renewal(s) waiting for approval'),
              if (n('sms') > 0) _row(Icons.sms_outlined, '${n('sms')} SMS purchase(s) waiting'),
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
      OverviewScreen(onGo: go, onOpen: _openItem),
      const ComingSoonScreen(tab: true, title: 'Manage Schools', subtitle: 'All registered schools on the platform', icon: Icons.apartment_outlined),
      const ComingSoonScreen(tab: true, title: 'Revenue', subtitle: 'Payments and platform income', icon: Icons.bar_chart_rounded),
      MoreScreen(onOpen: _openItem),
    ];
    return Scaffold(
      appBar: brandBar(
        context,
        back: false,
        bell: IconButton(
          onPressed: () => _showPending(data),
          icon: Badge(isLabelVisible: pending > 0, smallSize: 9, child: const Icon(Icons.notifications_none_rounded, size: 26)),
        ),
      ),
      drawer: _SaDrawer(onTab: go, onOpen: _openItem),
      body: IndexedStack(index: _index, children: pages),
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

class _SaDrawer extends ConsumerWidget {
  final void Function(int) onTab;
  final void Function(SaItem) onOpen;
  const _SaDrawer({required this.onTab, required this.onOpen});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(sessionProvider.select((s) => s.name));
    Widget tab(IconData icon, String label, int i) => ListTile(
          leading: Icon(icon),
          title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          onTap: () {
            Navigator.pop(context);
            onTab(i);
          },
        );
    return Drawer(
      child: SafeArea(
        child: ListView(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Row(children: [
              const LogoMark(height: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Wordmark(size: 20),
                  const SizedBox(height: 4),
                  Text(name.isEmpty ? 'Super Admin' : name, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ]),
              ),
            ]),
          ),
          const Divider(),
          tab(Icons.home_outlined, 'Overview', 0),
          tab(Icons.apartment_outlined, 'Schools', 1),
          tab(Icons.bar_chart_outlined, 'Revenue', 2),
          tab(Icons.grid_view_outlined, 'More', 3),
          for (final g in saGroups.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: Text(g.key.toUpperCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ),
            for (final it in g.value)
              ListTile(
                dense: true,
                leading: Icon(it.icon, size: 22),
                title: Text(it.title),
                onTap: () {
                  Navigator.pop(context);
                  onOpen(it);
                },
              ),
          ],
        ]),
      ),
    );
  }
}
