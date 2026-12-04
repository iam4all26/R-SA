import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'widgets.dart';

class SmsGatewayScreen extends ConsumerStatefulWidget {
  const SmsGatewayScreen({super.key});

  @override
  ConsumerState<SmsGatewayScreen> createState() => _SmsGatewayScreenState();
}

class _SmsGatewayScreenState extends ConsumerState<SmsGatewayScreen> {
  final _key = TextEditingController();
  final _sender = TextEditingController();
  bool _dnd = true, _show = false, _loading = true, _saving = false, _testing = false, _dirty = false;
  String _hint = '', _lastChecked = '';
  double _balance = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _key.dispose();
    _sender.dispose();
    super.dispose();
  }

  void _apply(Map<String, dynamic> s) {
    _sender.text = s['sender_name'].toString();
    _dnd = s['force_dnd'] == true;
    _hint = s['key_hint'].toString();
    _lastChecked = s['last_checked'].toString();
    _balance = s['balance'] is num ? (s['balance'] as num).toDouble() : 0;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'sms/settings') as Map);
      if (!mounted) return;
      setState(() {
        _apply(Map<String, dynamic>.from(d['settings'] as Map));
        _loading = false;
        _dirty = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    final clean = _sender.text.replaceAll(' ', '');
    if (clean.length > 11 || !RegExp(r'^[A-Za-z0-9]*$').hasMatch(clean)) {
      await showMessage(context, 'Check the sender name', 'Use 11 letters or numbers at most, with no symbols.');
      return;
    }
    setState(() => _saving = true);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'sms/settings', body: {'api_key': _key.text.trim(), 'sender_name': _sender.text.trim(), 'force_dnd': _dnd ? 1 : 0}) as Map);
      ref.invalidate(smsStoreProvider);
      if (!mounted) return;
      setState(() {
        _apply(Map<String, dynamic>.from(d['settings'] as Map));
        _key.clear();
        _dirty = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not saved', e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _test() async {
    final phone = TextEditingController();
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Send test SMS'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('A short test message is sent from the wallet. This uses real balance.', style: TextStyle(fontSize: 13)),
          const SizedBox(height: 10),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(100, 44)), onPressed: () => Navigator.pop(c, true), child: const Text('Send')),
        ],
      ),
    );
    final number = phone.text.trim();
    phone.dispose();
    if (go != true || !mounted) return;
    setState(() => _testing = true);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'sms/test', body: {'phone': number}, timeout: const Duration(seconds: 45)) as Map);
      if (!mounted) return;
      setState(() => _balance = d['balance'] is num ? (d['balance'] as num).toDouble() : _balance);
      await showMessage(context, 'Test sent', d['message'].toString());
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Test failed', e.message);
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_dirty || _saving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await confirm(context, 'Discard changes?', 'Your gateway changes have not been saved.', 'Discard');
        if (leave && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: brandBar(context, back: true, title: 'SMS Gateway'),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const PageHeader(showTitle: false, title: 'SMS Gateway', subtitle: 'Configure SMS API for sending messages', icon: Icons.chat_bubble_outline),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              ErrorBox(_error!, onRetry: _load)
            else ...[
              const InputDecorator(decoration: InputDecoration(labelText: 'Gateway Provider'), child: Text('80koboSMS')),
              const SizedBox(height: 12),
              TextField(
                controller: _key,
                obscureText: !_show,
                onChanged: (_) => setState(() => _dirty = true),
                decoration: InputDecoration(
                  labelText: 'API Key',
                  hintText: _hint.isEmpty ? 'Paste your API key' : '$_hint  (leave blank to keep)',
                  suffixIcon: IconButton(icon: Icon(_show ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _show = !_show)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(controller: _sender, maxLength: 11, onChanged: (_) => setState(() => _dirty = true), decoration: const InputDecoration(labelText: 'Sender Name', counterText: '')),
              const SizedBox(height: 8),
              AppCard(
                child: SwitchListTile(
                  value: _dnd,
                  onChanged: (v) => setState(() {
                    _dnd = v;
                    _dirty = true;
                  }),
                  title: const Text('Force DND (Do Not Disturb)', style: TextStyle(fontWeight: FontWeight.w500)),
                  subtitle: const Text('Filter out numbers in DND list'),
                ),
              ),
              const SizedBox(height: 8),
              AppCard(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    const Icon(Icons.savings_outlined, color: Color(0xFFE8890C), size: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Wallet Balance', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                        Text(naira(_balance), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500, color: cs.primary)),
                      ]),
                    ),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('Last Checked', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                      Text(_lastChecked.isEmpty ? '-' : '${fmtDate(_lastChecked)}, ${fmtTime(_lastChecked)}', style: const TextStyle(fontSize: 12)),
                    ]),
                  ]),
                ),
              ),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 54)),
                    onPressed: _testing ? null : _test,
                    icon: _testing ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_outlined),
                    label: const Text('Test SMS'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: GradButton(label: 'Save Gateway', icon: Icons.save_outlined, busy: _saving, onPressed: _save)),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}
