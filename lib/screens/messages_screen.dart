import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/session.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'widgets.dart';

List<Map<String, dynamic>> _maps(dynamic l) => ((l as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

const _types = {'info': 'Information (blue)', 'success': 'Good news (green)', 'warning': 'Warning (yellow)', 'danger': 'Urgent issue (red)'};
const _channels = {'both': 'Website and app', 'web': 'Website only', 'app': 'App only'};
const _links = {'none': 'No link', 'url': 'A web page or link', 'app': 'An app screen'};

Color _typeColor(String t) {
  switch (t) {
    case 'danger':
      return const Color(0xFFD33F3F);
    case 'warning':
      return const Color(0xFFD99A00);
    case 'success':
      return const Color(0xFF1E9E6A);
    default:
      return const Color(0xFF2F6FDE);
  }
}

IconData _typeIcon(String t) {
  switch (t) {
    case 'danger':
      return Icons.error_outline;
    case 'warning':
      return Icons.warning_amber_rounded;
    case 'success':
      return Icons.check_circle_outline;
    default:
      return Icons.info_outline;
  }
}

/// Message from the platform to school admins: website, app or both; all schools or chosen ones.
class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({super.key});

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen> {
  List<Map<String, dynamic>> _messages = [], _schools = [], _screens = [];
  bool _loading = true, _busy = false;
  String? _error;

  final _title = TextEditingController();
  final _text = TextEditingController();
  final _url = TextEditingController();
  final _linkText = TextEditingController();
  final _secs = TextEditingController(text: '10');
  String _type = 'info', _channel = 'both', _linkKind = 'none', _screen = 'rules';
  bool _allSchools = true, _must = false;
  final Set<int> _chosen = {};
  DateTime? _expires;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _text.dispose();
    _url.dispose();
    _linkText.dispose();
    _secs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'messages') as Map);
      _messages = _maps(d['messages']);
      _schools = _maps(d['schools']);
      _screens = _maps(d['app_screens']);
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pickSchools() async {
    final temp = {..._chosen};
    await showDialog<void>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text('Choose schools (${temp.length})'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(shrinkWrap: true, children: [
              for (final s in _schools)
                CheckboxListTile(
                  dense: true,
                  value: temp.contains(_i(s['id'])),
                  onChanged: (v) => set(() => v == true ? temp.add(_i(s['id'])) : temp.remove(_i(s['id']))),
                  title: Text('${s['name']}'),
                  subtitle: Text('${s['subdomain']}.recordly.ng', style: const TextStyle(fontSize: 12)),
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                setState(() {
                  _chosen
                    ..clear()
                    ..addAll(temp);
                });
                Navigator.pop(c);
              },
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, initialDate: _expires ?? now.add(const Duration(days: 7)), firstDate: now, lastDate: now.add(const Duration(days: 730)));
    if (d != null) setState(() => _expires = d);
  }

  Future<void> _send() async {
    if (_title.text.trim().isEmpty || _text.text.trim().isEmpty) {
      await showMessage(context, 'Missing', 'Enter a title and a message.');
      return;
    }
    if (!_allSchools && _chosen.isEmpty) {
      await showMessage(context, 'Missing', 'Choose at least one school, or switch to All schools.');
      return;
    }
    final who = _allSchools ? 'every active school' : '${_chosen.length} school(s)';
    if (!await confirm(context, 'Send this message?', 'It goes to the admins of $who (${_channels[_channel]}). You can delete it later, but anyone who has already seen it keeps what they read.', 'Send')) return;
    setState(() => _busy = true);
    try {
      final body = <String, dynamic>{
        'title': _title.text.trim(),
        'message': _text.text.trim(),
        'type': _type,
        'channel': _channel,
        'audience': _allSchools ? 'all' : 'selected',
        'school_ids': _chosen.toList(),
        'link_kind': _linkKind,
        'link_url': _url.text.trim(),
        'link_text': _linkText.text.trim(),
        'app_screen': _screen,
        'must_read': _must ? 1 : 0,
        'min_reading_time': int.tryParse(_secs.text.trim()) ?? 0,
        'expires_at': _expires == null ? '' : '${_expires!.year.toString().padLeft(4, '0')}-${_expires!.month.toString().padLeft(2, '0')}-${_expires!.day.toString().padLeft(2, '0')} 23:59:59',
      };
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'messages/send', body: body) as Map);
      if (mounted) await showMessage(context, 'Sent', d['message'].toString());
      _title.clear();
      _text.clear();
      _url.clear();
      _linkText.clear();
      _expires = null;
      await _load();
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not sent', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Map<String, dynamic> m) async {
    if (!await confirm(context, 'Delete this message?', 'Admins who have not read it will no longer see it.', 'Delete', color: const Color(0xFFD33F3F))) return;
    try {
      await ref.read(sessionProvider.notifier).call('POST', 'messages/delete', body: {'id': m['id']});
      await _load();
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not deleted', e.message);
    }
  }

  Widget _preview() {
    final color = _typeColor(_type);
    return Container(
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14), border: Border.all(color: color.withValues(alpha: 0.6))),
      padding: const EdgeInsets.all(14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(_typeIcon(_type), color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_title.text.trim().isEmpty ? 'Title' : _title.text.trim(), style: TextStyle(fontWeight: FontWeight.w700, color: color)),
            const SizedBox(height: 4),
            Text(_text.text.trim().isEmpty ? 'Your message appears here.' : _text.text.trim(), style: const TextStyle(fontSize: 13)),
            if (_linkKind != 'none') Padding(padding: const EdgeInsets.only(top: 8), child: Text('[ ${_linkText.text.trim().isEmpty ? 'Open' : _linkText.text.trim()} ]', style: TextStyle(color: color, fontWeight: FontWeight.w600))),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final screenOpts = {for (final s in _screens) s['key'].toString(): s['label'].toString()};
    return Scaffold(
      appBar: brandBar(context, back: true, title: 'Message Schools'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
          const PageHeader(showTitle: false, title: 'Message Schools', subtitle: 'Send a notice to school admins', icon: Icons.campaign_outlined),
          const SizedBox(height: 10),
          if (_error != null) ErrorBox(_error!, onRetry: _load),
          if (_loading && _messages.isEmpty && _error == null) const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator())),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('New message', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 10),
                TextField(controller: _title, maxLength: 160, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Title')),
                const SizedBox(height: 6),
                TextField(controller: _text, minLines: 4, maxLines: 10, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Message', alignLabelWithHint: true)),
                const SizedBox(height: 12),
                PickField<String>(label: 'Colour and importance', value: _type, options: _types, onChanged: (v) => setState(() => _type = v)),
                const SizedBox(height: 10),
                PickField<String>(label: 'Where it appears', value: _channel, options: _channels, onChanged: (v) => setState(() => _channel = v)),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _allSchools,
                  onChanged: (v) => setState(() => _allSchools = v),
                  title: const Text('All schools'),
                  subtitle: Text(_allSchools ? 'Every active school' : (_chosen.isEmpty ? 'Choose the schools below' : '${_chosen.length} school(s) chosen'), style: const TextStyle(fontSize: 12)),
                ),
                if (!_allSchools) OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)), onPressed: _pickSchools, icon: const Icon(Icons.apartment), label: Text('Choose schools (${_chosen.length})')),
                const SizedBox(height: 10),
                PickField<String>(label: 'Link (optional)', value: _linkKind, options: _links, onChanged: (v) => setState(() => _linkKind = v)),
                if (_linkKind == 'url') ...[
                  const SizedBox(height: 10),
                  TextField(controller: _url, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Link', helperText: 'https://... or a page on the school\'s own site, for example /academy.php')),
                ],
                if (_linkKind == 'app') ...[
                  const SizedBox(height: 10),
                  PickField<String>(label: 'App screen', value: _screen, options: screenOpts.isEmpty ? {'rules': 'Rules and regulations'} : screenOpts, onChanged: (v) => setState(() => _screen = v)),
                ],
                if (_linkKind != 'none') ...[
                  const SizedBox(height: 10),
                  TextField(controller: _linkText, maxLength: 60, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Button text', hintText: 'Open')),
                ],
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _must,
                  onChanged: (v) => setState(() => _must = v),
                  title: const Text('Must read'),
                  subtitle: const Text('The button stays locked for a few seconds so it is read', style: TextStyle(fontSize: 12)),
                ),
                if (_must) TextField(controller: _secs, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Seconds before they can close it (0 to 120)')),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Text(_expires == null ? 'Never expires' : 'Expires on ${_expires!.year}-${_expires!.month.toString().padLeft(2, '0')}-${_expires!.day.toString().padLeft(2, '0')}', style: const TextStyle(fontSize: 14))),
                  TextButton(onPressed: _pickDate, child: const Text('Set expiry')),
                  if (_expires != null) TextButton(onPressed: () => setState(() => _expires = null), child: const Text('Clear')),
                ]),
                const SizedBox(height: 10),
                Text('Preview', style: TextStyle(color: cs.outline, fontSize: 12)),
                const SizedBox(height: 6),
                _preview(),
                const SizedBox(height: 14),
                GradButton(label: 'Send Message', icon: Icons.send, busy: _busy, onPressed: _busy ? null : _send),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Sent messages', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 8),
          if (!_loading && _messages.isEmpty) Text('Nothing sent yet.', style: TextStyle(color: cs.outline)),
          for (final m in _messages)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: Container(
                  decoration: BoxDecoration(border: Border(left: BorderSide(color: _typeColor('${m['type']}'), width: 5))),
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(_typeIcon('${m['type']}'), size: 18, color: _typeColor('${m['type']}')),
                      const SizedBox(width: 8),
                      Expanded(child: Text('${m['title']}', style: const TextStyle(fontWeight: FontWeight.w700))),
                      IconButton(visualDensity: VisualDensity.compact, onPressed: () => _delete(m), icon: const Icon(Icons.delete_outline)),
                    ]),
                    Text('${m['message']}', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 6),
                    Text('${_channels[m['channel']] ?? m['channel']}  |  ${m['audience']}', style: TextStyle(color: cs.outline, fontSize: 12)),
                    Text('Read by ${m['read_by']} admin(s) in ${m['read_schools']} school(s)  |  ${m['created_at']}', style: TextStyle(color: cs.outline, fontSize: 12)),
                    if (m['must_read'] == true || m['expired'] == true || '${m['link_kind']}' != 'none')
                      Text(
                        [if (m['must_read'] == true) 'Must read', if ('${m['link_kind']}' != 'none') 'Has a link', if (m['expired'] == true) 'Expired' else if (m['expires_at'] != null) 'Expires ${m['expires_at']}'].join('  |  '),
                        style: TextStyle(color: cs.outline, fontSize: 12),
                      ),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
