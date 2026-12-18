import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';

/// The server's error code (e.g. NO_CLINIC, AI_CONSENT_REQUIRED), if any.
String? apiErrorCode(Object error) {
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['code'] is String) return data['code'] as String;
  }
  return null;
}

int? apiStatus(Object error) =>
    error is DioException ? error.response?.statusCode : null;

/// A message to show the user. The server writes its messages in Thai; they
/// are shown as they are. Network problems get a translated message.
String errorMessage(BuildContext context, Object error) {
  final t = AppLocalizations.of(context);
  if (error is DioException) {
    final data = error.response?.data;
    if (data is Map && data['error'] is String) return data['error'] as String;
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.connectionError:
        return t.errorNetwork;
      default:
        final code = error.response?.statusCode;
        if (code != null && code >= 500) return t.errorServer;
    }
  }
  if (error is UserMessage) return error.message(t);
  return t.errorUnknown;
}

/// An error raised by the app itself, with a translated message.
class UserMessage implements Exception {
  const UserMessage(this.message);
  final String Function(AppLocalizations t) message;
}
