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
const _colors = <String, String>{
  '': 'None',
  'management': 'Management (Blue)',
  'finance': 'Finance (Green)',
  'students': 'Students (Pink)',
  'exams': 'Exams (Yellow)',
  'timetable': 'Timetable (Purple)',
  'operations': 'Operations (Teal)',
  'resources': 'Resources (Red)',
  'settings': 'Settings (Orange)',
  'account': 'Account (Indigo)',
};
const _colorValues = <String, Color>{
  'management': Color(0xFF0369A1), 'finance': Color(0xFF166534), 'students': Color(0xFF9D174D), 'exams': Color(0xFF92400E), 'timetable': Color(0xFF5B21B6),
  'operations': Color(0xFF0F766E), 'resources': Color(0xFFE11D48), 'settings': Color(0xFF9A3412), 'account': Color(0xFF4338CA),
};
String _roleName(String r) => r.isEmpty ? r : r[0].toUpperCase() + r.substring(1).replaceAll('_', ' ');

class MenuEditorScreen extends ConsumerStatefulWidget {
  const MenuEditorScreen({super.key});

  @override
  ConsumerState<MenuEditorScreen> createState() => _MenuEditorScreenState();
}

class _MenuEditorScreenState extends ConsumerState<MenuEditorScreen> {
  String _role = 'admin';
  bool _tools = false, _busy = false;

  Future<bool> _post(String path, Map<String, dynamic> body, {bool snack = true}) async {
    setState(() => _busy = true);
    try {
      final d = await ref.read(sessionProvider.notifier).call('POST', path, body: body, timeout: const Duration(seconds: 40));
      ref.invalidate(menuProvider(_role));
      if (mounted && snack && d is Map && d['message'] != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
      return true;
    } on ApiException catch (e) {
      ref.invalidate(menuProvider(_role));
      if (mounted) await showMessage(context, 'Not done', e.message);
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Moves one item up or down among its siblings and saves the new order for all of them.
  Future<void> _move(List<Map<String, dynamic>> siblings, int index, int delta) async {
    final to = index + delta;
    if (to < 0 || to >= siblings.length) return;
    final list = [...siblings];
    final it = list.removeAt(index);
    list.insert(to, it);
    await _post('menu/reorder', {'order': [for (var k = 0; k < list.length; k++) {'id': list[k]['id'], 'order': (k + 1) * 10}]}, snack: false);
  }

  Future<void> _form(Map<String, dynamic> menu, {Map<String, dynamic>? item, int? parentId}) async {
    final isEdit = item != null;
    final label = TextEditingController(text: item?['label']?.toString() ?? '');
    final url = TextEditingController(text: item?['url']?.toString() ?? '');
    final icon = TextEditingController(text: item?['icon']?.toString() ?? '');
    var type = item?['type']?.toString() ?? 'link';
    var color = item?['color']?.toString() ?? '';
    var scope = 'specific';
    var role = _role;
    var parent = parentId ?? (item == null ? 0 : _parentOf(menu, item));
    final dropdowns = <int, String>{0: '-- Top level --', for (final p in (menu['items'] as List)) if (p['type'] == 'dropdown') _i(p['id']): p['label'].toString()};
    final roles = (menu['roles'] as List).map((e) => e.toString()).toList();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(isEdit ? 'Edit Menu Item' : 'Add Menu Item', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
            const SizedBox(height: 14),
            if (!isEdit) ...[
              PickField<String>(label: 'Apply to', value: scope, options: const {'everyone': 'Everyone (all roles)', 'all_staff': 'All staff (not students/parents)', 'specific': 'One role only'}, onChanged: (v) => set(() => scope = v)),
              const SizedBox(height: 12),
              if (scope == 'specific') ...[
                PickField<String>(label: 'Role', value: role, options: {for (final r in roles) r: _roleName(r)}, onChanged: (v) => set(() => role = v)),
                const SizedBox(height: 12),
              ],
            ],
            PickField<String>(label: 'Type', value: type, options: const {'link': 'Link', 'dropdown': 'Dropdown (parent)', 'header': 'Header', 'separator': 'Separator'}, onChanged: (v) => set(() => type = v)),
            if (type == 'link' && (isEdit || scope == 'specific')) ...[
              const SizedBox(height: 12),
              PickField<int>(label: 'Place inside', value: dropdowns.containsKey(parent) ? parent : 0, options: dropdowns, onChanged: (v) => set(() => parent = v)),
            ],
            if (type != 'separator') ...[
              const SizedBox(height: 12),
              TextField(controller: label, decoration: const InputDecoration(labelText: 'Label', hintText: 'e.g. Dashboard')),
            ],
            if (type == 'link') ...[
              const SizedBox(height: 12),
              TextField(controller: url, decoration: const InputDecoration(labelText: 'Link address', hintText: '/admin/dashboard.php')),
            ],
            if (type == 'link' || type == 'dropdown') ...[
              const SizedBox(height: 12),
              TextField(controller: icon, onChanged: (_) => set(() {}), decoration: InputDecoration(labelText: 'Icon name', hintText: 'bi-speedometer2', helperText: 'A Bootstrap icon name', suffixIcon: Icon(biIcon(icon.text.trim())))),
            ],
            if (type == 'dropdown' || (type == 'link' && parent == 0)) ...[
              const SizedBox(height: 12),
              PickField<String>(label: 'Colour', value: color, options: _colors, onChanged: (v) => set(() => color = v)),
            ],
            const SizedBox(height: 16),
            GradButton(
              label: 'Save Item',
              icon: Icons.save_outlined,
              onPressed: () async {
                if (type != 'separator' && label.text.trim().isEmpty) {
                  await showMessage(ctx, 'Check the details', 'Enter a label.');
                  return;
                }
                if (type == 'link' && url.text.trim().isEmpty) {
                  await showMessage(ctx, 'Check the details', 'Enter the link address.');
                  return;
                }
                Navigator.pop(ctx);
                await _post('menu/save', {'id': item?['id'] ?? 0, 'scope': scope, 'role': role, 'type': type, 'label': label.text.trim(), 'url': url.text.trim(), 'icon': icon.text.trim(), 'color': color, 'parent_id': type == 'link' ? parent : 0});
              },
            ),
          ]),
        ),
      ),
    );
    label.dispose();
    url.dispose();
    icon.dispose();
  }

  int _parentOf(Map<String, dynamic> menu, Map<String, dynamic> item) {
    for (final p in (menu['items'] as List)) {
      for (final c in (p['children'] as List)) {
        if (_i(c['id']) == _i(item['id'])) return _i(p['id']);
      }
    }
    return 0;
  }

  Future<void> _delete(Map<String, dynamic> it) async {
    final extra = it['type'] == 'dropdown' ? ' This also deletes the ${(it['children'] as List).length} item(s) inside it.' : '';
    if (!await confirm(context, 'Delete menu item?', 'This changes the menu every school sees.$extra', 'Delete', color: _red)) return;
    await _post('menu/delete', {'id': it['id']});
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final data = ref.watch(menuProvider(_role));
    final menu = data.valueOrNull;
    return HeroScaffold(
      title: 'Global Menu Editor',
      subtitle: 'Manage platform menu for all schools',
      image: 'assets/images/menu_3d.png',
      imageWidth: 110,
      child: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(menuProvider(_role));
          try {
            await ref.read(menuProvider(_role).future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const SizedBox(height: 14),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [ButtonSegment(value: false, label: Text('Menu Items')), ButtonSegment(value: true, label: Text('Tools'))],
              selected: {_tools},
              onSelectionChanged: (s) => setState(() => _tools = s.first),
            ),
            const SizedBox(height: 12),
            if (_tools) ...[
              AppCard(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Text('Rebuild menu cache', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text('Every school reads its menu from a saved file that is updated automatically after each change. Use this if a school still shows an old menu.', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
                    const SizedBox(height: 12),
                    GradButton(label: 'Rebuild Now', icon: Icons.refresh, busy: _busy, onPressed: () => _post('menu/rebuild', {})),
                  ]),
                ),
              ),
            ] else ...[
              SizedBox(
                height: 44,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final r in (menu?['roles'] as List?)?.map((e) => e.toString()).toList() ?? const ['admin'])
                    Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(label: Text(_roleName(r)), selected: _role == r, onSelected: (_) => setState(() => _role = r))),
                ]),
              ),
              const SizedBox(height: 10),
              GradButton(label: 'Add Menu Item', icon: Icons.add, onPressed: menu == null ? null : () => _form(menu)),
              const SizedBox(height: 12),
              if (_busy) const LinearProgressIndicator(),
              data.when(
                loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load the menu.', onRetry: () => ref.invalidate(menuProvider(_role))),
                data: (d) {
                  final items = (d['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
                  if (items.isEmpty) return AppCard(child: Padding(padding: const EdgeInsets.all(28), child: Center(child: Text('No menu items for this role.', style: TextStyle(color: cs.onSurfaceVariant)))));
                  return Column(children: [
                    for (var k = 0; k < items.length; k++) _topCard(cs, d, items, k),
                  ]);
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _arrows(List<Map<String, dynamic>> sib, int k) => Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.keyboard_arrow_up), onPressed: _busy || k == 0 ? null : () => _move(sib, k, -1)),
        IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.keyboard_arrow_down), onPressed: _busy || k == sib.length - 1 ? null : () => _move(sib, k, 1)),
      ]);

  Widget _topCard(ColorScheme cs, Map<String, dynamic> menu, List<Map<String, dynamic>> items, int k) {
    final it = items[k];
    final type = it['type'].toString();
    final color = _colorValues[it['color']] ?? cs.primary;
    final actions = Row(mainAxisSize: MainAxisSize.min, children: [
      _arrows(items, k),
      IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.edit_outlined, size: 20, color: kSaPurple), onPressed: () => _form(menu, item: it)),
      IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.delete_outline, size: 20, color: _red), onPressed: () => _delete(it)),
    ]);
    if (type == 'header') {
      return AppCard(color: cs.secondaryContainer, child: ListTile(dense: true, title: Text(it['label'].toString().toUpperCase(), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12, letterSpacing: 1)), trailing: actions));
    }
    if (type == 'separator') {
      return AppCard(child: ListTile(dense: true, title: Row(children: [const Expanded(child: Divider()), const SizedBox(width: 8), Text('SEPARATOR', style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)), const SizedBox(width: 8), const Expanded(child: Divider())]), trailing: actions));
    }
    if (type == 'dropdown') {
      final kids = (it['children'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      return AppCard(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 0),
            child: Row(children: [
              CircleAvatar(backgroundColor: color.withValues(alpha: 0.14), child: Icon(biIcon(it['icon'].toString()), color: color, size: 20)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(it['label'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
                Text('Dropdown  |  ${kids.length} items', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
              ])),
            ]),
          ),
          Align(alignment: Alignment.centerRight, child: Row(mainAxisSize: MainAxisSize.min, children: [IconButton(visualDensity: VisualDensity.compact, tooltip: 'Add item inside', icon: const Icon(Icons.add_circle_outline, color: Color(0xFF1E9E6A)), onPressed: () => _form(menu, parentId: _i(it['id']))), actions])),
          for (var c = 0; c < kids.length; c++) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 8, 4, 0),
              child: Row(children: [
                Icon(biIcon(kids[c]['icon'].toString()), size: 20, color: cs.onSurfaceVariant),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(kids[c]['label'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                  Text(kids[c]['url'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
                ])),
              ]),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                _arrows(kids, c),
                IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.edit_outlined, size: 20, color: kSaPurple), onPressed: () => _form(menu, item: kids[c])),
                IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.delete_outline, size: 20, color: _red), onPressed: () => _delete(kids[c])),
              ]),
            ),
          ],
          const SizedBox(height: 4),
        ]),
      );
    }
    return AppCard(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 0),
          child: Row(children: [
            CircleAvatar(backgroundColor: color.withValues(alpha: 0.14), child: Icon(biIcon(it['icon'].toString()), color: color, size: 20)),
            const SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(it['label'].toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
              Text(it['url'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ])),
          ]),
        ),
        Align(alignment: Alignment.centerRight, child: actions),
        const SizedBox(height: 2),
      ]),
    );
  }
}
