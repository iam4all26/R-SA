import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/anim.dart';
import '../core/api.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'catalog.dart';
import 'page_hero.dart';
import 'quick_actions.dart' show toolColor;
import 'routes.dart';
import 'school_actions.dart';
import 'schools_screen.dart';
import 'widgets.dart';

/// "2026-12-26 16:27:05" -> "26 Dec 2026, 4:27 PM" (12-hour, always AM or PM).
String whenText(dynamic v) {
  final s = (v ?? '').toString();
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2})').firstMatch(s);
  if (m == null) return s;
  const mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final h = int.parse(m.group(4)!);
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '${int.parse(m.group(3)!)} ${mon[int.parse(m.group(2)!) - 1]} ${m.group(1)}, $h12:${m.group(5)} ${h >= 12 ? 'PM' : 'AM'}';
}

// ---------------------------------------------------------------------------------------------
// Staff side (customer support)
// ---------------------------------------------------------------------------------------------

/// What a customer-support account sees: schools, a few read-only tools, and its own account.
class SupportShell extends ConsumerStatefulWidget {
  const SupportShell({super.key});

  @override
  ConsumerState<SupportShell> createState() => _SupportShellState();
}

class _SupportShellState extends ConsumerState<SupportShell> {
  int _index = 0;
  DateTime? _lastBack;

  void _onBack() {
    if (_index != 0) {
      setState(() => _index = 0);
      return;
    }
    final now = DateTime.now();
    if (_lastBack != null && now.difference(_lastBack!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _lastBack = now;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Press back again to exit'), duration: Duration(seconds: 2)));
  }

  @override
  Widget build(BuildContext context) {
    final mustChange = ref.watch(sessionProvider.select((s) => s.mustChange));
    if (mustChange) return const ChangePasswordScreen(forced: true);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onBack();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
        child: Scaffold(
          body: IndexedStack(index: _index, children: const [SchoolsScreen(), _SupportTools(), _SupportAccount()]),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: const [
              NavigationDestination(icon: Icon(Icons.apartment_outlined), selectedIcon: Icon(Icons.apartment_rounded), label: 'Schools'),
              NavigationDestination(icon: Icon(Icons.support_agent_outlined), selectedIcon: Icon(Icons.support_agent), label: 'Help Tools'),
              NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Account'),
            ],
          ),
        ),
      ),
    );
  }
}

class _SupportTools extends StatelessWidget {
  const _SupportTools();

  static const _items = [
    SaItem('Error Log', 'Read errors by school (read only)', Icons.bug_report_outlined),
    SaItem('SMS History', 'Message logs and sending records', Icons.history),
    SaItem('Recordly Academy', 'Training videos to share with schools', Icons.smart_display_outlined),
  ];

  @override
  Widget build(BuildContext context) => ListView(
        padding: EdgeInsets.zero,
        children: [
          const HeroHeader(
            image: 'assets/images/hero_3d.png',
            actions: [HeroThemeSwitch()],
            text: HeroTitle('Help Tools', 'Look things up while helping a school'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final it in _items)
                AppCard(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                    leading: AccentIcon(it.icon, color: toolColor(it.title), size: 40),
                    title: Text(it.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    subtitle: Text(it.sub, style: const TextStyle(fontSize: 12)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screenFor(it))),
                  ),
                ),
              const SizedBox(height: 14),
              Text('Everything you open here is recorded in the activity log.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ]),
          ),
        ],
      );
}

class _SupportAccount extends ConsumerWidget {
  const _SupportAccount();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const HeroHeader(
          image: 'assets/images/hero_3d.png',
          actions: [HeroThemeSwitch()],
          text: HeroTitle('My Account', 'Your sign-in and password'),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppCard(
              child: ListTile(
                leading: const AccentIcon(Icons.person_outline, color: kSaPurple, size: 40),
                title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Customer support'),
              ),
            ),
            AppCard(
              child: ListTile(
                leading: const AccentIcon(Icons.lock_outline, color: kSaPurple, size: 40),
                title: const Text('Change password', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChangePasswordScreen())),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
              onPressed: () async {
                if (await confirm(context, 'Sign out?', 'You will need your password to sign in again.', 'Sign out')) {
                  await ref.read(sessionProvider.notifier).logout();
                }
              },
            ),
          ]),
        ),
      ],
    );
  }
}

/// Staff change their own password. [forced] = first sign-in with a temporary password: nothing else is reachable until it is changed.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  final bool forced;
  const ChangePasswordScreen({super.key, this.forced = false});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordState();
}

class _ChangePasswordState extends ConsumerState<ChangePasswordScreen> {
  final _cur = TextEditingController();
  final _new = TextEditingController();
  final _again = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _cur.dispose();
    _new.dispose();
    _again.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_cur.text.isEmpty) return setState(() => _error = 'Enter your current password.');
    if (_new.text.length < 8) return setState(() => _error = 'The new password must be at least 8 characters.');
    if (_new.text != _again.text) return setState(() => _error = 'The two new passwords do not match.');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).call('POST', 'me/password', body: {'current': _cur.text, 'new': _new.text});
      if (!mounted) return;
      ref.read(sessionProvider.notifier).passwordChanged();
      if (!widget.forced) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password changed')));
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final body = ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (widget.forced)
          Padding(padding: const EdgeInsets.only(bottom: 14), child: Text('You signed in with a temporary password. Choose your own to continue.', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
        TextField(controller: _cur, obscureText: true, decoration: const InputDecoration(labelText: 'Current password', prefixIcon: Icon(Icons.lock_outline))),
        const SizedBox(height: 12),
        TextField(controller: _new, obscureText: true, decoration: const InputDecoration(labelText: 'New password (8+ characters)', prefixIcon: Icon(Icons.lock_reset))),
        const SizedBox(height: 12),
        TextField(controller: _again, obscureText: true, decoration: const InputDecoration(labelText: 'New password again', prefixIcon: Icon(Icons.lock_reset))),
        if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: Colors.red.shade600))),
        const SizedBox(height: 18),
        GradButton(label: _busy ? 'Saving...' : 'Change Password', icon: Icons.check, busy: _busy, onPressed: _save),
        if (widget.forced) ...[
          const SizedBox(height: 10),
          TextButton(onPressed: () => ref.read(sessionProvider.notifier).logout(), child: const Text('Sign out')),
        ],
      ],
    );
    if (widget.forced) {
      return PopScope(canPop: false, child: Scaffold(appBar: AppBar(title: const Text('Set a new password'), automaticallyImplyLeading: false), body: SafeArea(child: body)));
    }
    return HeroScaffold(title: 'Change Password', subtitle: 'Sign-ins on your other phones end', image: 'assets/images/hero_3d.png', child: body);
  }
}

// ---------------------------------------------------------------------------------------------
// Owner side: staff accounts and the activity log
// ---------------------------------------------------------------------------------------------

class StaffScreen extends ConsumerStatefulWidget {
  const StaffScreen({super.key});

  @override
  ConsumerState<StaffScreen> createState() => _StaffScreenState();
}

class _StaffScreenState extends ConsumerState<StaffScreen> {
  List<Map<String, dynamic>> _staff = [];
  List<Map<String, dynamic>> _roles = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'staff') as Map);
      _staff = [for (final e in d['staff'] as List) Map<String, dynamic>.from(e as Map)];
      _roles = [for (final e in d['roles'] as List) Map<String, dynamic>.from(e as Map)];
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _post(Map<String, dynamic> body, {bool showTemp = false}) async {
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'staff/save', body: body) as Map);
      if (!mounted) return;
      if (showTemp && d['temp_password'] != null) {
        await _showTemp((d['username'] ?? body['username'] ?? '').toString(), d['temp_password'].toString());
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((d['message'] ?? 'Saved').toString())));
      }
      await _load();
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not saved', e.message);
    }
  }

  Future<void> _showTemp(String username, String pw) => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (c) => AlertDialog(
          title: const Text('Temporary password'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (username.isNotEmpty) Text('Username: $username'),
            const SizedBox(height: 8),
            SelectableText(pw, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 1)),
            const SizedBox(height: 10),
            const Text('This is shown only once. Give it to the staff member; they must choose their own at first sign-in.', style: TextStyle(fontSize: 12.5)),
          ]),
          actions: [
            TextButton(onPressed: () => copyText(context, pw, 'Password copied'), child: const Text('Copy')),
            FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Done')),
          ],
        ),
      );

  Future<void> _form([Map<String, dynamic>? s]) async {
    final editing = s != null;
    final name = TextEditingController(text: s?['name']?.toString() ?? '');
    final user = TextEditingController(text: s?['username']?.toString() ?? '');
    final email = TextEditingController(text: s?['email']?.toString() ?? '');
    final phone = TextEditingController(text: s?['phone']?.toString() ?? '');
    String role = s?['role']?.toString() ?? (_roles.isNotEmpty ? _roles.first['key'].toString() : 'support');
    final res = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(c).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(editing ? 'Edit staff member' : 'New staff member', style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w500)),
              const SizedBox(height: 14),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.person_outline))),
              const SizedBox(height: 10),
              TextField(controller: user, enabled: !editing, autocorrect: false, decoration: const InputDecoration(labelText: 'Username (for sign-in)', prefixIcon: Icon(Icons.alternate_email))),
              const SizedBox(height: 10),
              TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email (optional)', prefixIcon: Icon(Icons.mail_outline))),
              const SizedBox(height: 10),
              TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone (optional)', prefixIcon: Icon(Icons.phone_outlined))),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _roles.any((r) => r['key'] == role) ? role : null,
                decoration: const InputDecoration(labelText: 'Role', prefixIcon: Icon(Icons.badge_outlined)),
                items: [for (final r in _roles) DropdownMenuItem(value: r['key'].toString(), child: Text(r['label'].toString()))],
                onChanged: (v) => setS(() => role = v ?? role),
              ),
              const SizedBox(height: 16),
              GradButton(label: editing ? 'Save' : 'Create Account', icon: Icons.check, onPressed: () => Navigator.pop(c, true)),
            ]),
          ),
        ),
      ),
    );
    if (res != true) return;
    if (editing) {
      await _post({'action': 'edit', 'id': s['id'], 'name': name.text.trim(), 'email': email.text.trim(), 'phone': phone.text.trim(), 'role': role});
    } else {
      await _post({'action': 'create', 'name': name.text.trim(), 'username': user.text.trim(), 'email': email.text.trim(), 'phone': phone.text.trim(), 'role': role}, showTemp: true);
    }
  }

  Future<void> _menu(String v, Map<String, dynamic> s) async {
    final label = s['name'].toString();
    if (v == 'edit') return _form(s);
    if (v == 'reset') {
      if (await confirm(context, 'Reset password?', '$label will be signed out everywhere and given a new temporary password.', 'Reset')) {
        await _post({'action': 'reset_password', 'id': s['id']}, showTemp: true);
      }
    } else if (v == 'revoke') {
      if (await confirm(context, 'Sign out everywhere?', '$label will have to sign in again on every phone.', 'Sign out')) {
        await _post({'action': 'revoke_sessions', 'id': s['id']});
      }
    } else if (v == 'disable') {
      if (await confirm(context, 'Disable account?', '$label can no longer sign in and is signed out now. The activity log is kept.', 'Disable', color: Colors.red.shade600)) {
        await _post({'action': 'disable', 'id': s['id']});
      }
    } else if (v == 'enable') {
      await _post({'action': 'enable', 'id': s['id']});
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return HeroScaffold(
      title: 'Staff Accounts',
      subtitle: 'Customer support and other team roles',
      image: 'assets/images/hero_3d.png',
      actions: [HeroRound(Icons.person_add_alt_1_outlined, onTap: () => _form())],
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
          children: [
            if (_loading) const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator())),
            if (_error != null) ErrorBox(_error!, onRetry: _load),
            if (!_loading && _error == null && _staff.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: Text('No staff yet. Tap the add button at the top.'))),
            for (final s in _staff)
              AppCard(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        Text('@${s['username']}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                        const SizedBox(height: 6),
                        Wrap(spacing: 6, runSpacing: 4, children: [
                          StatusChip(s['role_label'].toString(), cs.primary),
                          StatusChip(s['active'] == true ? 'Active' : 'Disabled', s['active'] == true ? const Color(0xFF1E9E6A) : const Color(0xFFE5484D)),
                          if (s['must_change_password'] == true) const StatusChip('Temp password', Color(0xFFE8890C)),
                        ]),
                        const SizedBox(height: 6),
                        Text(s['last_login_at'] == null ? 'Never signed in' : 'Last sign-in ${whenText(s['last_login_at'])}${(s['last_login_ip'] ?? '').toString().isEmpty ? '' : ' from ${s['last_login_ip']}'}',
                            style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                        Text('${s['actions']} logged action(s), ${s['sessions']} open session(s)', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                      ]),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (v) => _menu(v, s),
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Edit'), dense: true)),
                        const PopupMenuItem(value: 'reset', child: ListTile(leading: Icon(Icons.lock_reset), title: Text('Reset password'), dense: true)),
                        const PopupMenuItem(value: 'revoke', child: ListTile(leading: Icon(Icons.phonelink_erase_outlined), title: Text('Sign out everywhere'), dense: true)),
                        if (s['active'] == true)
                          PopupMenuItem(value: 'disable', child: ListTile(leading: Icon(Icons.block, color: Colors.red.shade600), title: Text('Disable', style: TextStyle(color: Colors.red.shade600)), dense: true))
                        else
                          const PopupMenuItem(value: 'enable', child: ListTile(leading: Icon(Icons.check_circle_outline), title: Text('Enable'), dense: true)),
                      ],
                    ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

String _actionLabel(Map<String, dynamic> e) {
  const names = {
    'auth.login': 'Signed in',
    'auth.logout': 'Signed out',
    'school.open_as_admin': 'Opened school as admin',
    'staff.create': 'Created staff account',
    'staff.edit': 'Edited staff account',
    'staff.disable': 'Disabled staff account',
    'staff.enable': 'Enabled staff account',
    'staff.reset_password': 'Reset staff password',
    'staff.revoke_sessions': 'Signed staff out everywhere',
  };
  final a = (e['action'] ?? '').toString();
  return names[a] ?? a;
}

class AuditScreen extends ConsumerStatefulWidget {
  const AuditScreen({super.key});

  @override
  ConsumerState<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends ConsumerState<AuditScreen> {
  final _q = TextEditingController();
  final List<Map<String, dynamic>> _items = [];
  String _filter = ''; // '', denied, school.open, auth
  int _page = 1;
  int _total = 0;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) return;
    if (reset) {
      _items.clear();
      _page = 1;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final query = <String, dynamic>{'page': _page};
      if (_q.text.trim().isNotEmpty) query['q'] = _q.text.trim();
      if (_filter == 'denied') query['result'] = 'denied';
      if (_filter == 'school.open') query['action'] = 'school.open';
      if (_filter == 'auth') query['action'] = 'auth.';
      if (_filter == 'staff') query['action'] = 'staff.';
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'audit', query: query) as Map);
      _total = (d['total'] as num?)?.toInt() ?? 0;
      _items.addAll([for (final e in d['entries'] as List) Map<String, dynamic>.from(e as Map)]);
    } on ApiException catch (e) {
      _error = e.message;
    }
    if (mounted) setState(() => _loading = false);
  }

  void _detail(Map<String, dynamic> e) {
    Widget row(String k, dynamic v) => (v == null || v.toString().isEmpty)
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 74, child: Text(k, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant))),
              Expanded(child: SelectableText(v.toString(), style: const TextStyle(fontSize: 13))),
            ]),
          );
    final det = e['details'];
    final detText = det is Map ? det.entries.map((x) => '${x.key}: ${x.value}').join('\n') : (det ?? '').toString();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_actionLabel(e), style: Theme.of(c).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w500)),
            const SizedBox(height: 10),
            row('Who', '${e['actor']} (${e['role']})'),
            row('When', whenText(e['when'])),
            row('School', e['target']),
            row('Why', e['reason']),
            row('How', '${e['method'] ?? ''} ${e['route'] ?? ''}'.trim()),
            row('Result', '${e['result']}${e['status'] == null ? '' : ' (${e['status']})'}'),
            row('Details', detText),
            row('From IP', e['ip']),
            row('Device', e['device']),
            row('Phone/browser', e['agent']),
          ]),
        ),
      ),
    );
  }

  Color _resultColor(String r) => r == 'ok' ? const Color(0xFF1E9E6A) : (r == 'denied' ? const Color(0xFFE5484D) : const Color(0xFFE8890C));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const chips = {'': 'All', 'denied': 'Denied', 'school.open': 'Opened schools', 'auth': 'Sign-ins', 'staff': 'Staff changes'};
    return HeroScaffold(
      title: 'Activity Log',
      subtitle: 'Who did what, when, where, why and how',
      image: 'assets/images/hero_3d.png',
      child: RefreshIndicator(
        onRefresh: () => _load(reset: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
          children: [
            TextField(
              controller: _q,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(reset: true),
              decoration: InputDecoration(
                hintText: 'Search reason, school or action',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(icon: const Icon(Icons.close), onPressed: () { _q.clear(); _load(reset: true); }),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 38,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final c in chips.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(label: Text(c.value), selected: _filter == c.key, onSelected: (_) { _filter = c.key; _load(reset: true); }),
                  ),
              ]),
            ),
            const SizedBox(height: 8),
            if (_error != null) ErrorBox(_error!, onRetry: () => _load(reset: true)),
            if (!_loading && _error == null && _items.isEmpty) const Padding(padding: EdgeInsets.only(top: 50), child: Center(child: Text('Nothing recorded yet.'))),
            for (final e in _items)
              AppCard(
                child: ListTile(
                  onTap: () => _detail(e),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  title: Text('${e['actor']}  -  ${_actionLabel(e)}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                  subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if ((e['target'] ?? '').toString().isNotEmpty) Text(e['target'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                    if ((e['reason'] ?? '').toString().isNotEmpty) Text('Why: ${e['reason']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                    Text(whenText(e['when']), style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                  ]),
                  trailing: StatusChip(e['result'].toString(), _resultColor(e['result'].toString())),
                ),
              ),
            if (_loading) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
            if (!_loading && _items.length < _total)
              TextButton(onPressed: () { _page++; _load(); }, child: Text('Load more (${_items.length} of $_total)')),
          ],
        ),
      ),
    );
  }
}
