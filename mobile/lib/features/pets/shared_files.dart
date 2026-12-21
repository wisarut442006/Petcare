import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/history_list.dart';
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
    final f = Fmt(context);
    final t = f.t;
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
      child: CustomScrollView(
        slivers: [
          for (final (month, list) in groupRuns(
            files,
            (x) => x.takenAt == null ? '-' : f.monthYear(x.takenAt!),
          )) ...[
            SliverToBoxAdapter(
              child: HistoryHeading(month, note: t.filesCount(list.length)),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  mainAxisExtent: 206,
                ),
                itemCount: list.length,
                itemBuilder: (_, i) => SharedFileCard(list[i]),
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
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
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: FileThumb(file),
                ),
              ),
            ),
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
                  for (final line in [
                    if (title != f.fileCategory(file.category))
                      f.fileCategory(file.category),
                    if (file.takenAt != null) f.date(file.takenAt),
                  ])
                    Text(
                      line,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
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

String _fileUrl(SharedFile f, {required bool thumb}) =>
    '/api/portal/files/${f.id}?clinic_id=${f.clinicId}${thumb ? '&variant=thumb' : ''}';

/// The small picture of a shared file, or an icon when it has none.
class FileThumb extends StatelessWidget {
  const FileThumb(this.file, {super.key});
  final SharedFile file;

  @override
  Widget build(BuildContext context) {
    if (!file.isImage && !file.hasThumb) {
      return const ThumbIcon(Icons.description_outlined);
    }
    return AuthImage(_fileUrl(file, thumb: file.hasThumb));
  }
}

/// A square tile with an icon, for files without a picture.
class ThumbIcon extends StatelessWidget {
  const ThumbIcon(this.icon, {super.key});
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    color: AppColors.sageTint,
    alignment: Alignment.center,
    child: Icon(icon, color: AppColors.sageDark, size: 36),
  );
}

/// An image loaded with the sign-in token, cropped to fill its box.
class AuthImage extends ConsumerWidget {
  const AuthImage(this.url, {super.key});
  final String url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(authBytesProvider(url))
        .when(
          data: (b) => Image.memory(
            b,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) =>
                const ThumbIcon(Icons.broken_image_outlined),
          ),
          loading: () => Container(color: AppColors.grey),
          error: (_, _) => const ThumbIcon(Icons.broken_image_outlined),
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
      fileName: '$name${fileExtension(file.mime, name)}',
    );
    return;
  }
  openImageViewer(
    context,
    url: _fileUrl(file, thumb: false),
    title:
        file.label ?? file.caption ?? Fmt(context).fileCategory(file.category),
    caption: file.caption,
  );
}

/// The extension a phone app needs to recognise the file, unless the name
/// already has one.
String fileExtension(String mime, String name) {
  if (RegExp(r'\.[A-Za-z0-9]{2,4}$').hasMatch(name)) return '';
  return switch (mime) {
    'application/pdf' => '.pdf',
    'application/dicom' => '.dcm',
    'text/plain' => '.txt',
    _ => '',
  };
}

/// Full-screen, zoomable view of an image behind the sign-in token.
void openImageViewer(
  BuildContext context, {
  required String url,
  required String title,
  String? caption,
}) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => _ImageViewer(url: url, title: title, caption: caption),
    ),
  );
}

class _ImageViewer extends ConsumerWidget {
  const _ImageViewer({required this.url, required this.title, this.caption});
  final String url;
  final String title;
  final String? caption;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(authBytesProvider(url));
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(
          title,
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
          onRetry: () => ref.invalidate(authBytesProvider(url)),
        ),
      ),
      bottomNavigationBar: caption == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  caption!,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
    );
  }
}
