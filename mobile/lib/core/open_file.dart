import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../l10n/app_localizations.dart';
import 'api_client.dart';
import 'widgets.dart';

/// Downloads a file the server only gives to a signed-in user (a bill PDF,
/// a lab result…) into the app's cache and opens it with an app on the
/// phone (PDF viewer, …). The cache needs no storage permission and is
/// cleared by the system when space runs low.
Future<void> downloadAndOpen(
  BuildContext context,
  WidgetRef ref, {
  required String path,
  required String fileName,
  Map<String, dynamic>? query,
  Options? options,
}) async {
  final t = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  messenger.showSnackBar(
    SnackBar(
      content: Text(t.fileOpening),
      duration: const Duration(seconds: 30),
    ),
  );
  late final File file;
  final ok = await runAction(context, () async {
    final res = await ref
        .read(dioProvider)
        .get<List<int>>(
          path,
          queryParameters: query,
          options: (options ?? Options()).copyWith(
            responseType: ResponseType.bytes,
          ),
        );
    final dir = await getTemporaryDirectory();
    file = File('${dir.path}/${_safe(fileName)}');
    await file.writeAsBytes(res.data ?? const [], flush: true);
  });
  messenger.hideCurrentSnackBar();
  if (!ok) return;
  final result = await OpenFilex.open(file.path);
  if (result.type != ResultType.done) {
    messenger.showSnackBar(SnackBar(content: Text(t.fileNoApp)));
  }
}

/// A file name without path separators or characters a file system refuses.
String _safe(String name) {
  final s = name.replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
  return s.isEmpty ? 'file' : s;
}
