import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'page_hero.dart';
import 'plan_picker.dart';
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
        builder: (c) => Dialog(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Align(alignment: Alignment.centerRight, child: InkWell(customBorder: const CircleBorder(), onTap: () => Navigator.pop(c), child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close, size: 20)))),
              Center(child: PopIn(child: Image.asset('assets/images/trial_3d.png', height: 84, fit: BoxFit.contain))),
              const SizedBox(height: 8),
              const Text('Code Generated', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text('Trial code created successfully.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Theme.of(c).colorScheme.onSurfaceVariant)),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), color: kSaPurple.withValues(alpha: 0.08), border: Border.all(color: kSaPurple.withValues(alpha: 0.5))),
                child: Row(children: [
                  Expanded(child: Center(child: SelectableText(code, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 3, color: Color(0xFF2A0E78))))),
                  InkWell(customBorder: const CircleBorder(), onTap: () => copyText(c, code, 'Code copied'), child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.copy_rounded, size: 20, color: kSaPurple))),
                ]),
              ),
              const SizedBox(height: 10),
              Center(child: StatusChip('$days day(s) trial', kSaPurple)),
              const SizedBox(height: 16),
              Row(children: [
                Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46), foregroundColor: kSaPurple, side: const BorderSide(color: kSaPurple), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), onPressed: () => Navigator.pop(c), child: const Text('Close'))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), onPressed: () => copyText(c, code, 'Code copied'), child: const Text('Copy Code'))),
              ]),
            ]),
          ),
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
    return HeroScaffold(
      title: 'Trial Codes',
      subtitle: 'Generate and manage trial access',
      image: 'assets/images/trial_3d.png',
      imageWidth: 135,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(trialCodesProvider);
          ref.invalidate(plansProvider);
          try {
            await ref.read(trialCodesProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
          children: [
            AppCard(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Row(children: [
                    Icon(Icons.bolt_rounded, color: kCrown, size: 22),
                    SizedBox(width: 6),
                    Text('Generate new code', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  ]),
                  const SizedBox(height: 4),
                  Text('Codes let a school test a plan for free. Each code works once.', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                  const SizedBox(height: 14),
                  if (plansAsync.hasError)
                    ErrorBox('Could not load plans.', onRetry: () => ref.invalidate(plansProvider))
                  else
                    PlanPickField(plans: plans, value: _plan, onChanged: (v) => setState(() => _plan = v)),
                  const SizedBox(height: 12),
                  TextField(controller: _days, onChanged: (_) => setState(() {}), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Trial duration (days)', prefixIcon: Icon(Icons.calendar_month_outlined, size: 20))),
                  const SizedBox(height: 10),
                  Row(children: [
                    for (final n in [7, 14, 30])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => setState(() => _days.text = '$n'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              color: _days.text.trim() == '$n' ? kSaPurple : null,
                              border: Border.all(color: _days.text.trim() == '$n' ? kSaPurple : cs.outlineVariant),
                            ),
                            child: Text('$n days', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _days.text.trim() == '$n' ? Colors.white : cs.onSurface)),
                          ),
                        ),
                      ),
                  ]),
                  const SizedBox(height: 14),
                  GradButton(label: 'Generate Code', icon: Icons.bolt_rounded, busy: _busy, onPressed: _generate),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
              child: Row(children: [
                const Text('Recent codes', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const Spacer(),
                if (codes.valueOrNull != null) Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), decoration: BoxDecoration(color: kSaPurple.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)), child: Text('${codes.valueOrNull!.length}', style: const TextStyle(color: kSaPurple, fontWeight: FontWeight.w700, fontSize: 12))),
              ]),
            ),
            codes.when(
              loading: () => const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load codes.', onRetry: () => ref.invalidate(trialCodesProvider)),
              data: (list) => list.isEmpty
                  ? AppCard(child: Padding(padding: const EdgeInsets.all(26), child: Center(child: Text('No codes yet.', style: TextStyle(color: cs.onSurfaceVariant)))))
                  : Column(children: [
                      for (final c in list)
                        AppCard(
                          child: ListTile(
                            contentPadding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                            leading: const Tile3D(Icons.confirmation_number_rounded, color: Color(0xFF7B52EE), size: 38),
                            title: Text(c['code'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.2, fontSize: 14)),
                            subtitle: Text('${_i(c['days'])} days - ${planOpts[c['plan']] ?? c['plan']}\n${fmtDate(c['created_at'].toString())}', style: const TextStyle(fontSize: 11.5, height: 1.3)),
                            isThreeLine: true,
                            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                              StatusChip(c['status'] == 'active' ? 'Unused' : 'Used', c['status'] == 'active' ? const Color(0xFF1E9E6A) : const Color(0xFF8A8FA3)),
                              IconButton(icon: const Icon(Icons.copy_rounded, size: 19), onPressed: () => copyText(context, c['code'].toString(), 'Code copied')),
                            ]),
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
