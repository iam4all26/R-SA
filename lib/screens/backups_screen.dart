import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'page_hero.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
String _size(int b) => b >= 1048576 ? '${(b / 1048576).toStringAsFixed(1)} MB' : '${(b / 1024).toStringAsFixed(1)} KB';

class BackupsScreen extends ConsumerStatefulWidget {
  const BackupsScreen({super.key});

  @override
  ConsumerState<BackupsScreen> createState() => _BackupsScreenState();
}

class _BackupsScreenState extends ConsumerState<BackupsScreen> {
  String _mode = 'all'; // all | global | pick
  final _picked = <String>{};
  bool _busy = false;

  Future<void> _pickSchools(List<Map<String, dynamic>> targets) async {
    final temp = {..._picked};
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.8),
            child: Column(children: [
              const Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 8), child: Align(alignment: Alignment.centerLeft, child: Text('Choose what to back up', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500)))),
              Expanded(
                child: ListView(children: [
                  for (final t in targets)
                    CheckboxListTile(value: temp.contains(t['key']), title: Text(t['label'].toString()), subtitle: Text(t['sub'].toString()), onChanged: (v) => set(() => v == true ? temp.add(t['key'].toString()) : temp.remove(t['key']))),
                ]),
              ),
              Padding(padding: const EdgeInsets.all(16), child: GradButton(label: 'Done (${temp.length})', onPressed: () => Navigator.pop(c))),
            ]),
          ),
        ),
      ),
    );
    setState(() {
      _picked
        ..clear()
        ..addAll(temp);
    });
  }

  Future<void> _run(List<Map<String, dynamic>> targets) async {
    final keys = _mode == 'all' ? [for (final t in targets) t['key'].toString()] : _mode == 'global' ? ['global'] : _picked.toList();
    if (keys.isEmpty) {
      await showMessage(context, 'Nothing selected', 'Choose at least one database to back up.');
      return;
    }
    if (!await confirm(context, 'Create backup?', 'This backs up ${keys.length} database(s). It can take a few minutes on a large platform - keep this screen open.', 'Create')) return;
    setState(() => _busy = true);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'backups/run', body: {'targets': keys}, timeout: const Duration(minutes: 6)) as Map);
      ref.invalidate(backupsProvider);
      if (mounted) await showMessage(context, 'Backup created', d['message'].toString());
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Backup failed', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Downloads the backup inside the app, then lets you choose the folder to save it in.
  Future<void> _download(String file) async {
    final progress = ValueNotifier<double?>(null);
    var dialogOpen = false;
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'backups/link', body: {'file': file}) as Map);
      if (!mounted) return;
      dialogOpen = true;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PopScope(
          canPop: false,
          child: AlertDialog(
            title: const Text('Downloading backup'),
            content: ValueListenableBuilder<double?>(
              valueListenable: progress,
              builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(file, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 14),
                LinearProgressIndicator(value: v),
                const SizedBox(height: 8),
                Text(v == null ? 'Starting...' : '${(v * 100).round()}%', style: const TextStyle(fontSize: 12)),
              ]),
            ),
          ),
        ),
      );
      final res = await Dio().get<List<int>>(
        d['url'].toString(),
        options: Options(responseType: ResponseType.bytes, receiveTimeout: const Duration(minutes: 15)),
        onReceiveProgress: (got, total) {
          if (total > 0) progress.value = got / total;
        },
      );
      if (mounted && dialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
        dialogOpen = false;
      }
      final bytes = Uint8List.fromList(res.data ?? const <int>[]);
      if (bytes.isEmpty) throw 'The downloaded file was empty.';
      final saved = await FilePicker.platform.saveFile(dialogTitle: 'Choose where to save the backup', fileName: file, bytes: bytes);
      if (!mounted) return;
      if (saved == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Not saved. You closed the folder picker.')));
      } else {
        await showMessage(context, 'Backup saved', '$file (${_size(bytes.length)}) was saved.');
      }
    } on ApiException catch (e) {
      if (mounted && dialogOpen) Navigator.of(context, rootNavigator: true).pop();
      if (mounted) await showMessage(context, 'Not available', e.message);
    } catch (e) {
      if (mounted && dialogOpen) Navigator.of(context, rootNavigator: true).pop();
      if (mounted) await showMessage(context, 'Download failed', e is DioException ? 'The download was interrupted. Check your connection and try again.' : e.toString());
    } finally {
      progress.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final data = ref.watch(backupsProvider);
    return HeroScaffold(
      title: 'System Backups',
      subtitle: 'Create and manage platform backups',
      image: 'assets/images/backup_3d.png',
      imageWidth: 125,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(backupsProvider);
          try {
            await ref.read(backupsProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const SizedBox(height: 14),
            data.when(
              loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load backups.', onRetry: () => ref.invalidate(backupsProvider)),
              data: (d) {
                final targets = (d['targets'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                final files = (d['files'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Row(children: [
                    Tile3D(Icons.cloud_upload_rounded, color: kSaPurple, size: 34),
                    SizedBox(width: 10),
                    Text('Create New Backup', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16)),
                  ]),
                  const SizedBox(height: 10),
                  PickField<String>(label: 'Backup type', value: _mode, options: {'all': 'Everything (global + all ${targets.length - 1} schools)', 'global': 'Global registry only', 'pick': 'Choose schools...'}, onChanged: (v) {
                    setState(() => _mode = v);
                    if (v == 'pick') _pickSchools(targets);
                  }),
                  if (_mode == 'pick') Padding(padding: const EdgeInsets.only(top: 8), child: OutlinedButton.icon(onPressed: () => _pickSchools(targets), icon: const Icon(Icons.checklist), label: Text('${_picked.length} selected'))),
                  const SizedBox(height: 12),
                  GradButton(label: 'Create Backup', icon: Icons.cloud_upload_outlined, busy: _busy, onPressed: () => _run(targets)),
                  const SizedBox(height: 4),
                  if (_busy) Text('Working... this can take a few minutes.', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                  SectionTitle('Available Backups (${files.length})'),
                  if (files.isEmpty) AppCard(child: Padding(padding: const EdgeInsets.all(24), child: Center(child: Text('No backups yet.', style: TextStyle(color: cs.onSurfaceVariant))))),
                  for (final f in files)
                    Padding(
                      padding: EdgeInsets.zero,
                      child: AppCard(
                        child: ListTile(
                          leading: Tile3D(Icons.folder_zip_rounded, color: kSaPurple, size: 42),
                          title: Text(f['file'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                          subtitle: Text('${_size(_i(f['size']))}  |  ${fmtDate(f['created_at'].toString())}, ${fmtTime(f['created_at'].toString())}'),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(style: IconButton.styleFrom(backgroundColor: kSaPurple.withValues(alpha: 0.1)), icon: const Icon(Icons.download_rounded, color: kSaPurple, size: 20), onPressed: () => _download(f['file'].toString())),
                            IconButton(
                              style: IconButton.styleFrom(backgroundColor: const Color(0xFFD33F3F).withValues(alpha: 0.1)),
                              icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFD33F3F), size: 20),
                              onPressed: () async {
                                if (!await confirm(context, 'Delete backup?', '${f['file']} will be deleted from the server.', 'Delete', color: const Color(0xFFD33F3F))) return;
                                try {
                                  await ref.read(sessionProvider.notifier).call('POST', 'backups/delete', body: {'file': f['file']});
                                  ref.invalidate(backupsProvider);
                                } on ApiException catch (e) {
                                  if (context.mounted) await showMessage(context, 'Not done', e.message);
                                }
                              },
                            ),
                          ]),
                        ),
                      ),
                    ),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}
