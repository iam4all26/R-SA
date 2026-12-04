import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'widgets.dart';

class SmtpScreen extends ConsumerWidget {
  const SmtpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(smtpProvider);
    return Scaffold(
      appBar: brandBar(context, back: true, title: 'SMTP Configuration'),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Padding(padding: const EdgeInsets.all(16), child: ErrorBox(e is ApiException ? e.message : 'Could not load the email settings.', onRetry: () => ref.invalidate(smtpProvider))),
        data: (d) => _SmtpForm(s: d),
      ),
    );
  }
}

class _SmtpForm extends ConsumerStatefulWidget {
  final Map<String, dynamic> s;
  const _SmtpForm({required this.s});

  @override
  ConsumerState<_SmtpForm> createState() => _SmtpFormState();
}

class _SmtpFormState extends ConsumerState<_SmtpForm> {
  late final _host = TextEditingController(text: widget.s['host'].toString());
  late final _port = TextEditingController(text: '${widget.s['port']}');
  late final _user = TextEditingController(text: widget.s['username'].toString());
  final _pass = TextEditingController();
  late final _fromName = TextEditingController(text: widget.s['from_name'].toString());
  late final _fromEmail = TextEditingController(text: widget.s['from_email'].toString());
  late String _secure = widget.s['secure'].toString();
  bool _show = false, _busy = false, _dirty = false;

  @override
  void dispose() {
    for (final c in [_host, _port, _user, _pass, _fromName, _fromEmail]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'smtp', body: {'host': _host.text.trim(), 'port': int.tryParse(_port.text.trim()) ?? 587, 'username': _user.text.trim(), 'password': _pass.text, 'secure': _secure, 'from_name': _fromName.text.trim(), 'from_email': _fromEmail.text.trim()}) as Map);
      if (!mounted) return;
      setState(() => _dirty = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not saved', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    void touch() => setState(() => _dirty = true);
    return PopScope(
      canPop: !_dirty || _busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirm(context, 'Discard changes?', 'Your changes have not been saved.', 'Discard') && context.mounted) Navigator.pop(context);
      },
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
        const PageHeader(showTitle: false, title: 'SMTP Configuration', subtitle: 'Configure email server for notifications', icon: Icons.mail_outline),
        const SizedBox(height: 14),
        TextField(controller: _host, onChanged: (_) => touch(), keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'SMTP Host', hintText: 'smtp.example.com')),
        const SizedBox(height: 12),
        TextField(controller: _port, onChanged: (_) => touch(), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Port')),
        const SizedBox(height: 12),
        TextField(controller: _user, onChanged: (_) => touch(), keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Username')),
        const SizedBox(height: 12),
        TextField(
          controller: _pass,
          onChanged: (_) => touch(),
          obscureText: !_show,
          decoration: InputDecoration(
            labelText: 'Password',
            hintText: widget.s['password_set'] == true ? 'Saved  (leave blank to keep)' : 'Enter the password',
            suffixIcon: IconButton(icon: Icon(_show ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _show = !_show)),
          ),
        ),
        const SizedBox(height: 12),
        PickField<String>(label: 'Security', value: _secure, options: const {'tls': 'TLS', 'ssl': 'SSL', '': 'None'}, onChanged: (v) => setState(() {
              _secure = v;
              _dirty = true;
            })),
        const SizedBox(height: 12),
        TextField(controller: _fromName, onChanged: (_) => touch(), decoration: const InputDecoration(labelText: 'From Name')),
        const SizedBox(height: 12),
        TextField(controller: _fromEmail, onChanged: (_) => touch(), keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'From Email')),
        const SizedBox(height: 18),
        GradButton(label: 'Save Configuration', icon: Icons.save_outlined, busy: _busy, onPressed: _save),
      ]),
    );
  }
}
