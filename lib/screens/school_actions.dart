import 'package:flutter/material.dart';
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
  final ok = await confirm(context, 'Generate Support Login Link', 'Generate a one-time login link for $name. It works once and expires in 10 minutes. Your name is recorded in the access log.', 'Generate');
  if (!ok || !context.mounted) return;
  try {
    final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('POST', 'schools/support_link', body: {'id': school['id']}) as Map);
    if (!context.mounted) return;
    final url = d['url'].toString();
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Support link ready'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Valid for ${d['minutes']} minutes, single use.'),
          const SizedBox(height: 10),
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
    if (context.mounted) await showMessage(context, 'Not done', e.message);
  }
}
