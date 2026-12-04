import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'ai_screen.dart';
import 'backups_screen.dart';
import 'brand.dart';
import 'migration_screen.dart';
import 'referrals_screen.dart';
import 'school_actions.dart';
import 'smtp_screen.dart';
import 'sms_gateway_screen.dart';
import 'widgets.dart';

/// Saves a settings form. Returns true when saved.
Future<bool> saveSettings(BuildContext context, WidgetRef ref, Map<String, dynamic> body, {bool refresh = true}) async {
  try {
    final d = await ref.read(sessionProvider.notifier).call('POST', 'settings/save', body: body);
    if (refresh) ref.invalidate(settingsProvider);
    if (context.mounted && d is Map && d['message'] != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
    return true;
  } on ApiException catch (e) {
    if (context.mounted) await showMessage(context, 'Not saved', e.message);
    return false;
  }
}

class GlobalSettingsScreen extends ConsumerWidget {
  const GlobalSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final data = ref.watch(settingsProvider);
    Widget row(IconData icon, String title, String sub, VoidCallback onTap, {Widget? trailing}) => Padding(
          padding: EdgeInsets.zero,
          child: AppCard(
            child: ListTile(
              onTap: onTap,
              leading: AccentIcon(icon, color: cs.primary),
              title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
              subtitle: Text(sub),
              trailing: trailing ?? const Icon(Icons.chevron_right),
            ),
          ),
        );
    void go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w)).then((_) => ref.invalidate(settingsProvider));
    return Scaffold(
      appBar: brandBar(context, back: true, title: 'Global Settings'),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(settingsProvider);
          try {
            await ref.read(settingsProvider.future);
          } catch (_) {}
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const PageHeader(showTitle: false, title: 'Global Settings', subtitle: 'Platform configuration and integrations', icon: Icons.settings_outlined),
            const SizedBox(height: 14),
            data.when(
              loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => ErrorBox(e is ApiException ? e.message : 'Could not load the settings.', onRetry: () => ref.invalidate(settingsProvider)),
              data: (s) => Column(children: [
                row(Icons.apartment, 'Platform Identity', 'Name: ${s['site_name']}', () => go(const _IdentityScreen())),
                row(Icons.how_to_reg_outlined, 'Registration Control', s['allow_registration'] == true ? 'New school signups are open' : 'New school signups are closed', () {},
                    trailing: Switch(
                      value: s['allow_registration'] == true,
                      onChanged: (v) async {
                        if (!await confirm(context, v ? 'Open registrations?' : 'Close registrations?', v ? 'The public signup page will accept new schools.' : 'The public signup page will stop accepting new schools.', v ? 'Open' : 'Close')) return;
                        if (context.mounted) await saveSettings(context, ref, {'allow_registration': v ? 1 : 0});
                      },
                    )),
                row(Icons.support_agent_outlined, 'Support & Contact', 'Email, phone and WhatsApp details', () => go(const _SupportScreen())),
                row(Icons.credit_card_outlined, 'Payment Configuration', 'Paystack keys', () => go(const _PaymentScreen())),
                row(Icons.tune, 'Other Settings', 'AI, email, SMS, referrals, backups and migration', () => go(const _OtherSettingsScreen())),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared shell for the small settings forms.
class _FormPage extends ConsumerStatefulWidget {
  final String title, subtitle;
  final IconData icon;
  final List<Widget> Function(void Function() touch) fields;
  final Future<bool> Function(WidgetRef ref) onSave;
  const _FormPage({required this.title, required this.subtitle, required this.icon, required this.fields, required this.onSave});

  @override
  ConsumerState<_FormPage> createState() => _FormPageState();
}

class _FormPageState extends ConsumerState<_FormPage> {
  bool _dirty = false, _busy = false;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_dirty || _busy,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await confirm(context, 'Discard changes?', 'Your changes have not been saved.', 'Discard') && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: brandBar(context, back: true, title: widget.title),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
          PageHeader(showTitle: false, title: widget.title, subtitle: widget.subtitle, icon: widget.icon),
          const SizedBox(height: 14),
          ...widget.fields(() => setState(() => _dirty = true)),
          const SizedBox(height: 18),
          GradButton(
            label: 'Save Settings',
            icon: Icons.save_outlined,
            busy: _busy,
            onPressed: () async {
              setState(() => _busy = true);
              final ok = await widget.onSave(ref);
              if (!mounted) return;
              setState(() {
                _busy = false;
                if (ok) _dirty = false;
              });
              if (ok && mounted) Navigator.pop(context);
            },
          ),
        ]),
      ),
    );
  }
}

class _Loaded extends ConsumerWidget {
  final Widget Function(Map<String, dynamic> s) builder;
  const _Loaded(this.builder);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(settingsProvider).when(
          loading: () => Scaffold(appBar: brandBar(context, back: true), body: const Center(child: CircularProgressIndicator())),
          error: (e, _) => Scaffold(appBar: brandBar(context, back: true), body: Padding(padding: const EdgeInsets.all(16), child: ErrorBox(e is ApiException ? e.message : 'Could not load the settings.', onRetry: () => ref.invalidate(settingsProvider)))),
          data: builder,
        );
  }
}

class _IdentityScreen extends StatelessWidget {
  const _IdentityScreen();

  @override
  Widget build(BuildContext context) => _Loaded((s) {
        final name = TextEditingController(text: s['site_name'].toString());
        return _FormPage(
          title: 'Platform Identity',
          subtitle: 'Name shown on the login page and emails',
          icon: Icons.apartment,
          fields: (touch) => [TextField(controller: name, onChanged: (_) => touch(), decoration: const InputDecoration(labelText: 'Platform name'))],
          onSave: (ref) => saveSettings(context, ref, {'site_name': name.text.trim()}, refresh: false),
        );
      });
}

class _SupportScreen extends StatelessWidget {
  const _SupportScreen();

  @override
  Widget build(BuildContext context) => _Loaded((s) {
        final email = TextEditingController(text: s['support_email'].toString());
        final wa = TextEditingController(text: s['whatsapp_number'].toString());
        return _FormPage(
          title: 'Support & Contact',
          subtitle: 'Shown to schools who need help',
          icon: Icons.support_agent_outlined,
          fields: (touch) => [
            TextField(controller: email, onChanged: (_) => touch(), keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Support email')),
            const SizedBox(height: 12),
            TextField(controller: wa, onChanged: (_) => touch(), keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'WhatsApp number', hintText: '234...', helperText: 'Digits only, with the country code')),
          ],
          onSave: (ref) => saveSettings(context, ref, {'support_email': email.text.trim(), 'whatsapp_number': wa.text.trim()}, refresh: false),
        );
      });
}

class _PaymentScreen extends StatefulWidget {
  const _PaymentScreen();

  @override
  State<_PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<_PaymentScreen> {
  bool _show = false;

  @override
  Widget build(BuildContext context) => _Loaded((s) {
        final pub = TextEditingController(text: s['paystack_public'].toString());
        final sec = TextEditingController();
        return _FormPage(
          title: 'Payment Configuration',
          subtitle: 'Paystack keys used for school payments',
          icon: Icons.credit_card_outlined,
          fields: (touch) => [
            TextField(controller: pub, onChanged: (_) => touch(), decoration: const InputDecoration(labelText: 'Public key', hintText: 'pk_live_...')),
            const SizedBox(height: 12),
            StatefulBuilder(
              builder: (c, set) => TextField(
                controller: sec,
                onChanged: (_) => touch(),
                obscureText: !_show,
                decoration: InputDecoration(
                  labelText: 'Secret key',
                  hintText: s['secret_set'] == true ? '${s['secret_hint']}  (leave blank to keep)' : 'sk_live_...',
                  suffixIcon: IconButton(icon: Icon(_show ? Icons.visibility_off : Icons.visibility), onPressed: () => set(() => _show = !_show)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text('Wrong keys stop school payments from verifying. Double-check them before saving.', style: TextStyle(fontSize: 12)),
          ],
          onSave: (ref) => saveSettings(context, ref, {'paystack_public': pub.text.trim(), 'paystack_secret': sec.text.trim()}, refresh: false),
        );
      });
}

class _OtherSettingsScreen extends StatelessWidget {
  const _OtherSettingsScreen();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    Widget row(IconData i, String t, String sub, Widget page) => Padding(
          padding: EdgeInsets.zero,
          child: AppCard(child: ListTile(onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => page)), leading: AccentIcon(i, color: cs.primary), title: Text(t, style: const TextStyle(fontWeight: FontWeight.w500)), subtitle: Text(sub), trailing: const Icon(Icons.chevron_right))),
        );
    return Scaffold(
      appBar: brandBar(context, back: true, title: 'Other Settings'),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        const PageHeader(showTitle: false, title: 'Other Settings', subtitle: 'General platform configurations', icon: Icons.tune),
        const SizedBox(height: 14),
        row(Icons.auto_awesome_outlined, 'AI Configuration', 'Provider, model and prompt', const AiScreen()),
        row(Icons.mail_outline, 'SMTP Configuration', 'Email server for notifications', const SmtpScreen()),
        row(Icons.chat_bubble_outline, 'SMS Gateway', 'API settings for sending SMS', const SmsGatewayScreen()),
        row(Icons.card_giftcard_outlined, 'Referral Management', 'Rewards, referrals and coupons', const ReferralsScreen()),
        row(Icons.cloud_download_outlined, 'System Backups', 'Create and download backups', const BackupsScreen()),
        row(Icons.storage_outlined, 'SQL Migration', 'Run SQL on every school', const MigrationScreen()),
      ]),
    );
  }
}
