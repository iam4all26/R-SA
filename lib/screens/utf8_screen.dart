import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/anim.dart';
import '../core/api.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'page_hero.dart';
import 'school_actions.dart';
import 'widgets.dart';

int _n(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

/// Makes text columns of chosen tables utf8mb4 so Arabic and other scripts can be saved (same tool as the website page).
class Utf8Screen extends ConsumerStatefulWidget {
  const Utf8Screen({super.key});

  @override
  ConsumerState<Utf8Screen> createState() => _Utf8ScreenState();
}

class _Utf8ScreenState extends ConsumerState<Utf8Screen> {
  List<Map<String, dynamic>> _schools = [];
  List<Map<String, dynamic>> _tables = [];
  final Set<String> _picked = {};
  int? _school; // 0 = every school
  bool _loading = true, _busy = false, _backup = false;
  String? _error;
  List<Map<String, dynamic>> _results = [];

  @override
  void initState() {
    super.initState();
    _loadSchools();
  }

  Future<void> _loadSchools() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'school-tools/schools') as Map);
      _schools = [for (final e in d['schools'] as List) Map<String, dynamic>.from(e as Map)];
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _choose(int? id) async {
    setState(() {
      _school = id;
      _results = [];
      _tables = [];
      _error = null;
    });
    if (id == null) return;
    setState(() => _loading = true);
    try {
      // for "every school" the table list comes from the first school; the status chips are only shown for one school
      final probe = id == 0 ? (_schools.isEmpty ? 0 : _n(_schools.first['id'])) : id;
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'utf8/status', query: {'school_id': probe}) as Map);
      _tables = [for (final e in d['tables'] as List) Map<String, dynamic>.from(e as Map)];
      _picked
        ..clear()
        ..addAll([for (final t in _tables) if (t['default'] == true) t['key'].toString()]);
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _apply() async {
    final all = _school == 0;
    final ok = await confirm(context, all ? 'Convert EVERY school?' : 'Convert this school?',
        'The ticked tables will be changed to full UTF-8. Existing text is kept. Text already saved as "?" cannot be recovered.', 'Convert');
    if (!ok) return;
    setState(() {
      _busy = true;
      _results = [];
    });
    try {
      final d = Map<String, dynamic>.from(await ref
          .read(sessionProvider.notifier)
          .call('POST', 'utf8/apply', body: {'school_id': _school, 'tables': _picked.toList(), 'backup_done': true}, timeout: const Duration(minutes: 5)) as Map);
      _results = [for (final e in d['results'] as List) Map<String, dynamic>.from(e as Map)];
      if (_school != 0) await _choose(_school);
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not converted', e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final single = _school != null && _school != 0;
    return HeroScaffold(
      title: 'Arabic / UTF-8',
      subtitle: 'Let a school save Arabic and other scripts',
      image: 'assets/images/tools_3d.png',
      imageWidth: 125,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
        Text('Old school databases show Arabic as "????". This converts the tables you tick. Take a database backup first.', style: TextStyle(color: cs.outline, fontSize: 13)),
        const SizedBox(height: 14),
        if (_error != null) ErrorBox(_error!, onRetry: _school == null ? _loadSchools : () => _choose(_school)),
        PickField<int>(
          label: 'School',
          value: _school,
          options: {0: 'Every school', for (final s in _schools) _n(s['id']): '${s['name']} (${s['subdomain']})'},
          onChanged: _choose,
        ),
        if (_loading) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
        if (!_loading && _tables.isNotEmpty) ...[
          const SectionTitle('Tables'),
          AppCard(
            child: Column(children: [
              for (final t in _tables)
                CheckboxListTile(
                  value: _picked.contains(t['key']),
                  onChanged: (v) => setState(() => v == true ? _picked.add(t['key'].toString()) : _picked.remove(t['key'])),
                  title: Text('${t['label']}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  subtitle: Text(t['key'].toString(), style: const TextStyle(fontSize: 11.5)),
                  secondary: !single
                      ? null
                      : (t['columns'] == null
                          ? const StatusChip('Not here', Color(0xFF8A8FA3))
                          : (_n(t['columns']) > 0 ? StatusChip('${_n(t['columns'])} to convert', const Color(0xFFE8890C)) : const StatusChip('UTF-8', Color(0xFF1E9E6A)))),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          CheckboxListTile(
            value: _backup,
            onChanged: (v) => setState(() => _backup = v == true),
            title: const Text('I have taken a database backup.', style: TextStyle(fontSize: 14)),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          const SizedBox(height: 10),
          GradButton(
            label: _busy ? 'Converting...' : (_school == 0 ? 'Convert all schools' : 'Convert this school'),
            icon: Icons.translate,
            busy: _busy,
            onPressed: (_backup && _picked.isNotEmpty) ? _apply : null,
          ),
        ],
        for (final r in _results) ...[
          const SizedBox(height: 14),
          AppCard(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r['school'].toString(), style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                for (final l in (r['lines'] as List)) Text('- $l', style: TextStyle(fontSize: 12.5, color: l.toString().contains('FAILED') || l.toString().startsWith('Could not') ? Colors.red.shade600 : null)),
              ]),
            ),
          ),
        ],
      ]),
    );
  }
}
