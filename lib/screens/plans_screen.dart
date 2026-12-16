import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'page_hero.dart';
import 'plan_picker.dart' show kCrown;
import 'school_actions.dart';
import 'widgets.dart';

double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

class PlansScreen extends ConsumerWidget {
  const PlansScreen({super.key});

  Future<void> _post(BuildContext context, WidgetRef ref, String path, Map<String, dynamic> body) async {
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', path, body: body) as Map);
      ref.invalidate(plansProvider);
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
    } on ApiException catch (e) {
      if (context.mounted) await showMessage(context, 'Not done', e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(plansProvider);
    final cs = Theme.of(context).colorScheme;
    return HeroScaffold(
      title: 'Subscription Plans',
      subtitle: 'Manage platform plans and pricing',
      image: 'assets/images/plans_3d.png',
      imageWidth: 100,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(plansProvider);
          try {
            await ref.read(plansProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
          children: [
            Row(children: [
              Expanded(child: Text('Manage platform plans and pricing', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5))),
              const SizedBox(width: 10),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 42), padding: const EdgeInsets.symmetric(horizontal: 14), textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600), backgroundColor: kSaPurple, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PlanFormScreen())),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('New Plan'),
              ),
            ]),
            const SizedBox(height: 12),
            async.when(
              loading: () => const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load plans.', onRetry: () => ref.invalidate(plansProvider)),
              data: (plans) {
                if (plans.isEmpty) {
                  return AppCard(child: Padding(padding: const EdgeInsets.all(28), child: Center(child: Text('No plans yet.', style: TextStyle(color: cs.onSurfaceVariant)))));
                }
                return Column(children: [
                  for (final p in plans)
                    Padding(
                      padding: EdgeInsets.zero,
                      child: Opacity(
                        opacity: p['active'] == true ? 1 : 0.6,
                        child: AppCard(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                const Icon(Icons.workspace_premium_rounded, color: kCrown, size: 24),
                                const SizedBox(width: 8),
                                Expanded(child: Text(p['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
                                PopupMenuButton<String>(
                                  onSelected: (v) async {
                                    if (v == 'edit') {
                                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => PlanFormScreen(plan: p)));
                                    } else if (v == 'toggle') {
                                      _post(context, ref, 'plans/toggle', {'id': p['id']});
                                    } else if (v == 'delete') {
                                      if (await confirm(context, 'Delete plan?', 'Delete "${p['name']}"? This cannot be undone.', 'Delete', color: const Color(0xFFE5484D)) && context.mounted) {
                                        _post(context, ref, 'plans/delete', {'id': p['id']});
                                      }
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit_outlined, size: 18, color: kSaPurple), SizedBox(width: 10), Text('Edit plan')])),
                                    PopupMenuItem(value: 'toggle', child: Row(children: [Icon(p['active'] == true ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18, color: kSaPurple), const SizedBox(width: 10), Text(p['active'] == true ? 'Hide plan' : 'Show plan')])),
                                    const PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline, size: 18, color: Color(0xFFE5484D)), SizedBox(width: 10), Text('Delete plan', style: TextStyle(color: Color(0xFFE5484D)))])),
                                  ],
                                ),
                              ]),
                              Text.rich(TextSpan(children: [
                                TextSpan(text: naira(_d(p['price'])), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: kSaPurple)),
                                TextSpan(text: p['duration'] == 'sessional' ? ' / Year' : ' / Term', style: TextStyle(color: cs.onSurfaceVariant)),
                              ])),
                              if (p['description'].toString().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(p['description'].toString(), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5))),
                              const SizedBox(height: 8),
                              for (final f in p['features'].toString().split('\n').where((x) => x.trim().isNotEmpty).take(5))
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 3),
                                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    const Icon(Icons.check_circle, size: 15, color: Color(0xFF1E9E6A)),
                                    const SizedBox(width: 8),
                                    Expanded(child: Text(f.trim(), style: const TextStyle(fontSize: 12.5))),
                                  ]),
                                ),
                              const SizedBox(height: 8),
                              Wrap(spacing: 6, runSpacing: 4, children: [
                                StatusChip(p['active'] == true ? 'Active' : 'Hidden', p['active'] == true ? const Color(0xFF1E9E6A) : const Color(0xFFE8890C)),
                                StatusChip('${_i(p['schools'])} school(s)', cs.primary),
                              ]),
                            ]),
                          ),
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
}

class PlanFormScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? plan;
  const PlanFormScreen({super.key, this.plan});

  @override
  ConsumerState<PlanFormScreen> createState() => _PlanFormScreenState();
}

class _PlanFormScreenState extends ConsumerState<PlanFormScreen> {
  late final _name = TextEditingController(text: widget.plan?['name']?.toString() ?? '');
  late final _slug = TextEditingController(text: widget.plan?['slug']?.toString() ?? '');
  late final _price = TextEditingController(text: widget.plan == null ? '' : _d(widget.plan!['price']).toStringAsFixed(0));
  late final _desc = TextEditingController(text: widget.plan?['description']?.toString() ?? '');
  late final _features = TextEditingController(text: widget.plan?['features']?.toString() ?? '');
  late String _duration = widget.plan?['duration']?.toString() == 'sessional' ? 'sessional' : 'termly';
  bool _dirty = false;
  bool _busy = false;

  bool get _editing => widget.plan != null;
  bool get _slugLocked => _editing && _i(widget.plan!['schools']) > 0;

  @override
  void dispose() {
    for (final c in [_name, _slug, _price, _desc, _features]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'plans/save', body: {
        if (_editing) 'id': widget.plan!['id'],
        'name': _name.text.trim(),
        'slug': _slug.text.trim().toLowerCase(),
        'price': _price.text.trim(),
        'duration': _duration,
        'description': _desc.text.trim(),
        'features': _features.text.trim(),
      }) as Map);
      ref.invalidate(plansProvider);
      _dirty = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
        Navigator.of(context).pop();
      }
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not saved', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _d0() => setState(() => _dirty = true);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirm(context, 'Discard changes?', 'You have changes that are not saved.', 'Discard') && context.mounted) Navigator.of(context).pop();
      },
      child: HeroScaffold(
        title: _editing ? 'Edit Plan' : 'Create Plan',
        subtitle: 'Name, price and what the plan includes',
        image: 'assets/images/plans_3d.png',
        imageWidth: 100,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
          children: [
            const SizedBox(height: 4),
            TextField(controller: _name, onChanged: (_) => _d0(), textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Plan name', hintText: 'e.g. Standard Termly')),
            const SizedBox(height: 12),
            TextField(
              controller: _slug,
              readOnly: _slugLocked,
              autocorrect: false,
              onChanged: (_) => _d0(),
              decoration: InputDecoration(
                labelText: 'Plan ID (slug)',
                hintText: 'e.g. standard_termly',
                helperText: _slugLocked ? 'Locked - ${_i(widget.plan!['schools'])} school(s) are on this plan' : 'Letters, numbers, - and _ only',
                suffixIcon: _slugLocked ? const Icon(Icons.lock_outline) : null,
              ),
            ),
            const SizedBox(height: 12),
            TextField(controller: _price, onChanged: (_) => _d0(), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Price (₦)')),
            const SizedBox(height: 12),
            PickField<String>(
              label: 'Billing period',
              value: _duration,
              options: const {'termly': 'Termly (4 months)', 'sessional': 'Sessional (1 year)'},
              onChanged: (v) => setState(() { _duration = v; _dirty = true; }),
            ),
            const SizedBox(height: 12),
            TextField(controller: _desc, onChanged: (_) => _d0(), decoration: const InputDecoration(labelText: 'Short description', hintText: 'e.g. For small schools')),
            const SizedBox(height: 12),
            TextField(
              controller: _features,
              onChanged: (_) => _d0(),
              minLines: 4,
              maxLines: 10,
              decoration: const InputDecoration(labelText: 'Features', hintText: 'One feature per line', alignLabelWithHint: true),
            ),
            const SizedBox(height: 6),
            Text('The plan ID is used by the system to match schools to this plan.', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            const SizedBox(height: 18),
            GradButton(label: _editing ? 'Save plan' : 'Create plan', icon: Icons.save_outlined, busy: _busy, onPressed: _dirty ? _save : null),
          ],
        ),
      ),
    );
  }
}
