import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
String _units(int v) {
  final s = v.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

class SmsStoreScreen extends ConsumerWidget {
  const SmsStoreScreen({super.key});

  Future<void> _run(BuildContext context, WidgetRef ref, Future<dynamic> Function() job) async {
    try {
      final d = await job();
      ref.invalidate(smsStoreProvider);
      if (context.mounted && d is Map && d['message'] != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
      }
    } on ApiException catch (e) {
      if (context.mounted) await showMessage(context, 'Not done', e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final store = ref.watch(smsStoreProvider);
    return Scaffold(
      appBar: brandBar(context, back: true, title: 'SMS Reseller Store'),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(smsStoreProvider);
          try {
            await ref.read(smsStoreProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            PageHeader(
              showTitle: false,
              title: 'SMS Reseller Store',
              subtitle: 'Platform SMS management and sales',
              icon: Icons.send_outlined,
              trailing: store.hasValue
                  ? IconButton(
                      tooltip: '80kobo requirement calculator',
                      icon: Icon(Icons.calculate_outlined, color: cs.primary, size: 30),
                      onPressed: () {
                        final d = store.value!;
                        final schools = (d['schools'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                        _calcSheet(context, d, schools);
                      },
                    )
                  : null,
            ),
            const SizedBox(height: 14),
            store.when(
              loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load the SMS store.', onRetry: () => ref.invalidate(smsStoreProvider)),
              data: (d) {
                final bundles = (d['bundles'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                final queue = (d['queue'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                final schools = (d['schools'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                final purchases = (d['purchases'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(gradient: kSaGradient, borderRadius: BorderRadius.circular(18)),
                    child: Row(children: [
                      const Icon(Icons.account_balance_wallet_outlined, color: Colors.white, size: 34),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('Wallet Balance', style: TextStyle(color: Colors.white70, fontSize: 13)),
                          FittedBox(fit: BoxFit.scaleDown, child: Text(naira(_d(d['wallet'])), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w500))),
                        ]),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: kSaPurple, minimumSize: const Size(96, 40)),
                        onPressed: () => openLink(context, 'https://www.80kobosms.com'),
                        child: const Text('+ Top Up'),
                      ),
                    ]),
                  ),
                  if (d['low'] == true)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: const Color(0xFFE5484D).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE5484D))),
                      child: Row(children: [
                        const Icon(Icons.warning_amber_rounded, color: Color(0xFFE5484D)),
                        const SizedBox(width: 10),
                        Expanded(child: Text('Your 80kobosms balance (${naira(_d(d['wallet']))}) is below your limit of ${naira(_d(d['low_limit']))}. Top up soon so schools can keep sending SMS.', style: const TextStyle(fontSize: 13))),
                      ]),
                    ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: StatCard(icon: Icons.payments_outlined, label: 'Revenue', value: naira(_d(d['revenue'])), color: const Color(0xFF1E9E6A))),
                    const SizedBox(width: 10),
                    Expanded(child: StatCard(icon: Icons.sell_outlined, label: 'Units sold', value: _units(_i(d['units_sold'])), color: const Color(0xFF5B3BCA))),
                  ]),
                  const SizedBox(height: 10),
                  Row(children: [
                    Expanded(child: StatCard(icon: Icons.inventory_2_outlined, label: 'Outstanding', value: _units(_i(d['outstanding_units'])), color: const Color(0xFFE8890C))),
                    const SizedBox(width: 10),
                    Expanded(child: StatCard(icon: Icons.sms_outlined, label: 'Raw SMS owed', value: _units(_i(d['raw_liability'])), color: const Color(0xFFD64B7A))),
                  ]),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                    child: Text('Outstanding = units schools have bought and not used yet. Raw SMS owed = outstanding units x ${_i(d['rate'])}, the real SMS you must still deliver on 80kobosms.', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  ),
                  AppCard(
                    child: ListTile(
                      leading: AccentIcon(Icons.notifications_active_outlined, color: cs.primary),
                      title: const Text('Low balance warning', style: TextStyle(fontWeight: FontWeight.w500)),
                      subtitle: Text(_d(d['low_limit']) > 0 ? 'Warn me when the wallet falls below ${naira(_d(d['low_limit']))}' : 'Off. Tap to set a limit.'),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => _alertSheet(context, ref, _d(d['low_limit'])),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _Tile(icon: Icons.add_circle_outline, label: 'Add Credit', onTap: () => _addCredit(context, ref, schools))),
                    const SizedBox(width: 10),
                    Expanded(child: _Tile(icon: Icons.layers_outlined, label: 'SMS Units', onTap: () => _unitsSheet(context, d, schools, purchases))),
                    const SizedBox(width: 10),
                    Expanded(child: _Tile(icon: Icons.shopping_cart_outlined, label: 'Purchase Queue', badge: queue.length, onTap: () => _queueSheet(context, ref, queue))),
                  ]),
                  Row(children: [
                    const Expanded(child: SectionTitle('Pricing Tiers')),
                    TextButton(onPressed: () => _bundleSheet(context, ref, bundles), child: const Text('Manage')),
                  ]),
                  if (bundles.isEmpty)
                    AppCard(child: Padding(padding: const EdgeInsets.all(24), child: Center(child: Text('No bundles yet. Tap Manage to add one.', style: TextStyle(color: cs.onSurfaceVariant)))))
                  else
                    for (final b in bundles)
                      Padding(
                        padding: EdgeInsets.zero,
                        child: AppCard(
                          child: ListTile(
                            leading: AccentIcon(Icons.layers_outlined, color: cs.primary),
                            title: Text('${_units(_i(b['units']))} units', style: const TextStyle(fontWeight: FontWeight.w500)),
                            subtitle: Text('${naira(_d(b['price']))}  |  ${naira(_d(b['price']) / (_i(b['units']) == 0 ? 1 : _i(b['units'])))} / unit'),
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              StatusChip(b['active'] == true ? 'Active' : 'Off', b['active'] == true ? const Color(0xFF1E9E6A) : const Color(0xFF8A8FA3)),
                              IconButton(icon: const Icon(Icons.more_vert), onPressed: () => _bundleSheet(context, ref, bundles)),
                            ]),
                          ),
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

  /// Same as the website's "80kobo Requirement Calculator": how many raw 80kobo units a number of school units needs.
  Future<void> _calcSheet(BuildContext context, Map<String, dynamic> d, List<Map<String, dynamic>> schools) {
    final unitsC = TextEditingController();
    final rateC = TextEditingController(text: '${_i(d['rate']) == 0 ? 4 : _i(d['rate'])}');
    final searchC = TextEditingController();
    final wallet = _d(d['wallet']);
    final all = _i(d['outstanding_units']);
    String fmt(double n) => n == n.roundToDouble() ? _units(n.round()) : n.toStringAsFixed(2);
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) {
          final units = double.tryParse(unitsC.text.trim()) ?? 0;
          final rate = double.tryParse(rateC.text.trim()) ?? 0;
          final raw = units * rate;
          final gap = wallet - raw;
          final q = searchC.text.trim().toLowerCase();
          final shown = schools.where((s) => q.isEmpty || s['name'].toString().toLowerCase().contains(q)).toList();
          Widget row(String a, String b, {Color? color}) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [Expanded(child: Text(a, style: const TextStyle(fontSize: 13))), Text(b, style: TextStyle(fontWeight: FontWeight.w600, color: color))]),
              );
          return SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.9),
              child: ListView(padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(c).viewInsets.bottom + 16), shrinkWrap: true, children: [
                const Text('80kobo Requirement Calculator', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
                const SizedBox(height: 4),
                const Text('Enter the units a school has to see what you need on your real SMS website.', style: TextStyle(fontSize: 13)),
                const SizedBox(height: 12),
                TextField(controller: unitsC, keyboardType: TextInputType.number, onChanged: (_) => set(() {}), decoration: const InputDecoration(labelText: 'School units', hintText: 'e.g. 198')),
                const SizedBox(height: 10),
                TextField(controller: rateC, keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => set(() {}), decoration: const InputDecoration(labelText: 'Raw 80kobo units per 1 school unit')),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(onPressed: () => set(() => unitsC.text = '$all'), child: Text('Use all schools combined (${_units(all)} units)')),
                ),
                AppCard(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(children: [
                      row('Raw units needed on 80kobo', fmt(raw)),
                      row('SMS pages with Force DND (2 units each)', fmt((units / 2).floorToDouble())),
                      row('SMS pages without DND (1 unit each)', fmt(units)),
                      const Divider(),
                      row('Your 80kobo balance now', fmt(wallet)),
                      row(gap >= 0 ? 'Surplus on 80kobo' : 'Shortfall - top up', fmt(gap.abs()), color: gap >= 0 ? const Color(0xFF1E9E6A) : const Color(0xFFE5484D)),
                    ]),
                  ),
                ),
                const SectionTitle('Schools and current units'),
                TextField(controller: searchC, onChanged: (_) => set(() {}), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search school')),
                const SizedBox(height: 6),
                for (final s in shown)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text(s['name'].toString()),
                    subtitle: Text('Raw needed: ${_units((_i(s['units']) * (double.tryParse(rateC.text.trim()) ?? 0)).round())}'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(_units(_i(s['units'])), style: TextStyle(fontWeight: FontWeight.w600, color: _i(s['units']) < 20 ? const Color(0xFFE5484D) : null)),
                      TextButton(onPressed: () => set(() => unitsC.text = '${_i(s['units'])}'), child: const Text('Calculate')),
                    ]),
                  ),
                const SizedBox(height: 4),
                const Text('Schools under 20 units are shown in red.', style: TextStyle(fontSize: 12)),
              ]),
            ),
          );
        },
      ),
    ).whenComplete(() {
      unitsC.dispose();
      rateC.dispose();
      searchC.dispose();
    });
  }

  Future<void> _alertSheet(BuildContext context, WidgetRef ref, double current) async {
    final c0 = TextEditingController(text: current > 0 ? current.toStringAsFixed(current == current.roundToDouble() ? 0 : 2) : '');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Low balance warning', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          const Text('You get a red warning here and on the Overview when your 80kobosms wallet falls below this amount. Enter 0 to turn it off.', style: TextStyle(fontSize: 13)),
          const SizedBox(height: 14),
          TextField(controller: c0, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Warn me below (same amount as Wallet Balance)')),
          const SizedBox(height: 16),
          GradButton(
            label: 'Save',
            icon: Icons.check,
            onPressed: () async {
              final v = double.tryParse(c0.text.trim());
              if (v == null || v < 0) {
                await showMessage(c, 'Check the amount', 'Enter a number, or 0 to turn the warning off.');
                return;
              }
              if (c.mounted) Navigator.pop(c);
              if (context.mounted) await _run(context, ref, () => ref.read(sessionProvider.notifier).call('POST', 'sms/alert', body: {'low_limit': v}));
            },
          ),
        ]),
      ),
    );
    c0.dispose();
  }

  Future<void> _addCredit(BuildContext context, WidgetRef ref, List<Map<String, dynamic>> schools) async {
    int? tid;
    final units = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Add SMS Credit', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            const Text('Manually credit units to a school. Use this only for payments you have confirmed.', style: TextStyle(fontSize: 13)),
            const SizedBox(height: 14),
            PickField<int>(label: 'School', value: tid, options: {for (final s in schools) _i(s['id']): '${s['name']}  (${_units(_i(s['units']))})'}, onChanged: (v) => set(() => tid = v)),
            const SizedBox(height: 12),
            TextField(controller: units, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Units to credit')),
            const SizedBox(height: 16),
            GradButton(
              label: 'Credit Units',
              icon: Icons.add,
              onPressed: () async {
                final n = int.tryParse(units.text.trim()) ?? 0;
                if (tid == null || n < 1) {
                  await showMessage(c, 'Check the details', 'Choose a school and enter the units.');
                  return;
                }
                final ok = await confirm(c, 'Credit units?', 'Add ${_units(n)} units to this school now. This cannot be undone from the app.', 'Credit');
                if (!ok) return;
                if (c.mounted) Navigator.pop(c);
                if (context.mounted) {
                  await _run(context, ref, () => ref.read(sessionProvider.notifier).call('POST', 'sms/credit', body: {'tenant_id': tid, 'units': n}));
                }
              },
            ),
          ]),
        ),
      ),
    );
    units.dispose();
  }

  Future<void> _unitsSheet(BuildContext context, Map<String, dynamic> d, List<Map<String, dynamic>> schools, List<Map<String, dynamic>> purchases) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.85),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), shrinkWrap: true, children: [
            const Text('SMS Units', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
            const SectionTitle('School balances'),
            for (final s in schools)
              ListTile(contentPadding: EdgeInsets.zero, title: Text(s['name'].toString()), trailing: Text(_units(_i(s['units'])), style: const TextStyle(fontWeight: FontWeight.w500))),
          ]),
        ),
      ),
    );
  }

  Future<void> _queueSheet(BuildContext context, WidgetRef ref, List<Map<String, dynamic>> queue) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.85),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), shrinkWrap: true, children: [
            const Text('Purchase Queue', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            const Text('Approve only after you have confirmed the payment succeeded (for example on Paystack).', style: TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            if (queue.isEmpty) const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('Nothing waiting.'))),
            for (final p in queue)
              AppCard(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p['school'].toString(), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text('${_units(_i(p['units']))} units  |  ${naira(_d(p['amount']))}'),
                    Text('Ref: ${p['reference']}  |  ${fmtDate(p['created_at'].toString())}', style: const TextStyle(fontSize: 12)),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.check),
                          label: const Text('Approve'),
                          onPressed: () async {
                            final ok = await confirm(c, 'Approve purchase?', 'Credit ${_units(_i(p['units']))} units to ${p['school']}?', 'Approve');
                            if (!ok) return;
                            if (c.mounted) Navigator.pop(c);
                            if (context.mounted) await _run(context, ref, () => ref.read(sessionProvider.notifier).call('POST', 'sms/purchases/approve', body: {'id': p['id']}));
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFD33F3F)),
                          icon: const Icon(Icons.close),
                          label: const Text('Decline'),
                          onPressed: () async {
                            final ok = await confirm(c, 'Decline purchase?', 'No units will be credited.', 'Decline', color: const Color(0xFFD33F3F));
                            if (!ok) return;
                            if (c.mounted) Navigator.pop(c);
                            if (context.mounted) await _run(context, ref, () => ref.read(sessionProvider.notifier).call('POST', 'sms/purchases/decline', body: {'id': p['id']}));
                          },
                        ),
                      ),
                    ]),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Future<void> _bundleSheet(BuildContext context, WidgetRef ref, List<Map<String, dynamic>> bundles) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.85),
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), shrinkWrap: true, children: [
            const Text('Manage Pricing Tiers', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
            const SizedBox(height: 10),
            GradButton(label: 'Add Bundle', icon: Icons.add, onPressed: () {
              Navigator.pop(c);
              _bundleForm(context, ref, null, bundles.length + 1);
            }),
            const SizedBox(height: 10),
            for (final b in bundles)
              AppCard(
                child: ListTile(
                  title: Text('${_units(_i(b['units']))} units - ${naira(_d(b['price']))}', style: const TextStyle(fontWeight: FontWeight.w500)),
                  subtitle: Text('Order ${b['sort_order']}  |  ${b['active'] == true ? 'Active' : 'Off'}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Switch(
                      value: b['active'] == true,
                      onChanged: (_) async {
                        Navigator.pop(c);
                        await _run(context, ref, () => ref.read(sessionProvider.notifier).call('POST', 'sms/bundles/toggle', body: {'id': b['id']}));
                      },
                    ),
                    IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () {
                      Navigator.pop(c);
                      _bundleForm(context, ref, b, _i(b['sort_order']));
                    }),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Future<void> _bundleForm(BuildContext context, WidgetRef ref, Map<String, dynamic>? b, int order) async {
    final units = TextEditingController(text: b == null ? '' : '${_i(b['units'])}');
    final price = TextEditingController(text: b == null ? '' : _d(b['price']).toStringAsFixed(0));
    final sort = TextEditingController(text: '$order');
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(c).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(b == null ? 'Add Bundle' : 'Edit Bundle', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
          const SizedBox(height: 14),
          TextField(controller: units, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Units')),
          const SizedBox(height: 12),
          TextField(controller: price, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Price (naira)')),
          const SizedBox(height: 12),
          TextField(controller: sort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Display order')),
          const SizedBox(height: 16),
          GradButton(
            label: 'Save Bundle',
            icon: Icons.save_outlined,
            onPressed: () async {
              final u = int.tryParse(units.text.trim()) ?? 0;
              final p = double.tryParse(price.text.trim()) ?? 0;
              if (u <= 0 || p <= 0) {
                await showMessage(c, 'Check the details', 'Enter the units and a price above zero.');
                return;
              }
              Navigator.pop(c);
              await _run(context, ref, () => ref.read(sessionProvider.notifier).call('POST', 'sms/bundles/save', body: {'id': b?['id'] ?? 0, 'units': u, 'price': p, 'sort_order': int.tryParse(sort.text.trim()) ?? 1}));
            },
          ),
        ]),
      ),
    );
    units.dispose();
    price.dispose();
    sort.dispose();
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String label;
  final int badge;
  final VoidCallback onTap;
  const _Tile({required this.icon, required this.label, required this.onTap, this.badge = 0});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AppCard(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          child: Column(children: [
            Badge(isLabelVisible: badge > 0, label: Text('$badge'), child: Icon(icon, color: cs.primary, size: 28)),
            const SizedBox(height: 6),
            Text(label, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
          ]),
        ),
      ),
    );
  }
}
