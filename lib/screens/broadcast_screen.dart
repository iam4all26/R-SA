import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'widgets.dart';

class BroadcastScreen extends ConsumerStatefulWidget {
  const BroadcastScreen({super.key});

  @override
  ConsumerState<BroadcastScreen> createState() => _BroadcastScreenState();
}

class _BroadcastScreenState extends ConsumerState<BroadcastScreen> {
  final _msg = TextEditingController();
  List<Map<String, dynamic>> _schools = [];
  double _wallet = 0;
  bool _loading = true, _busy = false, _all = true;
  String? _error;
  final _chosen = <int>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _msg.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'sms/recipients') as Map);
      if (!mounted) return;
      setState(() {
        _schools = (d['schools'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _wallet = d['wallet'] is num ? (d['wallet'] as num).toDouble() : 0;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  List<int> get _targetIds => _all ? [for (final s in _schools) if (s['valid'] == true) s['id'] as int] : _chosen.toList();

  Future<void> _pickSchools() async {
    final temp = {..._chosen};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.8),
            child: Column(children: [
              const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Align(alignment: Alignment.centerLeft, child: Text('Select schools', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)))),
              Expanded(
                child: ListView(children: [
                  for (final s in _schools)
                    CheckboxListTile(
                      value: temp.contains(s['id']),
                      title: Text(s['name'].toString()),
                      subtitle: Text(s['valid'] == true ? s['phone'].toString() : 'No valid phone number', style: TextStyle(color: s['valid'] == true ? null : const Color(0xFFD33F3F))),
                      onChanged: (v) => set(() => v == true ? temp.add(s['id'] as int) : temp.remove(s['id'])),
                    ),
                ]),
              ),
              Padding(padding: const EdgeInsets.all(16), child: GradButton(label: 'Done (${temp.length})', onPressed: () => Navigator.pop(c))),
            ]),
          ),
        ),
      ),
    );
    setState(() {
      _chosen
        ..clear()
        ..addAll(temp);
      _all = false;
    });
  }

  Future<void> _send() async {
    final ids = _targetIds;
    final text = _msg.text.trim();
    if (ids.isEmpty || text.isEmpty) {
      await showMessage(context, 'Check the details', 'Choose at least one school and type a message.');
      return;
    }
    final ok = await confirm(context, 'Send broadcast?', 'This sends the message to ${ids.length} school(s) and spends real SMS wallet balance.', 'Send');
    if (!ok) return;
    setState(() => _busy = true);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'sms/broadcast', body: {'tenant_ids': ids, 'message': text}, timeout: const Duration(seconds: 60)) as Map);
      ref.invalidate(smsStoreProvider);
      if (!mounted) return;
      _msg.clear();
      setState(() => _wallet = d['wallet'] is num ? (d['wallet'] as num).toDouble() : _wallet);
      await showMessage(context, 'Sent', d['message'].toString());
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not sent', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final len = _msg.text.length;
    final pages = len == 0 ? 0 : (len / 160).ceil();
    final sendLabel = _all ? 'All Schools (${_schools.where((s) => s['valid'] == true).length})' : (_chosen.isEmpty ? 'Select Specific Schools' : '${_chosen.length} selected');
    return PopScope(
      canPop: _msg.text.trim().isEmpty || _busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await confirm(context, 'Discard message?', 'Your message has not been sent.', 'Discard');
        if (leave && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: brandBar(context, back: true, title: 'Broadcast System'),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const PageHeader(showTitle: false, title: 'Broadcast System', subtitle: 'Send SMS to multiple schools', icon: Icons.send_outlined),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              ErrorBox(_error!, onRetry: _load)
            else ...[
              const Text('Send To', style: TextStyle(fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              PickField<bool>(label: 'Recipients', value: _all, options: {true: 'All Schools (${_schools.where((s) => s['valid'] == true).length})', false: 'Select Specific Schools'}, onChanged: (v) {
                setState(() => _all = v);
                if (!v) _pickSchools();
              }),
              if (!_all) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(onPressed: _pickSchools, icon: const Icon(Icons.checklist), label: Text(sendLabel)),
              ],
              const SizedBox(height: 14),
              const Text('Message', style: TextStyle(fontWeight: FontWeight.w500)),
              const SizedBox(height: 8),
              TextField(controller: _msg, maxLines: 7, maxLength: 1000, buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null, onChanged: (_) => setState(() {}), decoration: const InputDecoration(hintText: 'Type your SMS message here...')),
              Align(alignment: Alignment.centerRight, child: Text('$len / 160 ($pages page${pages == 1 ? '' : 's'})', style: TextStyle(fontSize: 12, color: len > 160 ? const Color(0xFFD33F3F) : cs.onSurfaceVariant))),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: cs.primary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(12)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.info_outline, color: cs.primary, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text('The message goes to the admin phone of each selected school through the SMS gateway. Wallet balance: ${naira(_wallet)}. Schools without a valid phone number are skipped.', style: const TextStyle(fontSize: 13))),
                ]),
              ),
              const SizedBox(height: 16),
              GradButton(label: 'Send Broadcast', icon: Icons.send_outlined, busy: _busy, onPressed: _send),
            ],
          ],
        ),
      ),
    );
  }
}
