import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'catalog.dart';
import 'routes.dart';
import 'widgets.dart';

/// Tools the owner pins to the home page and to the centre Quick Actions button. Saved on the phone.
const String _kShortcutsPref = 'home_shortcuts_v1';
const String kPendingShortcut = 'Pending Signups';
const List<String> kDefaultShortcuts = ['Create School', kPendingShortcut, 'SMS Reseller Store', 'Broadcast System', 'Subscription Plans', 'Trial Codes', 'App Versions', 'Global Settings'];

class ShortcutsNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => ref.read(prefsProvider).getStringList(_kShortcutsPref) ?? kDefaultShortcuts;

  Future<void> set(List<String> v) async {
    state = v;
    await ref.read(prefsProvider).setStringList(_kShortcutsPref, v);
  }
}

final shortcutsProvider = NotifierProvider<ShortcutsNotifier, List<String>>(ShortcutsNotifier.new);

/// Every tool that can be pinned: the Pending Signups page plus all built pages from the catalog.
List<SaItem> pinnableItems() => [
      const SaItem(kPendingShortcut, 'New registrations and renewals', Icons.how_to_reg_outlined),
      for (final g in saGroups.values) ...g.where((e) => builtTitles.contains(e.title)),
    ];

/// Each tool keeps one colour everywhere, picked from its title.
Color toolColor(String title) {
  var h = 0;
  for (final c in title.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  const palette = [Color(0xFF6D4AE6), Color(0xFF2F6FDB), Color(0xFF1E9E6A), Color(0xFFE8890C), Color(0xFFD64B7A), Color(0xFF0E9AA7), Color(0xFFE5484D), Color(0xFF8A4FD6)];
  return palette[h % palette.length];
}

/// Shorter names for the small tiles, so a label never breaks in the middle of a word.
const Map<String, String> _short = {
  'Subscription Plans': 'Plans',
  'SMS Reseller Store': 'SMS Store',
  'Broadcast System': 'Broadcast',
  'Recordly Academy': 'Academy',
  'Global Menu Editor': 'Menu Editor',
  'Global Scheme Library': 'Schemes',
  'School Health Scan': 'Health Scan',
  'Passport Migration': 'Passports',
  'Global Registry Backfill': 'Registry',
  'Smart Schema Sync': 'Schema Sync',
  'Referral Management': 'Referrals',
  'SMTP Configuration': 'SMTP',
  'AI Configuration': 'AI Setup',
  'Gender Dictionary': 'Genders',
  'Pending Signups': 'Signups',
  'Message Schools': 'Messages',
  'Global Settings': 'Settings',
  'System Backups': 'Backups',
  'Create School': 'New School',
};
String shortTitle(String t) => _short[t] ?? t;

/// One tool as a small card: glossy icon above a two-line label, with an optional count badge.
class ToolTile extends StatelessWidget {
  final SaItem item;
  final VoidCallback onTap;
  final int badge;
  final bool plain;
  const ToolTile({super.key, required this.item, required this.onTap, this.badge = 0, this.plain = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: dark ? cs.surfaceContainerHigh : Colors.white,
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      shadowColor: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: dark ? cs.outlineVariant.withValues(alpha: 0.4) : const Color(0xFFE9E5FA)),
            boxShadow: dark ? null : [BoxShadow(color: kSaPurple.withValues(alpha: 0.07), blurRadius: 12, offset: const Offset(0, 5))],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(3, 10, 3, 8),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Badge(
                isLabelVisible: badge > 0,
                label: Text('$badge'),
                child: Tile3D(item.icon, color: toolColor(item.title), size: 40),
              ),
              const SizedBox(height: 7),
              Text(shortTitle(item.title), textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 10.5, height: 1.15)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The pinned tools as a 5-column grid (used by the home page and the Quick Actions sheet).
class ToolGrid extends StatelessWidget {
  final List<SaItem> items;
  final void Function(SaItem) onTap;
  final int Function(SaItem) badge;
  final Widget? last;
  const ToolGrid({super.key, required this.items, required this.onTap, required this.badge, this.last});

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 4,
      padding: EdgeInsets.zero, // a GridView otherwise adds the phone's status-bar height above itself
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 0.92,
      children: [
        for (final it in items) ToolTile(item: it, badge: badge(it), onTap: () => onTap(it)),
        if (last != null) last!,
      ],
    );
  }
}

List<SaItem> pinnedItems(List<String> chosen) {
  final byTitle = {for (final e in pinnableItems()) e.title: e};
  return [for (final t in chosen) if (byTitle[t] != null) byTitle[t]!];
}

/// Switch tools on/off for the home page and the Quick Actions button.
Future<void> showCustomizeShortcuts(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => Consumer(builder: (c, ref, _) {
      final chosen = ref.watch(shortcutsProvider);
      final all = pinnableItems();
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.8),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Row(children: [
                const Expanded(child: Text('Quick actions', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500))),
                TextButton(onPressed: () => ref.read(shortcutsProvider.notifier).set(kDefaultShortcuts), child: const Text('Reset')),
              ]),
            ),
            Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 6), child: Text('Switch on the tools you open most. ${chosen.length} pinned.', style: TextStyle(fontSize: 12, color: Theme.of(c).colorScheme.onSurfaceVariant))),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final it in all)
                  SwitchListTile(
                    secondary: Tile3D(it.icon, color: toolColor(it.title), size: 34),
                    title: Text(it.title, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13.5)),
                    value: chosen.contains(it.title),
                    onChanged: (on) {
                      final next = [...chosen]..remove(it.title);
                      if (on) next.add(it.title);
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

/// The centre "+" button: your pinned tools in one sheet.
Future<void> showQuickActions(
  BuildContext context, {
  required void Function(SaItem) onOpen,
  required VoidCallback onPending,
  required int pending,
  required int errors,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark ? null : const Color(0xFFF7F5FF),
    builder: (c) => Consumer(builder: (c, ref, _) {
      final items = pinnedItems(ref.watch(shortcutsProvider));
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.75),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Icon(Icons.bolt_rounded, color: Color(0xFFF2A100)),
                const SizedBox(width: 6),
                const Expanded(child: Text('Quick Actions', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
                TextButton.icon(onPressed: () { Navigator.pop(c); showCustomizeShortcuts(context); }, icon: const Icon(Icons.tune, size: 17), label: const Text('Customize')),
              ]),
              const SizedBox(height: 8),
              if (items.isEmpty)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No quick actions yet. Tap Customize to pin your tools.')))
              else
                ToolGrid(
                  items: items,
                  badge: (it) => it.title == kPendingShortcut ? pending : (it.title == 'Error Log' ? errors : 0),
                  onTap: (it) {
                    Navigator.pop(c);
                    it.title == kPendingShortcut ? onPending() : onOpen(it);
                  },
                ),
            ]),
          ),
        ),
      );
    }),
  );
}

/// Find any built tool by name.
Future<void> showToolSearch(BuildContext context, {required void Function(SaItem) onOpen, required VoidCallback onPending}) {
  final query = ValueNotifier<String>('');
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.75),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                autofocus: true,
                onChanged: (v) => query.value = v.trim().toLowerCase(),
                decoration: const InputDecoration(hintText: 'Find a tool', prefixIcon: Icon(Icons.search), isDense: true),
              ),
            ),
            Flexible(
              child: ValueListenableBuilder<String>(
                valueListenable: query,
                builder: (c, q, _) {
                  final all = pinnableItems();
                  final list = q.isEmpty ? all : all.where((e) => e.title.toLowerCase().contains(q) || e.sub.toLowerCase().contains(q)).toList();
                  if (list.isEmpty) return const Padding(padding: EdgeInsets.all(28), child: Text('No tool matches that.'));
                  return ListView(shrinkWrap: true, children: [
                    for (final it in list)
                      ListTile(
                        dense: true,
                        leading: Tile3D(it.icon, color: toolColor(it.title), size: 34),
                        title: Text(it.title, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13.5)),
                        subtitle: Text(it.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5)),
                        onTap: () {
                          Navigator.pop(c);
                          it.title == kPendingShortcut ? onPending() : onOpen(it);
                        },
                      ),
                  ]);
                },
              ),
            ),
          ]),
        ),
      ),
    ),
  );
}
