import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'brand.dart';
import 'school_actions.dart';
import 'school_detail_screen.dart';
import 'school_forms.dart';
import 'widgets.dart';

double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

const _types = <String, String>{
  '': 'Select type...',
  'Nursery': 'Nursery',
  'Primary': 'Primary',
  'Nursery & Primary': 'Nursery & Primary',
  'Secondary': 'Secondary',
  'Comprehensive (Nur, Pri & Sec)': 'Comprehensive (Nur, Pri & Sec)',
};
const _assess = <String, String>{
  'Test + Exam': 'Standard (Test + Exam)',
  '1st C.A + 2nd C.A + Exams': 'Advanced (CA1 + CA2 + Exam)',
};

class CreateSchoolScreen extends ConsumerStatefulWidget {
  const CreateSchoolScreen({super.key});

  @override
  ConsumerState<CreateSchoolScreen> createState() => _CreateSchoolScreenState();
}

class _CreateSchoolScreenState extends ConsumerState<CreateSchoolScreen> {
  final _name = TextEditingController();
  final _sub = TextEditingController();
  final _motto = TextEditingController();
  final _s1 = TextEditingController(text: '${DateTime.now().year}');
  final _s2 = TextEditingController(text: '${DateTime.now().year + 1}');
  final _admin = TextEditingController();
  final _user = TextEditingController(text: 'admin');
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _pass = TextEditingController(text: '123456');
  final _trialDays = TextEditingController(text: '7');
  final _amount = TextEditingController();

  String _type = '';
  String _assessType = 'Test + Exam';
  String? _plan;
  bool _trial = false;
  Uint8List? _logoBytes;
  String? _logoName;
  bool _busy = false;
  bool _dirty = false;
  Map<String, dynamic>? _made;

  Timer? _debounce;
  String _domainMsg = '';
  bool? _domainOk;

  @override
  void dispose() {
    _debounce?.cancel();
    for (final c in [_name, _sub, _motto, _s1, _s2, _admin, _user, _email, _phone, _pass, _trialDays, _amount]) {
      c.dispose();
    }
    super.dispose();
  }

  void _touch() => setState(() => _dirty = true);

  void _checkDomain(String raw) {
    _debounce?.cancel();
    final v = raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (v.length < 3) {
      setState(() {
        _domainMsg = v.isEmpty ? '' : 'At least 3 characters';
        _domainOk = v.isEmpty ? null : false;
      });
      return;
    }
    setState(() {
      _domainMsg = 'Checking...';
      _domainOk = null;
    });
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      try {
        final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'schools/check_domain', query: {'subdomain': v}) as Map);
        if (mounted && _sub.text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '') == v) {
          setState(() {
            _domainOk = d['available'] == true;
            _domainMsg = d['message'].toString();
          });
        }
      } on ApiException {
        if (mounted) setState(() => _domainMsg = '');
      }
    });
  }

  Future<void> _pickLogo() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    final f = r?.files.single;
    if (f == null || f.bytes == null) return;
    setState(() {
      _logoBytes = f.bytes;
      _logoName = f.name;
      _dirty = true;
    });
  }

  void _setPlan(String slug, double price) {
    setState(() {
      _plan = slug;
      _dirty = true;
      if (!_trial) _amount.text = price.toStringAsFixed(0);
    });
  }

  Future<void> _submit(List<Map<String, dynamic>> plans) async {
    final sub = _sub.text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    String? problem;
    if (_name.text.trim().isEmpty) {
      problem = 'Enter the school name.';
    } else if (sub.length < 3) {
      problem = 'Enter a subdomain of at least 3 letters or numbers.';
    } else if (_domainOk == false) {
      problem = 'That subdomain is not available.';
    } else if (_type.isEmpty) {
      problem = 'Choose the school type.';
    } else if (_admin.text.trim().isEmpty || _user.text.trim().isEmpty) {
      problem = "Enter the administrator's name and username.";
    } else if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())) {
      problem = "Enter the administrator's email address.";
    } else if (!RegExp(r'^\d{6}$').hasMatch(_pass.text.trim())) {
      problem = 'The default password must be exactly 6 digits.';
    } else if (_plan == null) {
      problem = 'Choose a plan.';
    }
    if (problem != null) {
      await showMessage(context, 'Check the form', problem);
      return;
    }
    final ok = await confirm(context, 'Create this school?', 'This creates a new database and the portal ${sub}.recordly.ng. It can take up to a minute.', 'Create');
    if (!ok || !mounted) return;

    setState(() => _busy = true);
    try {
      final form = FormData.fromMap({
        'school_name': _name.text.trim(),
        'subdomain': sub,
        'school_type': _type,
        'assessment_type': _assessType,
        'motto': _motto.text.trim(),
        'session_start': _s1.text.trim(),
        'session_end': _s2.text.trim(),
        'admin_name': _admin.text.trim(),
        'username': _user.text.trim(),
        'email': _email.text.trim(),
        'phone': _phone.text.trim(),
        'password': _pass.text.trim(),
        'plan': _plan,
        'is_trial': _trial ? 1 : 0,
        'trial_days': _trialDays.text.trim(),
        'amount_received': _trial ? 0 : _amount.text.trim(),
        if (_logoBytes != null) 'logo': MultipartFile.fromBytes(_logoBytes!, filename: _logoName ?? 'logo.png'),
      });
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'schools/create', form: form, timeout: const Duration(minutes: 4)) as Map);
      ref.read(schoolsVersionProvider.notifier).state++;
      ref.invalidate(overviewProvider);
      if (mounted) setState(() { _made = d; _dirty = false; });
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'School not created', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _label(String t) => Padding(padding: const EdgeInsets.fromLTRB(4, 18, 0, 10), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16)));

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (_made != null) return _Success(made: _made!, onAnother: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const CreateSchoolScreen())));

    final plansAsync = ref.watch(plansProvider);
    final plans = plansAsync.valueOrNull ?? const <Map<String, dynamic>>[];
    if (_plan == null && plans.isNotEmpty) {
      // like the website: pre-select the "standard" plan
      final std = plans.where((p) => p['slug'].toString().contains('standard'));
      if (std.isNotEmpty) {
        final p = std.first;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _plan == null) {
            setState(() {
              _plan = p['slug'].toString();
              _amount.text = _d(p['price']).toStringAsFixed(0);
            });
          }
        });
      }
    }

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirm(context, 'Discard this form?', 'The school has not been created yet.', 'Discard') && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: brandBar(context, back: true, title: 'Create School'),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            const PageHeader(showTitle: false, title: 'Create School', subtitle: 'Manually provision a new school', icon: Icons.add_business_outlined),
            _label('School profile'),
            Center(
              child: GestureDetector(
                onTap: _pickLogo,
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: cs.outlineVariant, width: 1.5),
                    color: cs.primary.withValues(alpha: 0.06),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _logoBytes != null ? Image.memory(_logoBytes!, fit: BoxFit.cover) : Icon(Icons.add_a_photo_outlined, color: cs.primary, size: 30),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(child: Text(_logoBytes == null ? 'School logo (optional)' : 'Tap to change', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12))),
            const SizedBox(height: 12),
            TextField(controller: _name, onChanged: (_) => _touch(), textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'School name', hintText: 'e.g. Imperial College')),
            const SizedBox(height: 12),
            TextField(
              controller: _sub,
              autocorrect: false,
              onChanged: (v) {
                _touch();
                _checkDomain(v);
              },
              decoration: InputDecoration(
                labelText: 'Subdomain (URL)',
                hintText: 'imperial',
                suffixText: '.recordly.ng',
                helperText: _domainMsg.isEmpty ? 'Letters and numbers only' : _domainMsg,
                helperStyle: TextStyle(color: _domainOk == true ? const Color(0xFF1E9E6A) : (_domainOk == false ? const Color(0xFFE5484D) : null), fontWeight: FontWeight.w500),
              ),
            ),
            const SizedBox(height: 12),
            PickField<String>(label: 'School type', value: _type, options: _types, onChanged: (v) => setState(() { _type = v; _dirty = true; })),
            const SizedBox(height: 12),
            PickField<String>(label: 'Assessment type', value: _assessType, options: _assess, onChanged: (v) => setState(() { _assessType = v; _dirty = true; })),
            const SizedBox(height: 12),
            TextField(controller: _motto, onChanged: (_) => _touch(), decoration: const InputDecoration(labelText: 'School motto (optional)', hintText: 'e.g. Knowledge is Power')),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextField(controller: _s1, onChanged: (_) => _touch(), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Session start'))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: _s2, onChanged: (_) => _touch(), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Session end'))),
            ]),
            _label('Administrator account'),
            TextField(controller: _admin, onChanged: (_) => _touch(), textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Full name')),
            const SizedBox(height: 12),
            TextField(controller: _user, onChanged: (_) => _touch(), autocorrect: false, decoration: const InputDecoration(labelText: 'Username')),
            const SizedBox(height: 12),
            TextField(controller: _email, onChanged: (_) => _touch(), keyboardType: TextInputType.emailAddress, autocorrect: false, decoration: const InputDecoration(labelText: 'Email address')),
            const SizedBox(height: 12),
            TextField(controller: _phone, onChanged: (_) => _touch(), keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Phone number (optional)')),
            const SizedBox(height: 12),
            TextField(
              controller: _pass,
              onChanged: (_) => _touch(),
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: 'Default password', helperText: 'Default is 123456. Numbers only.', counterText: ''),
            ),
            _label('Plan'),
            if (plansAsync.hasError)
              ErrorBox('Could not load plans.', onRetry: () => ref.invalidate(plansProvider))
            else if (plansAsync.isLoading)
              const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
            else
              for (final p in plans)
                Padding(
                  padding: EdgeInsets.zero,
                  child: AppCard(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: BorderSide(color: _plan == p['slug'] ? cs.primary : cs.outlineVariant, width: _plan == p['slug'] ? 2 : 1),
                    ),
                    child: ListTile(
                      onTap: () => _setPlan(p['slug'].toString(), _d(p['price'])),
                      leading: Icon(_plan == p['slug'] ? Icons.radio_button_checked : Icons.radio_button_off, color: cs.primary),
                      title: Text(p['name'].toString(), style: const TextStyle(fontWeight: FontWeight.w500)),
                      subtitle: Text(p['duration'] == 'sessional' ? 'Per year' : 'Per term'),
                      trailing: Text(naira(_d(p['price'])), style: const TextStyle(fontWeight: FontWeight.w500)),
                    ),
                  ),
                ),
            _label('Account type'),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, icon: Icon(Icons.verified_outlined), label: Text('Paid')),
                ButtonSegment(value: true, icon: Icon(Icons.timer_outlined), label: Text('Free Trial')),
              ],
              selected: {_trial},
              onSelectionChanged: (s) => setState(() {
                _trial = s.first;
                _dirty = true;
                if (_trial) {
                  _amount.text = '0';
                } else if (_plan != null) {
                  final p = plans.where((x) => x['slug'] == _plan);
                  if (p.isNotEmpty) _amount.text = _d(p.first['price']).toStringAsFixed(0);
                }
              }),
            ),
            const SizedBox(height: 12),
            if (_trial) ...[
              TextField(controller: _trialDays, onChanged: (_) => _touch(), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Trial length (days)', helperText: 'Documents carry the Recordly watermark during the trial')),
              const SizedBox(height: 4),
              Text('A free trial records ₦0 received.', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            ] else
              TextField(
                controller: _amount,
                onChanged: (_) => _touch(),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount received (₦)', helperText: "Defaults to the plan's price. Edit it if the school paid a different amount."),
              ),
            const SizedBox(height: 22),
            GradButton(label: 'Create School', icon: Icons.add_business_outlined, busy: _busy, onPressed: () => _submit(plans)),
            if (_busy) Padding(padding: const EdgeInsets.only(top: 10), child: Text('Setting up the database - please keep this screen open.', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12))),
          ],
        ),
      ),
    );
  }
}

class _Success extends StatelessWidget {
  final Map<String, dynamic> made;
  final VoidCallback onAnother;
  const _Success({required this.made, required this.onAnother});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 100, child: Text(k, style: TextStyle(color: cs.onSurfaceVariant))),
            Expanded(child: SelectableText(v, style: const TextStyle(fontWeight: FontWeight.w500))),
          ]),
        );
    return Scaffold(
      appBar: brandBar(context, back: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const SizedBox(height: 10),
          const Center(child: CircleAvatar(radius: 34, backgroundColor: Color(0xFF1E9E6A), child: Icon(Icons.check, color: Colors.white, size: 38))),
          const SizedBox(height: 14),
          Text('School created', textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w500)),
          const SizedBox(height: 6),
          Text(made['message'].toString(), textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
          const SizedBox(height: 18),
          AppCard(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                row('School', made['school'].toString()),
                row('Portal', made['url'].toString()),
                row('Username', made['username'].toString()),
                row('Password', made['password'].toString()),
                row('Plan ends', fmtDate(made['expires'].toString())),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          GradButton(
            label: 'Welcome message',
            icon: Icons.chat_outlined,
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => WelcomeScreen(schoolId: _i(made['id']), initialPassword: made['password'].toString()))),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(icon: const Icon(Icons.copy, size: 18), label: const Text('Copy portal link'), onPressed: () => copyText(context, made['url'].toString(), 'Link copied')),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            icon: const Icon(Icons.apartment, size: 18),
            label: const Text('View school'),
            onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SchoolDetailScreen(id: _i(made['id'])))),
          ),
          const SizedBox(height: 10),
          TextButton(onPressed: onAnother, child: const Text('Create another school')),
        ],
      ),
    );
  }
}
