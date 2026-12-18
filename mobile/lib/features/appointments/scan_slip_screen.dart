import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_error.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/portal_api.dart';
import '../../core/widgets.dart';
import 'external_form_screen.dart';

enum _Stage { pick, uploading, reading }

/// Photo of an outside clinic's appointment slip → AI reads it → the owner
/// checks the filled-in form. Without AI (not set up, no consent, failure)
/// the photo is still attached and the form is filled in by hand.
class ScanSlipScreen extends ConsumerStatefulWidget {
  const ScanSlipScreen({super.key});

  @override
  ConsumerState<ScanSlipScreen> createState() => _ScanSlipScreenState();
}

class _ScanSlipScreenState extends ConsumerState<ScanSlipScreen> {
  _Stage _stage = _Stage.pick;

  Future<void> _start(ImageSource source) async {
    final t = Fmt(context).t;
    final info = await ref
        .read(appointmentsProvider.future)
        .catchError(
          (_) => const AppointmentsData(
            clinics: [],
            items: [],
            suggestClinics: [],
            suggestPets: [],
            scanAvailable: false,
          ),
        );
    if (!mounted) return;

    // the photo goes abroad only with consent, asked before it is taken
    var useAi = info.scanAvailable;
    if (useAi && !ref.read(meProvider).aiScanConsent) {
      useAi = await _askConsent(info.scanProvider);
      if (!mounted) return;
    }

    final XFile? photo;
    try {
      photo = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2400,
        maxHeight: 2400,
        imageQuality: 88,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(errorMessage(context, e))));
      }
      return;
    }
    if (photo == null || !mounted) return;

    final api = ref.read(portalApiProvider);
    setState(() => _stage = _Stage.uploading);
    final int slipId;
    try {
      slipId = await api.uploadSlip(photo.path);
    } catch (e) {
      if (!mounted) return;
      setState(() => _stage = _Stage.pick);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(errorMessage(context, e))));
      return;
    }
    if (!mounted) return;
    if (!useAi) {
      return _openForm(
        ExternalFormArgs.photoOnly(
          slipId,
          info.scanAvailable ? t.scanAttachOnly : t.scanNotAvailable,
        ),
      );
    }

    setState(() => _stage = _Stage.reading);
    List<SlipDraft> slips;
    try {
      slips = await api.scanSlip(slipId);
    } catch (e) {
      if (!mounted) return;
      final msg =
          apiErrorCode(e) == 'AI_CONSENT_REQUIRED' || apiStatus(e) == 503
          ? t.scanNotAvailable
          : t.scanFailed;
      return _openForm(ExternalFormArgs.photoOnly(slipId, msg));
    }
    if (!mounted) return;
    if (slips.isEmpty) {
      return _openForm(ExternalFormArgs.photoOnly(slipId, t.scanNothing));
    }
    final chosen = slips.length == 1 ? slips.first : await _pickSlip(slips);
    if (!mounted) return;
    if (chosen == null) {
      setState(() => _stage = _Stage.pick);
      return;
    }
    _openForm(ExternalFormArgs.scanned(chosen, slipId));
  }

  void _openForm(ExternalFormArgs args) {
    context.pushReplacement('/external', extra: args);
  }

  Future<bool> _askConsent(String? provider) async {
    final t = Fmt(context).t;
    final name = switch (provider) {
      'gemini' => 'Google (Gemini)',
      'anthropic' => 'Anthropic (Claude)',
      _ => t.aiProviderUnknown,
    };
    final ok = await confirm(
      context,
      t.aiConsentTitle,
      body: t.aiConsentBody(name),
      ok: t.aiConsentAccept,
      cancel: t.aiConsentDecline,
    );
    if (!ok || !mounted) return false;
    return runAction(
      context,
      () => ref.read(authProvider.notifier).setAiScanConsent(true),
    );
  }

  Future<SlipDraft?> _pickSlip(List<SlipDraft> slips) {
    final f = Fmt(context);
    return showModalBottomSheet<SlipDraft>(
      useRootNavigator: true,
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              f.t.scanPickOne(slips.length),
              style: Theme.of(c).textTheme.titleMedium,
            ),
            for (final s in slips)
              ListTile(
                leading: const Icon(Icons.event_note),
                title: Text(
                  '${f.date(s.date)}${s.time != null ? ' · ${s.time}' : ''}',
                ),
                subtitle: Text(
                  [
                    s.clinicName ?? '',
                    s.petName ?? '',
                    f.apptType(s.type),
                  ].join(' · '),
                ),
                onTap: () => Navigator.pop(c, s),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Fmt(context).t;
    ref.watch(appointmentsProvider); // keeps scan_available loaded for _start
    return Scaffold(
      appBar: AppBar(title: Text(t.scanSlip)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: switch (_stage) {
            _Stage.pick => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(
                  Icons.document_scanner_outlined,
                  size: 80,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  t.scanSlipSub,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  t.externalNote,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: () => _start(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: Text(t.scanTakePhoto),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: () => _start(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(t.scanPickGallery),
                ),
              ],
            ),
            _Stage.uploading || _Stage.reading => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 20),
                Text(
                  _stage == _Stage.uploading ? t.scanUploading : t.scanReading,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          },
        ),
      ),
    );
  }
}
