import 'dart:async';
import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'school_actions.dart';
import 'school_detail_screen.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

class SchoolsScreen extends ConsumerStatefulWidget {
  final VoidCallback onAdd;
  const SchoolsScreen({super.key, required this.onAdd});

  @override
  ConsumerState<SchoolsScreen> createState() => _SchoolsScreenState();
}

class _SchoolsScreenState extends ConsumerState<SchoolsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _status = '';
  String _plan = '';
  final List<Map<String, dynamic>> _items = [];
  Map<String, dynamic> _counts = {};
  List<Map<String, dynamic>> _plans = [];
  bool _loading = false;
  bool _more = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    if (reset) _items.clear();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'schools',
          query: {'status': _status, 'plan': _plan, 'q': _search.text.trim(), 'limit': 30, 'offset': _items.length}) as Map);
      _items.addAll((d['items'] as List).map((e) => Map<String, dynamic>.from(e as Map)));
      _counts = Map<String, dynamic>.from(d['counts'] as Map);
      _plans = (d['plans'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      _more = d['has_more'] == true;
    } on ApiException catch (e) {
      _error = e.message;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickPlan() async {
    final v = await pickOne<String>(context, 'Filter by plan', {'': 'All plans', for (final p in _plans) p['slug'].toString(): p['name'].toString()}, _plan);
    if (v != null) {
      _plan = v;
      _load(reset: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(schoolsVersionProvider, (_, __) => _load(reset: true));
    final cs = Theme.of(context).colorScheme;
    String c(String k) => _counts.isEmpty ? '' : ' (${_i(_counts[k])})';
    final chips = <String, String>{
      '': 'All${c('total')}',
      'active': 'Active${c('active')}',
      'trial': 'Trial${c('trial')}',
      'expired': 'Expired${c('expired')}',
      'suspended': 'Suspended${c('suspended')}',
    };

    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          PageHeader(
            showTitle: false,
            title: 'Manage Schools',
            subtitle: 'All registered schools on the platform',
            trailing: FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 42), padding: const EdgeInsets.symmetric(horizontal: 14), textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500), backgroundColor: kSaPurple),
              onPressed: widget.onAdd,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add School'),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _search,
            textInputAction: TextInputAction.search,
            onChanged: (_) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 450), () => _load(reset: true));
              setState(() {});
            },
            decoration: InputDecoration(
              hintText: 'Search school name or subdomain...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty ? null : IconButton(icon: const Icon(Icons.close), onPressed: () { _search.clear(); _load(reset: true); }),
            ),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final e in chips.entries)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(e.value),
                        selected: _status == e.key,
                        showCheckmark: false,
                        selectedColor: cs.primary,
                        labelStyle: TextStyle(fontWeight: FontWeight.w500, color: _status == e.key ? Colors.white : cs.onSurface),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: cs.outlineVariant)),
                        onSelected: (_) {
                          _status = e.key;
                          _load(reset: true);
                        },
                      ),
                    ),
                ]),
              ),
            ),
            IconButton.outlined(
              onPressed: _plans.isEmpty ? null : _pickPlan,
              icon: Badge(isLabelVisible: _plan.isNotEmpty, smallSize: 8, child: const Icon(Icons.tune)),
              tooltip: 'Filter by plan',
            ),
          ]),
          const SizedBox(height: 12),
          for (final s in _items) _SchoolTile(s),
          if (_items.isEmpty && !_loading && _error == null)
            AppCard(child: Padding(padding: const EdgeInsets.all(28), child: Center(child: Text('No schools found.', style: TextStyle(color: cs.onSurfaceVariant))))),
          if (_error != null) ErrorBox(_error!, onRetry: () => _load(reset: _items.isEmpty)),
          if (_loading) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
          if (_more && !_loading && _error == null) OutlinedButton(onPressed: () => _load(), child: const Text('Load more')),
        ],
      ),
    );
  }
}

Color statusColor(Map<String, dynamic> s) {
  if (s['is_trial'] == true) return const Color(0xFF2F6FDB);
  return switch (s['status']) {
    'active' => const Color(0xFF1E9E6A),
    'suspended' => const Color(0xFFE8890C),
    _ => const Color(0xFFE5484D),
  };
}

String statusText(Map<String, dynamic> s) {
  if (s['is_trial'] == true) return 'Trial';
  final v = s['status'].toString();
  return v.isEmpty ? v : v[0].toUpperCase() + v.substring(1);
}

class _SchoolTile extends ConsumerWidget {
  final Map<String, dynamic> s;
  const _SchoolTile(this.s);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final trial = s['is_trial'] == true;
    final days = s['days_left'];
    final second = trial ? (days == null ? 'Trial' : (_i(days) > 0 ? '${_i(days)} days' : 'Ended')) : s['plan_name'].toString();
    return Padding(
      padding: EdgeInsets.zero,
      child: AppCard(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchoolDetailScreen(id: _i(s['id'])))),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            child: Row(children: [
              SchoolAvatar(s['logo'].toString(), size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500)),
                  Text('${s['subdomain']}.recordly.ng', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 4, children: [
                    StatusChip(statusText(s), statusColor(s)),
                    if (second.isNotEmpty) StatusChip(second, cs.primary),
                  ]),
                ]),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  switch (v) {
                    case 'open':
                      openLink(context, s['url'].toString());
                    case 'login':
                      loginAsAdmin(context, ref, s);
                    case 'toggle':
                      toggleSchoolStatus(context, ref, s);
                    default:
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchoolDetailScreen(id: _i(s['id']))));
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'view', child: Text('View details')),
                  const PopupMenuItem(value: 'open', child: Text('Open portal')),
                  const PopupMenuItem(value: 'login', child: Text('Login as admin')),
                  PopupMenuItem(value: 'toggle', child: Text(s['status'] == 'active' ? 'Suspend school' : 'Activate school')),
                ],
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
