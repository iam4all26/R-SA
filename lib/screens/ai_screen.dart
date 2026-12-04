import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'widgets.dart';

class AiScreen extends ConsumerWidget {
  const AiScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(aiProvider);
    return Scaffold(
      appBar: brandBar(context, back: true, title: 'AI Configuration'),
      body: data.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Padding(padding: const EdgeInsets.all(16), child: ErrorBox(e is ApiException ? e.message : 'Could not load the AI settings.', onRetry: () => ref.invalidate(aiProvider))),
        data: (d) => _AiForm(data: d),
      ),
    );
  }
}

class _AiForm extends ConsumerStatefulWidget {
  final Map<String, dynamic> data;
  const _AiForm({required this.data});

  @override
  ConsumerState<_AiForm> createState() => _AiFormState();
}

class _AiFormState extends ConsumerState<_AiForm> {
  final _key = TextEditingController();
  final _model = TextEditingController();
  final _url = TextEditingController();
  final _prompt = TextEditingController();
  late String _provider;
  bool _show = false, _busy = false, _dirty = false;

  Map<String, dynamic> get _presets => Map<String, dynamic>.from(widget.data['presets'] as Map);
  Map<String, dynamic> get _saved => Map<String, dynamic>.from(widget.data['saved'] as Map);

  @override
  void initState() {
    super.initState();
    _provider = widget.data['active'].toString();
    _fill();
  }

  /// Fills the fields with what is saved for the provider, or its default model and endpoint.
  void _fill() {
    final s = _saved[_provider] == null ? null : Map<String, dynamic>.from(_saved[_provider] as Map);
    final p = Map<String, dynamic>.from(_presets[_provider] as Map);
    _model.text = (s?['model']?.toString().isNotEmpty ?? false) ? s!['model'].toString() : p['model'].toString();
    _url.text = (s?['base_url']?.toString().isNotEmpty ?? false) ? s!['base_url'].toString() : p['base_url'].toString();
    _prompt.text = s?['system_prompt']?.toString() ?? '';
    _key.clear();
  }

  @override
  void dispose() {
    for (final c in [_key, _model, _url, _prompt]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'ai/save', body: {'provider': _provider, 'api_key': _key.text.trim(), 'model': _model.text.trim(), 'base_url': _url.text.trim(), 'system_prompt': _prompt.text.trim()}) as Map);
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
    final saved = _saved[_provider] == null ? null : Map<String, dynamic>.from(_saved[_provider] as Map);
    void touch() => setState(() => _dirty = true);
    return PopScope(
      canPop: !_dirty || _busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirm(context, 'Discard changes?', 'Your changes have not been saved.', 'Discard') && context.mounted) Navigator.pop(context);
      },
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
        const PageHeader(showTitle: false, title: 'AI Configuration', subtitle: 'Configure the AI service for lesson generation', icon: Icons.auto_awesome_outlined),
        const SizedBox(height: 14),
        PickField<String>(label: 'AI Provider / Service', value: _provider, options: {for (final e in _presets.entries) e.key: '${(e.value as Map)['label']}${(_saved[e.key] != null && (_saved[e.key] as Map)['active'] == true) ? '  (active)' : ''}'}, onChanged: (v) => setState(() {
              _provider = v;
              _fill();
              _dirty = true;
            })),
        const SizedBox(height: 12),
        TextField(
          controller: _key,
          onChanged: (_) => touch(),
          obscureText: !_show,
          decoration: InputDecoration(
            labelText: 'API Key',
            hintText: saved?['key_set'] == true ? '${saved!['key_hint']}  (leave blank to keep)' : 'Paste the API key',
            suffixIcon: IconButton(icon: Icon(_show ? Icons.visibility_off : Icons.visibility), onPressed: () => setState(() => _show = !_show)),
          ),
        ),
        const SizedBox(height: 12),
        TextField(controller: _model, onChanged: (_) => touch(), decoration: const InputDecoration(labelText: 'Model name')),
        const SizedBox(height: 12),
        TextField(controller: _url, onChanged: (_) => touch(), keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'API endpoint (base URL)')),
        const SizedBox(height: 12),
        TextField(controller: _prompt, onChanged: (_) => touch(), maxLines: 5, decoration: const InputDecoration(labelText: 'Lesson generation prompt', alignLabelWithHint: true)),
        const SizedBox(height: 8),
        const Text('Saving makes this the active provider. The key is stored on the server and is never shown again.', style: TextStyle(fontSize: 12)),
        const SizedBox(height: 16),
        GradButton(label: 'Save Configuration', icon: Icons.save_outlined, busy: _busy, onPressed: _save),
      ]),
    );
  }
}
