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

  String kg(double v) => '${NumberFormat('0.##', _lang).format(v)} ${t.unitKg}';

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

String speciesEmoji(String? s) => switch (s) {
  'dog' => '🐶',
  'cat' => '🐱',
  'rabbit' => '🐰',
  'bird' => '🐦',
  _ => '🐾',
};

DateTime today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}
