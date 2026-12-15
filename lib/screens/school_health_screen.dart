import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/anim.dart';
import '../core/api.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'page_hero.dart';
import 'widgets.dart';

/// Read-only scan of every school (website: School tools > Health scan). Nothing is changed in any school.
class SchoolHealthScreen extends ConsumerStatefulWidget {
  const SchoolHealthScreen({super.key});

  @override
  ConsumerState<SchoolHealthScreen> createState() => _SchoolHealthScreenState();
}

class _SchoolHealthScreenState extends ConsumerState<SchoolHealthScreen> {
  bool _busy = false;
  String? _error;
  int? _scanned, _total;
  List<Map<String, dynamic>>? _findings;
  String? _filter; // a finding title, or null for all

  Future<void> _scan() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'health/scan', body: {}, timeout: const Duration(minutes: 4)) as Map);
      _scanned = (d['scanned'] as num?)?.toInt() ?? 0;
      _total = (d['total'] as num?)?.toInt() ?? 0;
      _filter = null;
      _findings = ((d['findings'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _badge(List<Map<String, dynamic>> g) {
    final bad = g.any((f) => f['title'] == 'Could not scan') || g.length >= 4;
    final color = bad ? Colors.red.shade400 : Colors.orange.shade700;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.18), borderRadius: BorderRadius.circular(20)),
      child: Text('${g.length}', style: TextStyle(color: color, fontWeight: FontWeight.w700)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final findings = _findings;
    // categories with the number of schools that have them
    final cats = <String, Set<int>>{};
    for (final f in findings ?? const <Map<String, dynamic>>[]) {
      cats.putIfAbsent(f['title'].toString(), () => <int>{}).add((f['school_id'] as num).toInt());
    }
    // group by school, only the chosen category, worst school first
    final groups = <int, List<Map<String, dynamic>>>{};
    for (final f in findings ?? const <Map<String, dynamic>>[]) {
      if (_filter != null && f['title'] != _filter) continue;
      groups.putIfAbsent((f['school_id'] as num).toInt(), () => []).add(f);
    }
    final schoolCount = {for (final f in findings ?? const <Map<String, dynamic>>[]) f['school_id']}.length;
    final ordered = groups.values.toList()
      ..sort((a, b) {
        final c = b.length.compareTo(a.length);
        return c != 0 ? c : a.first['school'].toString().compareTo(b.first['school'].toString());
      });
    return HeroScaffold(
      title: 'School Health Scan',
      subtitle: 'Check every school for structure problems',
      image: 'assets/images/health_3d.png',
      imageWidth: 135,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
        const SizedBox(height: 8),
        if (findings == null) ...[
          AppCard(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(children: [
                for (final c in const [
                  (Icons.event_busy_rounded, 'Terms outside their session'),
                  (Icons.calendar_month_rounded, 'Terms with no dates'),
                  (Icons.layers_rounded, 'Duplicate class names'),
                  (Icons.menu_book_rounded, 'Duplicate subjects'),
                  (Icons.groups_rounded, 'No or several current sessions'),
                  (Icons.layers_rounded, 'A current session with no class lists'),
                  (Icons.bar_chart_rounded, 'Scores that belong to no session'),
                ])
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(color: kSaPurple.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
                    child: Row(children: [
                      Icon(c.$1, size: 20, color: kSaPurple),
                      const SizedBox(width: 12),
                      Expanded(child: Text(c.$2, style: const TextStyle(fontSize: 13.5))),
                    ]),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: kSaPurple.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Tile3D(Icons.info_outline_rounded, color: kSaPurple, size: 38),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Important', style: TextStyle(fontWeight: FontWeight.w700, color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFC9B8FF) : kSaPurple)),
                const SizedBox(height: 2),
                const Text('It only reads and reports problems. Nothing is changed.', style: TextStyle(fontSize: 13)),
              ])),
            ]),
          ),
          const SizedBox(height: 14),
        ],
        GradButton(label: findings == null ? 'Run Scan' : 'Scan Again', icon: Icons.search, busy: _busy, onPressed: _busy ? null : _scan),
        const SizedBox(height: 14),
        if (_error != null) ErrorBox(_error!, onRetry: _scan),
        if (findings != null) ...[
          Text('Scanned $_scanned of $_total school(s). ${findings.length} finding(s) in $schoolCount school(s).', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          if (findings.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Icon(Icons.check_circle, color: Colors.green.shade600),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('No problems found.')),
                ]),
              ),
            ),
          if (cats.isNotEmpty)
            Wrap(spacing: 8, runSpacing: 6, children: [
              ChoiceChip(label: Text('All ($schoolCount)'), selected: _filter == null, onSelected: (_) => setState(() => _filter = null)),
              for (final e in cats.entries)
                ChoiceChip(label: Text('${e.key} (${e.value.length})'), selected: _filter == e.key, onSelected: (_) => setState(() => _filter = _filter == e.key ? null : e.key)),
            ]),
          const SizedBox(height: 10),
          for (final g in ordered)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    key: PageStorageKey<String>('school-${g.first['school_id']}-${_filter ?? 'all'}'),
                    initiallyExpanded: false,
                    tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    title: Text(g.first['school'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    subtitle: Text(g.first['subdomain'].toString(), style: TextStyle(color: cs.outline, fontSize: 12)),
                    trailing: _badge(g),
                    children: [
                      for (final f in g) ...[
                        const Divider(height: 16),
                        Row(children: [
                          Icon(f['title'] == 'Could not scan' ? Icons.error_outline : Icons.warning_amber_rounded, size: 18, color: f['title'] == 'Could not scan' ? cs.error : Colors.orange.shade700),
                          const SizedBox(width: 8),
                          Expanded(child: Text(f['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w600))),
                        ]),
                        const SizedBox(height: 4),
                        Text(f['detail'].toString(), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          if (findings.isNotEmpty)
            Text('Tap a school to see its problems. To fix one, use School Tools.', style: TextStyle(color: cs.outline, fontSize: 12)),
        ],
      ]),
    );
  }
}
