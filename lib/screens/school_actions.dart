import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import 'widgets.dart';

Future<void> showMessage(BuildContext context, String title, String text) {
  return showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(title: Text(title), content: Text(text), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('OK'))]),
  );
}

Future<bool> confirm(BuildContext context, String title, String text, String action, {Color? color}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(110, 44), backgroundColor: color),
          onPressed: () => Navigator.pop(c, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Suspend an active school or activate a suspended/expired one (same toggle as the website).
Future<void> toggleSchoolStatus(BuildContext context, WidgetRef ref, Map<String, dynamic> school) async {
  final active = school['status'] == 'active';
  final name = school['name'].toString();
  final ok = await confirm(
    context,
    active ? 'Suspend School' : 'Activate School',
    active ? 'Suspend $name? Nobody at the school will be able to sign in until it is activated again.' : 'Activate $name and let them sign in again?',
    active ? 'Suspend' : 'Activate',
    color: active ? const Color(0xFFE5484D) : const Color(0xFF1E9E6A),
  );
  if (!ok || !context.mounted) return;
  try {
    final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'schools/status', body: {'id': school['id']}) as Map);
    ref.read(schoolsVersionProvider.notifier).state++;
    ref.invalidate(schoolDetailProvider);
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(d['message'].toString())));
  } on ApiException catch (e) {
    if (context.mounted) await showMessage(context, 'Not done', e.message);
  }
}

/// One-time sign-in link into the school's admin account.
Future<void> loginAsAdmin(BuildContext context, WidgetRef ref, Map<String, dynamic> school) async {
  final name = school['name'].toString();
  final ok = await confirm(context, 'Generate Support Login Link', 'Generate a one-time login link for $name. The link works once and must be opened within 10 minutes; the support session then lasts 30 minutes. Your name is recorded in the access log.', 'Generate');
  if (!ok || !context.mounted) return;
  final nav = Navigator.of(context, rootNavigator: true);
  // a short "working" animation while the link is made (never shorter than about a second, so it can be seen)
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => PopScope(
      canPop: false,
      child: Dialog(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            PulseIcon(icon: Icons.vpn_key_outlined, color: Theme.of(c).colorScheme.primary),
            const SizedBox(height: 10),
            const Text('Creating a secure link...', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
            const SizedBox(height: 4),
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: Theme.of(c).colorScheme.onSurfaceVariant)),
          ]),
        ),
      ),
    ),
  );
  try {
    final results = await Future.wait<dynamic>([
      ref.read(sessionProvider.notifier).call('POST', 'schools/support_link', body: {'id': school['id']}),
      Future<void>.delayed(const Duration(milliseconds: 1100)),
    ]);
    nav.pop();
    if (!context.mounted) return;
    final d = Map<String, dynamic>.from(results[0] as Map);
    final url = d['url'].toString();
    final minutes = int.tryParse('${d['minutes']}') ?? 10;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: PopIn(child: AccentIcon(Icons.vpn_key, color: Theme.of(c).colorScheme.primary, size: 64))),
          const SizedBox(height: 14),
          const Center(child: Text('Support link ready', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500))),
          const SizedBox(height: 6),
          Text('Open it within $minutes minutes. It works once, and the support session then lasts 30 minutes.', textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
          const SizedBox(height: 12),
          // the bar slowly empties as the link's time runs out
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 1, end: 0),
            duration: Duration(minutes: minutes),
            builder: (_, v, __) => ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: v, minHeight: 6)),
          ),
          const SizedBox(height: 12),
          SelectableText(url, style: const TextStyle(fontSize: 12)),
        ]),
        actions: [
          TextButton(onPressed: () => copyText(c, url, 'Support link copied'), child: const Text('Copy')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
            onPressed: () {
              Navigator.pop(c);
              openLink(context, url);
            },
            child: const Text('Open'),
          ),
        ],
      ),
    );
  } on ApiException catch (e) {
    nav.pop();
    if (context.mounted) await showMessage(context, 'Not done', e.message);
  } catch (_) {
    nav.pop();
    if (context.mounted) await showMessage(context, 'Not done', 'Something went wrong. Please try again.');
  }
}
