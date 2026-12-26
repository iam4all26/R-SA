import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../core/anim.dart';
import '../core/theme.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'brand.dart';
import 'browser_screen.dart';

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
        child: Text(text, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500)),
      );
}

/// A glossy "3D" rounded tile holding a white icon: gradient body, top-left shine and a soft coloured shadow.
class Tile3D extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const Tile3D(this.icon, {super.key, required this.color, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final hsl = HSLColor.fromColor(color);
    final top = hsl.withLightness((hsl.lightness + 0.16).clamp(0.0, 0.85)).withSaturation((hsl.saturation + 0.05).clamp(0.0, 1.0)).toColor();
    final bottom = hsl.withLightness((hsl.lightness - 0.07).clamp(0.12, 1.0)).toColor();
    final r = size * 0.3;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [top, bottom]),
        borderRadius: BorderRadius.circular(r),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.38), blurRadius: size * 0.32, offset: Offset(0, size * 0.13))],
        border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 1),
      ),
      child: Stack(alignment: Alignment.center, children: [
        Positioned(
          top: size * 0.06,
          left: size * 0.1,
          right: size * 0.1,
          height: size * 0.34,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(r * 0.9), bottom: Radius.circular(size)),
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.white.withValues(alpha: 0.34), Colors.white.withValues(alpha: 0.0)]),
            ),
          ),
        ),
        Icon(icon, color: Colors.white, size: size * 0.52, shadows: [Shadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 4, offset: const Offset(0, 2))]),
      ]),
    );
  }
}

/// Icon chip used across the app. Now the same glossy tile as the home screen.
class AccentIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const AccentIcon(this.icon, {super.key, required this.color, this.size = 44});

  @override
  Widget build(BuildContext context) => Tile3D(icon, color: color, size: size);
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
    return AppCard(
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
                FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: CountUpText(value, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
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
        child: Text(text, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: color)),
      );
}

/// Bold page title and subtitle, with an optional purple icon on the right.
class PageHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData? icon;
  final Widget? trailing;
  /// False when the screen's top bar already shows the title.
  final bool showTitle;
  const PageHeader({super.key, required this.title, required this.subtitle, this.icon, this.trailing, this.showTitle = true});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (showTitle) ...[
            Text(title, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
          ],
          Text(subtitle, style: TextStyle(color: cs.onSurface.withValues(alpha: showTitle ? 0.8 : 0.7), fontSize: showTitle ? 13 : 14)),
        ]),
      ),
      if (trailing != null) trailing! else if (icon != null) Icon(icon, color: cs.primary, size: 30),
    ]);
  }
}

/// Top bar. Inside a page it is just a back arrow (the page title is already on the page).
/// On the home tabs [showBrand] adds the logo and Super Admin pill; [bell] is the notifications button.
AppBar brandBar(BuildContext context, {required bool back, Widget? bell, bool showBrand = false, String? title}) {
  // Pages opened from a tab get the purple header: back arrow, then the page title (or the Recordly mark when there is no title).
  if (back) {
    return AppBar(
      automaticallyImplyLeading: false,
      leadingWidth: 52,
      foregroundColor: Colors.white,
      backgroundColor: const Color(0xFF3A1C9A),
      systemOverlayStyle: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      flexibleSpace: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2A0E78), Color(0xFF4A25B8), Color(0xFF6A3FE0)])),
      ),
      leading: IconButton(icon: const Icon(Icons.arrow_back, color: Colors.white), onPressed: () => Navigator.of(context).maybePop()),
      titleSpacing: 0,
      title: title == null
          ? const Row(children: [
              LogoMark(height: 24, ink: Colors.white, gap: Color(0xFF3A1C9A)),
              SizedBox(width: 6),
              Text('Recordly', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.3)),
            ])
          : Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w600)),
      actions: [if (bell != null) bell, const SizedBox(width: 6)],
    );
  }
  return AppBar(
    automaticallyImplyLeading: false,
    leadingWidth: 0,
    leading: const SizedBox.shrink(),
    titleSpacing: 16,
    title: showBrand
        ? const Row(children: [
            LogoMark(height: 30),
            SizedBox(width: 10),
            Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: SaPill())),
          ])
        : (title == null ? null : Text(title, maxLines: 1, overflow: TextOverflow.ellipsis)),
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
        Center(child: Text('This page is coming soon', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500))),
        const SizedBox(height: 10),
        const Center(child: StatusChip('Coming soon', Color(0xFFE8890C))),
      ],
    );
    if (tab) return body;
    return Scaffold(appBar: brandBar(context, back: true), body: body);
  }
}

/// Opens a link inside the app, in a real in-app browser page. Pass [external] only for links that must leave the app
/// (WhatsApp, file downloads). Non-web links (tel:, mailto:) always go to the phone.
Future<void> openLink(BuildContext context, String url, {bool external = false}) async {
  final uri = Uri.tryParse(url);
  if (uri == null) return;
  final web = uri.scheme == 'http' || uri.scheme == 'https';
  if (!external && web) {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => InAppBrowserScreen(url: url)));
    return;
  }
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) {}
  await Clipboard.setData(ClipboardData(text: url));
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open the link. It was copied instead.')));
  }
}

Future<void> copyText(BuildContext context, String text, String message) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

/// Bottom-sheet list of choices. Returns the chosen key, or null when dismissed.
Future<T?> pickOne<T>(BuildContext context, String title, Map<T, String> options, T? selected, {Widget Function(T)? leadingFor}) {
  return showModalBottomSheet<T>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.7),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 8), child: Text(title, style: Theme.of(c).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w500))),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final e in options.entries)
                ListTile(
                  leading: leadingFor == null ? null : leadingFor(e.key),
                  title: Text(e.value, style: e.key == selected ? TextStyle(fontWeight: FontWeight.w500, color: Theme.of(c).colorScheme.primary) : null),
                  selected: e.key == selected,
                  selectedTileColor: Theme.of(c).colorScheme.primary.withValues(alpha: 0.08),
                  onTap: () => Navigator.pop(c, e.key),
                ),
            ]),
          ),
        ]),
      ),
    ),
  );
}

/// A form field that opens a bottom-sheet list (used instead of plain dropdowns).
class PickField<T> extends StatelessWidget {
  final String label;
  final T? value;
  final Map<T, String> options;
  final void Function(T) onChanged;
  final String? leadingImage;
  final Widget Function(T)? leadingFor;
  const PickField({super.key, required this.label, required this.value, required this.options, required this.onChanged, this.leadingImage, this.leadingFor});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () async {
        final v = await pickOne<T>(context, label, options, value, leadingFor: leadingFor);
        if (v != null) onChanged(v);
      },
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.keyboard_arrow_down), prefixIcon: (leadingFor != null && value != null) ? Padding(padding: const EdgeInsets.all(10), child: leadingFor!(value as T)) : (leadingImage == null ? null : Padding(padding: const EdgeInsets.all(10), child: Image.asset(leadingImage!, width: 24, height: 24, fit: BoxFit.contain))), prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 24)),
        child: Text(options[value] ?? '-', maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

/// A school's logo, or a building icon when it has none or it cannot load.
class SchoolAvatar extends StatelessWidget {
  final String logo;
  final double size;
  const SchoolAvatar(this.logo, {super.key, this.size = 46});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fallback = AccentIcon(Icons.apartment, color: cs.primary, size: size);
    if (logo.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.3),
      child: Container(
        width: size,
        height: size,
        color: Colors.white,
        // Cached on the phone by file name: downloaded once, reused until the school uploads a new logo file.
        child: CachedNetworkImage(
          imageUrl: 'https://recordly.ng/assets/img/${Uri.encodeComponent(logo)}',
          cacheKey: 'school-logo-$logo',
          fit: BoxFit.contain,
          fadeInDuration: const Duration(milliseconds: 150),
          placeholder: (_, __) => fallback,
          errorWidget: (_, __, ___) => fallback,
        ),
      ),
    );
  }
}


/// Android / iOS badge used wherever a platform is shown.
Widget platformIcon(String key, {double size = 24}) {
  final ios = key == 'ios';
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: ios ? const Color(0xFF1D1D1F) : const Color(0xFF3DDC84), borderRadius: BorderRadius.circular(size * 0.3)),
    child: Icon(ios ? Icons.apple : Icons.android, size: size * 0.7, color: ios ? Colors.white : const Color(0xFF0B3D20)),
  );
}

/// Play Store, App Store or custom-link picture.
Widget storeIcon(String key, {double size = 24}) {
  if (key == 'play_store') return Image.asset('assets/images/playstore_3d.png', width: size, height: size, fit: BoxFit.contain);
  if (key == 'app_store') return Image.asset('assets/images/appstore_3d.png', width: size, height: size, fit: BoxFit.contain);
  return Tile3D(Icons.link_rounded, color: kSaPurple, size: size);
}

/// Password box with a show/hide eye and a "123 / ABC" key to switch between the number pad and the full keyboard
/// (temporary passwords are letters and numbers; older passwords may be numbers only).
class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? action;
  const PasswordField({super.key, required this.controller, required this.hint, this.icon = Icons.lock_outline, this.onSubmitted, this.action});

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hide = true;
  bool _numeric = false;
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _switchKeys() {
    setState(() => _numeric = !_numeric);
    // reopen the keyboard so the phone shows the new layout straight away
    _focus.unfocus();
    Future<void>.delayed(const Duration(milliseconds: 60), () {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: widget.controller,
        focusNode: _focus,
        obscureText: _hide,
        autocorrect: false,
        enableSuggestions: false,
        textInputAction: widget.action,
        keyboardType: _numeric ? TextInputType.number : TextInputType.visiblePassword,
        onSubmitted: widget.onSubmitted,
        decoration: InputDecoration(
          hintText: widget.hint,
          prefixIcon: Icon(widget.icon),
          suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(40, 36), padding: const EdgeInsets.symmetric(horizontal: 6)),
              onPressed: _switchKeys,
              child: Text(_numeric ? 'ABC' : '123', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ),
            IconButton(icon: Icon(_hide ? Icons.visibility_off_outlined : Icons.visibility_outlined), onPressed: () => setState(() => _hide = !_hide)),
          ]),
        ),
      );
}
