import 'dart:async';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
import 'brand.dart';
import 'page_hero.dart';
import 'school_actions.dart';
import 'widgets.dart';

double _d(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;
int _i(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

void _changed(WidgetRef ref, int id) {
  ref.read(schoolsVersionProvider.notifier).state++;
  ref.invalidate(schoolDetailProvider(id));
}

/// Shared: save a few fields through POST /schools/edit.
Future<bool> _saveEdit(BuildContext context, WidgetRef ref, int id, Map<String, dynamic> fields) async {
  try {
    final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'schools/edit', body: {'id': id, ...fields}) as Map);
    _changed(ref, id);
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
    return true;
  } on ApiException catch (e) {
    if (context.mounted) await showMessage(context, 'Not saved', e.message);
    return false;
  }
}

Future<bool> _discard(BuildContext context) => confirm(context, 'Discard changes?', 'You have changes that are not saved.', 'Discard');

// ---------------------------------------------------------------- School information

const _schoolTypes = <String, String>{
  '': 'Select type...',
  'Nursery': 'Nursery',
  'Primary': 'Primary',
  'Nursery & Primary': 'Nursery & Primary',
  'Secondary': 'Secondary',
  'Comprehensive (Nur, Pri & Sec)': 'Comprehensive',
};
const _assessTypes = <String, String>{
  'Test + Exam': 'Standard (Test + Exam)',
  '1st C.A + 2nd C.A + Exams': 'Advanced',
};

class SchoolInfoScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> school;
  const SchoolInfoScreen({super.key, required this.school});

  @override
  ConsumerState<SchoolInfoScreen> createState() => _SchoolInfoScreenState();
}

class _SchoolInfoScreenState extends ConsumerState<SchoolInfoScreen> {
  late final _username = TextEditingController(text: widget.school['admin_username'].toString());
  late final _session = TextEditingController(text: widget.school['current_session'].toString());
  late final _email = TextEditingController(text: widget.school['admin_email'].toString());
  late final _phone = TextEditingController(text: widget.school['admin_phone'].toString());
  late final _motto = TextEditingController(text: widget.school['school_motto'].toString());
  late String _type = _schoolTypes.containsKey(widget.school['school_type'].toString()) ? widget.school['school_type'].toString() : '';
  late String _assess = _assessTypes.containsKey(widget.school['assessment_type'].toString()) ? widget.school['assessment_type'].toString() : 'Test + Exam';
  late String _logo = widget.school['logo'].toString();
  bool _dirty = false;
  bool _busy = false;

  int get _id => _i(widget.school['id']);

  @override
  void dispose() {
    _username.dispose();
    _session.dispose();
    _motto.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await _saveEdit(context, ref, _id, {
      'school_type': _type,
      'assessment_type': _assess,
      'admin_username': _username.text.trim(),
      'admin_email': _email.text.trim(),
      'admin_phone': _phone.text.trim(),
      'current_session': _session.text.trim(),
      'school_motto': _motto.text.trim(),
    });
    if (mounted) {
      setState(() {
        _busy = false;
        if (ok) _dirty = false;
      });
    }
  }

  Future<void> _logoCall(FormData form) async {
    setState(() => _busy = true);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'schools/logo', form: form) as Map);
      _changed(ref, _id);
      if (mounted) {
        setState(() => _logo = d['logo'].toString());
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
      }
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Logo not changed', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pickLogo() async {
    final r = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    final f = r?.files.single;
    if (f == null || f.bytes == null) return;
    await _logoCall(FormData.fromMap({'id': _id, 'logo': MultipartFile.fromBytes(f.bytes!, filename: f.name)}));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.school;
    final cs = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _discard(context) && context.mounted) Navigator.of(context).pop();
      },
      child: HeroScaffold(
        title: 'School Information',
        subtitle: 'Profile, logo and contact details',
        image: 'assets/images/schoolinfo_3d.png',
        imageWidth: 150,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
          children: [
            const SizedBox(height: 6),
            Center(child: SchoolAvatar(_logo, size: 96)),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(96, 42), shape: const StadiumBorder(), foregroundColor: kSaPurple, side: const BorderSide(color: kSaPurple), textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                onPressed: _busy ? null : _pickLogo,
                icon: const Icon(Icons.image_outlined, size: 18),
                label: const Text('Change logo'),
              ),
              if (_logo.isNotEmpty) ...[
                const SizedBox(width: 10),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          if (await confirm(context, 'Remove logo?', 'The school will go back to the default logo.', 'Remove', color: const Color(0xFFE5484D))) {
                            await _logoCall(FormData.fromMap({'id': _id, 'remove': 1}));
                          }
                        },
                  child: const Text('Remove', style: TextStyle(color: Color(0xFFE5484D))),
                ),
              ],
            ]),
            const SizedBox(height: 18),
            const Padding(
              padding: EdgeInsets.only(bottom: 8, left: 2),
              child: Row(children: [
                Tile3D(Icons.info_outline_rounded, color: kSaPurple, size: 34),
                SizedBox(width: 10),
                Text('Basic Details', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              ]),
            ),
            AppCard(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Column(children: [
                  _ReadRow(Icons.apartment_rounded, 'School name', s['name'].toString()),
                  _ReadRow(Icons.event_outlined, 'Created', fmtDate(s['created_at'].toString()), last: true),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            PickField<String>(label: 'School type', value: _type, options: _schoolTypes, onChanged: (v) => setState(() { _type = v; _dirty = true; })),
            const SizedBox(height: 12),
            PickField<String>(label: 'Assessment type', value: _assess, options: _assessTypes, onChanged: (v) => setState(() { _assess = v; _dirty = true; })),
            const SizedBox(height: 12),
            TextField(controller: _email, keyboardType: TextInputType.emailAddress, autocorrect: false, onChanged: (_) => setState(() => _dirty = true), decoration: const InputDecoration(labelText: 'Owner email', prefixIcon: Icon(Icons.mail_outline_rounded, size: 20))),
            const SizedBox(height: 12),
            TextField(controller: _phone, keyboardType: TextInputType.phone, onChanged: (_) => setState(() => _dirty = true), decoration: const InputDecoration(labelText: 'Owner phone number', hintText: 'e.g. 08012345678', prefixIcon: Icon(Icons.phone_outlined, size: 20))),
            const SizedBox(height: 12),
            TextField(controller: _username, onChanged: (_) => setState(() => _dirty = true), decoration: const InputDecoration(labelText: 'Admin username', hintText: 'e.g. admin', prefixIcon: Icon(Icons.person_outline_rounded, size: 20))),
            const SizedBox(height: 12),
            TextField(controller: _session, onChanged: (_) => setState(() => _dirty = true), decoration: const InputDecoration(labelText: 'Current session', hintText: 'e.g. 2025/2026', prefixIcon: Icon(Icons.settings_outlined, size: 20))),
            const SizedBox(height: 12),
            TextField(controller: _motto, onChanged: (_) => setState(() => _dirty = true), decoration: const InputDecoration(labelText: 'School motto', prefixIcon: Icon(Icons.format_quote_rounded, size: 20))),
            const SizedBox(height: 8),
            Text('Owner email and phone are the contact details kept by Recordly (used for messages and SMS). They do not change the school\'s own login.', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
            const SizedBox(height: 18),
            GradButton(label: 'Save changes', icon: Icons.save_outlined, busy: _busy, onPressed: _dirty ? _save : null),
          ],
        ),
      ),
    );
  }
}

class _ReadRow extends StatelessWidget {
  final IconData icon;
  final String k;
  final String v;
  final bool last;
  const _ReadRow(this.icon, this.k, this.v, {this.last = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.5)))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Icon(icon, size: 18, color: kSaPurple),
        const SizedBox(width: 10),
        SizedBox(width: 92, child: Text(k, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12))),
        Expanded(child: Text(v.isEmpty ? '-' : v, textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Subscription & payment

class SubscriptionScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> school;
  final List<Map<String, dynamic>> plans;
  final List<Map<String, dynamic>> history;
  const SubscriptionScreen({super.key, required this.school, required this.plans, required this.history});

  @override
  ConsumerState<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends ConsumerState<SubscriptionScreen> {
  late String _status = widget.school['status'].toString();
  late String _plan = widget.school['plan_slug'].toString();
  late String _expiry = widget.school['expires'].toString();
  late bool _trial = widget.school['is_trial'] == true;
  bool _dirty = false;
  bool _busy = false;

  int get _id => _i(widget.school['id']);

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final init = DateTime.tryParse(_expiry) ?? now;
    final d = await showDatePicker(context: context, initialDate: init, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (d != null) {
      setState(() {
        _expiry = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        _dirty = true;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final ok = await _saveEdit(context, ref, _id, {'status': _status, 'plan_slug': _plan, 'subscription_expires': _expiry, 'is_trial': _trial ? 1 : 0});
    if (mounted) {
      setState(() {
        _busy = false;
        if (ok) _dirty = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final planOpts = <String, String>{for (final p in widget.plans) p['slug'].toString(): '${p['name']} - ${naira(_d(p['price']))}'};
    if (!planOpts.containsKey(_plan)) planOpts[_plan] = _plan.isEmpty ? 'No plan' : _plan;
    final total = widget.history.fold<double>(0, (a, h) => a + _d(h['amount']));
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _discard(context) && context.mounted) Navigator.of(context).pop();
      },
      child: HeroScaffold(
        title: 'Subscription & Payment',
        subtitle: 'Plan, status and payment history',
        image: 'assets/images/billing_3d.png',
        imageWidth: 115,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
          children: [
            const SizedBox(height: 6),
            PickField<String>(
              label: 'Account status',
              value: _status,
              options: const {'active': 'Active', 'suspended': 'Suspended', 'expired': 'Expired'},
              onChanged: (v) => setState(() { _status = v; _dirty = true; }),
            ),
            const SizedBox(height: 12),
            PickField<String>(label: 'Plan', value: _plan, options: planOpts, onChanged: (v) => setState(() { _plan = v; _dirty = true; })),
            const SizedBox(height: 12),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _pickDate,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: 'Expiry date',
                  prefixIcon: const Icon(Icons.calendar_month_outlined, size: 20),
                  suffixIcon: _expiry.isEmpty ? null : IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() { _expiry = ''; _dirty = true; })),
                ),
                child: Text(_expiry.isEmpty ? 'Unlimited / not set' : fmtDate(_expiry)),
              ),
            ),
            const SizedBox(height: 12),
            PickField<bool>(
              label: 'Account type',
              value: _trial,
              options: const {false: 'Paid / Full Version', true: 'Free Trial (Demo) - PDFs and receipts carry the Recordly watermark'},
              onChanged: (v) => setState(() { _trial = v; _dirty = true; }),
            ),
            const SizedBox(height: 18),
            GradButton(label: 'Save changes', icon: Icons.save_outlined, busy: _busy, onPressed: _dirty ? _save : null),
            const SectionTitle('Payment history'),
            if (widget.history.isEmpty)
              AppCard(child: Padding(padding: const EdgeInsets.all(22), child: Center(child: Text('No completed payments on record yet.', style: TextStyle(color: cs.onSurfaceVariant)))))
            else ...[
              Padding(padding: const EdgeInsets.only(bottom: 10), child: Text('${widget.history.length} payment(s) - ${naira(total)} in total', style: TextStyle(color: cs.onSurfaceVariant))),
              for (final h in widget.history)
                Padding(
                  padding: EdgeInsets.zero,
                  child: AppCard(
                    child: ListTile(
                      leading: const Tile3D(Icons.layers_rounded, color: Color(0xFF7B52EE), size: 38),
                      title: Text(h['type'].toString(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                      subtitle: Text(fmtDate(h['created_at'].toString()), style: const TextStyle(fontSize: 12)),
                      trailing: Text(naira(_d(h['amount'])), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: Color(0xFF1E9E6A))),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Support & access

class SupportScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic> school;
  const SupportScreen({super.key, required this.school});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  late final _sub = TextEditingController(text: widget.school['subdomain'].toString());
  late String _current = widget.school['subdomain'].toString();
  bool _busy = false;

  @override
  void dispose() {
    _sub.dispose();
    super.dispose();
  }

  Future<void> _rename() async {
    final name = widget.school['name'].toString();
    final ok = await confirm(context, 'Change school link?', "$name's portal will move to ${_sub.text.trim().toLowerCase()}.recordly.ng. The old link stops working immediately.", 'Change link', color: const Color(0xFFE5484D));
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'schools/rename', body: {'id': widget.school['id'], 'subdomain': _sub.text.trim()}) as Map);
      _changed(ref, _i(widget.school['id']));
      if (mounted) {
        setState(() {
          _current = d['subdomain'].toString();
          _sub.text = _current;
        });
        await showMessage(context, 'Link changed', d['message'].toString());
      }
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not changed', e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return HeroScaffold(
      title: 'Support & Access',
      subtitle: 'Login link, school address and welcome message',
      image: 'assets/images/access_3d.png',
      imageWidth: 130,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
        children: [
          const SizedBox(height: 2),
          const SectionTitle('Login as admin'),
          AppCard(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Creates a one-time sign-in link for this school\'s admin account. It works once, expires in 10 minutes and is recorded in the access log.', style: TextStyle(color: cs.onSurfaceVariant)),
                const SizedBox(height: 12),
                GradButton(label: 'Generate support link', icon: Icons.vpn_key_rounded, onPressed: () => loginAsAdmin(context, ref, widget.school)),
              ]),
            ),
          ),
          const SectionTitle('School address'),
          AppCard(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Now: $_current.recordly.ng', style: const TextStyle(fontWeight: FontWeight.w500)),
                const SizedBox(height: 10),
                TextField(
                  controller: _sub,
                  autocorrect: false,
                  decoration: const InputDecoration(labelText: 'New subdomain', suffixText: '.recordly.ng', helperText: 'Letters and numbers only, at least 3 characters'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _busy ? null : _rename, child: Text(_busy ? 'Changing...' : 'Change link')),
              ]),
            ),
          ),
          const SectionTitle('Welcome message'),
          AppCard(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              leading: const Tile3D(Icons.mark_email_unread_rounded, color: Color(0xFF2F6FDB), size: 38),
              title: const Text('Welcome message', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: const Text('Login details to send to the school', style: TextStyle(fontSize: 12)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => WelcomeScreen(schoolId: _i(widget.school['id'])))),
            ),
          ),
          const SectionTitle('Renewal reminder'),
          AppCard(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              leading: const Tile3D(Icons.notifications_active_rounded, color: Color(0xFFE08A00), size: 38),
              title: const Text('Renewal reminder', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: const Text('A polite message that follows the expiry date', style: TextStyle(fontSize: 12)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RenewalScreen(schoolId: _i(widget.school['id'])))),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Renewal reminder

class RenewalScreen extends ConsumerStatefulWidget {
  final int schoolId;
  const RenewalScreen({super.key, required this.schoolId});

  @override
  ConsumerState<RenewalScreen> createState() => _RenewalScreenState();
}

class _RenewalScreenState extends ConsumerState<RenewalScreen> {
  Map<String, dynamic>? _r;
  String? _error;
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _details = TextEditingController();
  bool _nameSet = false, _phoneSet = false, _detailsSet = false, _saving = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load(first: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _name.dispose();
    _phone.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<void> _load({bool first = false}) async {
    if (first) setState(() => _error = null);
    try {
      final q = <String, dynamic>{'id': widget.schoolId};
      if (_nameSet) q['name'] = _name.text;
      if (_phoneSet) q['phone'] = _phone.text;
      if (_detailsSet) q['details'] = _details.text;
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'schools/renewal', query: q) as Map);
      if (!mounted) return;
      setState(() {
        _r = d;
        if (first || !_nameSet) _name.text = d['admin_name'].toString();
        if (first || !_phoneSet) _phone.text = d['phone'].toString();
        if (first || !_detailsSet) _details.text = d['details'].toString();
      });
    } on ApiException catch (e) {
      if (mounted && first) setState(() => _error = e.message);
    }
  }

  void _edited() {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 400), () => _load());
  }

  String _waNumber(String phone) {
    final d = phone.replaceAll(RegExp(r'\D+'), '');
    if (d.isEmpty) return '';
    if (d.startsWith('234')) return d;
    if (d.startsWith('0')) return '234${d.substring(1)}';
    if (d.length == 10) return '234$d';
    return d;
  }

  String _when() {
    final days = _r?['days'];
    if (days is! num) return 'No expiry date is set for this school.';
    final n = days.toInt();
    if (n < 0) return 'Expired ${-n} day(s) ago.';
    if (n == 0) return 'Expires today.';
    return 'Expires in $n day(s).';
  }

  Future<void> _saveDefault() async {
    setState(() => _saving = true);
    try {
      final d = await ref.read(sessionProvider.notifier).call('POST', 'schools/renewal/details', body: {'details': _details.text});
      if (mounted && d is Map) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
    } on ApiException catch (e) {
      if (mounted) await showMessage(context, 'Not saved', e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final msg = (_r?['message'] ?? '').toString();
    return HeroScaffold(
      title: 'Renewal reminder',
      subtitle: 'A polite message to the school owner',
      image: 'assets/images/access_3d.png',
      imageWidth: 130,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
        children: [
          const SizedBox(height: 6),
          if (_error != null)
            ErrorBox(_error!, onRetry: () => _load(first: true))
          else if (_r == null)
            const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()))
          else ...[
            Text(_r!['school'].toString(), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16)),
            const SizedBox(height: 2),
            Text(_when(), style: TextStyle(fontWeight: FontWeight.w600, color: cs.onSurfaceVariant)),
            const SizedBox(height: 12),
            TextField(controller: _name, onChanged: (_) { _nameSet = true; _edited(); }, decoration: const InputDecoration(labelText: 'Administrator name', hintText: 'School Administrator')),
            const SizedBox(height: 10),
            TextField(controller: _phone, onChanged: (_) { _phoneSet = true; _edited(); }, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'WhatsApp phone number')),
            const SizedBox(height: 10),
            TextField(
              controller: _details,
              onChanged: (_) { _detailsSet = true; _edited(); },
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(labelText: 'Renewal details', helperText: 'Plan, price, how to pay, your contact. You can use {PLAN}, {PRICE} and {DURATION}.'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)), onPressed: _saving ? null : _saveDefault, child: Text(_saving ? 'Saving...' : 'Save details as my default')),
            const SectionTitle('Preview'),
            AppCard(child: Padding(padding: const EdgeInsets.all(14), child: SelectableText(msg, style: const TextStyle(fontSize: 13, height: 1.4)))),
            const SizedBox(height: 14),
            GradButton(label: 'Copy message', icon: Icons.copy, onPressed: () => copyText(context, msg, 'Reminder copied')),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.chat, size: 20, color: Color(0xFF1E9E6A)),
              label: const Text('Send on WhatsApp'),
              onPressed: () {
                final n = _waNumber(_phone.text);
                if (n.isEmpty) {
                  showMessage(context, 'Phone number needed', 'Enter the school admin\'s phone number first.');
                  return;
                }
                openLink(context, 'https://wa.me/$n?text=${Uri.encodeComponent(msg)}', external: true);
              },
            ),
            const SizedBox(height: 8),
            Text('The wording follows the expiry date and is the same as on the website. Nothing is sent automatically.', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Welcome message

class WelcomeScreen extends ConsumerStatefulWidget {
  final int schoolId;
  final String? initialPassword;
  const WelcomeScreen({super.key, required this.schoolId, this.initialPassword});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  Map<String, dynamic>? _w;
  String? _error;
  final _name = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  final _phone = TextEditingController();
  bool _trial = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _user.dispose();
    _pass.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'schools/welcome', query: {'id': widget.schoolId}) as Map);
      setState(() {
        _w = d;
        _name.text = d['admin_name'].toString();
        _user.text = d['username'].toString();
        _pass.text = widget.initialPassword ?? d['default_password'].toString();
        _phone.text = d['phone'].toString();
        _trial = d['is_trial'] == true;
      });
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    }
  }

  String _build() {
    final w = _w!;
    final def = Map<String, dynamic>.from(w['defaults'] as Map);
    String v(String k, String x) => x.trim().isEmpty ? def[k].toString() : x.trim();
    final user = _user.text.trim().isNotEmpty ? _user.text.trim() : w['email'].toString();
    var url = w['url'].toString();
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    var block = '';
    if (_trial) {
      var ex = '';
      final t = DateTime.tryParse(w['expires'].toString().replaceFirst(' ', 'T'));
      if (t != null) {
        const m = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
        ex = '${t.day} ${m[t.month - 1]} ${t.year}';
      }
      block = '\n\n${w['trial_text'].toString().replaceAll('{EXPIRES}', ex.isEmpty ? def['EXPIRES'].toString() : ex)}';
    }
    return w['template'].toString().replaceAllMapped(RegExp(r'\{(NAME|SCHOOL|URL|USERNAME|PASSWORD|TRIAL_BLOCK)\}'), (m) {
      switch (m[1]) {
        case 'NAME':
          return v('NAME', _name.text);
        case 'SCHOOL':
          return v('SCHOOL', w['school'].toString());
        case 'URL':
          return v('URL', url);
        case 'USERNAME':
          return v('USERNAME', user);
        case 'PASSWORD':
          return v('PASSWORD', _pass.text);
        default:
          return block;
      }
    });
  }

  String _waNumber(String phone) {
    final d = phone.replaceAll(RegExp(r'\D+'), '');
    if (d.isEmpty) return '';
    if (d.startsWith('234')) return d;
    if (d.startsWith('0')) return '234${d.substring(1)}';
    if (d.length == 10) return '234$d';
    return d;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return HeroScaffold(
      title: 'Welcome message',
      subtitle: 'Send the login details to the school',
      image: 'assets/images/access_3d.png',
      imageWidth: 130,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
        children: [
          const SizedBox(height: 6),
          if (_error != null)
            ErrorBox(_error!, onRetry: _load)
          else if (_w == null)
            const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()))
          else ...[
            Text(_w!['school'].toString(), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 16)),
            const SizedBox(height: 12),
            TextField(controller: _name, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Administrator name', hintText: 'School Administrator')),
            const SizedBox(height: 10),
            TextField(controller: _user, onChanged: (_) => setState(() {}), autocorrect: false, decoration: const InputDecoration(labelText: 'Username')),
            const SizedBox(height: 10),
            TextField(controller: _pass, onChanged: (_) => setState(() {}), autocorrect: false, decoration: const InputDecoration(labelText: 'Default password')),
            const SizedBox(height: 10),
            TextField(controller: _phone, onChanged: (_) => setState(() {}), keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'WhatsApp phone number')),
            SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Include free-trial notice'), value: _trial, onChanged: (v) => setState(() => _trial = v)),
            const SectionTitle('Preview'),
            AppCard(child: Padding(padding: const EdgeInsets.all(14), child: SelectableText(_build(), style: const TextStyle(fontSize: 13, height: 1.4)))),
            const SizedBox(height: 14),
            GradButton(label: 'Copy message', icon: Icons.copy, onPressed: () => copyText(context, _build(), 'Welcome message copied')),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              icon: const Icon(Icons.chat, size: 20, color: Color(0xFF1E9E6A)),
              label: const Text('Send on WhatsApp'),
              onPressed: () {
                final n = _waNumber(_phone.text);
                if (n.isEmpty) {
                  showMessage(context, 'Phone number needed', 'Enter the school admin\'s phone number first.');
                  return;
                }
                openLink(context, 'https://wa.me/$n?text=${Uri.encodeComponent(_build())}', external: true);
              },
            ),
            const SizedBox(height: 8),
            Text('The wording comes from the website template, so changes there apply here too.', style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }
}
