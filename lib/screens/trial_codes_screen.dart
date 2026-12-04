import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

class TrialCodesScreen extends ConsumerStatefulWidget {
  const TrialCodesScreen({super.key});

  @override
  ConsumerState<TrialCodesScreen> createState() => _TrialCodesScreenState();
}

class _TrialCodesScreenState extends ConsumerState<TrialCodesScreen> {
  String? _plan;
  final _days = TextEditingController(text: '7');
  bool _busy = false;

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final days = int.tryParse(_days.text.trim()) ?? 0;
    if (_plan == null || days < 1 || days > 365) {
      await showMessage(context, 'Check the details', 'Choose a plan and a duration between 1 and 365 days.');
      return;
    }
    setState(() => _busy = true);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'trial_codes/generate', body: {'plan': _plan, 'days': days}) as Map);
      ref.invalidate(trialCodesProvider);
      if (!mounted) return;
      final code = d['code'].toString();
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Code generated'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            SelectableText(code, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w500, letterSpacing: 3)),
            const SizedBox(height: 6),
            Text('$days day(s) trial'),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close')),
            FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(110, 44)), onPressed: () => copyText(c, code, 'Code copied'), child: const Text('Copy')),
          ],
        ),
      );
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not done', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final plansAsync = ref.watch(plansProvider);
    final codes = ref.watch(trialCodesProvider);
    final plans = plansAsync.valueOrNull ?? const <Map<String, dynamic>>[];
    final planOpts = <String, String>{for (final p in plans) p['slug'].toString(): p['name'].toString()};
    return Scaffold(
      appBar: brandBar(context, back: true, title: 'Trial Codes'),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(trialCodesProvider);
          ref.invalidate(plansProvider);
          try {
            await ref.read(trialCodesProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const PageHeader(showTitle: false, title: 'Trial Codes', subtitle: 'Generate and manage trial access', icon: Icons.confirmation_number_outlined),
            const SizedBox(height: 14),
            AppCard(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Text('Generate new code', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text('Codes let a school test a plan for free. Each code works once.', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                  const SizedBox(height: 14),
                  if (plansAsync.hasError)
                    ErrorBox('Could not load plans.', onRetry: () => ref.invalidate(plansProvider))
                  else
                    PickField<String>(label: 'Plan', value: _plan, options: planOpts, onChanged: (v) => setState(() => _plan = v)),
                  const SizedBox(height: 12),
                  TextField(controller: _days, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Trial duration (days)')),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    for (final n in [7, 14, 30])
                      ActionChip(label: Text('$n days'), onPressed: () => setState(() => _days.text = '$n')),
                  ]),
                  const SizedBox(height: 14),
                  GradButton(label: 'Generate Code', icon: Icons.bolt, busy: _busy, onPressed: _generate),
                ]),
              ),
            ),
            const SectionTitle('Recent codes'),
            codes.when(
              loading: () => const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load codes.', onRetry: () => ref.invalidate(trialCodesProvider)),
              data: (list) => list.isEmpty
                  ? AppCard(child: Padding(padding: const EdgeInsets.all(26), child: Center(child: Text('No codes yet.', style: TextStyle(color: cs.onSurfaceVariant)))))
                  : Column(children: [
                      for (final c in list)
                        Padding(
                          padding: EdgeInsets.zero,
                          child: AppCard(
                            child: ListTile(
                              contentPadding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
                              title: Text(c['code'].toString(), style: const TextStyle(fontWeight: FontWeight.w500, letterSpacing: 1.5, fontSize: 16)),
                              subtitle: Text('${_i(c['days'])} days - ${planOpts[c['plan']] ?? c['plan']}  |  ${fmtDate(c['created_at'].toString())}'),
                              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                                StatusChip(c['status'] == 'active' ? 'Unused' : 'Used', c['status'] == 'active' ? const Color(0xFF1E9E6A) : const Color(0xFF8A8FA3)),
                                IconButton(icon: const Icon(Icons.copy, size: 20), onPressed: () => copyText(context, c['code'].toString(), 'Code copied')),
                              ]),
                            ),
                          ),
                        ),
                    ]),
            ),
          ],
        ),
      ),
    );
  }
}
