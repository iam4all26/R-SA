import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'page_hero.dart';
import 'school_actions.dart';
import 'school_forms.dart';
import 'schools_screen.dart' show statusColor, statusText;
import 'menu_screen.dart';
import 'widgets.dart';

class SchoolDetailScreen extends ConsumerWidget {
  final int id;
  const SchoolDetailScreen({super.key, required this.id});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(schoolDetailProvider(id));
    final cs = Theme.of(context).colorScheme;
    final owner = ref.watch(isOwnerProvider);
    return HeroScaffold(
      title: 'School Details',
      subtitle: 'Manage this school',
      image: 'assets/images/school_3d.png',
      imageWidth: 125,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(schoolDetailProvider(id));
          try {
            await ref.read(schoolDetailProvider(id).future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
          children: [
            async.when(
              loading: () => const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load this school.', onRetry: () => ref.invalidate(schoolDetailProvider(id))),
              data: (d) {
                final s = Map<String, dynamic>.from(d['school'] as Map);
                final active = s['status'] == 'active';
                Widget menu(IconData icon, Color tone, String title, String sub, VoidCallback? onTap) => Padding(
                      padding: EdgeInsets.zero,
                      child: Opacity(
                        opacity: onTap == null ? 0.6 : 1,
                        child: AppCard(
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                            leading: Tile3D(icon, color: tone, size: 40),
                            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                            subtitle: Text(sub, style: const TextStyle(fontSize: 12)),
                            trailing: onTap == null ? const StatusChip('Soon', Color(0xFFE8890C)) : const Icon(Icons.chevron_right),
                            onTap: onTap,
                          ),
                        ),
                      ),
                    );
                Future<void> go(Widget w) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => w));
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  AppCard(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(children: [
                        SchoolAvatar(s['logo'].toString(), size: 56),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            Text('${s['subdomain']}.recordly.ng', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                            const SizedBox(height: 6),
                            Wrap(spacing: 6, runSpacing: 4, children: [
                              StatusChip(statusText(s), statusColor(s)),
                              if (s['plan_name'].toString().isNotEmpty) StatusChip(s['plan_name'].toString(), cs.primary),
                            ]),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: GradButton(label: 'Open Portal', icon: Icons.open_in_new, onPressed: () => openLink(context, s['url'].toString())),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 54,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54), foregroundColor: kSaPurple, side: const BorderSide(color: kSaPurple, width: 1.2), padding: const EdgeInsets.symmetric(horizontal: 8), textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                          onPressed: () => loginAsAdmin(context, ref, s),
                          icon: const Icon(Icons.person_outline, size: 20),
                          label: const Text('Login as Admin'),
                        ),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  if (owner) menu(Icons.description_rounded, kSaPurple, 'School Information', 'Profile, logo and contact details', () => go(SchoolInfoScreen(school: s))),
                  if (owner) menu(Icons.layers_rounded, const Color(0xFF7B52EE), 'Subscription & Payment', 'Plan, status and payment history',
                      () => go(SubscriptionScreen(school: s, plans: (d['plans'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(), history: (d['history'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList()))),
                  menu(Icons.vpn_key_rounded, const Color(0xFF2F6FDB), 'Support & Access', 'Login link, school address and welcome message', () => go(SupportScreen(school: s))),
                  if (owner) menu(Icons.settings_rounded, const Color(0xFF8A5CF6), 'School Settings', 'Menu, features and configurations', () => go(const MenuEditorScreen())),
                  const SizedBox(height: 6),
                  if (owner) OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: active ? const Color(0xFFE5484D) : const Color(0xFF1E9E6A),
                      side: BorderSide(color: (active ? const Color(0xFFE5484D) : const Color(0xFF1E9E6A)).withValues(alpha: 0.6)),
                    ),
                    onPressed: () => toggleSchoolStatus(context, ref, s),
                    icon: Icon(active ? Icons.block : Icons.check_circle_outline),
                    label: Text(active ? 'Suspend School' : 'Activate School'),
                  ),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}
