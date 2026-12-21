import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

typedef Handler = (int, Object?) Function(
  RequestOptions req,
  Map<String, dynamic> body,
);

/// A stand-in for the Pawbean API: answers by "METHOD /path" and records
/// every request, so tests never touch the network.
class FakeServer implements HttpClientAdapter {
  FakeServer(this.routes);

  final Map<String, Handler> routes;
  final List<RequestOptions> requests = [];

  List<String> get calls =>
      requests.map((r) => '${r.method} ${r.path}').toList();

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final key = '${options.method} ${options.path}';
    final handler = routes[key];
    final body = options.data is Map
        ? (options.data as Map).cast<String, dynamic>()
        : <String, dynamic>{};
    final (status, json) = handler == null
        ? (404, {'error': 'no route $key'})
        : handler(options, body);
    return ResponseBody.fromString(
      jsonEncode(json),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Map<String, dynamic> session({
  String access = 'A1',
  String refresh = 'R1',
  List<String> roles = const ['OWNER'],
}) => {
  'access_token': access,
  'refresh_token': refresh,
  'token_type': 'Bearer',
  'expires_in': 1800,
  'user': {
    'user_id': 7,
    'email': 'owner@example.com',
    'full_name': 'Somchai Jaidee',
    'roles': roles,
  },
};

Map<String, dynamic> me({
  bool privacyOk = true,
  List<Map<String, dynamic>> clinics = const [],
}) => {
  'user_id': 7,
  'email': 'owner@example.com',
  'full_name': 'Somchai Jaidee',
  'phone': '0812345678',
  'roles': ['OWNER'],
  'clinics': clinics,
  'privacy_ok': privacyOk,
  'ai_scan_consent': false,
};

/// Empty answers for the screens behind sign-in.
Map<String, Handler> emptyPortal() => {
  'GET /api/portal/appointments': (_, _) => (
    200,
    {
      'clinics': [],
      'items': [],
      'suggest': {'clinics': [], 'pets': []},
      'scan_available': false,
    },
  ),
  'GET /api/portal/pets': (_, _) =>
      (200, {'refs': [], 'groups': [], 'suggestions': []}),
  'GET /api/notifications': (_, _) => (200, {'unread': 0, 'items': []}),
  'GET /api/portal': (_, _) =>
      (200, {'clinics': [], 'owner': null, 'pets': [], 'invoices': []}),
  'GET /api/portal/external-vaccinations': (_, _) => (200, <Object>[]),
};
