import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'session.dart';

/// Platform overview. The number is how many months of growth to load (6 or 12).
final overviewProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, int>((ref, months) async {
  final d = await ref.read(sessionProvider.notifier).call('GET', 'overview', query: {'months': months});
  return Map<String, dynamic>.from(d as Map);
});

/// Revenue summary and the first page of payments for a period: all, month, year, today.
final revenueProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, String>((ref, period) async {
  final d = await ref.read(sessionProvider.notifier).call('GET', 'revenue', query: {'period': period, 'limit': 5});
  return Map<String, dynamic>.from(d as Map);
});

/// Waiting school signups and renewals.
final pendingProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final d = await ref.read(sessionProvider.notifier).call('GET', 'pending');
  return Map<String, dynamic>.from(d as Map);
});

/// One school: details, payment history and the plan list.
final schoolDetailProvider = FutureProvider.autoDispose.family<Map<String, dynamic>, int>((ref, id) async {
  final d = await ref.read(sessionProvider.notifier).call('GET', 'schools/detail', query: {'id': id});
  return Map<String, dynamic>.from(d as Map);
});

/// Bumped whenever a school changes, so the list reloads.
final schoolsVersionProvider = StateProvider<int>((ref) => 0);

/// Subscription plans with how many schools use each.
final plansProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'plans') as Map);
  return (d['plans'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
});

/// Latest trial codes.
final trialCodesProvider = FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final d = Map<String, dynamic>.from(await ref.read(sessionProvider.notifier).call('GET', 'trial_codes') as Map);
  return (d['codes'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
});

/// SMS Reseller Store: wallet, totals, pricing tiers, purchase queue and school balances.
final smsStoreProvider = FutureProvider.autoDispose<Map<String, dynamic>>((ref) async {
  final d = await ref.read(sessionProvider.notifier).call('GET', 'sms/store');
  return Map<String, dynamic>.from(d as Map);
});
