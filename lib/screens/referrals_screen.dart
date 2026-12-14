import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'page_hero.dart';
import 'widgets.dart';

double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

class ReferralsScreen extends ConsumerStatefulWidget {
  const ReferralsScreen({super.key});

  @override
  ConsumerState<ReferralsScreen> createState() => _ReferralsScreenState();
}

class _ReferralsScreenState extends ConsumerState<ReferralsScreen> {
  Future<bool> _post(String path, Map<String, dynamic> body) async {
    try {
      final d = await ref.read(sessionProvider.notifier).call('POST', path, body: body);
      ref.invalidate(referralsProvider);
      if (mounted && d is Map && d['message'] != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
      return true;
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not done', e.message);
      return false;
    }
  }

  Future<void> _settings(Map<String, dynamic> s) async {
    final cash = TextEditingController(text: '${_d(s['cash_percent'])}');
    final disc = TextEditingController(text: '${s['discount_percent']}');
    final days = TextEditingController(text: '${s['validity_days']}');
    final policy = TextEditingController(text: s['policy'].toString());
    var enabled = s['enabled'] == true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Reward Configuration', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: enabled, onChanged: (v) => set(() => enabled = v), title: const Text('Programme status'), subtitle: Text(enabled ? 'Referrals are on' : 'Referrals are off')),
            TextField(controller: cash, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Cash commission (%)')),
            const SizedBox(height: 12),
            TextField(controller: disc, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Coupon discount (%)')),
            const SizedBox(height: 12),
            TextField(controller: days, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Coupon validity (days)')),
            const SizedBox(height: 12),
            TextField(controller: policy, maxLines: 4, decoration: const InputDecoration(labelText: 'Policy text (shown to schools)', alignLabelWithHint: true)),
            const SizedBox(height: 16),
            GradButton(
              label: 'Save Settings',
              icon: Icons.save_outlined,
              onPressed: () async {
                Navigator.pop(c);
                await _post('referrals/settings', {'enabled': enabled ? 1 : 0, 'cash_percent': double.tryParse(cash.text.trim()) ?? 0, 'discount_percent': int.tryParse(disc.text.trim()) ?? 0, 'validity_days': int.tryParse(days.text.trim()) ?? 0, 'policy': policy.text});
              },
            ),
          ]),
        ),
      ),
    );
    for (final x in [cash, disc, days, policy]) {
      x.dispose();
    }
  }

  Future<void> _manual(List<Map<String, dynamic>> schools) async {
    final opts = {for (final s in schools) s['id'] as int: s['name'].toString()};
    final amount = TextEditingController();
    int? a, b;
    var status = 'paid';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Image.asset('assets/images/referral_3d.png', height: 92, fit: BoxFit.contain)),
            const SizedBox(height: 6),
            const Text('Log Manual Referral', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            const Text('Record a referral and reward the inviter', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5)),
            const SizedBox(height: 14),
            PickField<int>(label: 'Inviter school', value: a, options: opts, onChanged: (v) => set(() => a = v)),
            const SizedBox(height: 12),
            PickField<int>(label: 'New school', value: b, options: opts, onChanged: (v) => set(() => b = v)),
            const SizedBox(height: 12),
            TextField(controller: amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cash amount (naira)')),
            const SizedBox(height: 12),
            PickField<String>(label: 'Status', value: status, options: const {'paid': 'Paid (credit the wallet)', 'pending': 'Pending'}, onChanged: (v) => set(() => status = v)),
            const SizedBox(height: 16),
            GradButton(
              label: 'Log Referral',
              icon: Icons.handshake_outlined,
              onPressed: () async {
                final amt = double.tryParse(amount.text.trim()) ?? -1;
                if (a == null || b == null || amt < 0) {
                  await showMessage(c, 'Check the details', 'Choose both schools and enter an amount.');
                  return;
                }
                if (status == 'paid' && !await confirm(c, 'Credit wallet?', 'The inviter school wallet will be credited ${naira(amt)} now.', 'Credit')) return;
                if (c.mounted) Navigator.pop(c);
                await _post('referrals/manual', {'referrer_id': a, 'referred_id': b, 'cash_amount': amt, 'status': status});
              },
            ),
          ]),
        ),
      ),
    );
    amount.dispose();
  }

  Future<void> _coupon(List<Map<String, dynamic>> schools) async {
    final opts = {for (final s in schools) s['id'] as int: s['name'].toString()};
    final disc = TextEditingController(text: '15');
    var date = DateTime.now().add(const Duration(days: 365));
    int? tid;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Center(child: Image.asset('assets/images/coupon_3d.png', height: 92, fit: BoxFit.contain)),
            const SizedBox(height: 6),
            const Text('Generate Coupon', textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
            const Text('Create a discount coupon for a school', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5)),
            const SizedBox(height: 14),
            PickField<int>(label: 'School', value: tid, options: opts, onChanged: (v) => set(() => tid = v)),
            const SizedBox(height: 12),
            TextField(controller: disc, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Discount (%)')),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                final p = await showDatePicker(context: c, initialDate: date, firstDate: DateTime.now(), lastDate: DateTime.now().add(const Duration(days: 3650)));
                if (p != null) set(() => date = p);
              },
              child: InputDecorator(decoration: const InputDecoration(labelText: 'Expires', suffixIcon: Icon(Icons.calendar_today_outlined)), child: Text(fmtDate(date.toIso8601String()))),
            ),
            const SizedBox(height: 16),
            GradButton(
              label: 'Generate Coupon',
              icon: Icons.confirmation_number_outlined,
              onPressed: () async {
                final p = int.tryParse(disc.text.trim()) ?? 0;
                if (tid == null || p < 1 || p > 100) {
                  await showMessage(c, 'Check the details', 'Choose a school and a discount from 1 to 100.');
                  return;
                }
                Navigator.pop(c);
                final ex = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
                await _post('referrals/coupon', {'tenant_id': tid, 'discount_percent': p, 'expires_at': ex});
              },
            ),
          ]),
        ),
      ),
    );
    disc.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final data = ref.watch(referralsProvider);
    return HeroScaffold(
      title: 'Referral & Rewards',
      subtitle: 'Growth settings and manual rewards',
      image: 'assets/images/rewards_3d.png',
      imageWidth: 150,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(referralsProvider);
          try {
            await ref.read(referralsProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const SizedBox(height: 14),
            data.when(
              loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load referrals.', onRetry: () => ref.invalidate(referralsProvider)),
              data: (d) {
                final s = Map<String, dynamic>.from(d['settings'] as Map);
                final schools = (d['schools'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                final refs = (d['referrals'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                final cps = (d['coupons'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  AppCard(
                    child: ListTile(
                      onTap: () => _settings(s),
                      leading: AccentIcon(Icons.tune, color: cs.primary),
                      title: const Text('Reward Configuration', style: TextStyle(fontWeight: FontWeight.w500)),
                      subtitle: Text('${s['enabled'] == true ? 'On' : 'Off'}  |  ${_d(s['cash_percent'])}% cash  |  ${s['discount_percent']}% coupon  |  ${s['validity_days']} days'),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)), onPressed: () => _manual(schools), icon: const Icon(Icons.handshake_outlined), label: const Text('Log Referral'))),
                    const SizedBox(width: 10),
                    Expanded(child: OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50)), onPressed: () => _coupon(schools), icon: const Icon(Icons.confirmation_number_outlined), label: const Text('New Coupon'))),
                  ]),
                  const SectionTitle('Recent referrals'),
                  if (refs.isEmpty) AppCard(child: Padding(padding: const EdgeInsets.all(22), child: Center(child: Text('No referrals yet.', style: TextStyle(color: cs.onSurfaceVariant))))),
                  for (final r in refs)
                    AppCard(
                      child: ListTile(
                        title: Text('${r['referrer']}  ->  ${r['referred']}', style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                        subtitle: Text(fmtDate(r['created_at'].toString())),
                        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(naira(_d(r['cash'])), style: const TextStyle(fontWeight: FontWeight.w500)),
                          StatusChip(r['status'] == 'paid' ? 'Paid' : 'Pending', r['status'] == 'paid' ? const Color(0xFF1E9E6A) : const Color(0xFFE8890C)),
                        ]),
                      ),
                    ),
                  const SectionTitle('Recent coupons'),
                  if (cps.isEmpty) AppCard(child: Padding(padding: const EdgeInsets.all(22), child: Center(child: Text('No coupons yet.', style: TextStyle(color: cs.onSurfaceVariant))))),
                  for (final c in cps)
                    AppCard(
                      child: ListTile(
                        title: Text(c['school'].toString(), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                        subtitle: Text('${c['code']}  |  expires ${fmtDate(c['expires_at'].toString())}'),
                        trailing: StatusChip(c['used'] == true ? 'Used' : 'Active (${c['percent']}%)', c['used'] == true ? const Color(0xFF8A8FA3) : const Color(0xFF1E9E6A)),
                      ),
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
