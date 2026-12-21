/// Typed views of the server's JSON. Field names follow the API
/// (see src/app/api/portal/** and src/lib/services/** in the web project).
library;

typedef Json = Map<String, dynamic>;

String? _s(Object? v) => v?.toString();
int? _i(Object? v) =>
    v is int ? v : (v is num ? v.toInt() : int.tryParse('$v'));
double? _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v');
bool _b(Object? v) => v == true;
List<Json> _list(Object? v) => v is List
    ? v.whereType<Map>().map((e) => e.cast<String, dynamic>()).toList()
    : const [];
List<String> _strings(Object? v) =>
    v is List ? v.map((e) => '$e').toList() : const [];

/// A timestamp from the server (ISO 8601, UTC) in the phone's time zone.
DateTime? _ts(Object? v) =>
    v == null ? null : DateTime.tryParse('$v')?.toLocal();

/// A calendar date "YYYY-MM-DD" (no time zone).
DateTime? _date(Object? v) {
  if (v == null) return null;
  final s = '$v';
  return DateTime.tryParse(s.length >= 10 ? s.substring(0, 10) : s);
}

// ---------------------------------------------------------------- account

class ClinicLink {
  const ClinicLink({
    required this.clinicId,
    required this.name,
    this.province,
    this.hn,
  });
  final int clinicId;
  final String name;
  final String? province;
  final String? hn;

  factory ClinicLink.fromJson(Json j) => ClinicLink(
    clinicId: _i(j['clinic_id'])!,
    name: _s(j['clinic_name']) ?? '',
    province: _s(j['province']),
    hn: _s(j['hn']),
  );
}

class Me {
  const Me({
    required this.userId,
    required this.email,
    required this.fullName,
    this.phone,
    required this.roles,
    required this.clinics,
    required this.privacyOk,
    required this.aiScanConsent,
    this.createdAt,
    this.avatarVersion,
  });

  final int userId;
  final String email;
  final String fullName;
  final String? phone;
  final List<String> roles;
  final List<ClinicLink> clinics;
  final bool privacyOk;
  final bool aiScanConsent;

  /// When the account was made.
  final DateTime? createdAt;

  /// The owner's own profile photo (only they see it); null = none.
  final String? avatarVersion;
  String? get avatarUrl =>
      avatarVersion == null ? null : '/api/portal/avatar?v=$avatarVersion';

  bool get isOwner => roles.contains('OWNER');

  factory Me.fromJson(Json j) => Me(
    userId: _i(j['user_id'])!,
    email: _s(j['email']) ?? '',
    fullName: _s(j['full_name']) ?? '',
    phone: _s(j['phone']),
    roles: _strings(j['roles']),
    clinics: _list(j['clinics']).map(ClinicLink.fromJson).toList(),
    privacyOk: _b(j['privacy_ok']),
    aiScanConsent: _b(j['ai_scan_consent']),
    createdAt: _ts(j['created_at']),
    avatarVersion: j['avatar_version']?.toString(),
  );
}

class NotifyPrefs {
  const NotifyPrefs(this.raw);
  final Json raw;
  bool flag(String key) => raw[key] != false;
  int get reminderHours => _i(raw['reminder_hours']) ?? 24;
}

// ---------------------------------------------------------------- pets

/// One record of a pet: at a clinic (key `p<pet_id>`) or added by the owner (`h<id>`).
class PetRef {
  const PetRef(this.raw);
  final Json raw;

  String get key => raw['key'] as String;
  bool get isHome => raw['kind'] == 'home';
  int? get petId => _i(raw['pet_id']);
  int? get clinicId => _i(raw['clinic_id']);
  String? get clinicName => _s(raw['clinic_name']);
  String get name => _s(raw['name']) ?? '';
  String get species => _s(raw['species']) ?? 'other';
  String? get breed => _s(raw['breed']);
  String get sex => _s(raw['sex']) ?? 'unknown';
  bool get neutered => _b(raw['neutered']);
  DateTime? get birthDate => _date(raw['birth_date']);
  String? get color => _s(raw['color']);
  String? get note => _s(raw['note']);
  bool get isDeceased => _b(raw['is_deceased']);
}

/// URL of the owner's own photo of a record (never a clinic's; no clinic sees it).
String ownerPhotoUrl(String key, String version) =>
    '/api/portal/pets/$key/photo?v=$version';

/// One animal: every record the owner linked together.
class PetGroup {
  const PetGroup({
    required this.key,
    required this.keys,
    required this.name,
    required this.species,
    required this.members,
    this.photoKey,
    this.photoVersion,
  });
  final String key;
  final List<String> keys;
  final String name;
  final String species;
  final List<PetRef> members;

  /// The record holding the animal's photo (the owner's own), if any.
  final String? photoKey;
  final String? photoVersion;
  String? get photoUrl => photoKey == null || photoVersion == null
      ? null
      : ownerPhotoUrl(photoKey!, photoVersion!);

  bool get hasHomeRecord => members.any((m) => m.isHome);
  PetRef? get homeRecord => members.where((m) => m.isHome).firstOrNull;
  List<PetRef> get clinicRecords => members.where((m) => !m.isHome).toList();

  factory PetGroup.fromJson(Json j) => PetGroup(
    key: j['key'] as String,
    keys: _strings(j['keys']),
    name: _s(j['name']) ?? '',
    species: _s(j['species']) ?? 'other',
    members: _list(j['members']).map(PetRef.new).toList(),
    photoKey: _s(j['photo_key']),
    photoVersion: j['photo_version']?.toString(),
  );
}

/// "These two records may be the same animal" — the owner confirms or dismisses.
class LinkSuggestion {
  const LinkSuggestion(this.a, this.b);
  final String a;
  final String b;
  factory LinkSuggestion.fromJson(Json j) =>
      LinkSuggestion(j['a'] as String, j['b'] as String);
}

class OwnerPets {
  const OwnerPets({
    required this.refs,
    required this.groups,
    required this.suggestions,
  });
  final List<PetRef> refs;
  final List<PetGroup> groups;
  final List<LinkSuggestion> suggestions;

  PetRef? ref(String key) => refs.where((r) => r.key == key).firstOrNull;

  factory OwnerPets.fromJson(Json j) => OwnerPets(
    refs: _list(j['refs']).map(PetRef.new).toList(),
    groups: _list(j['groups']).map(PetGroup.fromJson).toList(),
    suggestions: _list(j['suggestions']).map(LinkSuggestion.fromJson).toList(),
  );
}

class Weight {
  const Weight(this.raw);
  final Json raw;
  String get id => '${raw['id']}';
  String get petKey => _s(raw['pet_key']) ?? '';
  double get kg => _d(raw['weight_kg']) ?? 0;
  DateTime? get date => _date(raw['date']);
  String get place => _s(raw['place']) ?? '';
  String? get note => _s(raw['note']);
  int? get weightId => _i(raw['weight_id']);
  bool get mine => _b(raw['mine']);
}

class VisitSummary {
  const VisitSummary(this.raw);
  final Json raw;
  int get visitId => _i(raw['visit_id'])!;
  DateTime? get date => _date(raw['visit_date']);
  String? get complaint => _s(raw['chief_complaint']);
  String? get diagnosis => _s(raw['diagnosis']);
  String? get doctorName => _s(raw['doctor_name']);
  int? get clinicId => _i(raw['clinic_id']);
  String? get clinicName => _s(raw['clinic_name']);
}

class Vaccination {
  const Vaccination(this.raw);
  final Json raw;
  String get name => _s(raw['vaccine_name']) ?? '';
  int? get doseNo => _i(raw['dose_no']);
  DateTime? get givenOn => _date(raw['vaccinated_at']);
  DateTime? get nextDue => _date(raw['next_due_date']);
  String? get clinicName => _s(raw['clinic_name']);
  bool get external => _b(raw['external']);
  int? get extVaccId => _i(raw['ext_vacc_id']);
  int? get clinicId => _i(raw['clinic_id']);
}

/// GET /api/portal/pets/:key
class PetOverview {
  const PetOverview(this.raw);
  final Json raw;

  PetGroup get group => PetGroup.fromJson(raw['group'] as Json);
  List<LinkSuggestion> get suggestions =>
      _list(raw['suggestions']).map(LinkSuggestion.fromJson).toList();
  List<PetRef> get refs => _list(raw['refs']).map(PetRef.new).toList();
  List<VisitSummary> get visits =>
      _list(raw['visits']).map(VisitSummary.new).toList();
  List<Vaccination> get vaccinations =>
      _list(raw['vaccinations']).map(Vaccination.new).toList();
  List<Appointment> get appointments =>
      _list(raw['appointments']).map(Appointment.fromPetOverview).toList();
  List<Weight> get weights => _list(raw['weights']).map(Weight.new).toList();

  /// Other animals of the same species: candidates for "the same animal as…".
  List<Json> get others => _list(raw['others']);
}

// ---------------------------------------------------------------- appointments

class Appointment {
  const Appointment({
    required this.key,
    required this.external,
    required this.id,
    this.clinicId,
    required this.clinicName,
    this.clinicPhone,
    this.clinicHn,
    required this.petName,
    this.petKey,
    this.species,
    this.at,
    required this.hasTime,
    required this.type,
    required this.status,
    this.doctorName,
    this.detail,
    this.vaccines = const [],
    this.slipId,
    this.date,
    this.linkedClinicId,
  });

  final String key;

  /// Recorded by the owner for a clinic outside the system.
  final bool external;
  final int id;
  final int? clinicId;

  /// An owner-recorded appointment whose clinic is in the system (still owner-only).
  final int? linkedClinicId;
  final String clinicName;
  final String? clinicPhone;
  final String? clinicHn;
  final String petName;
  final String? petKey;
  final String? species;
  final DateTime? at;
  final bool hasTime;
  final String type;
  final String status;
  final String? doctorName;
  final String? detail;
  final List<String> vaccines;
  final int? slipId;
  final DateTime? date;

  bool get isUpcoming {
    final a = at;
    if (a == null) return false;
    final active = ['pending', 'confirmed', 'scheduled'].contains(status);
    if (!active) return false;
    // date-only outside appointments stay upcoming for the whole day
    final end = hasTime ? a : DateTime(a.year, a.month, a.day + 1);
    return end.isAfter(DateTime.now());
  }

  /// Recorded by the owner for a clinic that is not in the system.
  bool get outsideSystem => external && linkedClinicId == null;

  /// A clinic appointment the owner may still cancel in the app.
  bool get cancellable =>
      !external &&
      ['pending', 'confirmed'].contains(status) &&
      (at?.isAfter(DateTime.now()) ?? false);

  /// An outside appointment whose day has come: ask whether they went.
  bool get awaitingOutcome {
    if (!external || status != 'scheduled') return false;
    final a = at;
    return a != null && !a.isAfter(DateTime.now());
  }

  /// One item of GET /api/portal/appointments.
  factory Appointment.fromJson(Json j) => Appointment(
    key: j['key'] as String,
    external: j['source'] == 'external',
    id: _i(j['id'])!,
    clinicId: _i(j['clinic_id']),
    linkedClinicId: _i(j['linked_clinic_id']),
    clinicName: _s(j['clinic_name']) ?? '',
    clinicPhone: _s(j['clinic_phone']),
    clinicHn: _s(j['clinic_hn']),
    petName: _s(j['pet_name']) ?? '',
    petKey: _s(j['pet_key']),
    species: _s(j['species']),
    at: _ts(j['appointment_at']),
    hasTime: j['has_time'] != false,
    type: _s(j['type']) ?? 'checkup',
    status: _s(j['status']) ?? '',
    doctorName: _s(j['doctor_name']),
    detail: _s(j['detail']),
    vaccines: _strings(j['vaccines']),
    slipId: _i(j['slip_id']),
    date: _date(j['appointment_date']),
  );

  /// One item of the pet overview's appointment list (clinic or outside).
  factory Appointment.fromPetOverview(Json j) {
    final ext = _b(j['external']);
    final id = ext ? _i(j['ext_appt_id'])! : _i(j['appointment_id'])!;
    return Appointment(
      key: ext ? 'x$id' : 'c${j['clinic_id']}-$id',
      external: ext,
      id: id,
      clinicId: _i(j['clinic_id']),
      linkedClinicId: _i(j['linked_clinic_id']),
      clinicName: _s(j['clinic_name']) ?? '',
      petName: '',
      petKey: _s(j['pet_key']),
      at: _ts(j['appointment_at']),
      hasTime: j['has_time'] != false,
      type: _s(j['type']) ?? 'checkup',
      status: _s(j['status']) ?? '',
      detail: _s(ext ? j['note'] : j['reason']),
      vaccines: _strings(j['vaccines']),
      date: _date(j['appointment_date']),
    );
  }
}

class AppointmentsData {
  const AppointmentsData({
    required this.clinics,
    required this.items,
    required this.suggestClinics,
    required this.suggestPets,
    this.systemClinics = const [],
    required this.scanAvailable,
    this.scanProvider,
  });

  final List<ClinicLink> clinics;
  final List<Appointment> items;

  /// Names of outside clinics the owner used before (for the form).
  final List<Json> suggestClinics;
  final List<Json> suggestPets;

  /// Active clinics in the system: {clinic_id, clinic_name, clinic_phone, province}.
  final List<Json> systemClinics;
  final bool scanAvailable;
  final String? scanProvider;

  factory AppointmentsData.fromJson(Json j) {
    final suggest = (j['suggest'] as Map?)?.cast<String, dynamic>() ?? const {};
    return AppointmentsData(
      clinics: _list(j['clinics']).map(ClinicLink.fromJson).toList(),
      items: _list(j['items']).map(Appointment.fromJson).toList(),
      suggestClinics: _list(suggest['clinics']),
      suggestPets: _list(suggest['pets']),
      systemClinics: _list(suggest['system_clinics']),
      scanAvailable: _b(j['scan_available']),
      scanProvider: _s(j['scan_provider']),
    );
  }
}

/// A draft appointment read from a slip photo by AI. The owner checks it.
class SlipDraft {
  const SlipDraft(this.raw);
  final Json raw;
  String? get clinicName => _s(raw['clinic_name']);
  String? get clinicPhone => _s(raw['clinic_phone']);
  String? get clinicHn => _s(raw['clinic_hn']);
  String? get petName => _s(raw['pet_name']);
  String? get species => _s(raw['species']);
  DateTime? get date => _date(raw['appointment_date']);
  String? get time => _s(raw['appointment_time']);
  String? get type => _s(raw['type']);
  List<String> get vaccines => _strings(raw['vaccines']);
  String? get note => _s(raw['note']);
  List<String> get uncertain => _strings(raw['uncertain']);
}

// ---------------------------------------------------------------- records

/// One visit with its treatment, from GET /api/portal/records.
class VisitDetail {
  const VisitDetail(
    this.raw, {
    required this.clinicName,
    required this.petName,
  });
  final Json raw;
  final String clinicName;
  final String petName;

  int get visitId => _i(raw['visit_id'])!;
  DateTime? get date => _date(raw['visit_date']);
  String? get doctorName => _s(raw['doctor_name']);
  String? field(String k) {
    final v = _s(raw[k]);
    return (v == null || v.trim().isEmpty) ? null : v;
  }

  double? number(String k) => _d(raw[k]);
  List<Json> get prescriptions => _list(raw['prescriptions']);
}

class ClinicRecords {
  const ClinicRecords(this.raw);
  final Json raw;
  int get clinicId => _i(raw['clinic_id'])!;
  String get clinicName => _s(raw['clinic_name']) ?? '';
  List<Json> get pets => _list(raw['pets']);

  VisitDetail? visit(int visitId) {
    for (final p in pets) {
      for (final v in _list(p['visits'])) {
        if (_i(v['visit_id']) == visitId) {
          return VisitDetail(
            v,
            clinicName: clinicName,
            petName: _s(p['name']) ?? '',
          );
        }
      }
    }
    return null;
  }

  /// Images / results the clinic shared for one visit.
  List<SharedFile> filesOf(int visitId) => [
    for (final p in pets)
      for (final f in _list(p['files']))
        if (_i(f['visit_id']) == visitId) SharedFile(f, clinicId),
  ];
}

// ---------------------------------------------------------------- referrals

class Referral {
  const Referral(this.raw);
  final Json raw;
  int get id => _i(raw['referral_id'])!;
  String get code => _s(raw['code']) ?? '';
  String get issuedVia => _s(raw['issued_via']) ?? '';
  String get petName => _s(raw['pet_name']) ?? '';
  String? get species => _s(raw['species']);
  String? get sourceClinic => _s(raw['source_clinic_name']);
  String? get claimedClinic => _s(raw['claimed_clinic_name']);
  String get status => _s(raw['status']) ?? '';
  DateTime? get createdAt => _ts(raw['created_at']);
  DateTime? get expiresAt => _ts(raw['expires_at']);
  String? get rejectReason => _s(raw['reject_reason']);
  String get verifyUrl => _s(raw['verify_url']) ?? '';
}

// ---------------------------------------------------------------- notifications

class AppNotification {
  const AppNotification(this.raw);
  final Json raw;
  int get id => _i(raw['notification_id'])!;
  String get kind => _s(raw['kind']) ?? '';
  String get title => _s(raw['title']) ?? '';
  String? get body => _s(raw['body']);
  DateTime? get createdAt => _ts(raw['created_at']);
  bool get unread => raw['read_at'] == null;
  String? get link => _s(raw['link']);
  String? get refType => _s(raw['ref_type']);

  /// The animal and clinic it is about, when the server knows.
  String? get petKey => _s(raw['pet_key']);
  String? get petName => _s(raw['pet_name']);
  String? get clinicName => _s(raw['clinic_name']);
}

// ---------------------------------------------------------------- portal summary

/// GET /api/portal: clinic pets (with their next vaccine due) and bills,
/// across every linked clinic.
class PortalSummary {
  const PortalSummary(this.raw);
  final Json raw;
  List<ClinicPet> get pets => _list(raw['pets']).map(ClinicPet.new).toList();
  List<Invoice> get invoices =>
      _list(raw['invoices']).map(Invoice.new).toList();
}

class ClinicPet {
  const ClinicPet(this.raw);
  final Json raw;
  int get petId => _i(raw['pet_id'])!;
  int get clinicId => _i(raw['clinic_id'])!;
  String get clinicName => _s(raw['clinic_name']) ?? '';
  String get name => _s(raw['name']) ?? '';
  bool get isDeceased => _b(raw['is_deceased']);
  DateTime? get nextVaccineDue => _date(raw['next_vaccine_due']);
  String? get nextVaccineName => _s(raw['next_vaccine_name']);

  /// Drug allergies / cautions the clinic recorded.
  String? get allergies {
    final s = _s(raw['allergies'])?.trim();
    return s == null || s.isEmpty ? null : s;
  }
}

class Invoice {
  const Invoice(this.raw);
  final Json raw;
  int get id => _i(raw['invoice_id'])!;
  String get number => _s(raw['invoice_no']) ?? '';
  bool get paid => raw['status'] == 'paid';
  double get total => _d(raw['total']) ?? 0;
  DateTime? get date => _ts(raw['paid_at']) ?? _ts(raw['created_at']);
  int get clinicId => _i(raw['clinic_id'])!;
  String get clinicName => _s(raw['clinic_name']) ?? '';
}

/// An image or result a clinic chose to share with the owner.
class SharedFile {
  const SharedFile(this.raw, this.clinicId);
  final Json raw;
  final int clinicId;
  int get id => _i(raw['file_id'])!;
  int? get visitId => _i(raw['visit_id']);
  String get category => _s(raw['category']) ?? 'other';
  String? get label => _s(raw['label']);
  String? get caption => _s(raw['caption']);
  DateTime? get takenAt => _date(raw['taken_at']);
  String get mime => _s(raw['mime']) ?? '';
  bool get hasThumb => _b(raw['has_thumb']);
  bool get isImage => mime.startsWith('image/');
}

/// A vaccine the owner recorded from a clinic outside the system.
class OutsideVaccination {
  const OutsideVaccination(this.raw);
  final Json raw;
  int get id => _i(raw['ext_vacc_id'])!;
  String? get petKey => _s(raw['pet_key']);
  String get petName => _s(raw['pet_name']) ?? '';
  String get vaccine => _s(raw['vaccine_name']) ?? '';
  DateTime? get givenOn => _date(raw['vaccinated_at']);
  DateTime? get nextDue => _date(raw['next_due_date']);
}
