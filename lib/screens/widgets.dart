import 'package:flutter/material.dart';
import '../core/theme.dart';
import 'brand.dart';

String naira(num v) {
  final s = v.toStringAsFixed(0);
  final whole = s.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '₦$whole';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "2026-12-02 09:14:00" -> "Dec 2, 2026"
String fmtDate(String iso) {
  final d = DateTime.tryParse(iso.replaceFirst(' ', 'T'));
  return d == null ? '-' : '${_months[d.month - 1]} ${d.day}, ${d.year}';
}

/// "2026-12-02 09:14:00" -> "09:14 AM"
String fmtTime(String iso) {
  final d = DateTime.tryParse(iso.replaceFirst(' ', 'T'));
  if (d == null) return '';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${h.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

String ageLabel(int minutes) {
  if (minutes < 60) return '${minutes}m ago';
  if (minutes < 48 * 60) return '${(minutes / 60).round()}h ago';
  return '${(minutes / 1440).floor()} days ago';
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      );
}

/// A rounded square holding an icon, tinted with [color].
class AccentIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const AccentIcon(this.icon, {super.key, required this.color, this.size = 44});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(size * 0.3)),
        child: Icon(icon, color: color, size: size * 0.5),
      );
}

class ErrorBox extends StatelessWidget {
  final String message;
  final VoidCallback? onRetry;
  const ErrorBox(this.message, {super.key, this.onRetry});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: cs.errorContainer, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(Icons.error_outline, color: cs.onErrorContainer),
        const SizedBox(width: 10),
        Expanded(child: Text(message, style: TextStyle(color: cs.onErrorContainer))),
        if (onRetry != null) TextButton(onPressed: onRetry, child: const Text('Retry')),
      ]),
    );
  }
}

class StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final VoidCallback? onTap;
  const StatCard({super.key, required this.icon, required this.label, required this.value, required this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            AccentIcon(icon, color: color, size: 40),
            const SizedBox(width: 10),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                const SizedBox(height: 2),
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  final String text;
  final Color color;
  const StatusChip(this.text, this.color, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: color)),
      );
}

/// Bold page title and subtitle, with an optional purple icon on the right.
class PageHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData? icon;
  final Widget? trailing;
  const PageHeader({super.key, required this.title, required this.subtitle, this.icon, this.trailing});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(subtitle, style: TextStyle(color: cs.onSurface.withValues(alpha: 0.8), fontSize: 13)),
        ]),
      ),
      if (trailing != null) trailing! else if (icon != null) Icon(icon, color: cs.primary, size: 30),
    ]);
  }
}

/// Top bar used on every screen: menu or back, logo, name, Super Admin pill and bell.
AppBar brandBar(BuildContext context, {required bool back, Widget? bell}) {
  return AppBar(
    automaticallyImplyLeading: false,
    leadingWidth: back ? 52 : 0,
    leading: back ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => Navigator.of(context).maybePop()) : const SizedBox.shrink(),
    titleSpacing: back ? 0 : 16,
    title: const Row(children: [
      LogoMark(height: 30),
      SizedBox(width: 10),
      Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: SaPill())),
    ]),
    actions: [if (bell != null) bell, const SizedBox(width: 6)],
  );
}

/// Shown for pages that are planned but not built yet.
class ComingSoonScreen extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool tab;
  const ComingSoonScreen({super.key, required this.title, required this.subtitle, required this.icon, this.tab = false});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final body = ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        PageHeader(title: title, subtitle: subtitle, icon: icon),
        const SizedBox(height: 60),
        Center(child: AccentIcon(icon, color: cs.primary, size: 76)),
        const SizedBox(height: 18),
        Center(child: Text('This page is coming soon', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        const SizedBox(height: 10),
        const Center(child: StatusChip('Coming soon', Color(0xFFE8890C))),
      ],
    );
    if (tab) return body;
    return Scaffold(appBar: brandBar(context, back: true), body: body);
  }
}
