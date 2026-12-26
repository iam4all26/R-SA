import 'dart:async';
import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'page_hero.dart';
import 'school_actions.dart';
import 'school_detail_screen.dart';
import 'widgets.dart';

int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

class SchoolsScreen extends ConsumerStatefulWidget {
  final VoidCallback? onAdd; // null: no Add School button (staff)
  final VoidCallback? onBell;
  final VoidCallback? onSearch;
  final bool alert;
  const SchoolsScreen({super.key, this.onAdd, this.onBell, this.onSearch, this.alert = false});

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

  Widget _miniStat(BuildContext context, IconData icon, Color color, String value, String label) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 9),
        decoration: BoxDecoration(
          color: dark ? cs.surfaceContainerHigh : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: dark ? cs.outlineVariant.withValues(alpha: 0.4) : const Color(0xFFE9E5FA)),
          boxShadow: dark ? null : [BoxShadow(color: kSaPurple.withValues(alpha: 0.08), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: Row(children: [
          Tile3D(icon, color: color, size: 30),
          const SizedBox(width: 6),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.1))),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(label, style: TextStyle(fontSize: 9.5, color: cs.onSurfaceVariant))),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(schoolsVersionProvider, (_, __) => _load(reset: true));
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final name = ref.watch(sessionProvider.select((x) => x.name));
    String c(String k) => _counts.isEmpty ? '' : ' (${_i(_counts[k])})';
    final chips = <String, String>{
      '': 'All${c('total')}',
      'active': 'Active${c('active')}',
      'trial': 'Trial${c('trial')}',
      'expired': 'Expired${c('expired')}',
      'suspended': 'Suspended${c('suspended')}',
    };
    String n(String k) => _counts.isEmpty ? '-' : '${_i(_counts[k])}';

    return RefreshIndicator(
      edgeOffset: MediaQuery.of(context).padding.top + 40,
      onRefresh: () => _load(reset: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          HeroHeader(
            image: 'assets/images/school_3d.png',
            imageWidth: 125,
            actions: [if (widget.onSearch != null) HeroRound(Icons.search_rounded, onTap: widget.onSearch!), if (widget.onBell != null) HeroRound(Icons.notifications_none_rounded, onTap: widget.onBell!, dot: widget.alert), const HeroThemeSwitch()],
            text: const HeroTitle('Manage Schools', 'All registered schools on the platform'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                _miniStat(context, Icons.apartment_rounded, kSaPurple, n('total'), 'Total Schools'),
                const SizedBox(width: 8),
                _miniStat(context, Icons.verified_user_rounded, const Color(0xFF1E9E6A), n('active'), 'Active'),
                const SizedBox(width: 8),
                _miniStat(context, Icons.science_rounded, const Color(0xFF2F6FDB), n('trial'), 'Trial'),
                const SizedBox(width: 8),
                _miniStat(context, Icons.block_rounded, const Color(0xFFE5484D), n('expired'), 'Expired'),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(fontSize: 13),
                    onChanged: (_) {
                      _debounce?.cancel();
                      _debounce = Timer(const Duration(milliseconds: 450), () => _load(reset: true));
                      setState(() {});
                    },
                    decoration: InputDecoration(
                      hintText: 'Search school or subdomain',
                      hintStyle: const TextStyle(fontSize: 12.5),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                      prefixIcon: const Icon(Icons.search, size: 20),
                      suffixIcon: _search.text.isNotEmpty
                          ? IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () { _search.clear(); _load(reset: true); })
                          : IconButton(icon: Badge(isLabelVisible: _plan.isNotEmpty, smallSize: 8, child: const Icon(Icons.tune, size: 20)), tooltip: 'Filter by plan', onPressed: _plans.isEmpty ? null : _pickPlan),
                    ),
                  ),
                ),
                if (widget.onAdd != null) ...[
                const SizedBox(width: 10),
                Material(
                  color: Colors.transparent,
                  child: Ink(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF7B52EE), Color(0xFF4A25B8)]),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [BoxShadow(color: kSaPurple.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 5))],
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: widget.onAdd,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.add, color: Colors.white, size: 19),
                          SizedBox(width: 4),
                          Text('Add School', style: TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ]),
                      ),
                    ),
                  ),
                ),
                ],
              ]),
              const SizedBox(height: 12),
              SizedBox(
                height: 38,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final e in chips.entries)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () {
                          _status = e.key;
                          _load(reset: true);
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            gradient: _status == e.key ? const LinearGradient(colors: [Color(0xFF7B52EE), Color(0xFF4A25B8)]) : null,
                            color: _status == e.key ? null : (dark ? cs.surfaceContainerHigh : Colors.white),
                            border: Border.all(color: _status == e.key ? Colors.transparent : (dark ? cs.outlineVariant : const Color(0xFFE2DCF7))),
                            boxShadow: _status == e.key ? [BoxShadow(color: kSaPurple.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 4))] : null,
                          ),
                          child: Text(e.value, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _status == e.key ? Colors.white : cs.onSurface)),
                        ),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 12),
              for (final s in _items) _SchoolTile(s),
              if (_items.isEmpty && !_loading && _error == null)
                Container(padding: const EdgeInsets.all(28), child: Center(child: Text('No schools found.', style: TextStyle(color: cs.onSurfaceVariant)))),
              if (_error != null) ErrorBox(_error!, onRetry: () => _load(reset: _items.isEmpty)),
              if (_loading) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
              if (_more && !_loading && _error == null) OutlinedButton(onPressed: () => _load(), child: const Text('Load more')),
            ]),
          ),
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
    final dark = Theme.of(context).brightness == Brightness.dark;
    final trial = s['is_trial'] == true;
    final days = s['days_left'];
    final color = statusColor(s);
    final expired = s['status'].toString() == 'expired' || (!trial && days != null && _i(days) <= 0);
    final plan = s['plan_name'].toString();
    final exp = s['expires'].toString();
    final when = trial
        ? (days == null ? 'Trial' : (_i(days) > 0 ? '${_i(days)} days left' : 'Trial ended'))
        : (exp.isEmpty ? '' : '${expired ? 'Expired' : 'Expires'}: ${fmtDate(exp)}');

    Widget chip(IconData icon, String text, Color c) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: c.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(20)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 12.5, color: c),
            const SizedBox(width: 4),
            Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: c)),
          ]),
        );
    final statusIcon = trial ? Icons.science_outlined : (color == const Color(0xFF1E9E6A) ? Icons.check_circle_outline : (color == const Color(0xFFE8890C) ? Icons.pause_circle_outline : Icons.cancel_outlined));

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SchoolDetailScreen(id: _i(s['id'])))),
        child: Container(
          decoration: BoxDecoration(
            color: dark ? cs.surfaceContainerHigh : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: dark ? cs.outlineVariant.withValues(alpha: 0.4) : const Color(0xFFE9E5FA)),
            boxShadow: dark ? null : [BoxShadow(color: kSaPurple.withValues(alpha: 0.08), blurRadius: 16, offset: const Offset(0, 7))],
          ),
          clipBehavior: Clip.antiAlias,
          child: IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(width: 4, color: color),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 2, 10),
                  child: Row(children: [
                    SchoolAvatar(s['logo'].toString(), size: 46),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                        Text('${s['subdomain']}.recordly.ng', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                        const SizedBox(height: 6),
                        Wrap(spacing: 6, runSpacing: 5, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          chip(statusIcon, statusText(s), color),
                          if (!trial && plan.isNotEmpty) chip(Icons.workspace_premium_outlined, plan, kSaPurple2),
                          if (when.isNotEmpty)
                            Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Icons.event_outlined, size: 13, color: expired ? const Color(0xFFD64B4B) : cs.onSurfaceVariant),
                              const SizedBox(width: 3),
                              Text(when, style: TextStyle(fontSize: 10.5, color: expired ? const Color(0xFFD64B4B) : cs.onSurfaceVariant, fontWeight: expired ? FontWeight.w600 : FontWeight.w400)),
                            ]),
                        ]),
                      ]),
                    ),
                    PopupMenuButton<String>(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
                        const PopupMenuItem(value: 'view', child: Row(children: [Icon(Icons.visibility_outlined, size: 19, color: kSaPurple), SizedBox(width: 10), Text('View details')])),
                        const PopupMenuItem(value: 'open', child: Row(children: [Icon(Icons.open_in_new, size: 19, color: kSaPurple), SizedBox(width: 10), Text('Open portal')])),
                        const PopupMenuItem(value: 'login', child: Row(children: [Icon(Icons.person_outline, size: 19, color: kSaPurple), SizedBox(width: 10), Text('Login as admin')])),
                        PopupMenuItem(value: 'toggle', child: Row(children: [Icon(s['status'] == 'active' ? Icons.pause_circle_outline : Icons.play_circle_outline, size: 19, color: const Color(0xFFE5484D)), const SizedBox(width: 10), Text(s['status'] == 'active' ? 'Suspend school' : 'Activate school')])),
                      ],
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
