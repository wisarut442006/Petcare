import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';

/// One push notification, as the app sees it.
class PushMessage {
  const PushMessage({
    required this.title,
    this.body,
    this.link,
    this.kind = '',
    this.pet,
    this.clinic,
  });
  final String title;
  final String? body;

  /// The web path the server attached (e.g. `/portal/appointments`).
  final String? link;

  /// What happened, e.g. `appointment_cancelled`, `vaccine_due`.
  final String kind;

  /// The pet and clinic it is about, when the server sent them.
  final String? pet;
  final String? clinic;
}

/// The phone's push service. Tests replace it with a fake.
abstract class PushMessaging {
  /// Starts the service; false when this build has no Firebase set-up
  /// (no google-services.json) — the app then runs without push.
  Future<bool> start();

  /// Whether the person allows notifications on this phone.
  Future<bool> permitted();

  /// Shows the system permission prompt (Android 13+, iOS). True = allowed.
  Future<bool> requestPermission();

  Future<String?> token();
  Stream<String> get tokenRefresh;

  /// Arrived while the app is open (the system does not show these).
  Stream<PushMessage> get foreground;

  /// The person tapped a notification while the app was in the background.
  Stream<PushMessage> get opened;

  /// The notification that launched the app from closed, if any.
  Future<PushMessage?> initial();
}

class FirebasePushMessaging implements PushMessaging {
  bool? _started;

  FirebaseMessaging get _fm => FirebaseMessaging.instance;

  static PushMessage _from(RemoteMessage m) {
    String? text(String key) {
      final v = m.data[key];
      return v is String && v.isNotEmpty ? v : null;
    }

    return PushMessage(
      title: m.notification?.title ?? '',
      body: m.notification?.body,
      link: text('link'),
      kind: text('kind') ?? '',
      pet: text('pet'),
      clinic: text('clinic'),
    );
  }

  @override
  Future<bool> start() async {
    if (_started != null) return _started!;
    try {
      await Firebase.initializeApp();
      _started = true;
    } catch (e) {
      debugPrint('push off: $e');
      _started = false;
    }
    return _started!;
  }

  static bool _allowed(NotificationSettings s) =>
      s.authorizationStatus == AuthorizationStatus.authorized ||
      s.authorizationStatus == AuthorizationStatus.provisional;

  @override
  Future<bool> permitted() async =>
      _allowed(await _fm.getNotificationSettings());

  @override
  Future<bool> requestPermission() async =>
      _allowed(await _fm.requestPermission());

  // The FCM registration token is what the server's HTTP v1 `message.token`
  // sends to. The newer FID registration (register()/onRegistered) needs an
  // opt-in that turns these off, so the token API is kept on purpose.
  @override
  // ignore: deprecated_member_use
  Future<String?> token() => _fm.getToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get tokenRefresh => _fm.onTokenRefresh;

  @override
  Stream<PushMessage> get foreground => FirebaseMessaging.onMessage.map(_from);

  @override
  Stream<PushMessage> get opened =>
      FirebaseMessaging.onMessageOpenedApp.map(_from);

  @override
  Future<PushMessage?> initial() async {
    final m = await _fm.getInitialMessage();
    return m == null ? null : _from(m);
  }
}

final pushMessagingProvider = Provider<PushMessaging>(
  (ref) => FirebasePushMessaging(),
);

/// Where a notification's web link opens in the app. Tabs are switched to
/// (`go`); other pages open above the current screen (`push`).
({String path, bool tab}) routeForLink(String? link) {
  final path = link == null ? '' : Uri.tryParse(link)?.path ?? '';
  if (path.startsWith('/portal/appointments') ||
      path.startsWith('/appointments')) {
    return (path: '/appointments', tab: true);
  }
  if (path.startsWith('/portal/pets')) return (path: '/pets', tab: true);
  if (path.startsWith('/portal/referrals') || path.startsWith('/referrals')) {
    return (path: '/referrals', tab: false);
  }
  if (path.startsWith('/portal/bills') || path.startsWith('/portal/invoices')) {
    return (path: '/bills', tab: false);
  }
  return (path: '/notifications', tab: false);
}

/// Whether this phone allows the app's notifications; null when this build
/// has no push at all.
final pushPermissionProvider = FutureProvider.autoDispose<bool?>((ref) async {
  final push = ref.watch(pushMessagingProvider);
  if (!await push.start()) return null;
  return push.permitted();
});

/// Ties this phone's push token to the signed-in account on the server.
class PushRegistrar {
  PushRegistrar(this._ref);
  final Ref _ref;

  /// The token last sent to the server for this account.
  String? _registered;
  StreamSubscription<String>? _refresh;

  PushMessaging get _push => _ref.read(pushMessagingProvider);
  Dio get _dio => _ref.read(dioProvider);

  static String get _platform => Platform.isIOS ? 'ios' : 'android';

  /// Sends the current token (and later new ones) to the server.
  Future<void> register() async {
    final token = await _push.token();
    if (token != null) await _send(token);
    _refresh ??= _push.tokenRefresh.listen((t) => _send(t).ignore());
  }

  Future<void> _send(String token) async {
    await _dio.post<void>(
      '/api/devices',
      data: {'token': token, 'platform': _platform},
    );
    _registered = token;
  }

  /// Before sign-out (while the session still works): stop pushes to this
  /// phone for this account. Best effort — offline it is simply skipped.
  Future<void> unregister() async {
    _refresh?.cancel().ignore();
    _refresh = null;
    final token = _registered;
    _registered = null;
    if (token == null) return;
    try {
      await _dio.delete<void>('/api/devices', data: {'token': token});
    } on DioException {
      // the next account to sign in on this phone takes the token over
    }
  }
}

final pushRegistrarProvider = Provider<PushRegistrar>(PushRegistrar.new);
