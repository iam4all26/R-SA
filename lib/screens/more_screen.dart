import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/theme_mode.dart';
import 'widgets.dart';

class _Item {
  final String title;
  final String sub;
  final IconData icon;
  const _Item(this.title, this.sub, this.icon);
}

const _groups = <String, List<_Item>>{
  'Schools': [
    _Item('Create school', 'Add a school manually', Icons.add_business_outlined),
    _Item('Plans', 'Prices and features', Icons.workspace_premium_outlined),
    _Item('Trial codes', 'Generate and track codes', Icons.confirmation_number_outlined),
  ],
  'SMS': [
    _Item('SMS store', 'Bundles and prices', Icons.storefront_outlined),
    _Item('SMS history', 'Everything sent', Icons.history),
    _Item('Broadcast', 'Message all schools', Icons.campaign_outlined),
    _Item('SMS gateway', 'Provider settings', Icons.sms_outlined),
  ],
  'Content': [
    _Item('Academy', 'Training and guides', Icons.school_outlined),
    _Item('Scheme library', 'Global schemes of work', Icons.menu_book_outlined),
    _Item('Menu editor', 'Edit app menus', Icons.menu_open),
    _Item('Gender dictionary', 'Names and gender', Icons.translate),
  ],
  'System': [
    _Item('Global settings', 'Platform-wide options', Icons.settings_outlined),
    _Item('AI settings', 'Assistant and keys', Icons.auto_awesome_outlined),
    _Item('Email (SMTP)', 'Outgoing mail', Icons.email_outlined),
    _Item('Backups', 'Create and restore', Icons.backup_outlined),
    _Item('SQL migration', 'Update school databases', Icons.storage_outlined),
    _Item('Referrals', 'Referral programme', Icons.card_giftcard_outlined),
  ],
};

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    var n = 0;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text('More', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          for (final g in _groups.entries) ...[
            SectionTitle(g.key),
            for (final it in g.value)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Opacity(
                  opacity: 0.6,
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                      leading: AccentIcon(it.icon, color: accentAt(n++), size: 42),
                      title: Text(it.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(it.sub),
                      trailing: const StatusChip('Soon', Color(0xFFE8890C)),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ComingSoonScreen(title: it.title, subtitle: it.sub, icon: it.icon),
                      )),
                    ),
                  ),
                ),
              ),
          ],
          const SectionTitle('Display'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('Light')),
                  ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Dark')),
                  ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.phone_android), label: Text('System')),
                ],
                selected: {mode},
                onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).set(s.first),
              ),
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            icon: const Icon(Icons.logout),
            label: const Text('Sign out'),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Sign out?'),
                  content: const Text('You will need your password to sign in again.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                    FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(96, 44)), onPressed: () => Navigator.pop(c, true), child: const Text('Sign out')),
                  ],
                ),
              );
              if (ok == true) await ref.read(sessionProvider.notifier).logout();
            },
          ),
        ],
      ),
    );
  }
}
