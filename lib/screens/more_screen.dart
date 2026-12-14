import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../core/theme_mode.dart';
import 'catalog.dart';
import 'page_hero.dart';
import 'quick_actions.dart' show toolColor;
import 'routes.dart';
import 'widgets.dart';

class MoreScreen extends ConsumerWidget {
  final void Function(SaItem) onOpen;
  final VoidCallback? onBell;
  final bool alert;
  const MoreScreen({super.key, required this.onOpen, this.onBell, this.alert = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 0, 0, 24),
      children: [
        HeroHeader(
          image: 'assets/images/hero_3d.png',
          actions: [if (onBell != null) HeroRound(Icons.notifications_none_rounded, onTap: onBell!, dot: alert)],
          text: const HeroTitle('More', 'All platform tools and administrative functions'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final g in saGroups.entries) ...[
          SectionTitle(g.key),
          for (final it in g.value)
            Padding(
              padding: EdgeInsets.zero,
              child: Opacity(
                opacity: builtTitles.contains(it.title) ? 1 : 0.65,
                child: AppCard(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    leading: AccentIcon(it.icon, color: toolColor(it.title), size: 40),
                    title: Text(it.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    subtitle: Text(it.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                    trailing: builtTitles.contains(it.title) ? const Icon(Icons.chevron_right) : const StatusChip('Soon', Color(0xFFE8890C)),
                    onTap: () => onOpen(it),
                  ),
                ),
              ),
            ),
        ],
        const SectionTitle('Display'),
        AppCard(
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
          ]),
        ),
      ],
    );
  }
}
