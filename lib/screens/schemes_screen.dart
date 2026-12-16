import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'page_hero.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
const _red = Color(0xFFD33F3F);
const _amber = Color(0xFFE8890C);
const _terms = {1: 'First Term', 2: 'Second Term', 3: 'Third Term'};

Future<bool> _post(BuildContext context, WidgetRef ref, String path, Map<String, dynamic> body, List<void Function()> after) async {
  try {
    final d = await ref.read(sessionProvider.notifier).call('POST', path, body: body);
    for (final a in after) {
      a();
    }
    if (context.mounted && d is Map && d['message'] != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
    return true;
  } on ApiException catch (e) {
    if (context.mounted) await showMessage(context, 'Not done', e.message);
    return false;
  }
}

class SchemesScreen extends ConsumerStatefulWidget {
  const SchemesScreen({super.key});

  @override
  ConsumerState<SchemesScreen> createState() => _SchemesScreenState();
}

class _SchemesScreenState extends ConsumerState<SchemesScreen> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _form(Map<String, dynamic>? s) async {
    final title = TextEditingController(text: s?['title']?.toString() ?? '');
    final source = TextEditingController(text: s?['source']?.toString() ?? '');
    final desc = TextEditingController(text: s?['description']?.toString() ?? '');
    var premium = s?['premium'] == true;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) => HeroScaffold(
      title: s == null ? 'New Scheme Pack' : 'Edit Scheme Pack',
      subtitle: 'Create a scheme pack for use across all schools',
      image: 'assets/images/newpack_3d.png',
      imageWidth: 125,
      child: StatefulBuilder(
        builder: (ctx, set) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 18, 16, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: title, decoration: const InputDecoration(labelText: 'Title', hintText: 'Lagos State Scheme of Work 2026')),
            const SizedBox(height: 12),
            TextField(controller: source, decoration: const InputDecoration(labelText: 'Source label', hintText: 'Lagos State Ministry of Education')),
            const SizedBox(height: 12),
            TextField(controller: desc, maxLines: 2, decoration: const InputDecoration(labelText: 'Description')),
            SwitchListTile(contentPadding: EdgeInsets.zero, value: premium, onChanged: (v) => set(() => premium = v), title: const Text('Premium pack'), subtitle: const Text('Only schools on a premium plan can import it')),
            const SizedBox(height: 8),
            GradButton(
              label: 'Save Pack',
              icon: Icons.save_outlined,
              onPressed: () async {
                if (title.text.trim().isEmpty) {
                  await showMessage(ctx, 'Check the details', 'Enter a title.');
                  return;
                }
                Navigator.pop(ctx);
                await _post(context, ref, 'schemes/save', {'id': s?['id'] ?? 0, 'title': title.text.trim(), 'source': source.text.trim(), 'description': desc.text.trim(), 'premium': premium ? 1 : 0}, [() => ref.invalidate(schemesProvider)]);
              },
            ),
          ]),
        ),
      ),
      ),
    ));
    title.dispose();
    source.dispose();
    desc.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final data = ref.watch(schemesProvider);
    return HeroScaffold(
      title: 'Global Scheme Library',
      subtitle: 'Manage scheme packs and topics',
      image: 'assets/images/schemelib_3d.png',
      imageWidth: 125,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(schemesProvider);
          try {
            await ref.read(schemesProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const SizedBox(height: 14),
            TextField(controller: _q, onChanged: (_) => setState(() {}), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search scheme pack...')),
            const SizedBox(height: 10),
            GradButton(label: 'Add Scheme Pack', icon: Icons.add, onPressed: () => _form(null)),
            const SizedBox(height: 14),
            data.when(
              loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load schemes.', onRetry: () => ref.invalidate(schemesProvider)),
              data: (all) {
                final q = _q.text.trim().toLowerCase();
                final list = all.where((s) => q.isEmpty || '${s['title']} ${s['source']}'.toLowerCase().contains(q)).toList();
                if (list.isEmpty) return AppCard(child: Padding(padding: const EdgeInsets.all(28), child: Center(child: Text('No scheme packs yet.', style: TextStyle(color: cs.onSurfaceVariant)))));
                return Column(children: [
                  for (final s in list)
                    Padding(
                      padding: EdgeInsets.zero,
                      child: AppCard(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SchemeItemsScreen(schemeId: _i(s['id']), title: s['title'].toString()))),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              AccentIcon(Icons.menu_book_outlined, color: cs.primary),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(s['title'].toString(), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
                                  const SizedBox(height: 2),
                                  Text('${s['source']}${s['source'].toString().isEmpty ? '' : '  |  '}${_i(s['topics'])} topics', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                                  const SizedBox(height: 6),
                                  StatusChip(s['premium'] == true ? 'Premium' : 'Free', s['premium'] == true ? _amber : const Color(0xFF1E9E6A)),
                                ]),
                              ),
                              PopupMenuButton<String>(
                                onSelected: (v) async {
                                  if (v == 'edit') {
                                    await _form(s);
                                  } else if (await confirm(context, 'Delete pack?', 'This deletes "${s['title']}" and all ${_i(s['topics'])} of its topics. This cannot be undone.', 'Delete', color: _red)) {
                                    if (context.mounted) await _post(context, ref, 'schemes/delete', {'id': s['id']}, [() => ref.invalidate(schemesProvider)]);
                                  }
                                },
                                itemBuilder: (_) => [PopupMenuItem(value: 'edit', child: Row(children: [Icon(Icons.edit_outlined, size: 19, color: kSaPurple), const SizedBox(width: 10), Text('Edit')])), PopupMenuItem(value: 'delete', child: Row(children: [Icon(Icons.delete_outline, size: 19, color: Color(0xFFD33F3F)), const SizedBox(width: 10), Text('Delete', style: const TextStyle(color: Color(0xFFD33F3F)))]))],
                              ),
                            ]),
                          ),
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

class SchemeItemsScreen extends ConsumerStatefulWidget {
  final int schemeId;
  final String title;
  const SchemeItemsScreen({super.key, required this.schemeId, required this.title});

  @override
  ConsumerState<SchemeItemsScreen> createState() => _SchemeItemsScreenState();
}

class _SchemeItemsScreenState extends ConsumerState<SchemeItemsScreen> {
  final _q = TextEditingController();
  String? _fClass, _fSubject;
  int? _fTerm;
  int _limit = 40;

  void _refresh() {
    ref.invalidate(schemeItemsProvider(widget.schemeId));
    ref.invalidate(schemesProvider);
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _form(Map<String, dynamic>? it) async {
    final cls = TextEditingController(text: it?['class']?.toString() ?? '');
    final subject = TextEditingController(text: it?['subject']?.toString() ?? '');
    final week = TextEditingController(text: it == null ? '' : '${it['week']}');
    final topic = TextEditingController(text: it?['topic']?.toString() ?? '');
    final obj = TextEditingController(text: it?['objectives']?.toString() ?? '');
    var term = it == null ? 1 : _i(it['term']);
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) => HeroScaffold(
      title: it == null ? 'Add Topic' : 'Edit Topic',
      subtitle: it == null ? 'Add a new topic to this scheme pack' : 'Update the topic information',
      image: it == null ? 'assets/images/addtopic_3d.png' : 'assets/images/edittopic_3d.png',
      imageWidth: 125,
      child: StatefulBuilder(
        builder: (ctx, set) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 18, 16, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: TextField(controller: cls, decoration: const InputDecoration(labelText: 'Class', hintText: 'JSS 1'))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: subject, decoration: const InputDecoration(labelText: 'Subject', hintText: 'Mathematics'))),
            ]),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(flex: 3, child: PickField<int>(label: 'Term', value: term, options: _terms, onChanged: (v) => set(() => term = v))),
              const SizedBox(width: 10),
              Expanded(flex: 2, child: TextField(controller: week, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Week (1-20)'))),
            ]),
            const SizedBox(height: 12),
            TextField(controller: topic, decoration: const InputDecoration(labelText: 'Topic title')),
            const SizedBox(height: 12),
            TextField(controller: obj, maxLines: 3, decoration: const InputDecoration(labelText: 'Learning objectives')),
            const SizedBox(height: 16),
            GradButton(
              label: 'Save Topic',
              icon: Icons.save_outlined,
              onPressed: () async {
                final w = int.tryParse(week.text.trim()) ?? 0;
                if (cls.text.trim().isEmpty || subject.text.trim().isEmpty || topic.text.trim().isEmpty || w < 1 || w > 20) {
                  await showMessage(ctx, 'Check the details', 'Class, subject, topic and a week from 1 to 20 are required.');
                  return;
                }
                Navigator.pop(ctx);
                await _post(context, ref, 'schemes/item/save', {'scheme_id': widget.schemeId, 'id': it?['id'] ?? 0, 'class': cls.text.trim(), 'subject': subject.text.trim(), 'term': term, 'week': w, 'topic': topic.text.trim(), 'objectives': obj.text.trim()}, [_refresh]);
              },
            ),
          ]),
        ),
      ),
      ),
    ));
    for (final c in [cls, subject, week, topic, obj]) {
      c.dispose();
    }
  }

  Future<void> _bulk() async {
    final text = TextEditingController();
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) => HeroScaffold(
      title: 'Bulk Import',
      subtitle: 'Import many topics at once',
      image: 'assets/images/bulk_3d.png',
      imageWidth: 115,
      child: SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 18, 16, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFF2B01E).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(16)),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Format', style: TextStyle(fontWeight: FontWeight.w600)),
              SizedBox(height: 4),
              Text('One topic per line:\nClass | Subject | Term | Week | Topic | Objectives', style: TextStyle(fontSize: 13)),
            ]),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: kSaPurple.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Example', style: TextStyle(fontWeight: FontWeight.w600)),
              SizedBox(height: 4),
              Text('JSS 1 | Mathematics | 1 | 2 | Fractions | Add and subtract fractions', style: TextStyle(fontSize: 13)),
            ]),
          ),
          const SizedBox(height: 12),
          TextField(controller: text, maxLines: 8, style: const TextStyle(fontFamily: 'monospace', fontSize: 13), decoration: const InputDecoration(hintText: 'Paste your lines here...')),
          const SizedBox(height: 14),
          GradButton(
            label: 'Import Topics',
            icon: Icons.file_upload_outlined,
            onPressed: () async {
              if (text.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              await _post(context, ref, 'schemes/bulk', {'scheme_id': widget.schemeId, 'text': text.text}, [_refresh]);
            },
          ),
        ]),
      ),
      ),
      ),
    ));
    text.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final data = ref.watch(schemeItemsProvider(widget.schemeId));
    return HeroScaffold(
      title: widget.title,
      subtitle: 'Topics in this scheme pack',
      image: 'assets/images/schemelib_3d.png',
      imageWidth: 110,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(schemeItemsProvider(widget.schemeId));
          try {
            await ref.read(schemeItemsProvider(widget.schemeId).future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), onPressed: _bulk, icon: const Icon(Icons.file_upload_outlined), label: const Text('Bulk Import'))),
              const SizedBox(width: 10),
              Expanded(child: GradButton(label: 'Add Topic', icon: Icons.add, onPressed: () => _form(null))),
            ]),
            const SizedBox(height: 12),
            TextField(controller: _q, onChanged: (_) => setState(() => _limit = 40), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search topic...')),
            const SizedBox(height: 12),
            data.when(
              loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load topics.', onRetry: () => ref.invalidate(schemeItemsProvider(widget.schemeId))),
              data: (d) {
                final q = _q.text.trim().toLowerCase();
                final all = (d['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                final classes = {for (final i in all) i['class'].toString()}.toList()..sort();
                final subjects = {for (final i in all) if (_fClass == null || i['class'] == _fClass) i['subject'].toString()}.toList()..sort();
                final matched = all.where((i) => (_fClass == null || i['class'] == _fClass) && (_fSubject == null || i['subject'] == _fSubject) && (_fTerm == null || _i(i['term']) == _fTerm) && (q.isEmpty || '${i['class']} ${i['subject']} ${i['topic']}'.toLowerCase().contains(q))).toList();
                final list = matched.take(_limit).toList();
                final filtered = _fClass != null || _fSubject != null || _fTerm != null;
                final filters = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: PickField<String>(label: 'Class', value: _fClass ?? '', options: {'': 'All classes', for (final c in classes) c: c}, onChanged: (v) => setState(() {
                          _fClass = v.isEmpty ? null : v;
                          _fSubject = null;
                          _limit = 40;
                        }))),
                    const SizedBox(width: 10),
                    Expanded(child: PickField<String>(label: 'Subject', value: _fSubject ?? '', options: {'': 'All subjects', for (final c in subjects) c: c}, onChanged: (v) => setState(() {
                          _fSubject = v.isEmpty ? null : v;
                          _limit = 40;
                        }))),
                  ]),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, children: [
                    ChoiceChip(label: const Text('All terms'), selected: _fTerm == null, onSelected: (_) => setState(() {
                          _fTerm = null;
                          _limit = 40;
                        })),
                    for (final t in _terms.entries)
                      ChoiceChip(label: Text(t.value), selected: _fTerm == t.key, onSelected: (_) => setState(() {
                            _fTerm = t.key;
                            _limit = 40;
                          })),
                  ]),
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(children: [
                      Expanded(child: Text('${matched.length} of ${all.length} topics', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant))),
                      if (filtered) TextButton(onPressed: () => setState(() {
                            _fClass = null;
                            _fSubject = null;
                            _fTerm = null;
                            _limit = 40;
                          }), child: const Text('Clear filters')),
                    ]),
                  ),
                ]);
                if (list.isEmpty) return Column(children: [filters, AppCard(child: Padding(padding: const EdgeInsets.all(28), child: Center(child: Text(all.isEmpty ? 'No topics yet.' : 'No topics match.', style: TextStyle(color: cs.onSurfaceVariant)))))]);
                return Column(children: [
                  filters,
                  for (final i in list)
                    Padding(
                      padding: EdgeInsets.zero,
                      child: AppCard(
                        child: ListTile(
                          onTap: () => _form(i),
                          title: Text(i['topic'].toString(), style: const TextStyle(fontWeight: FontWeight.w500)),
                          subtitle: Text('${i['class']}  |  ${i['subject']}\n${_terms[_i(i['term'])] ?? 'Term ${i['term']}'}, Week ${i['week']}'),
                          isThreeLine: true,
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: _red),
                            onPressed: () async {
                              if (await confirm(context, 'Delete topic?', '"${i['topic']}" will be removed.', 'Delete', color: _red) && context.mounted) {
                                await _post(context, ref, 'schemes/item/delete', {'scheme_id': widget.schemeId, 'id': i['id']}, [_refresh]);
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                  if (matched.length > list.length) Padding(padding: const EdgeInsets.only(top: 4), child: OutlinedButton(onPressed: () => setState(() => _limit += 40), child: Text('Show more (${matched.length - list.length} left)'))),
                ]);
              },
            ),
          ],
        ),
      ),
    );
  }
}
