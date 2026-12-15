import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'page_hero.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
String _n(int v) => v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
const _male = Color(0xFF2F6FDB);
const _female = Color(0xFFD64B7A);

class GenderScreen extends ConsumerStatefulWidget {
  const GenderScreen({super.key});

  @override
  ConsumerState<GenderScreen> createState() => _GenderScreenState();
}

class _GenderScreenState extends ConsumerState<GenderScreen> {
  final _items = <Map<String, dynamic>>[];
  final _name = TextEditingController();
  final _bulk = TextEditingController();
  final _search = TextEditingController();
  bool _bulkMode = false, _loading = true, _more = false, _more2 = false, _busy = false, _dirty = false;
  String _gender = 'Male', _bulkGender = 'Male';
  int _total = 0, _males = 0, _females = 0, _matching = 0, _offset = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _name.dispose();
    _bulk.dispose();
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
      setState(() => _more2 = true);
    }
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'gender', query: {'search': _search.text.trim(), 'limit': 40, 'offset': _offset}) as Map);
      if (!mounted) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll((d['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
        _total = _i(d['total']);
        _males = _i(d['male']);
        _females = _i(d['female']);
        _matching = _i(d['matching']);
        _more = d['has_more'] == true;
        _offset = _i(d['next_offset']);
        _loading = false;
        _more2 = false;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() {
        _error = e.message;
        _loading = false;
        _more2 = false;
      });
    }
  }

  Future<bool> _post(String path, Map<String, dynamic> body) async {
    try {
      final d = await ref.read(sessionProvider.notifier).call('POST', path, body: body);
      if (mounted && d is Map && d['message'] != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
      return true;
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not done', e.message);
      return false;
    }
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    bool ok;
    if (_bulkMode) {
      if (_bulk.text.trim().isEmpty) {
        setState(() => _busy = false);
        await showMessage(context, 'Check the details', 'Paste at least one name.');
        return;
      }
      ok = await _post('gender/bulk', {'names': _bulk.text, 'gender': _bulkGender});
      if (ok) _bulk.clear();
    } else {
      if (_name.text.trim().isEmpty) {
        setState(() => _busy = false);
        await showMessage(context, 'Check the details', 'Enter a name.');
        return;
      }
      ok = await _post('gender/add', {'name': _name.text.trim(), 'gender': _gender});
      if (ok) _name.clear();
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _dirty = false;
    });
    if (ok) await _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirm(context, 'Discard entry?', 'What you typed has not been added.', 'Discard') && context.mounted) Navigator.pop(context);
      },
      child: HeroScaffold(
        title: 'Gender Dictionary',
        subtitle: 'Manage name to gender mapping',
        image: 'assets/images/gender_3d.png',
        imageWidth: 135,
        child: RefreshIndicator(
          onRefresh: () => _load(reset: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              const SizedBox(height: 14),
              Row(children: [
                Expanded(child: _Stat('Total', _n(_total), kSaPurple, Icons.groups_rounded, solid: true)),
                const SizedBox(width: 8),
                Expanded(child: _Stat('Male', _n(_males), _male, Icons.male_rounded)),
                const SizedBox(width: 8),
                Expanded(child: _Stat('Female', _n(_females), _female, Icons.female_rounded)),
              ]),
              const SizedBox(height: 14),
              SegmentedButton<bool>(
                style: SegmentedButton.styleFrom(selectedBackgroundColor: kSaPurple, selectedForegroundColor: Colors.white, shape: const StadiumBorder()),
                showSelectedIcon: false,
                segments: const [ButtonSegment(value: false, label: Text('Add Single Name'), icon: Icon(Icons.person_add_alt)), ButtonSegment(value: true, label: Text('Bulk Import'), icon: Icon(Icons.upload_file))],
                selected: {_bulkMode},
                onSelectionChanged: (s) => setState(() => _bulkMode = s.first),
              ),
              const SizedBox(height: 12),
              if (!_bulkMode) ...[
                TextField(controller: _name, onChanged: (_) => setState(() => _dirty = _name.text.isNotEmpty), decoration: const InputDecoration(labelText: 'Name', hintText: 'e.g. Ahmad')),
                const SizedBox(height: 12),
                PickField<String>(label: 'Gender', value: _gender, options: const {'Male': 'Male', 'Female': 'Female'}, onChanged: (v) => setState(() => _gender = v)),
              ] else ...[
                TextField(controller: _bulk, maxLines: 5, onChanged: (_) => setState(() => _dirty = _bulk.text.isNotEmpty), decoration: const InputDecoration(labelText: 'Names', hintText: 'Separate with commas or new lines')),
                const SizedBox(height: 12),
                PickField<String>(label: 'Gender for all of these', value: _bulkGender, options: const {'Male': 'Male', 'Female': 'Female'}, onChanged: (v) => setState(() => _bulkGender = v)),
              ],
              const SizedBox(height: 12),
              GradButton(label: _bulkMode ? 'Import Names' : 'Add Name', icon: Icons.add, busy: _busy, onPressed: _submit),
              const SizedBox(height: 18),
              Row(children: [
                const Tile3D(Icons.layers_rounded, color: kSaPurple, size: 34),
                const SizedBox(width: 10),
                Text('Dictionary Entries (${_n(_matching)})', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              ]),
              const SizedBox(height: 8),
              TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _load(reset: true),
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: 'Search names...', suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: () => _load(reset: true))),
              ),
              const SizedBox(height: 10),
              if (_loading)
                const Padding(padding: EdgeInsets.all(30), child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                ErrorBox(_error!, onRetry: () => _load(reset: true))
              else if (_items.isEmpty)
                AppCard(child: Padding(padding: const EdgeInsets.all(26), child: Center(child: Text('No names found.', style: TextStyle(color: cs.onSurfaceVariant)))))
              else
                for (final n in _items)
                  AppCard(
                    child: ListTile(
                      dense: true,
                      title: Text(_cap(n['name'].toString()), style: const TextStyle(fontWeight: FontWeight.w500)),
                      leading: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(color: (n['gender'] == 'Male' ? _male : _female).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(n['gender'] == 'Male' ? Icons.male_rounded : Icons.female_rounded, size: 16, color: n['gender'] == 'Male' ? _male : _female),
                          const SizedBox(width: 4),
                          Text(n['gender'].toString(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: n['gender'] == 'Male' ? _male : _female)),
                        ]),
                      ),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        IconButton(
                          tooltip: 'Switch gender',
                          icon: const Icon(Icons.swap_horiz),
                          onPressed: () async {
                            final g = n['gender'] == 'Male' ? 'Female' : 'Male';
                            if (await _post('gender/update', {'id': n['id'], 'gender': g})) setState(() => n['gender'] = g);
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: Color(0xFFD33F3F)),
                          onPressed: () async {
                            if (!await confirm(context, 'Remove name?', '"${_cap(n['name'].toString())}" will be removed from the dictionary.', 'Remove', color: const Color(0xFFD33F3F))) return;
                            if (await _post('gender/delete', {'id': n['id']})) await _load(reset: true);
                          },
                        ),
                      ]),
                    ),
                  ),
              if (!_loading && _error == null && _more)
                Padding(padding: const EdgeInsets.only(top: 6), child: OutlinedButton(onPressed: _more2 ? null : () => _load(), child: _more2 ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Load more'))),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  final Color color;
  final IconData icon;
  final bool solid;
  const _Stat(this.label, this.value, this.color, this.icon, {this.solid = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          gradient: solid ? kSaGradient : null,
          color: solid ? null : color.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(children: [
          Icon(icon, size: 22, color: solid ? Colors.white : color),
          const SizedBox(height: 4),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: solid ? Colors.white : color))),
          Text(label, style: TextStyle(fontSize: 12, color: solid ? Colors.white.withValues(alpha: 0.9) : color)),
        ]),
      );
}
