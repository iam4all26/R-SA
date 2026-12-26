import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'page_hero.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
List<Map<String, dynamic>> _maps(dynamic l) => ((l as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String _when(dynamic t) {
  if (t == null) return '-';
  final d = DateTime.fromMillisecondsSinceEpoch(_i(t) * 1000);
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${two(d.day)} ${_months[d.month - 1]} ${d.year}, $h:${two(d.minute)} ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// Full school name from the server, falling back to the short tag.
String _schoolName(dynamic name, dynamic tag) {
  final n = (name ?? '').toString().trim();
  if (n.isNotEmpty) return n;
  final t = (tag ?? '').toString();
  return (t.isEmpty || t == '-') ? 'Platform' : t.toUpperCase();
}

String _size(int b) => b >= 1048576 ? '${(b / 1048576).toStringAsFixed(1)} MB' : (b >= 1024 ? '${(b / 1024).round()} KB' : '$b B');

Color _levelColor(String l) {
  switch (l) {
    case 'fatal':
      return Colors.red.shade500;
    case 'warning':
      return Colors.orange.shade700;
    case 'notice':
      return Colors.blue.shade500;
    default:
      return Colors.blueGrey;
  }
}

String _levelName(String l) => l.isEmpty ? '' : l[0].toUpperCase() + l.substring(1);

/// Reads the platform error log (website: Error Log). Errors are grouped, paths are shortened and secrets are masked on the server.
/// When everything is fixed the log file can be deleted from here.
class ErrorLogScreen extends ConsumerStatefulWidget {
  const ErrorLogScreen({super.key});

  @override
  ConsumerState<ErrorLogScreen> createState() => _ErrorLogScreenState();
}

class _ErrorLogScreenState extends ConsumerState<ErrorLogScreen> {
  bool _loading = true, _busy = false;
  String? _error;
  List<Map<String, dynamic>> _files = [];
  Map<String, dynamic>? _sum;
  String? _file, _school, _level;
  String _range = 'all';
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final q = <String, dynamic>{'range': _range};
      if (_file != null) q['file'] = _file;
      if (_school != null) q['school'] = _school;
      if (_level != null) q['level'] = _level;
      if (_search.text.trim().isNotEmpty) q['q'] = _search.text.trim();
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'error-log', query: q, timeout: const Duration(minutes: 1)) as Map);
      _files = _maps(d['files']);
      _sum = d['summary'] == null ? null : Map<String, dynamic>.from(d['summary'] as Map);
      _file = _sum == null ? null : (_sum!['file'] as Map)['key'].toString();
      ref.invalidate(overviewProvider); // viewing the log marks it as read, so the indicators clear
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _delete() async {
    final f = _file;
    if (f == null) return;
    final ok = await confirm(context, 'Delete this log file?', '"$f" will be deleted permanently. Do this only after the errors are fixed. A new file is created automatically at the next error.', 'Delete', color: Colors.red.shade600);
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await ref.read(sessionProvider.notifier).call('POST', 'error-log/delete', body: {'file': f, 'confirm': 'DELETE'});
      _file = null;
      _school = null;
      _level = null;
      _search.clear();
      await _load();
      if (mounted) await showMessage(context, 'Deleted', '"$f" was deleted.');
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not deleted', e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  Widget _stat(String level, int n) {
    final sel = _level == level;
    final c = _levelColor(level);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          _level = sel ? null : level;
          _load();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: c.withOpacity(sel ? 0.24 : 0.12), borderRadius: BorderRadius.circular(18), border: Border.all(color: sel ? c : Colors.transparent, width: 1.5)),
          child: Column(children: [
            Tile3D(level == 'fatal' ? Icons.priority_high_rounded : level == 'warning' ? Icons.warning_amber_rounded : level == 'notice' ? Icons.info_outline_rounded : Icons.more_horiz_rounded, color: c, size: 34),
            const SizedBox(height: 6),
            Text('$n', style: TextStyle(color: c, fontSize: 22, fontWeight: FontWeight.w800)),
            Text(_levelName(level), style: TextStyle(color: c, fontSize: 11, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sum = _sum;
    final totals = sum == null ? <String, dynamic>{} : Map<String, dynamic>.from(sum['totals'] as Map);
    final schools = sum == null ? <Map<String, dynamic>>[] : _maps(sum['schools']);
    final groups = sum == null ? <Map<String, dynamic>>[] : _maps(sum['groups']);
    return HeroScaffold(
      title: 'Error Log',
      subtitle: 'Errors from every school, grouped and cleaned',
      image: 'assets/images/errorlog_3d.png',
      imageWidth: 135,
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
          const SizedBox(height: 8),
          if (_loading && sum == null) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
          if (_error != null) ErrorBox(_error!, onRetry: _load),
          if (!_loading && _error == null && sum == null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(children: [
                  Icon(Icons.check_circle, color: Colors.green.shade600),
                  const SizedBox(width: 10),
                  const Expanded(child: Text('No error log files. Nothing has been logged since the last clean-up.')),
                ]),
              ),
            ),
          if (sum != null) ...[
            if (_files.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DropdownButtonFormField<String>(
                  value: _file,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Log file', border: OutlineInputBorder()),
                  items: [for (final f in _files) DropdownMenuItem(value: f['key'].toString(), child: Text('${f['key']}  (${_size(_i(f['size']))})', overflow: TextOverflow.ellipsis))],
                  onChanged: (v) {
                    _file = v;
                    _school = null;
                    _level = null;
                    _search.clear();
                    _load();
                  },
                ),
              ),
            Row(children: [
              _stat('fatal', _i(totals['fatal'])),
              const SizedBox(width: 8),
              _stat('warning', _i(totals['warning'])),
              const SizedBox(width: 8),
              _stat('notice', _i(totals['notice'])),
              const SizedBox(width: 8),
              _stat('other', _i(totals['other'])),
            ]),
            const SizedBox(height: 10),
            TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'Search message or file',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty ? null : IconButton(icon: const Icon(Icons.close), onPressed: () { _search.clear(); _load(); }),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final r in const {'all': 'All time', '24h': 'Last 24h', '7d': 'Last 7 days'}.entries)
                ChoiceChip(shape: const StadiumBorder(), label: Text(r.value), selected: _range == r.key, onSelected: (_) { _range = r.key; _load(); }),
            ]),
            const SizedBox(height: 4),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final s in schools)
                ChoiceChip(
                  shape: const StadiumBorder(),
                  label: Text('${_schoolName(s['name'], s['tag'])} (${_i(s['count'])})'),
                  selected: _school == s['tag'],
                  avatar: _i(s['fatal']) > 0 ? Icon(Icons.error, size: 16, color: Colors.red.shade400) : null,
                  onSelected: (_) {
                    _school = _school == s['tag'] ? null : s['tag'].toString();
                    _load();
                  },
                ),
            ]),
            const SizedBox(height: 10),
            Text(
              '${_file ?? ''}  |  ${_size(_i((sum['file'] as Map)['size']))}  |  updated ${_when((sum['file'] as Map)['modified'])}${(sum['file'] as Map)['truncated'] == true ? '  |  newest 3 MB only' : ''}',
              style: TextStyle(color: cs.outline, fontSize: 12),
            ),
            const SizedBox(height: 4),
            if (_i(sum['new_total']) > 0)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: cs.primary.withOpacity(0.12), borderRadius: BorderRadius.circular(12), border: Border.all(color: cs.primary)),
                child: Row(children: [
                  Icon(Icons.notifications_active_outlined, color: cs.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${_i(sum['new_total'])} new error(s) since you last opened this log. They are marked NEW.', style: const TextStyle(fontSize: 13))),
                ]),
              ),
            Text('${_i(sum['group_count'])} different error(s). Fatal first, then by how often they repeat.', style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            if (_loading) const LinearProgressIndicator(),
            if (groups.isEmpty && !_loading) Card(child: Padding(padding: const EdgeInsets.all(16), child: Text('No errors match these filters.', style: TextStyle(color: cs.outline)))),
            for (final g in groups)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  clipBehavior: Clip.antiAlias,
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                      childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      leading: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: _levelColor(g['level'].toString()).withOpacity(0.16), borderRadius: BorderRadius.circular(8)),
                        child: Text(_levelName(g['level'].toString()), style: TextStyle(color: _levelColor(g['level'].toString()), fontSize: 11, fontWeight: FontWeight.w700)),
                      ),
                      title: Text((_i(g['new']) > 0 ? 'NEW  ' : '') + g['message'].toString(), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 2),
                          Text(_schoolName(g['school_name'], g['school']) + ((g['school'] != null && g['school'].toString().isNotEmpty && g['school'] != '-' && (g['school_name'] ?? '').toString().isNotEmpty) ? '  (${g['school'].toString().toUpperCase()})' : ''), style: TextStyle(color: cs.onSurface, fontSize: 12, fontWeight: FontWeight.w600)),
                          if (g['file'] != null) Text('${g['file']}:${g['line']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.outline, fontSize: 11)),
                          Text(_when(g['last']), style: TextStyle(color: cs.outline, fontSize: 11)),
                        ],
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                        decoration: BoxDecoration(color: cs.onSurface.withOpacity(0.85), borderRadius: BorderRadius.circular(20)),
                        child: Text('${_i(g['count'])}x', style: TextStyle(color: cs.surface, fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                      children: [
                        SelectableText(g['message'].toString(), style: const TextStyle(fontSize: 13)),
                        const SizedBox(height: 8),
                        Text('School: ${_schoolName(g['school_name'], g['school'])}\nFirst seen ${_when(g['first'])}\nLast seen ${_when(g['last'])}', style: TextStyle(color: cs.outline, fontSize: 12)),
                        if (g['file'] != null) ...[
                          const SizedBox(height: 6),
                          SelectableText('${g['file']}:${g['line']}', style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
                        ],
                        if ((g['trace'] as List).isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: Colors.black.withOpacity(0.85), borderRadius: BorderRadius.circular(8)),
                            child: SelectableText((g['trace'] as List).join('\n'), style: const TextStyle(color: Colors.white, fontFamily: 'monospace', fontSize: 11)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            if (ref.watch(isOwnerProvider)) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _busy ? null : _delete,
              style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade600, side: BorderSide(color: Colors.red.shade400)),
              icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.delete_outline),
              label: const Text('Delete this log file'),
            ),
            const SizedBox(height: 6),
            Text('Delete it after the errors are fixed. A new file starts at the next error.', style: TextStyle(color: cs.outline, fontSize: 12)),
            ],
          ],
        ]),
      ),
    );
  }
}
