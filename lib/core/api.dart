import 'dart:convert';
import 'package:dio/dio.dart';

/// The Super Admin API lives in the super_admin folder of the main site.
const String kApiBase = 'https://recordly.ng/super_admin/api/v1/';

class ApiException implements Exception {
  final int status;
  final String code;
  final String message;
  ApiException(this.status, this.code, this.message);

  bool get isUnauthenticated => status == 401 && code == 'unauthenticated';

  @override
  String toString() => message;
}

class ApiClient {
  final Dio _dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 20),
    receiveTimeout: const Duration(seconds: 30),
    sendTimeout: const Duration(seconds: 60),
    validateStatus: (_) => true,
  ));

  /// Sends a request and returns the `data` part of `{ok:true,data}`.
  /// Throws [ApiException] for `{ok:false,error}`, bad replies and no connection.
  Future<dynamic> request(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? body,
    FormData? form,
    String? token,
    Duration? timeout,
  }) async {
    try {
      final res = await _dio.request<String>(
        kApiBase + path,
        queryParameters: query,
        data: form ?? (body == null ? null : jsonEncode(body)),
        options: Options(
          method: method,
          responseType: ResponseType.plain,
          receiveTimeout: timeout,
          sendTimeout: timeout,
          headers: {
            'Accept': 'application/json',
            if (body != null && form == null) 'Content-Type': 'application/json',
            if (token != null) 'Authorization': 'Bearer $token',
          },
        ),
      );
      final status = res.statusCode ?? 0;
      Map<String, dynamic>? json;
      try {
        final d = jsonDecode(res.data ?? '');
        if (d is Map<String, dynamic>) json = d;
      } catch (_) {}
      if (json == null) {
        throw ApiException(status, 'bad_response', 'The server sent an unexpected reply. Please try again.');
      }
      if (json['ok'] == true) return json['data'];
      final err = (json['error'] is Map) ? json['error'] as Map : const {};
      throw ApiException(
        status,
        (err['code'] ?? 'error').toString(),
        (err['message'] ?? 'Something went wrong. Please try again.').toString(),
      );
    } on DioException {
      throw ApiException(0, 'network', 'Could not reach the server. Check your internet connection and try again.');
    }
  }
}
