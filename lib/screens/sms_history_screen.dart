import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/session.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
String _n(int v) => v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');

class SmsHistoryScreen extends ConsumerStatefulWidget {
  const SmsHistoryScreen({super.key});

  @override
  ConsumerState<SmsHistoryScreen> createState() => _SmsHistoryScreenState();
}

class _SmsHistoryScreenState extends ConsumerState<SmsHistoryScreen> {
  final _items = <Map<String, dynamic>>[];
  final _search = TextEditingController();
  int _messages = 0, _recipients = 0, _units = 0, _offset = 0;
  bool _loading = true, _more = false, _loadingMore = false;
  String? _error;
  String _range = 'all';

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _offset = 0;
      });
    } else {
      setState(() => _loadingMore = true);
    }
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'sms/history', query: {'limit': 20, 'offset': _offset}) as Map);
      if (!mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll((d['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
        _messages = _i(d['messages']);
        _recipients = _i(d['recipients']);
        _units = _i(d['units']);
        _more = d['has_more'] == true;
        _offset = _i(d['next_offset']);
        _loading = false;
        _loadingMore = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() {
        _error = e.message;
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  List<Map<String, dynamic>> get _shown {
    final now = DateTime.now();
    DateTime? from;
    if (_range == 'today') from = DateTime(now.year, now.month, now.day);
    if (_range == 'week') from = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    if (_range == 'month') from = DateTime(now.year, now.month, 1);
    final q = _search.text.trim().toLowerCase();
    return _items.where((m) {
      if (from != null) {
        final t = DateTime.tryParse(m['created_at'].toString().replaceFirst(' ', 'T'));
        if (t == null || t.isBefore(from)) return false;
      }
      if (q.isEmpty) return true;
      return '${m['message']} ${m['sender']} ${m['details']} ${m['created_at']}'.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final list = _shown;
    return Scaffold(
      appBar: brandBar(context, back: true, title: 'SMS History'),
      body: RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const PageHeader(showTitle: false, title: 'SMS History', subtitle: 'Platform SMS sending logs and records', icon: Icons.send_outlined),
            const SizedBox(height: 14),
            TextField(controller: _search, onChanged: (_) => setState(() {}), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search message, sender or date...')),
            const SizedBox(height: 10),
            Wrap(spacing: 8, children: [
              for (final e in {'all': 'All', 'today': 'Today', 'week': 'This Week', 'month': 'This Month'}.entries)
                ChoiceChip(label: Text(e.value), selected: _range == e.key, onSelected: (_) => setState(() => _range = e.key)),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _Stat(Icons.send_outlined, _n(_messages), 'Messages', cs.primary)),
              const SizedBox(width: 10),
              Expanded(child: _Stat(Icons.groups_outlined, _n(_recipients), 'Recipients', cs.primary)),
              const SizedBox(width: 10),
              Expanded(child: _Stat(Icons.layers_outlined, _n(_units), 'Units', const Color(0xFFE8890C))),
            ]),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              ErrorBox(_error!, onRetry: () => _load(reset: true))
            else if (list.isEmpty)
              AppCard(child: Padding(padding: const EdgeInsets.all(28), child: Center(child: Text(_items.isEmpty ? 'No messages sent yet.' : 'No messages match.', style: TextStyle(color: cs.onSurfaceVariant)))))
            else
              for (final m in list)
                Padding(
                  padding: EdgeInsets.zero,
                  child: AppCard(
                    child: ListTile(
                      onTap: () => _detail(m),
                      leading: const Icon(Icons.check_circle, color: Color(0xFF1E9E6A)),
                      title: Text(m['message'].toString().isEmpty ? 'Message' : m['message'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
                      subtitle: Text('To: ${m['details'].toString().isEmpty ? '${_i(m['recipients'])} recipients' : m['details']}\n${fmtDate(m['created_at'].toString())}, ${fmtTime(m['created_at'].toString())}'),
                      isThreeLine: true,
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        StatusChip('${_n(_i(m['units']))} units', cs.primary),
                      ]),
                    ),
                  ),
                ),
            if (!_loading && _error == null && _more)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: OutlinedButton(onPressed: _loadingMore ? null : () => _load(), child: _loadingMore ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Load more')),
              ),
          ],
        ),
      ),
    );
  }

  void _detail(Map<String, dynamic> m) {
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Message'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            SelectableText(m['message'].toString()),
            const SizedBox(height: 12),
            Text('Sender: ${m['sender']}'),
            Text('Recipients: ${_i(m['recipients'])} ${m['details'].toString().isEmpty ? '' : '(${m['details']})'}'),
            Text('Units used: ${_n(_i(m['units']))}'),
            Text('Sent: ${fmtDate(m['created_at'].toString())}, ${fmtTime(m['created_at'].toString())}'),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final IconData icon;
  final String value, label;
  final Color color;
  const _Stat(this.icon, this.value, this.label, this.color);

  @override
  Widget build(BuildContext context) => AppCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(children: [
            Icon(icon, color: color),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500))),
            Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        ),
      );
}
