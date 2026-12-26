import 'package:flutter/material.dart';
import '../core/anim.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/data.dart';
import '../core/session.dart';
import '../core/theme.dart';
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

Widget _dialogIcon(IconData icon, {Color? a, Color? b}) => Container(
      width: 64,
      height: 64,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a ?? const Color(0xFF8A5CF6), b ?? const Color(0xFF4A25B8)]),
        boxShadow: [BoxShadow(color: (b ?? kSaPurple).withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Icon(icon, color: Colors.white, size: 30),
    );

/// One-time sign-in link into the school's admin account.
Future<void> loginAsAdmin(BuildContext context, WidgetRef ref, Map<String, dynamic> school) async {
  final name = school['name'].toString();
  // staff must say why; the reason is kept in the activity log with their name, the time and the school
  String? reason;
  if (!ref.read(isOwnerProvider)) {
    reason = await askReason(context, 'Why do you need to open $name as its admin?');
    if (reason == null || !context.mounted) return;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => Dialog(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Align(alignment: Alignment.centerRight, child: InkWell(customBorder: const CircleBorder(), onTap: () => Navigator.pop(c, false), child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close, size: 20)))),
          Center(child: _dialogIcon(Icons.vpn_key_rounded)),
          const SizedBox(height: 14),
          const Text('Generate Support Login Link', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text('Generate a one-time login link for $name. The link works once and must be opened within 10 minutes. Your name is recorded in the access log.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.4, color: Theme.of(c).colorScheme.onSurfaceVariant)),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46), foregroundColor: kSaPurple, side: const BorderSide(color: kSaPurple), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), onPressed: () => Navigator.pop(c, false), child: const Text('Cancel'))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(0, 46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), onPressed: () => Navigator.pop(c, true), child: const Text('Generate'))),
          ]),
        ]),
      ),
    ),
  );
  if (ok != true || !context.mounted) return;
  final nav = Navigator.of(context, rootNavigator: true);
  // a short "working" animation while the link is made (never shorter than about a second, so it can be seen)
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => PopScope(
      canPop: false,
      child: Dialog(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 26, 24, 26),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(
              width: 72,
              height: 72,
              child: Stack(alignment: Alignment.center, children: [
                const SizedBox(width: 72, height: 72, child: CircularProgressIndicator(strokeWidth: 5, color: kSaPurple2)),
                Icon(Icons.vpn_key_rounded, color: Theme.of(c).colorScheme.primary, size: 28),
              ]),
            ),
            const SizedBox(height: 16),
            const Text('Creating a secure link...', textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: Theme.of(c).colorScheme.onSurfaceVariant)),
          ]),
        ),
      ),
    ),
  );
  try {
    final results = await Future.wait<dynamic>([
      ref.read(sessionProvider.notifier).call('POST', 'schools/support_link', body: {'id': school['id'], if (reason != null) 'reason': reason}),
      Future<void>.delayed(const Duration(milliseconds: 1100)),
    ]);
    nav.pop();
    if (!context.mounted) return;
    final d = Map<String, dynamic>.from(results[0] as Map);
    final url = d['url'].toString();
    final minutes = int.tryParse('${d['minutes']}') ?? 10;
    await showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(alignment: Alignment.centerRight, child: InkWell(customBorder: const CircleBorder(), onTap: () => Navigator.pop(c), child: const Padding(padding: EdgeInsets.all(4), child: Icon(Icons.close, size: 20)))),
            Center(child: PopIn(child: _dialogIcon(Icons.check_rounded, a: const Color(0xFF3DDC84), b: const Color(0xFF1E9E6A)))),
            const SizedBox(height: 14),
            const Text('Support Link Ready', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text('Open it within $minutes minutes. It works once.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Theme.of(c).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 12),
            // the bar slowly empties as the link's time runs out
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 1, end: 0),
              duration: Duration(minutes: minutes),
              builder: (_, v, __) => ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: v, minHeight: 6)),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: Theme.of(c).colorScheme.outlineVariant)),
              child: Row(children: [
                Expanded(child: SelectableText(url, style: const TextStyle(fontSize: 11.5))),
                InkWell(customBorder: const CircleBorder(), onTap: () => copyText(c, url, 'Support link copied'), child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.copy_rounded, size: 18, color: kSaPurple))),
              ]),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: OutlinedButton(style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46), foregroundColor: kSaPurple, side: const BorderSide(color: kSaPurple), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), onPressed: () => copyText(c, url, 'Support link copied'), child: const Text('Copy'))),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                  onPressed: () {
                    Navigator.pop(c);
                    openLink(context, url);
                  },
                  child: const Text('Open'),
                ),
              ),
            ]),
          ]),
        ),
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


/// Asks for a short reason (at least 10 characters). Returns null if cancelled.
Future<String?> askReason(BuildContext context, String question) {
  final ctl = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setS) {
        final ok = ctl.text.trim().length >= 10;
        return AlertDialog(
          title: const Text('Reason required'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(question, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 10),
            TextField(controller: ctl, autofocus: true, maxLines: 3, maxLength: 300, onChanged: (_) => setS(() {}), decoration: const InputDecoration(hintText: 'For example: parent cannot see results, ticket 123')),
            const SizedBox(height: 4),
            Text('Your name, the time, this school and your reason are saved in the activity log.', style: TextStyle(fontSize: 11.5, color: Theme.of(c).colorScheme.onSurfaceVariant)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
            FilledButton(onPressed: ok ? () => Navigator.pop(c, ctl.text.trim()) : null, child: const Text('Continue')),
          ],
        );
      },
    ),
  );
}
