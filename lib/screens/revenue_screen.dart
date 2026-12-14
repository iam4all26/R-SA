import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'page_hero.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

const _periods = {'all': 'All Time', 'month': 'This Month', 'year': 'This Year', 'today': 'Today'};

class PeriodChips extends StatelessWidget {
  final String value;
  final void Function(String) onChanged;
  const PeriodChips({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final e in _periods.entries)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(e.value),
              selected: value == e.key,
              showCheckmark: false,
              onSelected: (_) => onChanged(e.key),
              selectedColor: cs.primary,
              labelStyle: TextStyle(fontWeight: FontWeight.w500, color: value == e.key ? Colors.white : cs.onSurface),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: cs.outlineVariant)),
            ),
          ),
      ]),
    );
  }
}

Future<void> showReceipt(BuildContext context, Map<String, dynamic> t) {
  final cs = Theme.of(context).colorScheme;
  Widget row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k, style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(width: 16),
          Expanded(child: Text(v.isEmpty ? '-' : v, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w500))),
        ]),
      );
  final ref = (t['reference'] ?? '').toString();
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Center(child: CircleAvatar(radius: 24, backgroundColor: Color(0xFF1E9E6A), child: Icon(Icons.check, color: Colors.white))),
          const SizedBox(height: 10),
          Text('Payment Successful', textAlign: TextAlign.center, style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w500)),
          const SizedBox(height: 12),
          row('Billed to', (t['school'] ?? '').toString()),
          row('Email', (t['email'] ?? '').toString()),
          row('Date', '${fmtDate((t['created_at'] ?? '').toString())}, ${fmtTime((t['created_at'] ?? '').toString())}'),
          row('Plan', '${t['plan']} (${t['term']})'),
          row('Type', (t['type'] ?? '').toString()),
          row('Reference', ref),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: cs.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Expanded(child: Text('Total Paid', style: TextStyle(fontWeight: FontWeight.w500))),
              Text(naira(_d(t['amount'])), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w500, color: Color(0xFF1E9E6A))),
            ]),
          ),
          if (ref.isNotEmpty) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.copy, size: 18),
              label: const Text('Copy reference'),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: ref));
                ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('Reference copied')));
              },
            ),
          ],
        ]),
      ),
    ),
  );
}

class TransactionTile extends StatelessWidget {
  final Map<String, dynamic> t;
  const TransactionTile(this.t, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.zero,
      child: AppCard(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
          leading: Tile3D(Icons.apartment_rounded, color: kSaPurple, size: 42),
          title: Text((t['school'] ?? '').toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
          subtitle: Text('${t['plan']} - ${t['type']}', maxLines: 1, overflow: TextOverflow.ellipsis),
          trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(naira(_d(t['amount'])), style: const TextStyle(fontWeight: FontWeight.w600, color: Color(0xFF1E9E6A))),
            Text(fmtDate((t['created_at'] ?? '').toString()), style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
          ]),
          onTap: () => showReceipt(context, t),
        ),
      ),
    );
  }
}

class RevenueScreen extends ConsumerStatefulWidget {
  final VoidCallback? onBell;
  final bool alert;
  const RevenueScreen({super.key, this.onBell, this.alert = false});

  @override
  ConsumerState<RevenueScreen> createState() => _RevenueScreenState();
}

class _RevenueScreenState extends ConsumerState<RevenueScreen> {
  String _period = 'all';

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(revenueProvider(_period));
    final cs = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      HeroHeader(
        image: 'assets/images/revenue_3d.png',
        imageWidth: 135,
        actions: [if (widget.onBell != null) HeroRound(Icons.notifications_none_rounded, onTap: widget.onBell!, dot: widget.alert)],
        text: const HeroTitle('Revenue', 'Payments and platform income'),
      ),
      Expanded(child: RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(revenueProvider(_period));
        try {
          await ref.read(revenueProvider(_period).future);
        } catch (_) {}
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const SizedBox(height: 2),
          PeriodChips(value: _period, onChanged: (v) => setState(() => _period = v)),
          const SizedBox(height: 14),
          async.when(
            loading: () => const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator())),
            error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load revenue.', onRetry: () => ref.invalidate(revenueProvider(_period))),
            data: (d) {
              final list = (d['transactions'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 14, 18, 14),
                  decoration: BoxDecoration(gradient: kSaGradient, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: kSaPurple.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))]),
                  child: Row(children: [
                    Image.asset('assets/images/coins_3d.png', width: 76, height: 76, fit: BoxFit.contain),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('Total Revenue', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 2),
                        FittedBox(fit: BoxFit.scaleDown, child: Text(naira(_d(d['total'])), style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w500))),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: _Mini(icon: Icons.check_rounded, color: const Color(0xFF1E9E6A), label: 'Successful', value: '${_i(d['count'])}')),
                  const SizedBox(width: 8),
                  Expanded(child: _Mini(icon: Icons.close_rounded, color: const Color(0xFFE5484D), label: 'Failed', value: '${_i(d['failed'])}')),
                  const SizedBox(width: 8),
                  Expanded(child: _Mini(icon: Icons.apartment, color: cs.primary, label: 'Paid Schools', value: '${_i(d['paid_schools'])}')),
                ]),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 20, 0, 6),
                  child: Row(children: [
                    const Expanded(child: Text('Recent Transactions', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500))),
                    InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TransactionsScreen(period: _period))),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(color: kSaPurple.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
                        child: const Row(mainAxisSize: MainAxisSize.min, children: [
                          Text('View All', style: TextStyle(color: kSaPurple, fontWeight: FontWeight.w500, fontSize: 13)),
                          SizedBox(width: 4),
                          Icon(Icons.arrow_forward_rounded, size: 15, color: kSaPurple),
                        ]),
                      ),
                    ),
                  ]),
                ),
                if (list.isEmpty)
                  AppCard(child: Padding(padding: const EdgeInsets.all(24), child: Center(child: Text('No transactions found for this period.', style: TextStyle(color: cs.onSurfaceVariant)))))
                else
                  for (final t in list) TransactionTile(t),
              ]);
            },
          ),
        ],
      ),
    )),
    ]);
  }
}

class _Mini extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  const _Mini({required this.icon, required this.color, required this.label, required this.value});

  @override
  Widget build(BuildContext context) => AppCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(children: [
            Tile3D(icon, color: color, size: 38),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        ),
      );
}

/// Every completed payment for a period, loaded 30 at a time.
class TransactionsScreen extends ConsumerStatefulWidget {
  final String period;
  const TransactionsScreen({super.key, required this.period});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  late String _period = widget.period;
  final List<Map<String, dynamic>> _items = [];
  bool _loading = false;
  bool _more = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    if (reset) {
      _items.clear();
      _more = true;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'revenue',
          query: {'period': _period, 'limit': 30, 'offset': _items.length}) as Map);
      _items.addAll((d['transactions'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
      _more = d['has_more'] == true;
    } on ApiException catch (e) {
      _error = e.message;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return HeroScaffold(
      title: 'Transactions',
      subtitle: 'Completed payments',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const SizedBox(height: 14),
          PeriodChips(value: _period, onChanged: (v) {
            _period = v;
            _load(reset: true);
          }),
          const SizedBox(height: 14),
          for (final t in _items) TransactionTile(t),
          if (_items.isEmpty && !_loading && _error == null)
            const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('No transactions found for this period.'))),
          if (_error != null) ErrorBox(_error!, onRetry: () => _load()),
          if (_loading) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
          if (_more && !_loading && _error == null && _items.isNotEmpty)
            OutlinedButton(onPressed: () => _load(), child: const Text('Load more')),
        ],
      ),
    );
  }
}
