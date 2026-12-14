import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'page_hero.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

const _green = Color(0xFF1E9E6A);
const _red = Color(0xFFE5484D);

class PendingScreen extends ConsumerStatefulWidget {
  const PendingScreen({super.key});

  @override
  ConsumerState<PendingScreen> createState() => _PendingScreenState();
}

class _PendingScreenState extends ConsumerState<PendingScreen> {
  int? _tab; // 0 signups, 1 renewals, 2 SMS purchases; null = first tab that has items
  int? _busyId;

  void _refreshAll() {
    ref.invalidate(pendingProvider);
    ref.invalidate(overviewProvider);
  }

  Future<void> _act(Map<String, dynamic> item, int kind, bool approve) async {
    final signup = kind == 0;
    final sms = kind == 2;
    final name = item['school'].toString();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) {
        final color = approve ? _green : _red;
        final title = sms
            ? (approve ? 'Credit ${_i(item['units'])} SMS units to $name?' : 'Decline this SMS purchase?')
            : signup
                ? (approve ? 'Approve and provision this school?' : 'Decline this signup?')
                : (approve ? 'Approve payment for $name?' : 'Decline payment for $name?');
        final text = sms
            ? (approve
                ? 'Approve only after you have confirmed the payment succeeded (for example on Paystack). The units are credited once and cannot be credited twice.'
                : 'No units will be credited to $name.')
            : signup
            ? (approve
                ? "This will re-verify $name's payment with Paystack and create their school portal for real. Only do this if you've confirmed the payment actually succeeded."
                : 'No school will be created for $name. Only do this if the payment genuinely never went through.')
            : (approve ? 'This will re-verify with Paystack and extend the subscription for real.' : 'No subscription changes will be made.');
        return AlertDialog(
          icon: CircleAvatar(backgroundColor: color.withValues(alpha: 0.14), child: Icon(approve ? Icons.check : Icons.close, color: color)),
          title: Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18)),
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(110, 44), backgroundColor: color),
              onPressed: () => Navigator.pop(c, true),
              child: Text(approve ? 'Approve' : (signup ? 'Decline' : 'Decline')),
            ),
          ],
        );
      },
    );
    if (ok != true || !mounted) return;
    setState(() => _busyId = _i(item['id']));
    final path = sms ? 'sms/purchases/${approve ? 'approve' : 'decline'}' : 'pending/${signup ? 'signups' : 'renewals'}/${approve ? 'approve' : 'decline'}';
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', path, body: {'id': _i(item['id'])}) as Map);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
    } on ApiException catch (e) {
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Not done'),
            content: Text(e.message),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busyId = null);
      _refreshAll();
    }
  }

  void _inspect(Map<String, dynamic> it, int kind) {
    final signup = kind == 0;
    final sms = kind == 2;
    final cs = Theme.of(context).colorScheme;
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 100, child: Text(k, style: TextStyle(color: cs.onSurfaceVariant))),
            Expanded(child: Text(v.isEmpty ? '-' : v, style: const TextStyle(fontWeight: FontWeight.w500))),
          ]),
        );
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(it['school'].toString(), style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w500)),
            const SizedBox(height: 8),
            row('Website', it['subdomain'].toString().isEmpty ? '' : '${it['subdomain']}.recordly.ng'),
            if (sms) row('Payment type', 'SMS units') else if (signup) row('Admin email', it['email'].toString()) else row('Payment type', it['type'].toString()),
            if (sms) row('Units', '${_i(it['units'])}') else row('Plan', it['plan'].toString()),
            row('Amount', naira(_d(it['amount']))),
            row('Reference', it['reference'].toString()),
            row('Attempted', '${fmtDate(it['created_at'].toString())}, ${fmtTime(it['created_at'].toString())} (${ageLabel(_i(it['age_minutes']))})'),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(pendingProvider);
    final cs = Theme.of(context).colorScheme;
    final signups = async.valueOrNull == null ? <Map<String, dynamic>>[] : (async.value!['signups'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final renewals = async.valueOrNull == null ? <Map<String, dynamic>>[] : (async.value!['renewals'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final smsList = async.valueOrNull == null ? <Map<String, dynamic>>[] : ((async.value!['sms'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    final tab = _tab ?? (signups.isNotEmpty ? 0 : renewals.isNotEmpty ? 1 : smsList.isNotEmpty ? 2 : 0);
    final shown = tab == 0 ? signups : tab == 1 ? renewals : smsList;

    return HeroScaffold(
      title: 'Pending',
      subtitle: 'Signups, renewals and SMS purchases',
      image: 'assets/images/pending_3d.png',
      imageWidth: 120,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(pendingProvider);
          try {
            await ref.read(pendingProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: cs.primary.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                child: Text('${signups.length + renewals.length + smsList.length} Pending', style: TextStyle(fontWeight: FontWeight.w500, color: cs.primary, fontSize: 13)),
              ),
            ),
            const SizedBox(height: 10),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 0, icon: const Icon(Icons.apartment, size: 18), label: Text('Signups (${signups.length})')),
                ButtonSegment(value: 1, icon: const Icon(Icons.autorenew, size: 18), label: Text('Renewals (${renewals.length})')),
                ButtonSegment(value: 2, icon: const Icon(Icons.sms_outlined, size: 18), label: Text('SMS (${smsList.length})')),
              ],
              selected: {tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
            const SizedBox(height: 14),
            if (async.isLoading && !async.hasValue)
              const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()))
            else if (async.hasError && !async.hasValue)
              ErrorBox(async.error is ApiException ? (async.error as ApiException).message : 'Could not load pending items.', onRetry: () => ref.invalidate(pendingProvider))
            else if (shown.isEmpty)
              AppCard(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(children: [
                    const Icon(Icons.check_circle, size: 40, color: _green),
                    const SizedBox(height: 10),
                    Text(
                      tab == 0 ? 'Nothing pending - every signup attempt has gone through.' : tab == 1 ? 'Nothing pending - every renewal/upgrade has gone through.' : 'Nothing pending - every SMS purchase has gone through.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  ]),
                ),
              )
            else
              for (final it in shown) _ItemCard(it: it, kind: tab, busy: _busyId == _i(it['id']), onAct: _act, onInspect: _inspect),
          ],
        ),
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  final Map<String, dynamic> it;
  final int kind;
  final bool busy;
  final Future<void> Function(Map<String, dynamic>, int, bool) onAct;
  final void Function(Map<String, dynamic>, int) onInspect;
  const _ItemCard({required this.it, required this.kind, required this.busy, required this.onAct, required this.onInspect});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final signup = kind == 0;
    final sms = kind == 2;
    final sub = it['subdomain'].toString();
    final small = OutlinedButton.styleFrom(minimumSize: const Size(0, 42), padding: const EdgeInsets.symmetric(horizontal: 8), textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500));
    return Padding(
      padding: EdgeInsets.zero,
      child: AppCard(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              AccentIcon(Icons.apartment, color: cs.primary, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(it['school'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
                  if (sub.isNotEmpty) Text('$sub.recordly.ng', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                  const SizedBox(height: 2),
                  Text(
                    sms
                        ? '${_i(it['units'])} SMS units  |  ${naira(_d(it['amount']))}  |  ${ageLabel(_i(it['age_minutes']))}'
                        : signup
                        ? 'Plan: ${it['plan']}  |  ${naira(_d(it['amount']))}  |  ${ageLabel(_i(it['age_minutes']))}'
                        : '${it['type']}: ${it['plan']}  |  ${naira(_d(it['amount']))}  |  ${ageLabel(_i(it['age_minutes']))}',
                    style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                  ),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            if (busy)
              const Center(child: Padding(padding: EdgeInsets.all(6), child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))))
            else
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: small.copyWith(foregroundColor: const WidgetStatePropertyAll(_green), side: WidgetStatePropertyAll(BorderSide(color: _green.withValues(alpha: 0.5)))),
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('Approve'),
                    onPressed: () => onAct(it, kind, true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: small.copyWith(foregroundColor: const WidgetStatePropertyAll(_red), side: WidgetStatePropertyAll(BorderSide(color: _red.withValues(alpha: 0.5)))),
                    icon: const Icon(Icons.close, size: 18),
                    label: Text(signup ? 'Reject' : 'Decline'),
                    onPressed: () => onAct(it, kind, false),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: small,
                    icon: const Icon(Icons.visibility_outlined, size: 18),
                    label: const Text('Inspect'),
                    onPressed: () => onInspect(it, kind),
                  ),
                ),
              ]),
          ]),
        ),
      ),
    );
  }
}
