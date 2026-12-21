import 'package:material_ui/material_ui.dart' show TimeOfDay;
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';

/// Dates like the web app: Thai shows the Buddhist year (18 ธ.ค. 2569).
class Fmt {
  Fmt(BuildContext context)
    : _lang = Localizations.localeOf(context).languageCode,
      t = AppLocalizations.of(context);

  final String _lang;
  final AppLocalizations t;
  bool get _th => _lang == 'th';

  String date(DateTime? d) {
    if (d == null) return '-';
    final dm = DateFormat('d MMM', _lang).format(d);
    return '$dm ${_th ? d.year + 543 : d.year}';
  }

  /// 24-hour "HH:mm", the way Thai clinics write times.
  static String clock(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String time(DateTime? d) =>
      d == null ? '' : DateFormat('HH:mm', _lang).format(d);

  String dateTime(DateTime? d, {bool hasTime = true}) =>
      d == null ? '-' : (hasTime ? '${date(d)} · ${time(d)}' : date(d));

  /// Weekday + date, for appointment headers: "ศ. 18 ธ.ค. 2569".
  String dayDate(DateTime? d) {
    if (d == null) return '-';
    return '${DateFormat('EEE', _lang).format(d)} ${date(d)}';
  }

  /// Month and year: "ธันวาคม 2569" / "December 2026".
  String monthYear(DateTime d) =>
      '${DateFormat('MMMM', _lang).format(d)} ${_th ? d.year + 543 : d.year}';

  /// The year as people write it: "2569" / "2026".
  String year(DateTime d) => '${_th ? d.year + 543 : d.year}';

  /// Short month name: "ธ.ค." / "Dec".
  String monthShort(DateTime d) => DateFormat('MMM', _lang).format(d);

  /// "3 ปี 2 เดือน" from a birth date; null when unknown or in the future.
  String? age(DateTime? birth) {
    if (birth == null) return null;
    final n = today();
    var months = (n.year - birth.year) * 12 + n.month - birth.month;
    if (n.day < birth.day) months--;
    if (months < 0) return null;
    final y = months ~/ 12, m = months % 12;
    if (y == 0) return t.ageM(m);
    if (m == 0) return t.ageY(y);
    return t.ageYM(y, m);
  }

  /// "วันนี้" / "พรุ่งนี้" / "อีก 4 วัน" until [d]; null when it has passed.
  String? countdown(DateTime? d) {
    if (d == null) return null;
    final days = DateTime(d.year, d.month, d.day).difference(today()).inDays;
    if (days < 0) return null;
    if (days == 0) return t.dueToday;
    if (days == 1) return t.dueTomorrow;
    return t.inDays(days);
  }

  String kg(double v) => '${NumberFormat('0.##', _lang).format(v)} ${t.unitKg}';
  String baht(double v) => t.baht(NumberFormat('#,##0.00', _lang).format(v));

  String fileCategory(String c) => switch (c) {
    'exam' => t.fileCatExam,
    'procedure' => t.fileCatProcedure,
    'lab' => t.fileCatLab,
    'rapid_test' => t.fileCatRapid,
    'imaging' => t.fileCatImaging,
    'microscopy' => t.fileCatMicroscopy,
    'progression' => t.fileCatProgression,
    'grooming' => t.fileCatGrooming,
    _ => t.fileCatOther,
  };

  String species(String? s) => switch (s) {
    'dog' => t.speciesDog,
    'cat' => t.speciesCat,
    'rabbit' => t.speciesRabbit,
    'bird' => t.speciesBird,
    _ => t.speciesOther,
  };

  String sex(String? s) => switch (s) {
    'male' => t.sexMale,
    'female' => t.sexFemale,
    _ => t.sexUnknown,
  };

  String apptType(String? s) => switch (s) {
    'vaccine' => t.typeVaccine,
    'followup' => t.typeFollowup,
    'surgery' => t.typeSurgery,
    'grooming' => t.typeGrooming,
    _ => t.typeCheckup,
  };

  String apptStatus(String? s) => switch (s) {
    'pending' => t.statusPending,
    'confirmed' => t.statusConfirmed,
    'checked_in' => t.statusCheckedIn,
    'completed' => t.statusCompleted,
    'cancelled' => t.statusCancelled,
    'no_show' => t.statusNoShow,
    'scheduled' => t.statusScheduled,
    'done' => t.statusDone,
    'missed' => t.statusMissed,
    _ => s ?? '',
  };

  String referralStatus(String? s, {bool claimed = false}) => switch (s) {
    'pending' => claimed ? t.referralClaimed : t.referralWaiting,
    'accepted' => t.referralAccepted,
    'rejected' => t.referralRejected,
    'expired' => t.referralExpired,
    _ => s ?? '',
  };
}

const speciesKeys = ['dog', 'cat', 'rabbit', 'bird', 'other'];
const sexKeys = ['male', 'female', 'unknown'];
const apptTypeKeys = ['checkup', 'vaccine', 'followup', 'surgery', 'grooming'];

DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}
