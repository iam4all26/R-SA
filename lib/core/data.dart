import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'session.dart';

/// Platform overview. The number is how many months of growth to load (6 or 12).
final overviewProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, int>((ref, months) async {
  final d = await ref.read(sessionProvider.notifier).call('GET', 'overview', query: {'months': months});
  return Map<String, dynamic>.from(d as Map);
});
