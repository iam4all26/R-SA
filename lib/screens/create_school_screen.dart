import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'page_hero.dart';
import 'plan_picker.dart';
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

    final dark = Theme.of(context).brightness == Brightness.dark;

    Widget card(IconData icon, Color color, String title, String sub, List<Widget> children) => Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
          decoration: BoxDecoration(
            color: dark ? cs.surfaceContainerHigh : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: dark ? cs.outlineVariant.withValues(alpha: 0.4) : const Color(0xFFE9E5FA)),
            boxShadow: dark ? null : [BoxShadow(color: kSaPurple.withValues(alpha: 0.08), blurRadius: 18, offset: const Offset(0, 8))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Tile3D(icon, color: color, size: 34),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                  Text(sub, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                ]),
              ),
            ]),
            const SizedBox(height: 14),
            ...children,
          ]),
        );
    const gap = SizedBox(height: 11);
    InputDecoration dec(String label, IconData icon, {String? hint, String? helper, String? suffix, TextStyle? helperStyle}) => InputDecoration(
          labelText: label,
          hintText: hint,
          helperText: helper,
          helperStyle: helperStyle,
          suffixText: suffix,
          isDense: true,
          prefixIcon: Icon(icon, size: 19, color: cs.primary),
        );

    Widget typeSeg(String label, IconData icon, bool value) {
      final on = _trial == value;
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => setState(() {
            _trial = value;
            _dirty = true;
            if (_trial) {
              _amount.text = '0';
            } else if (_plan != null) {
              final p = plans.where((x) => x['slug'] == _plan);
              if (p.isNotEmpty) _amount.text = _d(p.first['price']).toStringAsFixed(0);
            }
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: on ? const LinearGradient(colors: [Color(0xFF7B52EE), Color(0xFF4A25B8)]) : null,
            ),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, size: 17, color: on ? Colors.white : cs.onSurface),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: on ? Colors.white : cs.onSurface)),
            ]),
          ),
        ),
      );
    }

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirm(context, 'Discard this form?', 'The school has not been created yet.', 'Discard') && context.mounted) Navigator.of(context).pop();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
        child: Scaffold(
          body: ListView(
            padding: EdgeInsets.zero,
            children: [
              const HeroHeader(
                back: true,
                image: 'assets/images/school_3d.png',
                imageWidth: 125,
                text: HeroTitle('Create School', 'Manually provision a new school on the platform'),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 28),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  card(Icons.school_rounded, kSaPurple, 'School Profile', 'Basic information about the school', [
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      GestureDetector(
                        onTap: _pickLogo,
                        child: Container(
                          width: 92,
                          height: 112,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: kSaPurple.withValues(alpha: 0.5), width: 1.4),
                            color: kSaPurple.withValues(alpha: 0.06),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: _logoBytes != null
                              ? Image.memory(_logoBytes!, fit: BoxFit.cover)
                              : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  const Icon(Icons.add_a_photo_outlined, color: kSaPurple, size: 28),
                                  const SizedBox(height: 6),
                                  Text('School Logo\n(Optional)', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant, height: 1.25)),
                                ]),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(children: [
                          TextField(controller: _name, onChanged: (_) => _touch(), textCapitalization: TextCapitalization.words, decoration: dec('School name', Icons.apartment_rounded, hint: 'e.g. Imperial College')),
                          gap,
                          TextField(
                            controller: _sub,
                            autocorrect: false,
                            onChanged: (v) {
                              _touch();
                              _checkDomain(v);
                            },
                            decoration: dec('Subdomain', Icons.link_rounded,
                                hint: 'imperial',
                                suffix: '.recordly.ng',
                                helper: _domainMsg.isEmpty ? 'Letters and numbers only' : _domainMsg,
                                helperStyle: TextStyle(color: _domainOk == true ? const Color(0xFF1E9E6A) : (_domainOk == false ? const Color(0xFFE5484D) : null), fontWeight: FontWeight.w500)),
                          ),
                        ]),
                      ),
                    ]),
                    gap,
                    Row(children: [
                      Expanded(child: PickField<String>(label: 'School type', value: _type, options: _types, onChanged: (v) => setState(() { _type = v; _dirty = true; }))),
                      const SizedBox(width: 10),
                      Expanded(child: PickField<String>(label: 'Assessment', value: _assessType, options: _assess, onChanged: (v) => setState(() { _assessType = v; _dirty = true; }))),
                    ]),
                    gap,
                    TextField(controller: _motto, onChanged: (_) => _touch(), decoration: dec('School motto (optional)', Icons.format_quote_rounded, hint: 'e.g. Knowledge is Power')),
                    gap,
                    Row(children: [
                      Expanded(child: TextField(controller: _s1, onChanged: (_) => _touch(), keyboardType: TextInputType.number, decoration: dec('Session start', Icons.event_outlined))),
                      const SizedBox(width: 10),
                      Expanded(child: TextField(controller: _s2, onChanged: (_) => _touch(), keyboardType: TextInputType.number, decoration: dec('Session end', Icons.event_available_outlined))),
                    ]),
                  ]),
                  card(Icons.admin_panel_settings_rounded, const Color(0xFF2F6FDB), 'Administrator Account', 'Login details for the school', [
                    TextField(controller: _admin, onChanged: (_) => _touch(), textCapitalization: TextCapitalization.words, decoration: dec('Full name', Icons.person_outline)),
                    gap,
                    Row(children: [
                      Expanded(child: TextField(controller: _user, onChanged: (_) => _touch(), autocorrect: false, decoration: dec('Username', Icons.alternate_email))),
                      const SizedBox(width: 10),
                      Expanded(child: TextField(controller: _phone, onChanged: (_) => _touch(), keyboardType: TextInputType.phone, decoration: dec('Phone (optional)', Icons.phone_outlined))),
                    ]),
                    gap,
                    TextField(controller: _email, onChanged: (_) => _touch(), keyboardType: TextInputType.emailAddress, autocorrect: false, decoration: dec('Email address', Icons.mail_outline)),
                    gap,
                    TextField(
                      controller: _pass,
                      onChanged: (_) => _touch(),
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: dec('Default password', Icons.lock_outline, helper: 'Default is 123456. Numbers only.').copyWith(counterText: ''),
                    ),
                  ]),
                  card(Icons.workspace_premium_rounded, const Color(0xFFE8890C), 'Plan & Account Type', 'Choose a subscription plan and account type', [
                    if (plansAsync.hasError)
                      ErrorBox('Could not load plans.', onRetry: () => ref.invalidate(plansProvider))
                    else if (plansAsync.isLoading)
                      const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator()))
                    else
                      PlanPickField(plans: plans, value: _plan, onChanged: (v) => _setPlan(v, _d(plans.firstWhere((x) => x['slug'] == v)['price']))),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: dark ? cs.outlineVariant : const Color(0xFFE2DCF7))),
                      child: Row(children: [typeSeg('Paid', Icons.verified_outlined, false), typeSeg('Free Trial', Icons.timer_outlined, true)]),
                    ),
                    gap,
                    if (_trial) ...[
                      TextField(controller: _trialDays, onChanged: (_) => _touch(), keyboardType: TextInputType.number, decoration: dec('Trial length (days)', Icons.hourglass_bottom_rounded, helper: 'Documents carry the Recordly watermark during the trial')),
                      const SizedBox(height: 4),
                      Text('A free trial records \u20a60 received.', style: TextStyle(fontSize: 11.5, color: cs.onSurfaceVariant)),
                    ] else
                      TextField(
                        controller: _amount,
                        onChanged: (_) => _touch(),
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: dec('Amount received (\u20a6)', Icons.payments_outlined, helper: "Defaults to the plan's price. Edit it if the school paid a different amount."),
                      ),
                  ]),
                  const SizedBox(height: 4),
                  GradButton(label: 'Create School', icon: Icons.add_business_outlined, busy: _busy, onPressed: () => _submit(plans)),
                  if (_busy) Padding(padding: const EdgeInsets.only(top: 10), child: Text('Setting up the database - please keep this screen open.', textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12))),
                ]),
              ),
            ],
          ),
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
    final top = MediaQuery.of(context).padding.top;
    final url = made['url'].toString();
    Widget row(IconData icon, String k, Widget value, {Widget? trailing, bool last = false}) => Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)))),
          child: Row(children: [
            Tile3D(icon, color: kSaPurple, size: 38),
            const SizedBox(width: 12),
            SizedBox(width: 78, child: Text(k, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13))),
            Expanded(child: value),
            if (trailing != null) trailing,
          ]),
        );
    Widget val(String v) => SelectableText(v, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14));
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: ListView(
          padding: EdgeInsets.zero,
          children: [
            ClipPath(
              clipper: WaveClipper(),
              child: Container(
                padding: EdgeInsets.fromLTRB(16, top + 10, 16, 40),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A0E78), Color(0xFF4A25B8), Color(0xFF6A3FE0)]),
                ),
                child: Column(children: [
                  SizedBox(
                    height: 36,
                    child: Row(children: [
                      InkWell(customBorder: const CircleBorder(), onTap: () => Navigator.of(context).maybePop(), child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.arrow_back, color: Colors.white, size: 22))),
                      const SizedBox(width: 6),
                      const LogoMark(height: 26, ink: Colors.white, gap: Color(0xFF3A1C9A)),
                      const SizedBox(width: 6),
                      const Text('Recordly', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.3)),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  Image.asset('assets/images/success_3d.png', height: 150, fit: BoxFit.contain),
                  const SizedBox(height: 8),
                  const Text('School Created', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(made['message'].toString(), textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 13, height: 1.35)),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                AppCard(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                    child: Column(children: [
                      row(Icons.apartment_rounded, 'School', val(made['school'].toString())),
                      row(Icons.link_rounded, 'Portal', Text(url, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5, color: kSaPurple)), trailing: IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.open_in_new_rounded, size: 20, color: kSaPurple), onPressed: () => openLink(context, url, external: true))),
                      row(Icons.person_rounded, 'Username', val(made['username'].toString())),
                      row(Icons.key_rounded, 'Password', val(made['password'].toString()), trailing: IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.copy_rounded, size: 19, color: kSaPurple), onPressed: () => copyText(context, made['password'].toString(), 'Password copied'))),
                      row(Icons.event_rounded, 'Plan ends', Align(alignment: Alignment.centerLeft, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), decoration: BoxDecoration(color: const Color(0xFFF2B01E).withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)), child: Text(fmtDate(made['expires'].toString()), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)))), last: true),
                    ]),
                  ),
                ),
                const SizedBox(height: 16),
                GradButton(
                  label: 'Welcome message',
                  icon: Icons.chat_outlined,
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => WelcomeScreen(schoolId: _i(made['id']), initialPassword: made['password'].toString()))),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), icon: const Icon(Icons.copy_rounded, size: 18), label: const Text('Copy link'), onPressed: () => copyText(context, url, 'Link copied'))),
                  const SizedBox(width: 10),
                  Expanded(child: OutlinedButton.icon(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), icon: const Icon(Icons.apartment_rounded, size: 18), label: const Text('View school'), onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => SchoolDetailScreen(id: _i(made['id'])))))),
                ]),
                const SizedBox(height: 12),
                Center(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(backgroundColor: kSaPurple.withValues(alpha: 0.1), foregroundColor: kSaPurple, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20))),
                    onPressed: onAnother,
                    icon: const Icon(Icons.add_circle_outline_rounded, size: 20),
                    label: const Text('Create another school'),
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
