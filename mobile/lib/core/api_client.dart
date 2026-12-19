import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth/auth_controller.dart';
import 'auth/token_store.dart';
import 'config.dart';

/// Builds a Dio with the app's base URL and timeouts. In debug builds it
/// trusts the self-signed certificate of the local `npm run dev:https` server,
/// and only for the emulator's host alias. Release builds never skip checks.
Dio buildDio({HttpClientAdapter? adapter}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Accept': 'application/json'},
    ),
  );
  if (adapter != null) {
    dio.httpClientAdapter = adapter;
  } else if (kDebugMode) {
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient();
        client.badCertificateCallback = (cert, host, port) =>
            host == AppConfig.localEmulatorHost;
        return client;
      },
    );
  }
  return dio;
}

/// The app's HTTP client: adds `Authorization: Bearer …` and renews the
/// access token once when the server answers 401.
/// Tests replace the network with a fake adapter here.
final httpAdapterProvider = Provider<HttpClientAdapter?>((ref) => null);

final dioProvider = Provider<Dio>((ref) {
  final adapter = ref.watch(httpAdapterProvider);
  final dio = buildDio(adapter: adapter);
  dio.interceptors.add(
    AuthInterceptor(
      store: ref.watch(tokenStoreProvider),
      dio: dio,
      refreshDio: buildDio(adapter: adapter),
      onExpired: () => ref.read(authProvider.notifier).sessionExpired(),
    ),
  );
  return dio;
});

/// Requests are queued while a refresh runs, so the single-use refresh token
/// is spent only once even when several requests get 401 together.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this.store,
    required this.dio,
    required this.refreshDio,
    required this.onExpired,
  });

  final TokenStore store;
  final Dio dio;
  final Dio refreshDio;
  final void Function() onExpired;

  static const _retried = 'auth_retried';
  static const _noRefreshPaths = [
    '/api/auth/login',
    '/api/auth/refresh',
    '/api/auth/register',
    '/api/auth/reset-password',
  ];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final t = store.current;
    if (t != null && !options.headers.containsKey('Authorization')) {
      options.headers['Authorization'] = 'Bearer ${t.access}';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final req = err.requestOptions;
    final unauthorized = err.response?.statusCode == 401;
    if (!unauthorized ||
        req.extra[_retried] == true ||
        _noRefreshPaths.any(req.path.startsWith) ||
        store.current == null) {
      return handler.next(err);
    }

    // Another queued request may have refreshed already: then just retry.
    final sentWith = req.headers['Authorization'];
    var tokens = store.current!;
    if (sentWith == 'Bearer ${tokens.access}') {
      final Tokens? renewed;
      try {
        renewed = await _refresh(tokens.refresh);
      } on DioException {
        return handler.next(err); // offline: keep the session, show the error
      }
      if (renewed == null) {
        await store.clear();
        onExpired();
        return handler.next(err);
      }
      tokens = renewed;
    }

    try {
      final retry = req.copyWith(
        headers: {...req.headers, 'Authorization': 'Bearer ${tokens.access}'},
        extra: {...req.extra, _retried: true},
      );
      handler.resolve(await dio.fetch(retry));
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  /// New tokens, or null when the server refused the refresh token (signed
  /// out). Throws [DioException] when the server could not be reached.
  Future<Tokens?> _refresh(String refreshToken) async {
    try {
      final res = await refreshDio.post<Map<String, dynamic>>(
        '/api/auth/refresh',
        data: {'refresh_token': refreshToken},
      );
      final t = Tokens.fromSession(res.data ?? const {});
      if (t != null) await store.save(t);
      return t;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) return null;
      rethrow;
    }
  }
}

/// Phase 1 connectivity check: GET /api/auth/providers is public and cheap.
final serverStatusProvider = FutureProvider.autoDispose<bool>((ref) async {
  final dio = ref.watch(dioProvider);
  try {
    final res = await dio.get<Map<String, dynamic>>('/api/auth/providers');
    return res.statusCode == 200;
  } on DioException {
    return false;
  }
});

/// Options for a request about one linked clinic (an owner sees all of them
/// at once; the server needs to know which one a write is for).
Options clinicOptions(int clinicId) =>
    Options(headers: {'X-Clinic-Id': '$clinicId'});
