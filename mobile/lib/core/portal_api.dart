import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';
import 'auth/auth_controller.dart';
import 'models.dart';

// Read providers. Each watches the signed-in account so it is rebuilt for a
// new account, and is disposed when no screen uses it.

Future<Json> _get(Ref ref, String path, {Options? options}) async {
  ref.watch(currentUserIdProvider);
  final res = await ref.watch(dioProvider).get<dynamic>(path, options: options);
  final data = res.data;
  return data is Map ? data.cast<String, dynamic>() : {'items': data};
}

final appointmentsProvider = FutureProvider.autoDispose<AppointmentsData>(
  (ref) async =>
      AppointmentsData.fromJson(await _get(ref, '/api/portal/appointments')),
);

final ownerPetsProvider = FutureProvider.autoDispose<OwnerPets>(
  (ref) async => OwnerPets.fromJson(await _get(ref, '/api/portal/pets')),
);

final petOverviewProvider = FutureProvider.autoDispose
    .family<PetOverview, String>(
      (ref, key) async => PetOverview(await _get(ref, '/api/portal/pets/$key')),
    );

final recordsProvider = FutureProvider.autoDispose<List<ClinicRecords>>((
  ref,
) async {
  final j = await _get(ref, '/api/portal/records');
  final clinics = j['clinics'];
  return clinics is List
      ? clinics
            .whereType<Map>()
            .map((c) => ClinicRecords(c.cast<String, dynamic>()))
            .toList()
      : const [];
});

final referralsProvider = FutureProvider.autoDispose<List<Referral>>((
  ref,
) async {
  final j = await _get(ref, '/api/portal/referrals');
  final items = j['items'];
  return items is List
      ? items
            .whereType<Map>()
            .map((r) => Referral(r.cast<String, dynamic>()))
            .toList()
      : const [];
});

class NotificationsData {
  const NotificationsData(this.unread, this.items);
  final int unread;
  final List<AppNotification> items;
}

final notificationsProvider = FutureProvider.autoDispose<NotificationsData>((
  ref,
) async {
  final j = await _get(ref, '/api/notifications');
  final items = j['items'];
  return NotificationsData(
    (j['unread'] as num?)?.toInt() ?? 0,
    items is List
        ? items
              .whereType<Map>()
              .map((n) => AppNotification(n.cast<String, dynamic>()))
              .toList()
        : const [],
  );
});

class OwnerSettings {
  const OwnerSettings(this.profile, this.prefs);
  final Json profile;
  final NotifyPrefs prefs;
}

final settingsProvider = FutureProvider.autoDispose<OwnerSettings>((ref) async {
  final j = await _get(ref, '/api/portal/settings');
  return OwnerSettings(
    (j['profile'] as Map?)?.cast<String, dynamic>() ?? const {},
    NotifyPrefs((j['prefs'] as Map?)?.cast<String, dynamic>() ?? const {}),
  );
});

/// Veterinarians of one linked clinic (booking form).
final doctorsProvider = FutureProvider.autoDispose.family<List<Json>, int>((
  ref,
  clinicId,
) async {
  final j = await _get(ref, '/api/doctors', options: clinicOptions(clinicId));
  final items = j['items'];
  return items is List
      ? items.whereType<Map>().map((d) => d.cast<String, dynamic>()).toList()
      : const [];
});

/// Clinic pets with their next vaccine due, and bills, across clinics.
final portalProvider = FutureProvider.autoDispose<PortalSummary>(
  (ref) async => PortalSummary(await _get(ref, '/api/portal')),
);

/// Vaccines the owner recorded from clinics outside the system.
final outsideVaccinationsProvider =
    FutureProvider.autoDispose<List<OutsideVaccination>>((ref) async {
      final j = await _get(ref, '/api/portal/external-vaccinations');
      final items = j['items'];
      return items is List
          ? items
                .whereType<Map>()
                .map((v) => OutsideVaccination(v.cast<String, dynamic>()))
                .toList()
          : const [];
    });

/// Images / results one clinic shared for one of its pet records.
final sharedFilesProvider = FutureProvider.autoDispose
    .family<List<SharedFile>, ({int clinicId, int petId})>((ref, q) async {
      final j = await _get(
        ref,
        '/api/portal/files?clinic_id=${q.clinicId}&pet_id=${q.petId}',
      );
      final items = j['items'];
      return items is List
          ? items
                .whereType<Map>()
                .map((f) => SharedFile(f.cast<String, dynamic>(), q.clinicId))
                .toList()
          : const [];
    });

/// The bytes behind a URL that needs the sign-in token (a shared image, a
/// referral image…), so it cannot be a plain image URL. Kept for a few
/// minutes so scrolling back is instant.
final authBytesProvider = FutureProvider.autoDispose.family<Uint8List, String>((
  ref,
  url,
) async {
  ref.watch(currentUserIdProvider);
  final res = await ref
      .watch(dioProvider)
      .get<List<int>>(url, options: Options(responseType: ResponseType.bytes));
  final keep = ref.keepAlive();
  Timer(const Duration(minutes: 5), keep.close);
  return Uint8List.fromList(res.data ?? const []);
});

/// GET /api/referrals/:id — the owner's view, with the records it carries.
final referralDetailProvider = FutureProvider.autoDispose.family<Json, int>(
  (ref, id) => _get(ref, '/api/referrals/$id'),
);

/// Writes. Screens call these, then invalidate the providers that changed.
class PortalApi {
  PortalApi(this._dio);
  final Dio _dio;

  Future<Json> _send(
    String method,
    String path, {
    Object? data,
    Options? options,
  }) async {
    final res = await _dio.request<dynamic>(
      path,
      data: data,
      options: (options ?? Options()).copyWith(method: method),
    );
    final d = res.data;
    return d is Map ? d.cast<String, dynamic>() : const {};
  }

  // --- clinic appointments
  Future<void> bookAppointment({
    required int clinicId,
    required int petId,
    required DateTime at,
    required String type,
    int? doctorId,
    String? reason,
  }) => _send(
    'POST',
    '/api/appointments',
    options: clinicOptions(clinicId),
    data: {
      'pet_id': petId,
      // the server reads this as Bangkok local time
      'appointment_at': _localIso(at),
      'type': type,
      'doctor_id': ?doctorId,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    },
  );

  Future<void> cancelAppointment({
    required int clinicId,
    required int id,
    String? reason,
  }) => _send(
    'POST',
    '/api/portal/appointments/$id/cancel',
    data: {
      'clinic_id': clinicId,
      if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
    },
  );

  // --- outside-clinic appointments
  Future<Json> saveExternalAppointment(Json body, {int? id}) => id == null
      ? _send('POST', '/api/portal/external-appointments', data: body)
      : _send('PUT', '/api/portal/external-appointments/$id', data: body);

  Future<void> deleteExternalAppointment(int id) =>
      _send('DELETE', '/api/portal/external-appointments/$id');

  Future<void> recordOutcome(
    int id, {
    required bool attended,
    List<String> vaccines = const [],
  }) => _send(
    'POST',
    '/api/portal/external-appointments/$id/outcome',
    data: {
      'attended': attended,
      if (attended)
        'vaccines': [
          for (final v in vaccines) {'vaccine_name': v},
        ],
    },
  );

  /// Uploads a slip photo → slip_id.
  Future<int> uploadSlip(String filePath) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath),
    });
    final j = await _send('POST', '/api/portal/external-slips', data: form);
    return (j['slip_id'] as num).toInt();
  }

  /// Sets or replaces the owner's own photo of a record. Kept with the
  /// owner's account only: no clinic sees it.
  Future<void> uploadPetPhoto(String key, String filePath) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath),
    });
    await _send('PUT', '/api/portal/pets/$key/photo', data: form);
  }

  Future<void> deletePetPhoto(String key) =>
      _send('DELETE', '/api/portal/pets/$key/photo');

  /// Sets or replaces the account's profile photo. Only the owner sees it.
  Future<void> uploadAvatar(String filePath) async {
    final form = FormData.fromMap({
      'file': await MultipartFile.fromFile(filePath),
    });
    await _send('PUT', '/api/portal/avatar', data: form);
  }

  Future<void> deleteAvatar() => _send('DELETE', '/api/portal/avatar');

  /// Reads a slip with AI (can take up to ~2.5 minutes when models are busy).
  Future<List<SlipDraft>> scanSlip(int slipId) async {
    final j = await _send(
      'POST',
      '/api/portal/external-slips/$slipId/scan',
      options: Options(receiveTimeout: const Duration(seconds: 170)),
    );
    final slips = j['slips'];
    return slips is List
        ? slips
              .whereType<Map>()
              .map((s) => SlipDraft(s.cast<String, dynamic>()))
              .toList()
        : const [];
  }

  // --- pets
  Future<Json> saveHomePet(Json body, {String? key}) => key == null
      ? _send('POST', '/api/portal/pets', data: body)
      : _send('PUT', '/api/portal/pets/$key', data: body);

  Future<void> deleteHomePet(String key) =>
      _send('DELETE', '/api/portal/pets/$key');

  Future<void> addWeight(
    String key, {
    required double kg,
    required DateTime on,
    String? note,
  }) => _send(
    'POST',
    '/api/portal/pets/$key/weights',
    data: {
      'weight_kg': kg,
      'measured_on': _date(on),
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    },
  );

  Future<void> deleteWeight(String key, int weightId) =>
      _send('DELETE', '/api/portal/pets/$key/weights/$weightId');

  Future<void> linkPets(List<String> keys, {bool fromSuggestion = false}) =>
      _send(
        'POST',
        '/api/portal/pet-links',
        data: {'keys': keys, 'via': fromSuggestion ? 'match' : 'owner'},
      );

  Future<void> dismissSuggestion(String a, String b) =>
      _send('POST', '/api/portal/pet-links/dismiss', data: {'a': a, 'b': b});

  Future<void> unlinkPet(String key) =>
      _send('DELETE', '/api/portal/pet-links/$key');

  // --- referrals
  /// Issues a referral that moves this pet's history out of [clinicId].
  Future<Json> issueReferral({required int clinicId, required int petId}) =>
      _send(
        'POST',
        '/api/portal/referrals',
        data: {'pet_id': petId, 'clinic_id': clinicId},
      );

  // --- outside-clinic vaccines
  Future<void> addOutsideVaccination({
    required String petKey,
    required String petName,
    required String species,
    required String clinicName,
    required String vaccine,
    required DateTime givenOn,
    DateTime? nextDue,
    String? note,
  }) => _send(
    'POST',
    '/api/portal/external-vaccinations',
    data: {
      'pet_key': petKey,
      'pet_name': petName,
      'species': species,
      'clinic_name': clinicName.trim(),
      'vaccine_name': vaccine.trim(),
      'vaccinated_at': _date(givenOn),
      if (nextDue != null) 'next_due_date': _date(nextDue),
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    },
  );

  Future<void> deleteOutsideVaccination(int id) =>
      _send('DELETE', '/api/portal/external-vaccinations/$id');

  // --- notifications & settings
  Future<void> markNotificationsRead([List<int>? ids]) =>
      _send('POST', '/api/notifications', data: {'ids': ?ids});

  Future<void> updateSettings(Json patch) =>
      _send('PATCH', '/api/portal/settings', data: patch);

  static String _two(int n) => n.toString().padLeft(2, '0');
  static String _date(DateTime d) =>
      '${d.year}-${_two(d.month)}-${_two(d.day)}';
  static String _localIso(DateTime d) =>
      '${_date(d)}T${_two(d.hour)}:${_two(d.minute)}';
}

final portalApiProvider = Provider<PortalApi>(
  (ref) => PortalApi(ref.watch(dioProvider)),
);

/// yyyy-MM-dd for request bodies.
String apiDate(DateTime d) => PortalApi._date(d);
