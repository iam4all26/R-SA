import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/session.dart';
import 'brand.dart';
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

  Future<void> _scan() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'health/scan', body: {}, timeout: const Duration(minutes: 4)) as Map);
      _scanned = (d['scanned'] as num?)?.toInt() ?? 0;
      _total = (d['total'] as num?)?.toInt() ?? 0;
      _findings = ((d['findings'] as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final findings = _findings;
    // group the findings by school, keeping the server order (schools A-Z)
    final groups = <int, List<Map<String, dynamic>>>{};
    for (final f in findings ?? const <Map<String, dynamic>>[]) {
      groups.putIfAbsent((f['school_id'] as num).toInt(), () => []).add(f);
    }
    return Scaffold(
      appBar: brandBar(context, back: true, title: 'School Health Scan'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
        const PageHeader(showTitle: false, title: 'School Health Scan', subtitle: 'Check every school for structure problems', icon: Icons.health_and_safety_outlined),
        const SizedBox(height: 8),
        Text(
          'Looks for terms outside their session, terms with no dates, duplicate class names, duplicate subjects, no or several current sessions, a current session with no class lists, and scores that belong to no session. It only reads. Nothing is changed.',
          style: TextStyle(color: cs.outline, fontSize: 13),
        ),
        const SizedBox(height: 14),
        GradButton(label: findings == null ? 'Run Scan' : 'Scan Again', icon: Icons.search, busy: _busy, onPressed: _busy ? null : _scan),
        const SizedBox(height: 14),
        if (_error != null) ErrorBox(_error!, onRetry: _scan),
        if (findings != null) ...[
          Text('Scanned $_scanned of $_total school(s). ${findings.length} finding(s) in ${groups.length} school(s).', style: const TextStyle(fontWeight: FontWeight.w600)),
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
          for (final g in groups.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(g.first['school'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                    Text(g.first['subdomain'].toString(), style: TextStyle(color: cs.outline, fontSize: 12)),
                    for (final f in g) ...[
                      const Divider(height: 20),
                      Row(children: [
                        Icon(f['title'] == 'Could not scan' ? Icons.error_outline : Icons.warning_amber_rounded, size: 18, color: f['title'] == 'Could not scan' ? cs.error : Colors.orange.shade700),
                        const SizedBox(width: 8),
                        Expanded(child: Text(f['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w600))),
                      ]),
                      const SizedBox(height: 4),
                      Text(f['detail'].toString(), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                    ],
                  ]),
                ),
              ),
            ),
          if (findings.isNotEmpty)
            Text('To fix a finding, use School tools on the website for now.', style: TextStyle(color: cs.outline, fontSize: 12)),
        ],
      ]),
    );
  }
}
