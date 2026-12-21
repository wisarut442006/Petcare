import '../../core/models.dart';
import '../../l10n/app_localizations.dart';

/// What a notification card says: a short headline for its kind, and the
/// facts from the server's text without the clinic (it has its own line) or
/// the closing hint. Unknown kinds, and those whose animal is gone, keep the
/// server's own words.
({String title, String? detail}) notificationText(
  AppNotification n,
  AppLocalizations t,
) {
  final pet = n.petName;
  final headline = switch (n.kind) {
    'appointment_created' => t.notifApptCreated,
    'appointment_confirmed' => t.notifApptConfirmed,
    'appointment_cancelled' => t.notifApptCancelled,
    'appointment_rescheduled' => t.notifApptRescheduled,
    'appointment_rejected' => t.notifApptRejected,
    'appointment_reminder' => t.notifApptReminder,
    'external_followup' => t.notifFollowup,
    'vaccine_due' =>
      n.title.startsWith('เลย') ? t.notifVaccineOverdue : t.notifVaccineSoon,
    'referral_received' => t.notifReferralReady,
    'referral_accepted' => t.notifReferralAccepted,
    'referral_rejected' => t.notifReferralRejected,
    _ => null,
  };
  if (pet == null || headline == null) return (title: n.title, detail: n.body);

  var body = n.body ?? '';
  final clinic = n.clinicName;
  if (clinic != null) {
    body = body
        .replaceFirst('$clinic ออกใบส่งตัวให้ · ', '')
        .replaceFirst(' · $clinic', '');
  }
  body = body
      .replaceFirst(' · ถ้าเวลาใหม่ไม่สะดวก ยกเลิกหรือขอนัดใหม่ได้', '')
      .replaceFirst(' · ขอนัดใหม่ได้', '');
  final parts = body.split(' — ');
  final lines = [
    parts.first,
    // the old time, or why the clinic said no; other endings are hints
    for (final p in parts.skip(1))
      if (p.startsWith('เปลี่ยนจาก') || p.startsWith('เหตุผล')) p,
  ];
  // a clinic reminder has the time in its title:
  // "เตือนนัด: โมจิ อา. 20 ธ.ค. 11:30"
  final lead = 'เตือนนัด: $pet ';
  if (n.kind == 'appointment_reminder' &&
      n.refType == 'appointment' &&
      n.title.startsWith(lead)) {
    lines[0] = '${n.title.substring(lead.length)} · ${lines[0]}';
  }
  final detail = lines.where((l) => l.isNotEmpty).join('\n');
  return (title: '$pet · $headline', detail: detail.isEmpty ? null : detail);
}
