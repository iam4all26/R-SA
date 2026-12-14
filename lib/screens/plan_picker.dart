import 'package:flutter/material.dart';
import '../core/theme.dart';
import 'widgets.dart';

double _pd(dynamic v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

const Color kCrown = Color(0xFFF2B01E);

String planPeriod(Map<String, dynamic> p) => p['duration'] == 'sessional' ? '/ Year' : '/ Term';

/// "Select Plan" bottom sheet: one row per plan with a crown, the price and a radio. Returns the chosen slug.
Future<String?> showPlanSheet(BuildContext context, List<Map<String, dynamic>> plans, String? selected) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
    builder: (c) {
      final cs = Theme.of(c).colorScheme;
      final dark = Theme.of(c).brightness == Brightness.dark;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(c).size.height * 0.8),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
            children: [
              const Padding(padding: EdgeInsets.fromLTRB(4, 0, 0, 12), child: Text('Select Plan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
              for (final p in plans)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.pop(c, p['slug'].toString()),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: selected == p['slug'] ? kSaPurple.withValues(alpha: dark ? 0.25 : 0.07) : null,
                        border: Border.all(color: selected == p['slug'] ? kSaPurple : (dark ? cs.outlineVariant : const Color(0xFFE2DCF7)), width: selected == p['slug'] ? 1.8 : 1),
                      ),
                      child: Row(children: [
                        Icon(selected == p['slug'] ? Icons.radio_button_checked : Icons.radio_button_off, color: selected == p['slug'] ? kSaPurple : cs.onSurfaceVariant, size: 22),
                        const SizedBox(width: 10),
                        const Icon(Icons.workspace_premium_rounded, color: kCrown, size: 26),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(p['name'].toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                            Text.rich(TextSpan(children: [
                              TextSpan(text: naira(_pd(p['price'])), style: const TextStyle(fontWeight: FontWeight.w700, color: kSaPurple)),
                              TextSpan(text: '  ${planPeriod(p)}', style: TextStyle(color: cs.onSurfaceVariant)),
                            ]), style: const TextStyle(fontSize: 13)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}

/// A form field that shows the chosen plan and opens the "Select Plan" sheet.
class PlanPickField extends StatelessWidget {
  final List<Map<String, dynamic>> plans;
  final String? value;
  final String label;
  final void Function(String slug) onChanged;
  const PlanPickField({super.key, required this.plans, required this.value, required this.onChanged, this.label = 'Plan'});

  @override
  Widget build(BuildContext context) {
    final match = plans.where((p) => p['slug'] == value);
    final p = match.isEmpty ? null : match.first;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: plans.isEmpty
          ? null
          : () async {
              final v = await showPlanSheet(context, plans, value);
              if (v != null) onChanged(v);
            },
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, prefixIcon: const Icon(Icons.workspace_premium_rounded, color: kCrown), suffixIcon: const Icon(Icons.keyboard_arrow_down)),
        child: Text(p == null ? 'Select a plan' : '${p['name']} - ${naira(_pd(p['price']))} ${planPeriod(p)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
      ),
    );
  }
}
