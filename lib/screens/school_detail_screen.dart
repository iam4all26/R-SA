import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import 'brand.dart';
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
    return Scaffold(
      appBar: brandBar(context, back: true, title: 'School Details'),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(schoolDetailProvider(id));
          try {
            await ref.read(schoolDetailProvider(id).future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const PageHeader(showTitle: false, title: 'School Details', subtitle: 'Manage this school'),
            const SizedBox(height: 14),
            async.when(
              loading: () => const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load this school.', onRetry: () => ref.invalidate(schoolDetailProvider(id))),
              data: (d) {
                final s = Map<String, dynamic>.from(d['school'] as Map);
                final active = s['status'] == 'active';
                Widget menu(IconData icon, String title, String sub, VoidCallback? onTap) => Padding(
                      padding: EdgeInsets.zero,
                      child: Opacity(
                        opacity: onTap == null ? 0.6 : 1,
                        child: AppCard(
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                            leading: Icon(icon, color: cs.primary, size: 28),
                            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
                            subtitle: Text(sub),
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
                        SchoolAvatar(s['logo'].toString(), size: 60),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(s['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16)),
                            Text('${s['subdomain']}.recordly.ng', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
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
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54), padding: const EdgeInsets.symmetric(horizontal: 8), textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                          onPressed: () => loginAsAdmin(context, ref, s),
                          icon: const Icon(Icons.person_outline, size: 20),
                          label: const Text('Login as Admin'),
                        ),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  menu(Icons.description_outlined, 'School Information', 'Profile, logo and contact details', () => go(SchoolInfoScreen(school: s))),
                  menu(Icons.mail_outline, 'Subscription & Payment', 'Plan, status and payment history',
                      () => go(SubscriptionScreen(school: s, plans: (d['plans'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList(), history: (d['history'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList()))),
                  menu(Icons.support_agent_outlined, 'Support & Access', 'Login link, school address and welcome message', () => go(SupportScreen(school: s))),
                  menu(Icons.settings_outlined, 'School Settings', 'Menu, features and configurations', () => go(const MenuEditorScreen())),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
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
