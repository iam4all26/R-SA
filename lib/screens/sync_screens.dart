import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'page_hero.dart';
import 'widgets.dart';

List<Map<String, dynamic>> _maps(dynamic l) => ((l as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

Future<List<Map<String, dynamic>>> _loadSchools(WidgetRef ref) async {
  final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'school-tools/schools') as Map);
  return _maps(d['schools']);
}

Widget _note(BuildContext context, String text) => Text(text, style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13));

Widget _resultCard(BuildContext context, String title, String sub, List<String> lines, {bool error = false}) {
  final cs = Theme.of(context).colorScheme;
  return Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(error ? Icons.error_outline : Icons.check_circle_outline, size: 18, color: error ? cs.error : Colors.green.shade600),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
          if (sub.isNotEmpty) Padding(padding: const EdgeInsets.only(left: 26, top: 2), child: Text(sub, style: TextStyle(color: cs.outline, fontSize: 12))),
          for (final l in lines) Padding(padding: const EdgeInsets.only(left: 26, top: 4), child: Text(l, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13))),
        ]),
      ),
    ),
  );
}

// ======================================================================================  Smart Schema Sync

/// Website: Smart Schema Sync. Scan is read-only. Apply creates missing tables (CREATE TABLE IF NOT EXISTS) and adds missing columns
/// (ALTER TABLE ADD COLUMN), exactly like the website tool.
class SchemaSyncScreen extends ConsumerStatefulWidget {
  const SchemaSyncScreen({super.key});

  @override
  ConsumerState<SchemaSyncScreen> createState() => _SchemaSyncScreenState();
}

class _SchemaSyncScreenState extends ConsumerState<SchemaSyncScreen> {
  bool _busy = false;
  String? _error, _progress;
  List<Map<String, dynamic>> _schools = [];
  final List<Map<String, dynamic>> _scan = []; // one per school: {school, tables, columns, error}
  final List<Map<String, dynamic>> _done = [];
  bool _scanned = false;

  Future<Map<String, dynamic>> _post(String path, int id) async =>
      Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', path, body: {'school_id': id}, timeout: const Duration(minutes: 3)) as Map);

  Future<void> _runScan() async {
    setState(() {
      _busy = true;
      _error = null;
      _scan.clear();
      _done.clear();
      _scanned = false;
    });
    try {
      _schools = await _loadSchools(ref);
      for (var n = 0; n < _schools.length; n++) {
        final s = _schools[n];
        if (mounted) setState(() => _progress = 'Scanning ${n + 1} of ${_schools.length}: ${s['name']}');
        try {
          final d = await _post('schema-sync/scan', _i(s['id']));
          _scan.add({'school': s, 'tables': List<String>.from((d['missing_tables'] as List?) ?? const []), 'columns': _maps(d['missing_columns']), 'error': null});
        } on ApiException catch (e) {
          _scan.add({'school': s, 'tables': <String>[], 'columns': <Map<String, dynamic>>[], 'error': e.message});
        }
      }
      _scanned = true;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() {
      _busy = false;
      _progress = null;
    });
  }

  bool _needs(Map<String, dynamic> r) => r['error'] == null && ((r['tables'] as List).isNotEmpty || (r['columns'] as List).isNotEmpty);

  Future<void> _apply() async {
    final todo = _scan.where(_needs).toList();
    if (todo.isEmpty) return;
    final ok = await confirm(context, 'Apply to ${todo.length} school(s)?',
        'This creates the missing tables and adds the missing columns in each listed school database (ALTER TABLE ADD COLUMN, the same as the website tool). Nothing is dropped or changed. Take a backup first if you have not.', 'Apply');
    if (!ok) return;
    setState(() {
      _busy = true;
      _done.clear();
    });
    for (var n = 0; n < todo.length; n++) {
      final s = Map<String, dynamic>.from(todo[n]['school'] as Map);
      if (mounted) setState(() => _progress = 'Applying ${n + 1} of ${todo.length}: ${s['name']}');
      try {
        final d = await _post('schema-sync/run', _i(s['id']));
        _done.add({'school': s, 'lines': List<String>.from((d['actions'] as List?) ?? const []), 'error': false});
      } on ApiException catch (e) {
        _done.add({'school': s, 'lines': [e.message], 'error': true});
      }
    }
    if (mounted) setState(() {
      _busy = false;
      _progress = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final need = _scan.where(_needs).toList();
    return HeroScaffold(
      title: 'Smart Schema Sync',
      subtitle: 'Bring every school database up to the master structure',
      image: 'assets/images/sync_3d.png',
      imageWidth: 125,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
        const SizedBox(height: 8),
        _note(context, 'Scan checks every school (any status) for missing tables and for the columns added in recent updates. It only reads. Apply then creates the missing tables and adds the missing columns, school by school.'),
        const SizedBox(height: 14),
        GradButton(label: _scanned ? 'Scan Again' : 'Scan All Schools', icon: Icons.search, busy: _busy && _done.isEmpty && !_scanned, onPressed: _busy ? null : _runScan),
        if (_progress != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_progress!, style: const TextStyle(fontWeight: FontWeight.w600))),
        const SizedBox(height: 14),
        if (_error != null) ErrorBox(_error!, onRetry: _runScan),
        if (_scanned) ...[
          Text('${_scan.length} school(s) scanned. ${need.length} need changes.', style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          if (need.isNotEmpty && _done.isEmpty) ...[
            GradButton(label: 'Apply to ${need.length} School(s)', icon: Icons.play_arrow, busy: _busy, onPressed: _busy ? null : _apply),
            const SizedBox(height: 12),
          ],
          for (final r in _scan)
            if (r['error'] != null)
              _resultCard(context, (r['school'] as Map)['name'].toString(), 'Could not scan', [r['error'].toString()], error: true)
            else if (_needs(r))
              _resultCard(context, (r['school'] as Map)['name'].toString(), (r['school'] as Map)['status'].toString(), [
                if ((r['tables'] as List).isNotEmpty) 'Missing tables: ${(r['tables'] as List).join(', ')}',
                for (final c in (r['columns'] as List)) "Missing column ${(c as Map)['table']}.${c['column']}",
              ]),
          if (need.isEmpty) _resultCard(context, 'All schools are up to date', '', const []),
        ],
        if (_done.isNotEmpty) ...[
          const SizedBox(height: 10),
          const SectionTitle('Result'),
          for (final r in _done) _resultCard(context, (r['school'] as Map)['name'].toString(), '', List<String>.from(r['lines'] as List), error: r['error'] == true),
        ],
      ]),
    );
  }
}

// ======================================================================================  Global Registry Backfill

/// Website: Global Registry Backfill. Copies each school's type, motto, assessment type, current session and admin username into
/// the global tenants table. Nothing inside a school is changed.
class RegistryBackfillScreen extends ConsumerStatefulWidget {
  const RegistryBackfillScreen({super.key});

  @override
  ConsumerState<RegistryBackfillScreen> createState() => _RegistryBackfillScreenState();
}

class _RegistryBackfillScreenState extends ConsumerState<RegistryBackfillScreen> {
  bool _busy = false;
  String? _error, _progress;
  final List<Map<String, dynamic>> _results = [];

  Future<void> _run() async {
    final ok = await confirm(context, 'Run for all schools?',
        'This reads each school (type, motto, assessment type, current session, admin username) and updates its record in the global school list. Nothing inside a school is changed.', 'Run');
    if (!ok) return;
    setState(() {
      _busy = true;
      _error = null;
      _results.clear();
    });
    try {
      final schools = await _loadSchools(ref);
      for (var n = 0; n < schools.length; n++) {
        final s = schools[n];
        if (mounted) setState(() => _progress = 'Syncing ${n + 1} of ${schools.length}: ${s['name']}');
        try {
          final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'registry-backfill/run', body: {'school_id': _i(s['id'])}, timeout: const Duration(minutes: 2)) as Map);
          final v = Map<String, dynamic>.from(d['values'] as Map);
          _results.add({
            'name': s['name'],
            'status': s['status'],
            'error': false,
            'lines': [
              'Type: ${v['school_type'] ?? '-'}',
              'Session: ${v['current_session'] ?? '-'}',
              'Admin: ${v['admin_username'] ?? '-'}',
              ...List<String>.from((d['notes'] as List?) ?? const []),
            ],
          });
        } on ApiException catch (e) {
          _results.add({'name': s['name'], 'status': s['status'], 'error': true, 'lines': [e.message]});
        }
      }
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() {
      _busy = false;
      _progress = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final failed = _results.where((r) => r['error'] == true).length;
    return HeroScaffold(
      title: 'Global Registry Backfill',
      subtitle: 'Refresh the global school list from each school',
      image: 'assets/images/backfill_3d.png',
      imageWidth: 125,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: kSaPurple.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
          child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Tile3D(Icons.upload_rounded, color: kSaPurple, size: 40),
            SizedBox(width: 12),
            Expanded(child: Text('Use this after Smart Schema Sync so older schools show their type, current session and admin username in the global list.', style: TextStyle(fontSize: 13.5, height: 1.35))),
          ]),
        ),
        const SizedBox(height: 14),
        GradButton(label: _results.isEmpty ? 'Run For All Schools' : 'Run Again', icon: Icons.play_arrow, busy: _busy, onPressed: _busy ? null : _run),
        if (_progress != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_progress!, style: const TextStyle(fontWeight: FontWeight.w600))),
        const SizedBox(height: 14),
        if (_error != null) ErrorBox(_error!, onRetry: _run),
        if (_results.isNotEmpty && !_busy) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('${_results.length - failed} synced, $failed failed.', style: const TextStyle(fontWeight: FontWeight.w600))),
        for (final r in _results) _resultCard(context, r['name'].toString(), r['status'].toString(), List<String>.from(r['lines'] as List), error: r['error'] == true),
      ]),
    );
  }
}

// ======================================================================================  Passport Migration

/// Website: Passport Migration. Moves a school's loose passports into its own folder. Student ids repeat across schools, so
/// files that another school also has an id for are marked and start unselected.
class PassportMigrationScreen extends ConsumerStatefulWidget {
  const PassportMigrationScreen({super.key});

  @override
  ConsumerState<PassportMigrationScreen> createState() => _PassportMigrationScreenState();
}

class _PassportMigrationScreenState extends ConsumerState<PassportMigrationScreen> {
  List<Map<String, dynamic>> _schools = [];
  int? _school;
  bool _loading = true, _busy = false;
  String? _error, _info;
  Map<String, dynamic>? _meta;
  List<Map<String, dynamic>> _files = [];
  final Set<String> _sel = {};
  int _canUndo = 0;
  final Map<String, Future<Uint8List?>> _pics = {};

  /// One picture from the server (shrunk). where: root = loose file, folder = already in the school folder.
  Future<Uint8List?> _pic(String file, String where, int max) {
    return _pics.putIfAbsent('$_school|$where|$file|$max', () async {
      try {
        final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'passports/image', query: {'school_id': _school, 'file': file, 'where': where, 'max': max}, timeout: const Duration(minutes: 1)) as Map);
        return base64Decode(d['data'].toString());
      } catch (_) {
        return null;
      }
    });
  }

  Widget _img(String file, String where, int max, double size) {
    return FutureBuilder<Uint8List?>(
      future: _pic(file, where, max),
      builder: (c, snap) {
        Widget child;
        if (snap.connectionState != ConnectionState.done) {
          child = const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)));
        } else if (snap.data == null) {
          child = const Icon(Icons.broken_image_outlined);
        } else {
          child = Image.memory(snap.data!, fit: BoxFit.cover, gaplessPlayback: true);
        }
        return ClipRRect(borderRadius: BorderRadius.circular(8), child: Container(width: size, height: size, color: Theme.of(c).colorScheme.surfaceContainerHighest, child: child));
      },
    );
  }

  void _enlarge(Map<String, dynamic> f) {
    final exists = f['dest_exists'] == true;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(f['name'].toString()),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(exists ? 'Loose file (${f['filename']})' : f['filename'].toString(), style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 6),
            _img(f['filename'].toString(), 'root', 700, 260),
            if (exists) ...[
              const SizedBox(height: 14),
              const Text('Already in the school folder', style: TextStyle(fontSize: 12)),
              const SizedBox(height: 6),
              FutureBuilder<Uint8List?>(
                future: _pic(f['filename'].toString(), 'folder', 700),
                builder: (c, snap) => snap.connectionState != ConnectionState.done
                    ? const SizedBox(width: 260, height: 40, child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
                    : snap.data == null
                        ? const Text('Preview not available.')
                        : ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(snap.data!, width: 260, fit: BoxFit.cover)),
              ),
            ],
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      try {
        final l = await _loadSchools(ref);
        _schools = l.where((s) => s['status'] == 'active').toList();
      } on ApiException catch (e) {
        _error = e.message;
      }
      if (mounted) setState(() => _loading = false);
    });
  }

  Future<void> _scan() async {
    if (_school == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
      _files = [];
      _sel.clear();
    });
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'passports/scan', query: {'school_id': _school}, timeout: const Duration(minutes: 3)) as Map);
      _meta = Map<String, dynamic>.from(d['school'] as Map);
      _files = _maps(d['files']);
      _canUndo = _i(d['can_undo']);
      for (final f in _files) {
        if (_i(f['shared_with']) == 0 && f['dest_exists'] != true) _sel.add(f['filename'].toString());
      }
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _migrate() async {
    if (_sel.isEmpty) return;
    final ok = await confirm(context, 'Move ${_sel.length} passport(s)?', 'They are moved into the folder "${_meta?['folder']}" keeping its name (ID.jpg), the same as the website upload. A file that already exists there is not touched. You can undo this from here afterwards.', 'Move');
    if (!ok) return;
    setState(() => _busy = true);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'passports/migrate', body: {'school_id': _school, 'files': _sel.toList()}, timeout: const Duration(minutes: 3)) as Map);
      final sk = (d['skipped'] as List?)?.length ?? 0;
      _info = 'Moved ${_i(d['moved'])} file(s)${sk > 0 ? ', skipped $sk' : ''}.';
      await _scan();
      return;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _undo() async {
    final ok = await confirm(context, 'Undo moves?', 'Moves $_canUndo file(s) that this tool moved for this school back to the main passports folder.', 'Undo');
    if (!ok) return;
    setState(() => _busy = true);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'passports/undo', body: {'school_id': _school}, timeout: const Duration(minutes: 3)) as Map);
      final sk = (d['skipped'] as List?)?.length ?? 0;
      _info = 'Moved back ${_i(d['restored'])} file(s)${sk > 0 ? ', skipped $sk' : ''}.';
      await _scan();
      return;
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return HeroScaffold(
      title: 'Passport Migration',
      subtitle: 'Move loose passports into each school folder',
      image: 'assets/images/passport_3d.png',
      imageWidth: 150,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: kSaPurple.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
          child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Tile3D(Icons.info_outline_rounded, color: kSaPurple, size: 40),
            SizedBox(width: 12),
            Expanded(child: Text('Pick a school and scan. Passports are matched to the school by student id. Tap a picture to enlarge it. Selected files are moved into that school\'s own folder, keeping the file name. A file that already exists there is shown for preview only.', style: TextStyle(fontSize: 13, height: 1.35))),
          ]),
        ),
        const SizedBox(height: 14),
        if (_loading) const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator())),
        if (!_loading) ...[
          DropdownButtonFormField<int>(
            value: _school,
            isExpanded: true,
            decoration: InputDecoration(labelText: 'School', border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)), prefixIcon: const Padding(padding: EdgeInsets.all(8), child: Tile3D(Icons.school_rounded, color: kSaPurple, size: 34)), prefixIconConstraints: const BoxConstraints(minWidth: 52, minHeight: 34)),
            items: [for (final s in _schools) DropdownMenuItem(value: _i(s['id']), child: Text(s['name'].toString(), overflow: TextOverflow.ellipsis))],
            onChanged: _busy ? null : (v) => setState(() {
              _school = v;
              _files = [];
              _meta = null;
              _info = null;
            }),
          ),
          const SizedBox(height: 12),
          GradButton(label: 'Scan School', icon: Icons.search, busy: _busy && _files.isEmpty, onPressed: (_busy || _school == null) ? null : _scan),
        ],
        const SizedBox(height: 14),
        if (_error != null) ErrorBox(_error!, onRetry: _scan),
        if (_info != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_info!, style: TextStyle(color: Colors.green.shade600, fontWeight: FontWeight.w600))),
        if (_meta != null) ...[
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.folder_rounded, size: 38, color: Color(0xFFF2B01E)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                const TextSpan(text: 'Destination: ', style: TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: 'passports/${_meta!['folder']}/', style: const TextStyle(fontWeight: FontWeight.w700, color: kSaPurple)),
              ])),
              const SizedBox(height: 2),
              Text('${_files.length} loose file(s) match this school\'s students.', style: TextStyle(color: cs.onSurfaceVariant)),
            ])),
          ]),
          if (_files.any((f) => _i(f['shared_with']) > 0))
            Container(
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFF2B01E).withValues(alpha: 0.18), borderRadius: BorderRadius.circular(14)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Icon(Icons.error_outline_rounded, size: 22, color: Color(0xFFD98A00)),
                const SizedBox(width: 10),
                Expanded(child: Text('Files marked "also in N other school(s)" use a student id that exists in other schools too, so the picture may belong to one of them. They start unselected.', style: TextStyle(fontSize: 12.5, height: 1.35, color: cs.onSurface))),
              ]),
            ),
          const SizedBox(height: 10),
          if (_files.isNotEmpty)
            Row(children: [
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: kSaPurple, backgroundColor: kSaPurple.withValues(alpha: 0.08), shape: const StadiumBorder()),
                onPressed: () => setState(() => _sel..clear()..addAll(_files.where((f) => f['dest_exists'] != true).map((f) => f['filename'].toString()))),
                icon: const Icon(Icons.check_box_outline_blank_rounded, size: 20),
                label: const Text('Select all'),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: kSaPurple, backgroundColor: kSaPurple.withValues(alpha: 0.08), shape: const StadiumBorder()),
                onPressed: () => setState(_sel.clear),
                icon: const Icon(Icons.cleaning_services_rounded, size: 18),
                label: const Text('Clear'),
              ),
            ]),
          for (final f in _files)
            Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _enlarge(f),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 4, 10),
                  child: Row(children: [
                    _img(f['filename'].toString(), 'root', 160, 64),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(f['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text('${f['reg_number']}  |  ${f['filename']}  |  ${f['date']}', style: TextStyle(color: cs.outline, fontSize: 12)),
                        if (f['dest_exists'] == true)
                          Text('Already in the school folder. Preview only.', style: TextStyle(color: Colors.blue.shade400, fontSize: 12.5, fontWeight: FontWeight.w700))
                        else if (_i(f['shared_with']) > 0)
                          Text('Also in ${f['shared_with']} other school(s)', style: TextStyle(color: Colors.orange.shade700, fontSize: 12)),
                                      ]),
                    ),
                    if (f['dest_exists'] != true)
                      Checkbox(value: _sel.contains(f['filename']), onChanged: _busy ? null : (v) => setState(() => v == true ? _sel.add(f['filename'].toString()) : _sel.remove(f['filename'])))
                    else
                      const SizedBox(width: 12),
                  ]),
                ),
              ),
            ),
          if (_files.isEmpty) _resultCard(context, 'Nothing to move', 'No loose passport files match this school.', const []),
          const SizedBox(height: 10),
          if (_files.isNotEmpty) GradButton(label: _sel.isEmpty ? 'Move Selected Files' : 'Move Selected Files (${_sel.length})', icon: Icons.swap_horiz_rounded, busy: _busy, onPressed: (_busy || _sel.isEmpty) ? null : _migrate),
          if (_canUndo > 0) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: _busy ? null : _undo, icon: const Icon(Icons.undo), label: Text('Undo earlier moves ($_canUndo)')),
          ],
        ],
      ]),
    );
  }
}
