import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'page_hero.dart';
import 'widgets.dart';

const _red = Color(0xFFD33F3F);

List<Map<String, dynamic>> _maps(dynamic l) => ((l as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

class _ToolInfo {
  final String key, title, sub;
  final IconData icon;
  const _ToolInfo(this.key, this.title, this.sub, this.icon);
}

const _tools = [
  _ToolInfo('merge', 'Merge classes', 'Merge an old or duplicate class into the real one', Icons.merge_type),
  _ToolInfo('lists', 'Class lists', 'Give the current session its class lists', Icons.format_list_numbered),
  _ToolInfo('scores', 'Scores without a session', 'Link scores that belong to no session', Icons.link),
  _ToolInfo('dupsub', 'Duplicate subjects', 'Merge a subject that exists twice in one class', Icons.copy_all_outlined),
  _ToolInfo('splits', 'Undo a split', 'Undo a class split done from Manage Students', Icons.undo),
  _ToolInfo('move', 'Move a term', 'Move a term into another academic session', Icons.drive_file_move_outline),
];

/// Repair tools for ONE school at a time (website: School tools). Every change shows a preview, needs a backup
/// confirmation, and (except the term move) has an undo list.
class SchoolToolsScreen extends ConsumerStatefulWidget {
  const SchoolToolsScreen({super.key});

  @override
  ConsumerState<SchoolToolsScreen> createState() => _SchoolToolsScreenState();
}

class _SchoolToolsScreenState extends ConsumerState<SchoolToolsScreen> {
  List<Map<String, dynamic>> _schools = [];
  bool _loading = true;
  String? _error;
  int? _school;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'school-tools/schools') as Map);
      _schools = _maps(d['schools']);
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return HeroScaffold(
      title: 'School Tools',
      subtitle: 'Repair tools for one school at a time',
      image: 'assets/images/tools_3d.png',
      imageWidth: 125,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
              const SizedBox(height: 8),
              Text('Each tool shows a preview first. Take a backup of the school before you apply anything.', style: TextStyle(color: cs.outline, fontSize: 13)),
              const SizedBox(height: 14),
              if (_error != null) ErrorBox(_error!, onRetry: _load),
              PickField<int>(
                label: 'School',
                value: _school,
                options: {for (final s in _schools) _i(s['id']): '${s['name']} (${s['subdomain']})'},
                onChanged: (v) => setState(() => _school = v),
              ),
              const SizedBox(height: 14),
              if (_school == null)
                Padding(
                  padding: const EdgeInsets.only(top: 24),
                  child: Column(children: [
                    Image.asset('assets/images/selectschool_3d.png', height: 150, fit: BoxFit.contain),
                    const SizedBox(height: 14),
                    const Text('Select a School', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Text('Choose a school from the dropdown above to see available repair tools.', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
                  ]),
                ),
              if (_school != null)
                for (final t in _tools)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        leading: Tile3D(t.icon, color: kSaPurple, size: 42),
                        title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(t.sub),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => _ToolScreen(schoolId: _school!, tool: t))),
                      ),
                    ),
                  ),
            ]),
    );
  }
}

class _ToolScreen extends ConsumerStatefulWidget {
  final int schoolId;
  final _ToolInfo tool;
  const _ToolScreen({required this.schoolId, required this.tool});

  @override
  ConsumerState<_ToolScreen> createState() => _ToolScreenState();
}

class _ToolScreenState extends ConsumerState<_ToolScreen> {
  Map<String, dynamic>? _d;
  bool _loading = true, _busy = false, _backup = false;
  String? _error;
  // parameters that drive the preview
  int? _src, _dst, _from, _keep, _remove, _term;
  bool _keepDiffering = false, _makeCurrent = true, _addTerms = true;
  final Set<String> _useUnlinked = {};
  final _name = TextEditingController();
  final _start = TextEditingController();
  final _end = TextEditingController();
  final _confirmText = TextEditingController();

  String get _tool => widget.tool.key;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _start.dispose();
    _end.dispose();
    _confirmText.dispose();
    super.dispose();
  }

  Map<String, dynamic> get _params {
    final q = <String, dynamic>{'school_id': widget.schoolId, 'tool': _tool};
    if (_tool == 'merge' && _src != null && _dst != null) {
      q['src'] = _src;
      q['dst'] = _dst;
    }
    if (_tool == 'lists' && _from != null) q['from'] = _from;
    if (_tool == 'dupsub' && _keep != null && _remove != null) {
      q['keep'] = _keep;
      q['remove'] = _remove;
    }
    return q;
  }

  Future<void> _load({Map<String, dynamic>? extra}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final q = {..._params, ...?extra};
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'school-tools/state', query: q, timeout: const Duration(minutes: 2)) as Map);
      _d = d;
      if (_tool == 'lists' && _from == null && d['from'] != null && _i(d['from']) > 0) _from = _i(d['from']);
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<Map<String, dynamic>?> _run(String action, Map<String, dynamic> body, {bool needsBackup = true}) async {
    if (needsBackup && !_backup) {
      await showMessage(context, 'Backup first', 'Tick the box to confirm you took a fresh backup of this school.');
      return null;
    }
    setState(() => _busy = true);
    try {
      final d = Map<String, dynamic>.from(await ref
          .read(sessionProvider.notifier)
          .call('POST', 'school-tools/run', body: {'school_id': widget.schoolId, 'tool': _tool, 'action': action, 'backup': _backup ? 1 : 0, ...body}, timeout: const Duration(minutes: 4)) as Map);
      if (mounted) await showMessage(context, 'Done', d['message'].toString());
      return d;
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not done', e.message);
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _undo(String action, String batch, String what) async {
    if (!await confirm(context, 'Undo this?', what, 'Undo', color: _red)) return;
    final r = await _run(action, {'batch': batch}, needsBackup: _tool == 'splits');
    if (r != null) await _load();
  }

  // ---------------------------------------------------------------------------------------------- shared widgets

  Widget _card(List<Widget> children) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children))),
      );

  Widget _problems(List<dynamic> p) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final x in p) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('$x', style: const TextStyle(color: _red, fontSize: 13)))],
      );

  Widget _backupBox() => CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _backup,
        onChanged: (v) => setState(() => _backup = v ?? false),
        title: const Text('I took a fresh backup of this school\'s database', style: TextStyle(fontSize: 14)),
      );

  Widget _undoList(String title, List<Map<String, dynamic>> rows, String action, String Function(Map<String, dynamic>) line) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return _card([
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      for (final b in rows) ...[
        const Divider(height: 18),
        Row(children: [
          Expanded(child: Text(line(b), style: const TextStyle(fontSize: 13))),
          if (b['undone'] == true)
            const Text('Undone', style: TextStyle(fontSize: 12))
          else
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(72, 40), padding: const EdgeInsets.symmetric(horizontal: 14)),
              onPressed: _busy ? null : () => _undo(action, b['batch'].toString(), 'Put back what ${b['batch']} changed? Rows changed since then are left alone.'),
              child: const Text('Undo'),
            ),
        ]),
      ],
    ]);
  }

  Widget _applyButton(String label, bool enabled, Future<void> Function() onTap) => GradButton(label: label, icon: Icons.build_outlined, busy: _busy, onPressed: enabled && !_busy ? () => onTap() : null);

  // ---------------------------------------------------------------------------------------------- merge classes

  List<Widget> _merge(Map<String, dynamic> d) {
    final classes = _maps(d['classes']);
    final opts = {for (final c in classes) _i(c['id']): '${c['name']} (${c['students']} students, id ${c['id']})'};
    final plan = d['plan'] == null ? null : Map<String, dynamic>.from(d['plan'] as Map);
    return [
      Text('Pick the OLD class that will be removed and the class to KEEP. The old class must have no students.', style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13)),
      const SizedBox(height: 10),
      PickField<int>(label: 'Old class (will be removed)', value: _src, options: opts, onChanged: (v) {
        _src = v;
        _load();
      }),
      const SizedBox(height: 10),
      PickField<int>(label: 'Class to keep', value: _dst, options: opts, onChanged: (v) {
        _dst = v;
        _load();
      }),
      const SizedBox(height: 12),
      if (plan != null)
        _card([
          Text('${plan['src_name']}  ->  ${plan['dst_name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          if (plan['warn'] != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${plan['warn']}', style: TextStyle(color: Colors.orange.shade800, fontSize: 13))),
          const SizedBox(height: 6),
          Text('Scores under the old class subjects: ${plan['scores_under']}', style: const TextStyle(fontSize: 13)),
          for (final r in _maps(plan['refs'])) Text('${r['table']}.${r['column']}: ${r['rows']} row(s) will point at the kept class', style: const TextStyle(fontSize: 13)),
          if ((plan['problems'] as List).isNotEmpty) ...[const SizedBox(height: 8), _problems(plan['problems'] as List)],
        ]),
      _backupBox(),
      const SizedBox(height: 8),
      _applyButton('Merge Classes', plan != null && plan['ok'] == true, () async {
        if (!await confirm(context, 'Merge these classes?', 'The old class is removed and its records move to the class you keep. You can undo it from the list below.', 'Merge', color: _red)) return;
        final r = await _run('merge', {'src': _src, 'dst': _dst});
        if (r != null) {
          _src = null;
          _dst = null;
          await _load();
        }
      }),
      const SizedBox(height: 14),
      _undoList('Recent merges', _maps(d['batches']), 'undo', (b) => '${b['class_name']} (id ${b['old_class_id']}) merged into id ${b['new_class_id']} - ${b['moved']} record(s) - ${b['at']}'),
    ];
  }

  // ---------------------------------------------------------------------------------------------- class lists

  List<Widget> _lists(Map<String, dynamic> d) {
    final sessions = _maps(d['sessions']);
    final plan = Map<String, dynamic>.from(d['plan'] as Map);
    final cur = _i(d['current_session']);
    final opts = {for (final s in sessions) if (_i(s['id']) != cur) _i(s['id']): '${s['name']} (${s['rows']} class-list rows)'};
    final toAdd = _i(plan['to_add']);
    final curName = sessions.where((s) => _i(s['id']) == cur).map((s) => s['name']).join();
    return [
      Text('Copies each student\'s class from another session into the current session ($curName) for students who have none there. Existing rows are never changed.', style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13)),
      const SizedBox(height: 10),
      PickField<int>(label: 'Copy class lists from', value: _from, options: opts, onChanged: (v) {
        _from = v;
        _load();
      }),
      const SizedBox(height: 12),
      _card([
        Text('$toAdd student(s) would get a class in the current session', style: const TextStyle(fontWeight: FontWeight.w700)),
        Text('${plan['already']} already have one and are left alone.', style: const TextStyle(fontSize: 13)),
        if ((plan['problems'] as List).isNotEmpty) ...[const SizedBox(height: 8), _problems(plan['problems'] as List)],
        for (final c in _maps(plan['by_class'])) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${c['name']}: ${c['active']} active${_i(c['other']) > 0 ? ', ${c['other']} other' : ''}', style: const TextStyle(fontSize: 13))),
      ]),
      _backupBox(),
      const SizedBox(height: 8),
      _applyButton('Add Class Lists', toAdd > 0, () async {
        if (!await confirm(context, 'Add class lists?', '$toAdd student(s) will get a class in the current session.', 'Add')) return;
        final r = await _run('apply', {'from': _from});
        if (r != null) await _load();
      }),
      const SizedBox(height: 14),
      _undoList('Recent additions', _maps(d['batches']), 'undo', (b) => '${b['batch']} - ${b['rows']} student(s) - ${b['at']}'),
    ];
  }

  // ---------------------------------------------------------------------------------------------- scores without session

  List<Widget> _scores(Map<String, dynamic> d) {
    final plan = Map<String, dynamic>.from(d['plan'] as Map);
    final link = _i(plan['to_link']), fill = _i(plan['to_fill']);
    final conflicts = _maps(plan['conflicts']);
    return [
      Text('Links scores that belong to no session to the session of their term, and fills a missing mark from the unlinked copy. Link and Fill never overwrites a mark that already exists. Marks that differ are handled separately below, and only when you choose.', style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13)),
      const SizedBox(height: 12),
      _card([
        Text('$link score(s) to link, $fill missing mark(s) to fill', style: const TextStyle(fontWeight: FontWeight.w700)),
        Text('${plan['same']} duplicate(s) already identical. ${plan['conflict_count']} mark(s) differ; Link and Fill will not change them.', style: const TextStyle(fontSize: 13)),
        for (final t in _maps(plan['terms'])) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${t['term']} (${t['session']}): ${t['link']} to link, ${t['twins']} twin(s)', style: const TextStyle(fontSize: 13))),
      ]),
      if (conflicts.isNotEmpty) ..._conflictCards(plan, conflicts),
      _backupBox(),
      const SizedBox(height: 8),
      _applyButton('Link and Fill', link > 0 || fill > 0, () async {
        if (!await confirm(context, 'Apply?', '$link score(s) will be linked and $fill missing mark(s) filled. Both can be undone.', 'Apply')) return;
        final r = await _run('apply', {});
        if (r != null) await _load();
      }),
      const SizedBox(height: 14),
      _undoList('Recent links', _maps(d['batches']), 'undo', (b) => '${b['batch']} - ${b['rows']} score(s) linked - ${b['at']}'),
      _undoList('Recent filled marks', _maps(d['fill_batches']), 'undofill', (b) => '${b['batch']} - ${b['rows']} mark(s) filled - ${b['at']}'),
      _undoList('Recent changed marks (differing marks)', _maps(d['override_batches']), 'undoresolve', (b) => '${b['batch']} - ${b['rows']} mark(s) changed - ${b['at']}'),
    ];
  }

  /// Differing marks: nothing changes unless you choose. Bulk rules skip rows whose subject no longer exists.
  List<Widget> _conflictCards(Map<String, dynamic> plan, List<Map<String, dynamic>> conflicts) {
    final cc = Map<String, dynamic>.from(plan['change_counts'] as Map);
    Future<void> bulk(String mode, String label) async {
      final n = _i(cc[mode]);
      if (n == 0) {
        await showMessage(context, label, 'This rule would not change any mark.');
        return;
      }
      if (!await confirm(context, label, '$n mark(s) will change to the value this rule picks. Rows whose subject no longer exists are skipped. You can undo it from the list below.', 'Change', color: _red)) return;
      final r = await _run('resolve', {'mode': mode});
      if (r != null) await _load();
    }

    final picked = _useUnlinked.where((k) => conflicts.any((c) => c['key'] == k)).toList();
    return [
      _card([
        Text('${plan['conflict_count']} mark(s) differ', style: const TextStyle(fontWeight: FontWeight.w700)),
        const Text('The current mark stays unless you choose otherwise. A mark with a missing subject is never changed by the rules below.', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 4, children: [
          OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 14)), onPressed: _busy ? null : () => bulk('unlinked', 'Use the unlinked mark'), child: Text('Use unlinked (${_i(cc['unlinked'])})')),
          OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 14)), onPressed: _busy ? null : () => bulk('higher', 'Keep the higher mark'), child: Text('Keep higher (${_i(cc['higher'])})')),
          OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40), padding: const EdgeInsets.symmetric(horizontal: 14)), onPressed: _busy ? null : () => bulk('lower', 'Keep the lower mark'), child: Text('Keep lower (${_i(cc['lower'])})')),
        ]),
        if (_i(cc['unknown_subject']) > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text('${cc['unknown_subject']} mark(s) have a subject that no longer exists: choose them one by one below.', style: TextStyle(color: Colors.orange.shade800, fontSize: 12))),
      ]),
      _card([
        const Text('Choose one by one', style: TextStyle(fontWeight: FontWeight.w700)),
        const Text('Tick a row to replace the current mark with the unlinked one.', style: TextStyle(fontSize: 12)),
        for (final c in conflicts)
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _useUnlinked.contains(c['key']),
            onChanged: (v) => setState(() => v == true ? _useUnlinked.add('${c['key']}') : _useUnlinked.remove('${c['key']}')),
            title: Text('${c['student']} - ${c['known'] == true ? c['subject'] : 'subject missing'} - ${c['field']}', style: const TextStyle(fontSize: 13)),
            subtitle: Text('current ${c['dest']}  |  unlinked ${c['old']}', style: const TextStyle(fontSize: 12)),
          ),
        if (_i(plan['conflict_count']) > conflicts.length) Text('Showing the first ${conflicts.length}. Use the rules above for the rest.', style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _busy || picked.isEmpty
              ? null
              : () async {
                  if (!await confirm(context, 'Replace ${picked.length} mark(s)?', 'The current mark is replaced by the unlinked one for the rows you ticked. You can undo it from the list below.', 'Replace', color: _red)) return;
                  final r = await _run('resolve', {'mode': 'unlinked', 'keys': picked});
                  if (r != null) {
                    _useUnlinked.clear();
                    await _load();
                  }
                },
          child: Text('Apply my choices (${picked.length})'),
        ),
      ]),
    ];
  }

  // ---------------------------------------------------------------------------------------------- duplicate subjects

  List<Widget> _dupsub(Map<String, dynamic> d) {
    final groups = (d['groups'] as List).map((g) => _maps(g)).toList();
    final plan = d['plan'] == null ? null : Map<String, dynamic>.from(d['plan'] as Map);
    return [
      Text('A subject that exists twice in the same class. Choose the copy to KEEP and the copy to REMOVE. Every score is kept: nothing is deleted without being logged.', style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13)),
      const SizedBox(height: 12),
      if (groups.isEmpty) _card([const Text('No duplicate subjects in this school.')]),
      for (final g in groups)
        _card([
          Text('${g.first['class_name']} - ${g.first['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          for (final r in g)
            Row(children: [
              Expanded(child: Text('id ${r['id']} - ${r['scores']} score row(s)${r['term_id'] != null ? ' - term ${r['term_id']}' : ''}', style: const TextStyle(fontSize: 13))),
              ChoiceChip(label: const Text('Keep'), selected: _keep == _i(r['id']), onSelected: (_) {
                _keep = _i(r['id']);
                if (_remove == _keep) _remove = null;
                _load();
              }),
              const SizedBox(width: 6),
              ChoiceChip(label: const Text('Remove'), selected: _remove == _i(r['id']), onSelected: (_) {
                _remove = _i(r['id']);
                if (_keep == _remove) _keep = null;
                _load();
              }),
            ]),
        ]),
      if (plan != null)
        _card([
          const Text('Preview', style: TextStyle(fontWeight: FontWeight.w700)),
          Text('${plan['to_move']} score(s) move, ${plan['to_fill']} filled from the duplicate, ${plan['identical']} identical copy(ies) removed.', style: const TextStyle(fontSize: 13)),
          if ((plan['problems'] as List).isNotEmpty) ...[const SizedBox(height: 6), _problems(plan['problems'] as List)],
          if (_i(plan['conflict_count']) > 0) ...[
            const SizedBox(height: 6),
            Text('${plan['conflict_count']} student(s) have different marks in both copies:', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            for (final c in _maps(plan['conflicts']))
              Text('${c['student']}: ${_maps(c['fields']).map((f) => '${f['field']} kept ${f['kept']} / duplicate ${f['duplicate']}').join(', ')}', style: const TextStyle(fontSize: 12)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _keepDiffering,
              onChanged: (v) => setState(() => _keepDiffering = v),
              title: const Text('Replace differing marks with the kept subject\'s marks', style: TextStyle(fontSize: 13)),
              subtitle: const Text('Off: students with different marks are left alone', style: TextStyle(fontSize: 12)),
            ),
          ],
        ]),
      _backupBox(),
      const SizedBox(height: 8),
      _applyButton('Merge Subjects', plan != null && plan['ok'] == true, () async {
        if (!await confirm(context, 'Merge these subjects?', 'Scores move to the kept subject. You can undo it from the list below.', 'Merge', color: _red)) return;
        final r = await _run('apply', {'keep': _keep, 'remove': _remove, 'conflict_mode': _keepDiffering ? 'keep' : 'leave'});
        if (r != null) {
          _keep = null;
          _remove = null;
          await _load();
        }
      }),
      const SizedBox(height: 14),
      _undoList('Recent merges', _maps(d['batches']), 'undo', (b) => '${b['batch']} - subject ${b['remove_id']} into ${b['keep_id']} - ${b['summary']} - ${b['at']}'),
    ];
  }

  // ---------------------------------------------------------------------------------------------- undo a split

  List<Widget> _splits(Map<String, dynamic> d) {
    final rows = _maps(d['batches']);
    return [
      Text('Undo a "Split class" done from the school\'s Manage Students page or the app. Rows changed since the split are left alone, and an undo that could hide newer data is refused.', style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13)),
      const SizedBox(height: 12),
      _backupBox(),
      const SizedBox(height: 8),
      if (rows.isEmpty) _card([const Text('No class has been split with the new split tool in this school yet.')]),
      for (final b in rows)
        _card([
          Text('${b['batch']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
          Text('${b['at']}', style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 4),
          Text(b['mode'] == 'new' ? '${b['name_old']} became ${b['name_new']}, new class ${b['name_b']}' : 'From ${b['from_class']} to ${b['to_class']}', style: const TextStyle(fontSize: 13)),
          Text('${b['students']} student(s). ${b['summary']}', style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 6),
          if (b['undone'] == true)
            const Text('Already undone', style: TextStyle(fontSize: 12))
          else ...[
            if ((b['problems'] as List).isNotEmpty) _problems(b['problems'] as List),
            const SizedBox(height: 4),
            OutlinedButton(onPressed: _busy || (b['problems'] as List).isNotEmpty ? null : () => _undo('undo', b['batch'].toString(), 'Undo the split ${b['batch']}?'), child: const Text('Undo this split')),
          ],
        ]),
    ];
  }

  // ---------------------------------------------------------------------------------------------- move a term

  Future<void> _preview() async {
    await _load(extra: {'term_id': _term, 'session_name': _name.text.trim(), 'session_start': _start.text.trim(), 'session_end': _end.text.trim()});
  }

  List<Widget> _move(Map<String, dynamic> d) {
    final terms = _maps(d['terms']);
    final sessions = _maps(d['sessions']);
    final opts = {for (final t in terms) _i(t['id']): '${t['name']} (${t['session']}, ${t['start']} to ${t['end']})'};
    final pv = d['preview'] == null ? null : Map<String, dynamic>.from(d['preview'] as Map);
    return [
      Text('Moves one term, and the rows that follow it, into another academic session. Use this only when the term really belongs to a new session; a mistyped year should be corrected in Sessions and Terms instead. There is no undo button: the undo SQL is shown after the move.', style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13)),
      const SizedBox(height: 6),
      Text('Existing sessions: ${sessions.map((s) => s['name']).join(', ')}', style: const TextStyle(fontSize: 12)),
      const SizedBox(height: 10),
      PickField<int>(label: 'Term to move', value: _term, options: opts, onChanged: (v) {
        setState(() {
          _term = v;
          final t = terms.firstWhere((x) => _i(x['id']) == v);
          if (_start.text.isEmpty) _start.text = '${t['start']}';
        });
      }),
      const SizedBox(height: 10),
      TextField(controller: _name, decoration: const InputDecoration(labelText: 'New session name (for example 2026/2027)')),
      const SizedBox(height: 10),
      TextField(controller: _start, decoration: const InputDecoration(labelText: 'Session start (YYYY-MM-DD)')),
      const SizedBox(height: 10),
      TextField(controller: _end, decoration: const InputDecoration(labelText: 'Session end (YYYY-MM-DD)')),
      SwitchListTile(contentPadding: EdgeInsets.zero, value: _makeCurrent, onChanged: (v) => setState(() => _makeCurrent = v), title: const Text('Make it the current session and term', style: TextStyle(fontSize: 14))),
      SwitchListTile(contentPadding: EdgeInsets.zero, value: _addTerms, onChanged: (v) => setState(() => _addTerms = v), title: const Text('Add the other periods if the session is new', style: TextStyle(fontSize: 14))),
      const SizedBox(height: 6),
      OutlinedButton.icon(onPressed: _busy || _term == null ? null : _preview, icon: const Icon(Icons.visibility_outlined), label: const Text('Preview')),
      const SizedBox(height: 12),
      if (pv != null)
        _card([
          Text('${pv['term']} -> ${pv['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(pv['creates_session'] == true ? 'The session ${pv['name']} will be created (${pv['start']} to ${pv['end']}).' : 'The session ${pv['name']} already exists.', style: const TextStyle(fontSize: 13)),
          Text('${pv['rows']} row(s) will move:', style: const TextStyle(fontSize: 13)),
          for (final e in (pv['counts'] is Map ? Map<String, dynamic>.from(pv['counts'] as Map) : <String, dynamic>{}).entries) Text('${e.key}: ${e.value}', style: const TextStyle(fontSize: 12)),
        ]),
      _backupBox(),
      TextField(controller: _confirmText, decoration: const InputDecoration(labelText: 'Type MOVE to confirm')),
      const SizedBox(height: 10),
      _applyButton('Move Term', pv != null, () async {
        final r = await _run('apply', {
          'term_id': _term,
          'session_name': _name.text.trim(),
          'session_start': _start.text.trim(),
          'session_end': _end.text.trim(),
          'make_current': _makeCurrent ? 1 : 0,
          'add_terms': _addTerms ? 1 : 0,
          'confirm': _confirmText.text.trim(),
        });
        if (r != null) {
          if (mounted) await showMessage(context, 'Undo SQL (keep this)', (r['undo_sql'] as List).join('\n'));
          _confirmText.clear();
          await _load();
        }
      }),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    List<Widget> body = const [];
    if (d != null) {
      switch (_tool) {
        case 'merge':
          body = _merge(d);
          break;
        case 'lists':
          body = _lists(d);
          break;
        case 'scores':
          body = _scores(d);
          break;
        case 'dupsub':
          body = _dupsub(d);
          break;
        case 'splits':
          body = _splits(d);
          break;
        case 'move':
          body = _move(d);
          break;
      }
    }
    final school = d == null ? null : Map<String, dynamic>.from(d['school'] as Map);
    return HeroScaffold(
      title: widget.tool.title,
      subtitle: school == null ? widget.tool.sub : '${school['name']}',
      image: 'assets/images/tools_3d.png',
      imageWidth: 100,
      child: RefreshIndicator(
        onRefresh: () => _load(),
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
          const SizedBox(height: 10),
          if (_error != null) ErrorBox(_error!, onRetry: _load),
          if (_loading && d == null) const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: CircularProgressIndicator())),
          ...body,
          if (_loading && d != null) const Padding(padding: EdgeInsets.only(top: 10), child: LinearProgressIndicator()),
        ]),
      ),
    );
  }
}
