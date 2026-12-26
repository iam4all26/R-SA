import 'package:dio/dio.dart' show FormData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api.dart';

final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('prefs'));

enum Phase { loading, signedOut, ready }

class Session {
  final Phase phase;
  final String name;
  final String role; // 'owner' or a staff role such as 'support'
  final bool mustChange; // staff must set a new password before anything else
  const Session(this.phase, [this.name = '', this.role = 'owner', this.mustChange = false]);
  bool get isOwner => role == 'owner';
}

/// Holds the sign-in token and every call to the API. A 401 signs the user out.
class SessionController extends Notifier<Session> {
  static const _kToken = 'sa_token_v1';
  static const _kName = 'sa_name_v1';
  static const _kRole = 'sa_role_v1';
  final _secure = const FlutterSecureStorage();
  final _api = ApiClient();
  String? _token;

  @override
  Session build() {
    _restore();
    return const Session(Phase.loading);
  }

  Future<void> _restore() async {
    try {
      _token = await _secure.read(key: _kToken);
    } catch (_) {
      _token = null;
    }
    final name = ref.read(prefsProvider).getString(_kName) ?? '';
    final role = ref.read(prefsProvider).getString(_kRole) ?? 'owner';
    state = _token == null ? const Session(Phase.signedOut) : Session(Phase.ready, name, role);
    if (_token != null) refreshMe();
  }

  /// Asks the server who this is now (role and forced password change). Failures keep what is stored.
  Future<void> refreshMe() async {
    try {
      final d = Map<String, dynamic>.from(await call('GET', 'me') as Map);
      final role = (d['role'] ?? 'owner').toString();
      final name = ((d['admin'] as Map)['name'] ?? state.name).toString();
      await ref.read(prefsProvider).setString(_kRole, role);
      await ref.read(prefsProvider).setString(_kName, name);
      state = Session(Phase.ready, name, role, d['must_change_password'] == true);
    } catch (_) {}
  }

  /// Staff changed their password: the forced-change screen can close.
  void passwordChanged() => state = Session(state.phase, state.name, state.role, false);

  Future<void> login(String loginId, String password) async {
    final d = Map<String, dynamic>.from(await _api.request('POST', 'auth/login',
        body: {'login_id': loginId, 'password': password, 'device': 'Super Admin app'}) as Map);
    _token = d['token'] as String;
    final name = ((d['admin'] as Map)['name'] ?? '').toString();
    await _secure.write(key: _kToken, value: _token);
    final role = (d['role'] ?? 'owner').toString();
    await ref.read(prefsProvider).setString(_kName, name);
    await ref.read(prefsProvider).setString(_kRole, role);
    state = Session(Phase.ready, name, role, d['must_change_password'] == true);
  }

  Future<void> logout() async {
    final t = _token;
    if (t != null) {
      try {
        await _api.request('POST', 'auth/logout', token: t, body: const {});
      } catch (_) {}
    }
    await _clear();
  }

  Future<void> _clear() async {
    _token = null;
    try {
      await _secure.delete(key: _kToken);
    } catch (_) {}
    state = const Session(Phase.signedOut);
  }

  /// Signed-in call. Returns the `data` part.
  Future<dynamic> call(String method, String path, {Map<String, dynamic>? query, Map<String, dynamic>? body, FormData? form, Duration? timeout}) async {
    try {
      return await _api.request(method, path, query: query, body: body, form: form, token: _token, timeout: timeout);
    } on ApiException catch (e) {
      if (e.isUnauthenticated) await _clear();
      rethrow;
    }
  }
}

final sessionProvider = NotifierProvider<SessionController, Session>(SessionController.new);

/// True when the signed-in user is the owner (a full Super Admin).
final isOwnerProvider = Provider<bool>((ref) => ref.watch(sessionProvider.select((s) => s.role)) == 'owner');
