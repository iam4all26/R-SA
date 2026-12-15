import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'school_actions.dart';
import 'page_hero.dart';
import 'widgets.dart';

const _red = Color(0xFFD33F3F);

class MigrationScreen extends ConsumerStatefulWidget {
  const MigrationScreen({super.key});

  @override
  ConsumerState<MigrationScreen> createState() => _MigrationScreenState();
}

class _MigrationScreenState extends ConsumerState<MigrationScreen> {
  final _sql = TextEditingController();
  bool _confirm = false, _schema = true, _busy = false;
  Map<String, dynamic>? _fresh;

  @override
  void dispose() {
    _sql.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    if (_sql.text.trim().isEmpty || !_confirm) {
      await showMessage(context, 'Not ready', 'Enter the SQL and tick the confirmation box.');
      return;
    }
    if (!await confirm(context, 'Run on ALL schools?', 'This SQL runs on every school database - active, suspended and expired. It cannot be undone from the app. Make sure you have a fresh backup.', 'Run Migration', color: _red)) return;
    setState(() => _busy = true);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'migration/run', body: {'sql': _sql.text, 'confirm': 1, 'update_schema': _schema ? 1 : 0}, timeout: const Duration(minutes: 10)) as Map);
      if (!mounted) return;
      setState(() {
        _fresh = Map<String, dynamic>.from(d['log'] as Map);
        _confirm = false;
      });
      await showMessage(context, 'Migration finished', d['message'].toString());
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not run', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final saved = ref.watch(migrationLogProvider);
    final log = _fresh ?? saved.valueOrNull;
    return PopScope(
      canPop: _sql.text.trim().isEmpty || _busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirm(context, 'Discard SQL?', 'The SQL you typed has not been run.', 'Discard') && context.mounted) Navigator.pop(context);
      },
      child: HeroScaffold(
        title: 'SQL Migration',
        subtitle: 'Run database migration across all schools',
        image: 'assets/images/sql_3d.png',
        imageWidth: 130,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: _red.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? 0.16 : 0.09), border: Border.all(color: _red.withValues(alpha: 0.4)), borderRadius: BorderRadius.circular(16)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Tile3D(Icons.warning_amber_rounded, color: _red, size: 40),
              SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('HIGH RISK OPERATION', style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFFFF8A8A) : _red, fontWeight: FontWeight.w600)),
                SizedBox(height: 2),
                Text('This runs your SQL on every school database and can affect ALL schools. Back up first.', style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface)),
              ])),
            ]),
          ),
          const SizedBox(height: 14),
          const Row(children: [
            Tile3D(Icons.code_rounded, color: kSaPurple, size: 34),
            SizedBox(width: 10),
            Text('SQL Command', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16)),
          ]),
          const SizedBox(height: 10),
          TextField(controller: _sql, onChanged: (_) => setState(() {}), maxLines: 9, style: const TextStyle(fontFamily: 'monospace', fontSize: 13), decoration: const InputDecoration(hintText: "ALTER TABLE schools\nADD COLUMN plan_type VARCHAR(20) NOT NULL DEFAULT 'basic';")),
          const SizedBox(height: 8),
          CheckboxListTile(contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, value: _schema, onChanged: (v) => setState(() => _schema = v == true), title: const Text('Update the master schema file afterwards', style: TextStyle(fontSize: 14))),
          CheckboxListTile(contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, activeColor: _red, value: _confirm, onChanged: (v) => setState(() => _confirm = v == true), title: const Text('I understand this will run on ALL schools and I have a backup.', style: TextStyle(fontSize: 14))),
          const SizedBox(height: 8),
          FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: _red, minimumSize: const Size(0, 54), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), onPressed: _busy ? null : _run, icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.play_arrow), label: Text(_busy ? 'Running... keep this screen open' : 'Run Migration')),
          const SectionTitle('Execution Log'),
          if (log == null)
            AppCard(child: Padding(padding: const EdgeInsets.all(20), child: Text('No migration has been run yet.', style: TextStyle(color: cs.onSurfaceVariant))))
          else ...[
            Text('${log['message']}  |  ${fmtDate(log['ran_at'].toString())}, ${fmtTime(log['ran_at'].toString())}', style: const TextStyle(fontWeight: FontWeight.w500)),
            const SizedBox(height: 8),
            for (final r in (log['results'] as List))
              AppCard(
                child: ListTile(
                  dense: true,
                  leading: Icon(r['status'] == 'success' ? Icons.check_circle : Icons.error, color: r['status'] == 'success' ? const Color(0xFF1E9E6A) : _red),
                  title: Text(r['school'].toString(), style: const TextStyle(fontWeight: FontWeight.w500)),
                  subtitle: Text(r['status'] == 'success' ? r['db'].toString() : '${r['db']}\n${r['message']}', style: const TextStyle(fontSize: 12)),
                ),
              ),
          ],
        ]),
      ),
    );
  }
}
