import 'dart:io';
import 'package:dio/dio.dart' show FormData, MultipartFile;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'bi_icons.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'page_hero.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
const _red = Color(0xFFD33F3F);

Future<void> _call(BuildContext context, WidgetRef ref, String path, Map<String, dynamic> body, void Function() after) async {
  try {
    final d = await ref.read(sessionProvider.notifier).call('POST', path, body: body);
    after();
    if (context.mounted && d is Map && d['message'] != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
  } on ApiException catch (e) {
    if (context.mounted) await showMessage(context, 'Not done', e.message);
  }
}

// ---------------------------------------------------------------- categories

class AcademyScreen extends ConsumerStatefulWidget {
  const AcademyScreen({super.key});

  @override
  ConsumerState<AcademyScreen> createState() => _AcademyScreenState();
}

class _AcademyScreenState extends ConsumerState<AcademyScreen> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _form(Map<String, dynamic> meta, Map<String, dynamic>? c) async {
    final title = TextEditingController(text: c?['title']?.toString() ?? '');
    final desc = TextEditingController(text: c?['description']?.toString() ?? '');
    final icon = TextEditingController(text: c?['icon']?.toString() ?? 'bi-play-circle');
    final sort = TextEditingController(text: '${c?['sort_order'] ?? 0}');
    final roles = Map<String, String>.from(meta['roles'] as Map);
    final plans = <String, String>{'basic': 'Basic (free for all)', 'standard': 'Standard', 'premium': 'Premium'};
    var role = c?['role_key']?.toString() ?? 'all';
    var plan = c?['min_plan']?.toString() ?? 'basic';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Image.asset('assets/images/folder_3d.png', width: 64, height: 64, fit: BoxFit.contain),
              const SizedBox(width: 12),
              Text(c == null ? 'New Category' : 'Edit Category', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
            ]),
            const SizedBox(height: 14),
            TextField(controller: title, decoration: const InputDecoration(labelText: 'Title')),
            const SizedBox(height: 12),
            PickField<String>(label: 'Audience', value: role, options: roles, onChanged: (v) => set(() => role = v)),
            const SizedBox(height: 12),
            PickField<String>(label: 'Minimum plan', value: plan, options: plans, onChanged: (v) => set(() => plan = v)),
            const SizedBox(height: 12),
            TextField(controller: desc, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
            const SizedBox(height: 12),
            TextField(controller: icon, decoration: const InputDecoration(labelText: 'Icon name', helperText: 'A Bootstrap icon name, for example bi-play-circle')),
            const SizedBox(height: 12),
            TextField(controller: sort, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Display order')),
            const SizedBox(height: 16),
            GradButton(
              label: 'Save Category',
              icon: Icons.save_outlined,
              onPressed: () async {
                if (title.text.trim().isEmpty) {
                  await showMessage(ctx, 'Check the details', 'Enter a category title.');
                  return;
                }
                Navigator.pop(ctx);
                await _call(context, ref, 'academy/category/save', {'id': c?['id'] ?? 0, 'title': title.text.trim(), 'role_key': role, 'min_plan': plan, 'description': desc.text.trim(), 'icon': icon.text.trim(), 'sort_order': int.tryParse(sort.text.trim()) ?? 0}, () => ref.invalidate(academyCategoriesProvider));
              },
            ),
          ]),
        ),
      ),
    );
    title.dispose();
    desc.dispose();
    icon.dispose();
    sort.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final data = ref.watch(academyCategoriesProvider);
    final meta = data.valueOrNull;
    return HeroScaffold(
      title: 'Recordly Academy',
      subtitle: 'Manage training categories and videos',
      image: 'assets/images/academy_3d.png',
      imageWidth: 130,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(academyCategoriesProvider);
          try {
            await ref.read(academyCategoriesProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: TextField(controller: _q, onChanged: (_) => setState(() {}), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search category...'))),
              const SizedBox(width: 10),
              FilledButton.icon(style: FilledButton.styleFrom(minimumSize: const Size(0, 52)), onPressed: meta == null ? null : () => _form(meta, null), icon: const Icon(Icons.add), label: const Text('Add Category')),
            ]),
            const SizedBox(height: 14),
            data.when(
              loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load the Academy.', onRetry: () => ref.invalidate(academyCategoriesProvider)),
              data: (d) {
                final q = _q.text.trim().toLowerCase();
                final list = (d['categories'] as List).map((e) => Map<String, dynamic>.from(e as Map)).where((c) => q.isEmpty || c['title'].toString().toLowerCase().contains(q)).toList();
                if (list.isEmpty) return AppCard(child: Padding(padding: const EdgeInsets.all(28), child: Center(child: Text('No categories found.', style: TextStyle(color: cs.onSurfaceVariant)))));
                return Column(children: [
                  for (final c in list)
                    Padding(
                      padding: EdgeInsets.zero,
                      child: AppCard(
                        child: ListTile(
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AcademyVideosScreen(categoryId: _i(c['id']), title: c['title'].toString()))),
                          leading: AccentIcon(biIcon(c['icon'].toString()), color: cs.primary),
                          title: Text(c['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w500)),
                          subtitle: Text('${_i(c['videos'])} videos  |  ${c['role_label']}  |  ${c['min_plan']}'),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(icon: const Icon(Icons.edit_outlined, color: kSaPurple), onPressed: () => _form(d, c)),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: _red),
                              onPressed: () async {
                                if (!await confirm(context, 'Delete category?', 'This deletes "${c['title']}" and all ${_i(c['videos'])} of its videos, including uploaded files. This cannot be undone.', 'Delete', color: _red)) return;
                                if (context.mounted) await _call(context, ref, 'academy/category/delete', {'id': c['id']}, () => ref.invalidate(academyCategoriesProvider));
                              },
                            ),
                          ]),
                        ),
                      ),
                    ),
                  const SectionTitle('Actions'),
                  Row(children: [
                    Expanded(child: _ActionTile(Icons.video_library_outlined, 'Manage Videos', () async {
                      final id = await pickOne<int>(context, 'Choose a category', {for (final c in list) _i(c['id']): c['title'].toString()}, null);
                      if (id != null && context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => AcademyVideosScreen(categoryId: id, title: list.firstWhere((c) => _i(c['id']) == id)['title'].toString())));
                    })),
                    const SizedBox(width: 10),
                    Expanded(child: _ActionTile(Icons.create_new_folder_outlined, 'New Category', () => _form(d, null))),
                  ]),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _ActionTile(this.icon, this.label, this.onTap);

  @override
  Widget build(BuildContext context) => AppCard(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(children: [Icon(icon, color: Theme.of(context).colorScheme.primary, size: 28), const SizedBox(height: 6), Text(label, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13))]),
          ),
        ),
      );
}

// -------------------------------------------------------------------- videos

class AcademyVideosScreen extends ConsumerWidget {
  final int categoryId;
  final String title;
  const AcademyVideosScreen({super.key, required this.categoryId, required this.title});

  String _watchUrl(Map<String, dynamic> v) {
    switch (v['type']) {
      case 'youtube':
        return 'https://www.youtube.com/watch?v=${v['youtube_id']}';
      case 'upload':
        return 'https://recordly.ng${v['file_path']}';
      default:
        return v['direct_url'].toString();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final data = ref.watch(academyVideosProvider(categoryId));
    return HeroScaffold(
      title: title,
      subtitle: 'Manage videos for this category',
      image: 'assets/images/academy_3d.png',
      imageWidth: 100,
      child: Stack(children: [
        RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(academyVideosProvider(categoryId));
          try {
            await ref.read(academyVideosProvider(categoryId).future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
          children: [
            const SizedBox(height: 14),
            data.when(
              loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load videos.', onRetry: () => ref.invalidate(academyVideosProvider(categoryId))),
              data: (d) {
                final list = (d['videos'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                if (list.isEmpty) return AppCard(child: Padding(padding: const EdgeInsets.all(28), child: Center(child: Text('No videos yet. Tap Add Video.', style: TextStyle(color: cs.onSurfaceVariant)))));
                return Column(children: [
                  for (final v in list)
                    Padding(
                      padding: EdgeInsets.zero,
                      child: AppCard(
                        child: ListTile(
                          leading: IconButton(icon: Icon(Icons.play_circle_fill, color: cs.primary, size: 34), onPressed: () => openLink(context, _watchUrl(v))),
                          title: Text(v['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w500)),
                          subtitle: Text('${v['type'] == 'youtube' ? 'YouTube' : v['type'] == 'upload' ? 'Uploaded file' : 'Direct link'}  |  order ${v['sort_order']}'),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, color: kSaPurple),
                              onPressed: () async {
                                final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => VideoFormScreen(categoryId: categoryId, video: v)));
                                if (ok == true) ref.invalidate(academyVideosProvider(categoryId));
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: _red),
                              onPressed: () async {
                                if (!await confirm(context, 'Delete video?', '"${v['title']}" will be removed${v['type'] == 'upload' ? ' along with its uploaded file' : ''}.', 'Delete', color: _red)) return;
                                if (context.mounted) {
                                  await _call(context, ref, 'academy/video/delete', {'id': v['id']}, () {
                                    ref.invalidate(academyVideosProvider(categoryId));
                                    ref.invalidate(academyCategoriesProvider);
                                  });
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
        Positioned(right: 16, bottom: 16, child: FloatingActionButton.extended(
        onPressed: () async {
          final ok = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => VideoFormScreen(categoryId: categoryId)));
          if (ok == true) {
            ref.invalidate(academyVideosProvider(categoryId));
            ref.invalidate(academyCategoriesProvider);
          }
        },
        icon: const Icon(Icons.add),
        label: const Text('Add Video'),
      )),
      ]),
    );
  }
}

class VideoFormScreen extends ConsumerStatefulWidget {
  final int categoryId;
  final Map<String, dynamic>? video;
  const VideoFormScreen({super.key, required this.categoryId, this.video});

  @override
  ConsumerState<VideoFormScreen> createState() => _VideoFormScreenState();
}

class _VideoFormScreenState extends ConsumerState<VideoFormScreen> {
  late final _title = TextEditingController(text: widget.video?['title']?.toString() ?? '');
  late final _desc = TextEditingController(text: widget.video?['description']?.toString() ?? '');
  late final _sort = TextEditingController(text: '${widget.video?['sort_order'] ?? 0}');
  late final _yt = TextEditingController(text: widget.video?['type'] == 'youtube' ? 'https://youtu.be/${widget.video?['youtube_id']}' : '');
  late final _url = TextEditingController(text: widget.video?['direct_url']?.toString() ?? '');
  late String _type = widget.video?['type']?.toString() ?? 'youtube';
  PlatformFile? _file;
  double _progress = 0;
  bool _busy = false, _dirty = false;

  @override
  void dispose() {
    for (final c in [_title, _desc, _sort, _yt, _url]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.video, withData: false);
    final f = r?.files.single;
    if (f == null || f.path == null) return;
    final ext = f.name.split('.').last.toLowerCase();
    if (!['mp4', 'webm', 'ogg'].contains(ext)) {
      if (mounted) await showMessage(context, 'Unsupported file', 'Choose an mp4, webm or ogg video.');
      return;
    }
    setState(() {
      _file = f;
      _dirty = true;
    });
  }

  /// Sends the file in 512 KB pieces (the website does the same to get past hosting limits).
  Future<Map<String, dynamic>> _upload(PlatformFile f) async {
    const chunk = 512 * 1024;
    final ext = f.name.split('.').last.toLowerCase();
    final temp = 'rsa_${DateTime.now().millisecondsSinceEpoch}.$ext';
    final raf = await File(f.path!).open();
    try {
      final len = await raf.length();
      final total = (len / chunk).ceil();
      Map<String, dynamic> last = {};
      for (var i = 0; i < total; i++) {
        await raf.setPosition(i * chunk);
        final bytes = await raf.read(i == total - 1 ? len - i * chunk : chunk);
        final form = FormData.fromMap({'chunk_index': i, 'total_chunks': total, 'temp_filename': temp, 'video_chunk': MultipartFile.fromBytes(bytes, filename: 'chunk.bin')});
        last = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'academy/video/chunk', form: form, timeout: const Duration(seconds: 90)) as Map);
        if (mounted) setState(() => _progress = (i + 1) / total);
      }
      return last;
    } finally {
      await raf.close();
    }
  }

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      await showMessage(context, 'Check the details', 'Enter a video title.');
      return;
    }
    setState(() {
      _busy = true;
      _progress = 0;
    });
    try {
      final body = <String, dynamic>{'id': widget.video?['id'] ?? 0, 'category_id': widget.categoryId, 'title': _title.text.trim(), 'description': _desc.text.trim(), 'sort_order': int.tryParse(_sort.text.trim()) ?? 0, 'type': _type, 'youtube_url': _yt.text.trim(), 'direct_url': _url.text.trim()};
      if (_type == 'upload' && _file != null) {
        final up = await _upload(_file!);
        body['file_path'] = up['file_path'];
        body['file_name'] = _file!.name;
      }
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'academy/video/save', body: body) as Map);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
      setState(() => _dirty = false);
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not saved', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    void touch() => setState(() => _dirty = true);
    return PopScope(
      canPop: !_dirty || _busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirm(context, 'Discard changes?', 'Your changes have not been saved.', 'Discard') && context.mounted) Navigator.pop(context);
      },
      child: HeroScaffold(
        title: widget.video == null ? 'Add Video' : 'Edit Video',
        subtitle: 'YouTube, direct link or uploaded file',
        image: 'assets/images/addvideo_3d.png',
        imageWidth: 125,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
          const SizedBox(height: 14),
          TextField(controller: _title, onChanged: (_) => touch(), decoration: const InputDecoration(labelText: 'Title')),
          const SizedBox(height: 12),
          TextField(controller: _desc, onChanged: (_) => touch(), maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 12),
          PickField<String>(label: 'Video type', value: _type, options: const {'youtube': 'YouTube', 'direct_url': 'Direct URL (mp4 link)', 'upload': 'Upload video file'}, onChanged: (v) => setState(() {
                _type = v;
                _dirty = true;
              })),
          const SizedBox(height: 12),
          if (_type == 'youtube') TextField(controller: _yt, onChanged: (_) => touch(), keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'YouTube link', hintText: 'https://www.youtube.com/watch?v=...')),
          if (_type == 'direct_url') TextField(controller: _url, onChanged: (_) => touch(), keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Direct video link', hintText: 'https://example.com/video.mp4')),
          if (_type == 'upload') ...[
            OutlinedButton.icon(onPressed: _busy ? null : _pick, icon: const Icon(Icons.upload_file), label: Text(_file == null ? (widget.video?['file_name'] != null && widget.video!['file_name'].toString().isNotEmpty ? 'Current: ${widget.video!['file_name']} (tap to replace)' : 'Choose video file') : _file!.name, overflow: TextOverflow.ellipsis)),
            if (_busy && _file != null) ...[
              const SizedBox(height: 10),
              LinearProgressIndicator(value: _progress),
              const SizedBox(height: 4),
              Text('Uploading: ${(_progress * 100).round()}%  - keep this screen open', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ],
          ],
          const SizedBox(height: 12),
          TextField(controller: _sort, onChanged: (_) => touch(), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Display order')),
          const SizedBox(height: 18),
          GradButton(label: 'Save Video', icon: Icons.save_outlined, busy: _busy, onPressed: _save),
        ]),
      ),
    );
  }
}
