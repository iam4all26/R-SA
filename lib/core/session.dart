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
  const Session(this.phase, [this.name = '']);
}

/// Holds the sign-in token and every call to the API. A 401 signs the user out.
class SessionController extends Notifier<Session> {
  static const _kToken = 'sa_token_v1';
  static const _kName = 'sa_name_v1';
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
    state = _token == null ? const Session(Phase.signedOut) : Session(Phase.ready, name);
  }

  Future<void> login(String loginId, String password) async {
    final d = Map<String, dynamic>.from(await _api.request('POST', 'auth/login',
        body: {'login_id': loginId, 'password': password, 'device': 'Super Admin app'}) as Map);
    _token = d['token'] as String;
    final name = ((d['admin'] as Map)['name'] ?? '').toString();
    await _secure.write(key: _kToken, value: _token);
    await ref.read(prefsProvider).setString(_kName, name);
    state = Session(Phase.ready, name);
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
