import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/open_file.dart';
import '../../core/portal_api.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Every image / result the clinics shared for this animal, newest first,
/// as a grid of thumbnails. Tap an image to see it full screen.
class SharedFilesTab extends ConsumerWidget {
  const SharedFilesTab(this.o, {super.key});
  final PetOverview o;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Fmt(context).t;
    final queries = [
      for (final m in o.group.clinicRecords)
        if (m.clinicId != null && m.petId != null)
          (clinicId: m.clinicId!, petId: m.petId!),
    ];
    final results = [
      for (final q in queries) ref.watch(sharedFilesProvider(q)),
    ];
    final error = results.where((r) => r.hasError).firstOrNull;
    if (error != null) {
      return ErrorView(
        error: error.error!,
        onRetry: () => ref.invalidate(sharedFilesProvider),
      );
    }
    if (results.any((r) => r.isLoading && !r.hasValue)) {
      return const Center(child: CircularProgressIndicator());
    }
    final files = [for (final r in results) ...?r.value]
      ..sort(
        (a, b) =>
            (b.takenAt ?? DateTime(0)).compareTo(a.takenAt ?? DateTime(0)),
      );
    if (files.isEmpty) {
      return EmptyView(icon: Icons.photo_library_outlined, text: t.noFiles);
    }
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(sharedFilesProvider);
        for (final q in queries) {
          await ref
              .read(sharedFilesProvider(q).future)
              .catchError((_) => <SharedFile>[]);
        }
      },
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.78,
        ),
        itemCount: files.length,
        itemBuilder: (_, i) => SharedFileCard(files[i]),
      ),
    );
  }
}

/// A thumbnail with what it is and when it was taken.
class SharedFileCard extends ConsumerWidget {
  const SharedFileCard(this.file, {super.key});
  final SharedFile file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final title = file.label ?? file.caption ?? f.fileCategory(file.category);
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openSharedFile(context, ref, file),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: FileThumb(file)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Text(
                    [
                      f.fileCategory(file.category),
                      if (file.takenAt != null) f.date(file.takenAt),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The small picture of a shared file, or an icon when it has none.
class FileThumb extends ConsumerWidget {
  const FileThumb(this.file, {super.key});
  final SharedFile file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget icon(IconData i) => Container(
      color: AppColors.sageTint,
      alignment: Alignment.center,
      child: Icon(i, color: AppColors.sageDark, size: 36),
    );
    if (!file.isImage && !file.hasThumb) {
      return icon(Icons.description_outlined);
    }
    final bytes = ref.watch(
      fileBytesProvider((
        clinicId: file.clinicId,
        fileId: file.id,
        thumb: file.hasThumb,
      )),
    );
    return bytes.when(
      data: (b) => Image.memory(
        b,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => icon(Icons.broken_image_outlined),
      ),
      loading: () => Container(color: AppColors.grey),
      error: (_, _) => icon(Icons.broken_image_outlined),
    );
  }
}

/// Shows an image full screen (pinch to zoom); any other file (PDF, …) is
/// downloaded and opened with an app on the phone.
void openSharedFile(BuildContext context, WidgetRef ref, SharedFile file) {
  if (!file.isImage) {
    final name = file.label ?? file.caption ?? 'result-${file.id}';
    downloadAndOpen(
      context,
      ref,
      path: '/api/portal/files/${file.id}',
      query: {'clinic_id': file.clinicId},
      fileName: '$name${_extension(file.mime, name)}',
    );
    return;
  }
  Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => _ImageViewer(file)));
}

/// The extension a phone app needs to recognise the file, unless the name
/// already has one.
String _extension(String mime, String name) {
  if (RegExp(r'\.[A-Za-z0-9]{2,4}$').hasMatch(name)) return '';
  return switch (mime) {
    'application/pdf' => '.pdf',
    'application/dicom' => '.dcm',
    'text/plain' => '.txt',
    _ => '',
  };
}

class _ImageViewer extends ConsumerWidget {
  const _ImageViewer(this.file);
  final SharedFile file;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = Fmt(context);
    final bytes = ref.watch(
      fileBytesProvider((
        clinicId: file.clinicId,
        fileId: file.id,
        thumb: false,
      )),
    );
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          file.label ?? file.caption ?? f.fileCategory(file.category),
          style: const TextStyle(color: Colors.white, fontSize: 17),
        ),
      ),
      body: bytes.when(
        data: (b) => InteractiveViewer(
          maxScale: 5,
          child: Center(child: Image.memory(b)),
        ),
        loading: () =>
            const Center(child: CircularProgressIndicator(color: Colors.white)),
        error: (e, _) => ErrorView(
          error: e,
          onRetry: () => ref.invalidate(fileBytesProvider),
        ),
      ),
      bottomNavigationBar: file.caption == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  file.caption!,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
    );
  }
}
