// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Pawbean';

  @override
  String get retry => 'Retry';

  @override
  String get cancel => 'Cancel';

  @override
  String get ok => 'OK';

  @override
  String get save => 'Save';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get close => 'Close';

  @override
  String get seeAll => 'See all';

  @override
  String get required => 'Required';

  @override
  String get optional => 'optional';

  @override
  String get saved => 'Saved';

  @override
  String get deleted => 'Deleted';

  @override
  String get unitKg => 'kg';

  @override
  String get errorNetwork =>
      'Cannot reach the server. Check your connection and try again.';

  @override
  String get errorServer => 'Server error. Please try again later.';

  @override
  String get errorUnknown => 'Something went wrong. Please try again.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get languageThai => 'ไทย';

  @override
  String get languagePickTitle => 'Choose a language';

  @override
  String get languageThaiSub => 'Thai';

  @override
  String get languageEnglishSub => 'อังกฤษ';

  @override
  String get languageLaterNote =>
      'You can change this later in More › Settings & privacy › Language.';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsPrivacyGroup => 'Settings & privacy';

  @override
  String get notifySettingsTitle => 'Notification settings';

  @override
  String get notifySettingsIntro => 'Choose what Pawbean tells you about';

  @override
  String get privacyCenter => 'Privacy centre';

  @override
  String get signInSecurity => 'Password & sign-in';

  @override
  String get aboutApp => 'About the app';

  @override
  String get deleteAccount => 'Delete account';

  @override
  String get deleteAccountSub => 'Delete your account and data for good';

  @override
  String get deleteWarn =>
      'This cannot be undone, and you can no longer sign in with this account.';

  @override
  String get deleteGoneTitle => 'What will be deleted';

  @override
  String get deleteGone1 => 'Your account, name, e-mail, phone and password';

  @override
  String get deleteGone2 =>
      'Pets you added yourself, profile photos and weights';

  @override
  String get deleteGone3 =>
      'Outside-clinic appointments, vaccines and slip photos';

  @override
  String get deleteGone4 =>
      'Unused referrals, notifications and linked devices';

  @override
  String get deleteKeptTitle => 'What clinics keep';

  @override
  String get deleteKept1 =>
      'Treatments, vaccines and bills a clinic recorded (the clinic\'s medical records — ask the clinic directly to delete them)';

  @override
  String get deleteUnderstand => 'I understand this cannot be undone';

  @override
  String get continueAction => 'Continue';

  @override
  String get deleteFinalTitle => 'Final confirmation';

  @override
  String deleteTypeHint(String word) {
    return 'Type $word to confirm';
  }

  @override
  String get deleteWord => 'DELETE';

  @override
  String get deleteConfirmLabel => 'Confirmation';

  @override
  String get deleteAccountForever => 'Delete account forever';

  @override
  String get deletedTitle => 'Account deleted';

  @override
  String get deletedBody =>
      'Your data has been removed from Pawbean.\nThank you for using it.';

  @override
  String get backToLogin => 'Back to sign in';

  @override
  String get loginTitle => 'For pet owners';

  @override
  String get email => 'E-mail';

  @override
  String get password => 'Password';

  @override
  String get newPassword => 'New password';

  @override
  String get confirmPassword => 'Confirm password';

  @override
  String get loginButton => 'Sign in';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get noAccount => 'No account yet?';

  @override
  String get registerLink => 'Sign up';

  @override
  String get invalidEmail => 'Invalid e-mail address';

  @override
  String get invalidPhone => 'Invalid phone number';

  @override
  String get passwordRule => 'At least 8 characters with letters and digits';

  @override
  String get passwordMismatch => 'Passwords do not match';

  @override
  String get staffAccount =>
      'This is a clinic staff account. Please use the website; this app is for pet owners.';

  @override
  String get sessionExpired => 'Your session has ended. Please sign in again.';

  @override
  String get logout => 'Sign out';

  @override
  String get logoutConfirm => 'Sign out on this device?';

  @override
  String get registerTitle => 'Sign up';

  @override
  String get registerIntro =>
      'Use the e-mail you gave your clinic: your pets\' records there are linked automatically.';

  @override
  String get stepEmail => 'E-mail';

  @override
  String get stepOtp => 'Verify code';

  @override
  String get stepDetails => 'Account details';

  @override
  String stepOf(int n, int total, String name) {
    return 'Step $n of $total · $name';
  }

  @override
  String get sendOtp => 'Send code';

  @override
  String get verifyOtp => 'Verify';

  @override
  String get otpLabel => '6-digit code';

  @override
  String get otpInvalid => 'Enter the 6-digit code';

  @override
  String otpSent(String email) {
    return 'We sent a code to $email (check your spam folder too).';
  }

  @override
  String devOtp(String code) {
    return 'Test server (no e-mail sent): the code is $code';
  }

  @override
  String get changeEmailOrResend => 'Change e-mail / send a new code';

  @override
  String emailVerified(String email) {
    return '$email verified';
  }

  @override
  String get fullName => 'Full name';

  @override
  String get phone => 'Phone';

  @override
  String get acceptPrivacyPrefix => 'I have read and accept the ';

  @override
  String get privacyNotice => 'privacy notice';

  @override
  String get mustAcceptPrivacy =>
      'Please read and accept the privacy notice first.';

  @override
  String get registerButton => 'Create account';

  @override
  String get forgotTitle => 'Forgot password';

  @override
  String get forgotIntro =>
      'Enter your account e-mail and we will send a code to set a new password.';

  @override
  String get forgotOtpNote =>
      'If this e-mail has an account, a code is on its way.';

  @override
  String get resetSignsOutOthers => 'Other devices will be signed out.';

  @override
  String get saveNewPassword => 'Set new password';

  @override
  String get consentTitle => 'Privacy notice';

  @override
  String get consentBody =>
      'Please read and accept the current privacy notice to continue. It explains what we keep, why, and your rights under Thailand\'s PDPA.';

  @override
  String get readPrivacyNotice => 'Read the privacy notice';

  @override
  String get acceptPrivacy => 'I have read and accept';

  @override
  String get consentDecline =>
      'If you do not accept, you can ask for your account to be deleted (contact details in the notice).';

  @override
  String get navHome => 'Home';

  @override
  String get navPets => 'Pets';

  @override
  String get navAppointments => 'Appointments';

  @override
  String get navMore => 'More';

  @override
  String homeGreeting(String name) {
    return 'Hello, $name';
  }

  @override
  String get homeUpcoming => 'Upcoming appointments';

  @override
  String get homeNoUpcoming => 'No upcoming appointments';

  @override
  String get homeMyPets => 'My pets';

  @override
  String get seeHistory => 'See full history';

  @override
  String get historyShort => 'History';

  @override
  String inDays(int n) {
    return 'in $n days';
  }

  @override
  String get dueToday => 'Today';

  @override
  String get dueTomorrow => 'Tomorrow';

  @override
  String ageYM(int y, int m) {
    return '$y y $m mo';
  }

  @override
  String ageY(int y) {
    return '$y years';
  }

  @override
  String ageM(int m) {
    return '$m months';
  }

  @override
  String clinicsCount(int n) {
    return '$n clinics';
  }

  @override
  String homeLinkedCount(int n) {
    return 'Linked clinics: $n';
  }

  @override
  String get openProfile => 'Open profile';

  @override
  String get homeNoClinic =>
      'Your account is not linked to a clinic yet — give the clinic counter the e-mail or phone you signed up with. Meanwhile you can add pets and outside appointments yourself.';

  @override
  String homeLinkedClinics(String names) {
    return 'Linked clinics: $names';
  }

  @override
  String homeOutcomePending(int count) {
    return '$count outside appointment(s) waiting for you to say whether you went';
  }

  @override
  String homeSuggestions(int count) {
    return '$count record(s) may be the same animal — tap to check';
  }

  @override
  String get quickBook => 'Book';

  @override
  String get quickAddPet => 'Add pet';

  @override
  String get speciesDog => 'Dog';

  @override
  String get speciesCat => 'Cat';

  @override
  String get speciesRabbit => 'Rabbit';

  @override
  String get speciesBird => 'Bird';

  @override
  String get speciesOther => 'Other';

  @override
  String get sexMale => 'Male';

  @override
  String get sexFemale => 'Female';

  @override
  String get sexUnknown => 'Unknown';

  @override
  String get typeCheckup => 'Check-up';

  @override
  String get typeVaccine => 'Vaccination';

  @override
  String get typeFollowup => 'Follow-up';

  @override
  String get typeSurgery => 'Surgery';

  @override
  String get typeGrooming => 'Grooming';

  @override
  String get statusPending => 'Awaiting clinic';

  @override
  String get statusConfirmed => 'Confirmed';

  @override
  String get statusCheckedIn => 'Checked in';

  @override
  String get statusCompleted => 'Completed';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get statusNoShow => 'No-show';

  @override
  String get statusScheduled => 'Scheduled';

  @override
  String get statusDone => 'Attended';

  @override
  String get statusMissed => 'Missed';

  @override
  String get petsEmpty =>
      'No pets yet. Add one yourself, or wait for your clinic to link its records.';

  @override
  String get addPet => 'Add pet';

  @override
  String get editPet => 'Edit pet';

  @override
  String get atHome => 'At home';

  @override
  String get addedByMe => 'Added by me';

  @override
  String get petName => 'Pet name';

  @override
  String get species => 'Species';

  @override
  String get breed => 'Breed';

  @override
  String get sex => 'Sex';

  @override
  String get neutered => 'Neutered';

  @override
  String get birthDate => 'Date of birth';

  @override
  String get color => 'Colour';

  @override
  String get note => 'Note';

  @override
  String get deceased => 'Deceased';

  @override
  String get notSet => 'Not set';

  @override
  String deletePetConfirm(String name) {
    return 'Delete $name? Weights you recorded for it are deleted too. Clinic records are not affected.';
  }

  @override
  String get homePetNote =>
      'Pets and photos you add are kept in your account only; no clinic sees them.';

  @override
  String get clinicPetNote => 'Clinic record — changes are made at the clinic.';

  @override
  String get recordsFrom => 'Records from';

  @override
  String get tabVisits => 'Visits';

  @override
  String get tabVaccines => 'Vaccines';

  @override
  String get tabAppointments => 'Appointments';

  @override
  String get tabWeights => 'Weight';

  @override
  String get noVisits => 'No visits yet';

  @override
  String get noVaccines => 'No vaccinations yet';

  @override
  String get noAppointments => 'No appointments';

  @override
  String get noWeights => 'No weights yet';

  @override
  String nextDue(String date) {
    return 'Next due $date';
  }

  @override
  String doseNo(int n) {
    return 'Dose $n';
  }

  @override
  String get recordedByMe => 'Recorded by me';

  @override
  String get addWeight => 'Add weight';

  @override
  String get weightKg => 'Weight (kg)';

  @override
  String get measuredOn => 'Date weighed';

  @override
  String get invalidNumber => 'Enter a valid number';

  @override
  String get deleteWeightConfirm => 'Delete this weight?';

  @override
  String get weightAtClinicNote =>
      'A weight added to a clinic record is kept with that clinic.';

  @override
  String get weightRecord => 'Keep with';

  @override
  String latestWeight(String kg) {
    return 'Latest $kg';
  }

  @override
  String get suggestionTitle => 'May be the same animal';

  @override
  String suggestionBody(String a, String b) {
    return '$a and $b have the same name and species. Same animal? If so the app shows them together (nothing is copied and no clinic is told).';
  }

  @override
  String get suggestionYes => 'Yes, same animal';

  @override
  String get suggestionNo => 'No';

  @override
  String get linkedDone => 'Linked';

  @override
  String get unlink => 'Unlink';

  @override
  String unlinkConfirm(String place) {
    return 'Unlink $place? Nothing is deleted; it is just no longer shown together.';
  }

  @override
  String get linkSameAs => 'Same animal as…';

  @override
  String get linkPickTitle => 'Choose the same animal';

  @override
  String get linkNoOthers => 'No other animal of the same species';

  @override
  String sourcesCount(int n) {
    return '$n sources';
  }

  @override
  String sourcesMenu(int n) {
    return 'Sources ($n)…';
  }

  @override
  String get sourcesMenuSub => 'Referral · unlink · delete';

  @override
  String sourcesTitle(String name) {
    return 'Where $name\'s records come from';
  }

  @override
  String sourcesSub(int n) {
    return 'Records from $n places, shown together here';
  }

  @override
  String sourceVisits(int n, String date) {
    return '$n visits · last $date';
  }

  @override
  String get sourceNoVisits => 'No visits yet';

  @override
  String get sourceHome => 'At home · added by you';

  @override
  String get sourceHomeSub => 'Weights and details you recorded';

  @override
  String get sourceRefer => 'Issue referral / move history';

  @override
  String get unlinkShort => 'Unlink';

  @override
  String unlinkTitle(String place, String name) {
    return 'Unlink “$place” from $name?';
  }

  @override
  String get unlinkPointSeparate =>
      'Records from here will show as a separate animal';

  @override
  String get unlinkPointKept => 'Nothing is deleted';

  @override
  String unlinkPointRelink(String action) {
    return 'You can link them again later with “$action”';
  }

  @override
  String deleteHomeTitle(String name) {
    return 'Delete $name that you added?';
  }

  @override
  String get deleteHomePointGone =>
      'Weights and details you recorded are deleted for good and cannot be restored';

  @override
  String get deleteHomePointKept => 'Clinic records are not affected';

  @override
  String get deleteForever => 'Delete for good';

  @override
  String get billsTitle => 'Bills';

  @override
  String get billsPaid => 'Paid';

  @override
  String get billsOpen => 'Unpaid';

  @override
  String billsCount(int n) {
    return '$n bills';
  }

  @override
  String get billsEmpty => 'No bills yet';

  @override
  String get billsAllClinics => 'All clinics';

  @override
  String get billsLimitNote => 'Showing the latest 50 bills per clinic';

  @override
  String baht(String amount) {
    return '฿$amount';
  }

  @override
  String get tabResults => 'Results';

  @override
  String get examRecord => 'Examination notes';

  @override
  String get vitalTemp => 'Temperature';

  @override
  String get vitalPulse => 'Heart rate /min';

  @override
  String get vitalBreath => 'Breaths /min';

  @override
  String latestOn(String date) {
    return 'Latest, $date';
  }

  @override
  String weightUpSince(String kg, String date) {
    return 'Up $kg since $date';
  }

  @override
  String weightDownSince(String kg, String date) {
    return 'Down $kg since $date';
  }

  @override
  String vaccinesInYear(String year) {
    return 'Given in $year';
  }

  @override
  String get addVaccineShort => 'Add vaccine';

  @override
  String get bookShort => 'Book';

  @override
  String vaccineTimeFor(String name) {
    return 'Time for $name';
  }

  @override
  String vaccineSoonFor(String name) {
    return '$name is due soon';
  }

  @override
  String get vaccineBooked => 'Vaccination booked';

  @override
  String get vaccineWaiting => 'Requested, awaiting the clinic';

  @override
  String get vaccineBookAgain => 'Vaccination missed';

  @override
  String vaccineApptPassed(String date) {
    return 'The $date appointment has passed with no dose recorded';
  }

  @override
  String vaccineApptCancelled(String date) {
    return 'The $date appointment was cancelled';
  }

  @override
  String get bookVaccineFull => 'Book a vaccination';

  @override
  String get bookAgain => 'Book again';

  @override
  String filesCount(int n) {
    return '$n items';
  }

  @override
  String get fileCatRapid => 'Rapid test';

  @override
  String get fileCatImaging => 'X-ray / ultrasound';

  @override
  String get fileCatMicroscopy => 'Microscopy';

  @override
  String get fileCatProgression => 'Progress photo';

  @override
  String get tabFiles => 'Images & results';

  @override
  String get noFiles => 'The clinic has not shared any images or results';

  @override
  String get fileOpening => 'Opening the file…';

  @override
  String get fileNoApp => 'No app on this phone can open this file type';

  @override
  String get billPdf => 'View PDF';

  @override
  String get fileCatExam => 'Exam';

  @override
  String get fileCatProcedure => 'Procedure';

  @override
  String get fileCatLab => 'Lab result';

  @override
  String get fileCatGrooming => 'Grooming';

  @override
  String get fileCatOther => 'Other';

  @override
  String get petPhotoAdd => 'Add a photo';

  @override
  String get petPhotoAddSub => 'Optional, you can add it later';

  @override
  String get petPhotoClear => 'Remove photo';

  @override
  String get petSavedPhotoFailed =>
      'Pet saved, but the photo was not uploaded. Tap the photo to try again.';

  @override
  String get petNameHint => 'e.g. Mali';

  @override
  String get breedHint => 'e.g. Scottish Fold';

  @override
  String get homeVaccinesDue => 'Vaccines due soon';

  @override
  String vaccineDueOn(String date) {
    return 'Due $date';
  }

  @override
  String vaccineOverdue(String date) {
    return 'Overdue since $date';
  }

  @override
  String get bookVaccine => 'Book';

  @override
  String get addOutsideVaccine => 'Add a vaccine from another clinic';

  @override
  String get outsideVaccineIntro =>
      'For vaccines given at a clinic outside this system. Kept in your account only.';

  @override
  String get vaccineName => 'Vaccine';

  @override
  String get vaccineGivenOn => 'Date given';

  @override
  String get vaccineNextDueOptional => 'Next dose due (optional)';

  @override
  String get vaccineNextAfterGiven =>
      'The next dose must be after the date given';

  @override
  String deleteOutsideVaccineTitle(String name) {
    return 'Delete the $name record?';
  }

  @override
  String get deleteOutsideVaccinePoint =>
      'Only the record you added is deleted. It cannot be restored.';

  @override
  String get securitySection => 'Security';

  @override
  String get changePassword => 'Change password';

  @override
  String get setPassword => 'Set a password';

  @override
  String get noPasswordYet => 'No password yet (signed in with Google)';

  @override
  String get currentPassword => 'Current password';

  @override
  String get passwordChanged => 'Password changed';

  @override
  String get googleAccount => 'Google account';

  @override
  String get googleLinked => 'Linked';

  @override
  String get googleNotLinked => 'Not linked';

  @override
  String googleLinkHint(String email) {
    return 'Tap to link the Google account $email';
  }

  @override
  String get googleLinkDone =>
      'Google account linked. You can sign in with Google next time.';

  @override
  String get googleNotConfigured =>
      'Google sign-in is not set up on the server.';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get orDivider => 'or';

  @override
  String get googleSignupTitle => 'Sign up with Google';

  @override
  String get googleSignupIntro =>
      'This Google account has no Pawbean account yet. Enter your name and phone to create one (clinics use the phone number to link your account).';

  @override
  String petPhotoTitle(String pet) {
    return '$pet\'s profile photo';
  }

  @override
  String get petPhotoWhere => 'Only you see this photo. Clinics don\'t.';

  @override
  String get petPhotoChange => 'Change photo';

  @override
  String get petPhotoView => 'View photo';

  @override
  String get petPhotoTake => 'Take a photo';

  @override
  String get petPhotoPick => 'Choose from gallery';

  @override
  String get petPhotoDelete => 'Remove photo';

  @override
  String get petPhotoSaved => 'Photo updated';

  @override
  String get petPhotoDeleted => 'Photo removed';

  @override
  String petPhotoDeleteTitle(String pet) {
    return 'Remove $pet\'s profile photo?';
  }

  @override
  String get petPhotoDeleteLoss =>
      'The photo is deleted. It cannot be restored.';

  @override
  String get petPhotoDeleteSafe =>
      'Medical history and other details stay as they are';

  @override
  String get allergiesTitle => 'Drug allergies / cautions';

  @override
  String get moveHistory => 'Move history to another clinic';

  @override
  String moveHistoryFrom(String clinic) {
    return 'Issue a referral from $clinic';
  }

  @override
  String moveHistoryBody(String pet, String clinic) {
    return 'You get a code and QR to show at the new clinic so it can import $pet\'s history from $clinic. $clinic is told.';
  }

  @override
  String get moveHistoryIssue => 'Issue referral';

  @override
  String get visitTitle => 'Visit details';

  @override
  String get doctor => 'Vet';

  @override
  String get chiefComplaint => 'Reason for visit';

  @override
  String get symptoms => 'Symptoms';

  @override
  String get examination => 'Examination';

  @override
  String get diagnosis => 'Diagnosis';

  @override
  String get procedures => 'Procedures';

  @override
  String get plan => 'Plan';

  @override
  String get advice => 'Advice';

  @override
  String get prescriptions => 'Medicines';

  @override
  String get vitals => 'Vital signs';

  @override
  String temperature(String v) {
    return 'Temperature $v °C';
  }

  @override
  String heartRate(String v) {
    return 'Heart rate $v /min';
  }

  @override
  String respRate(String v) {
    return 'Breathing $v /min';
  }

  @override
  String get visitNotFound => 'Visit details not found';

  @override
  String get upcoming => 'Upcoming';

  @override
  String get past => 'Past';

  @override
  String get apptEmptyUpcoming => 'No upcoming appointments';

  @override
  String get apptEmptyPast => 'No past appointments';

  @override
  String get newAppointment => 'New';

  @override
  String get bookClinic => 'Book with my clinic';

  @override
  String get bookClinicSub => 'Send a request; the clinic confirms';

  @override
  String get addExternal => 'Record a clinic appointment';

  @override
  String get addExternalSub =>
      'A clinic not on Pawbean; kept in your account only';

  @override
  String get scanSlip => 'Scan an appointment slip';

  @override
  String get scanSlipSub => 'Take a photo; AI fills the form';

  @override
  String get outsideClinic => 'Outside clinic';

  @override
  String get cancelAppt => 'Cancel appointment';

  @override
  String get cancelApptConfirm =>
      'Cancel this appointment? The clinic is told.';

  @override
  String get cancelReason => 'Reason (optional)';

  @override
  String get apptCancelled => 'Appointment cancelled';

  @override
  String get keepAppt => 'Keep';

  @override
  String get outcomeAsk => 'Did you go to this appointment?';

  @override
  String get outcomeYes => 'I went';

  @override
  String get outcomeNo => 'I did not go';

  @override
  String get outcomeVaccinesNote =>
      'The vaccines of this appointment are added to the vaccine history (recorded by you).';

  @override
  String get deleteApptConfirm => 'Delete this appointment?';

  @override
  String get clinic => 'Clinic';

  @override
  String get pet => 'Pet';

  @override
  String get date => 'Date';

  @override
  String get time => 'Time';

  @override
  String get timeOptional => 'Time (optional)';

  @override
  String get apptType => 'Type';

  @override
  String get reason => 'Reason';

  @override
  String get anyDoctor => 'Any vet';

  @override
  String get bookSent => 'Request sent — waiting for the clinic to confirm';

  @override
  String get bookNeedsClinic =>
      'Link your account at a clinic counter first (give them your e-mail or phone).';

  @override
  String get noPetsAtClinic => 'No pets registered at this clinic';

  @override
  String get pickTime => 'Choose a time';

  @override
  String get pickDate => 'Choose a date';

  @override
  String get timeInPast => 'Choose a time in the future';

  @override
  String get clinicName => 'Clinic name';

  @override
  String get clinicPhone => 'Clinic phone';

  @override
  String get clinicHn => 'HN at the clinic';

  @override
  String get vaccinesList => 'Vaccines (comma separated)';

  @override
  String get linkToPet => 'For which pet';

  @override
  String get noPetLink => 'Not linked — type a name';

  @override
  String get externalSaved => 'Appointment saved';

  @override
  String get externalNote =>
      'Appointments you record are kept in your account only. No clinic sees them, even one on Pawbean.';

  @override
  String get clinicInSystem => 'On Pawbean';

  @override
  String get clinicMatched =>
      'Linked to this clinic on Pawbean · the clinic won\'t see it';

  @override
  String get editAppointment => 'Edit appointment';

  @override
  String get slipPhoto => 'Slip photo';

  @override
  String get scanTakePhoto => 'Take photo';

  @override
  String get scanPickGallery => 'Choose from gallery';

  @override
  String get scanUploading => 'Uploading the photo…';

  @override
  String get scanReading => 'AI is reading the slip; this can take 1–2 minutes';

  @override
  String get scanNotAvailable =>
      'AI reading is not set up on the server — fill in the form yourself; the photo stays attached.';

  @override
  String get scanAttachOnly =>
      'Photo not sent to AI — please fill in the form; the photo stays attached.';

  @override
  String get scanFailed =>
      'Could not read the slip — fill in the form yourself; the photo is attached.';

  @override
  String get scanNothing =>
      'No appointment found in the photo — fill it in yourself.';

  @override
  String scanPickOne(int count) {
    return 'Found $count appointments in the photo — choose one';
  }

  @override
  String get scanFilled =>
      'Filled in from the slip — please check before saving.';

  @override
  String get scanUncertain => 'AI was unsure — please check';

  @override
  String get aiConsentTitle => 'Allow AI to read slip photos';

  @override
  String aiConsentBody(String provider) {
    return '• The slip photo is sent to $provider to be read. It is processed abroad (mostly in the USA) and may be kept under the provider\'s own policy.\n• The photo may show your name, the pet\'s name, HN and the clinic\'s phone — hidden photo data (such as GPS) is removed before sending.\n• Without consent you can still save the appointment (photo attached, filled in by hand). Withdraw any time in More › Privacy.';
  }

  @override
  String get aiConsentDecline => 'No — attach the photo only';

  @override
  String get aiConsentAccept => 'Agree and choose photo';

  @override
  String get aiProviderUnknown => 'the AI provider';

  @override
  String get referralPdf => 'Open the referral PDF';

  @override
  String get referralSent => 'Records sent with this referral';

  @override
  String get referralSentNote =>
      'Saved when the referral was issued; the new clinic sees exactly this';

  @override
  String referralSentSummary(int visits, int vaccines, int files) {
    return '$visits visits · $vaccines vaccines · $files images/results';
  }

  @override
  String get referralsTitle => 'Referrals';

  @override
  String get referralsEmpty =>
      'No referrals yet — issue one from a pet\'s page.';

  @override
  String referralFrom(String clinic) {
    return 'From $clinic';
  }

  @override
  String referralTo(String clinic) {
    return 'Received by $clinic';
  }

  @override
  String referralExpires(String date) {
    return 'Valid until $date';
  }

  @override
  String get referralShow =>
      'Let the new clinic scan this QR or enter the code below.';

  @override
  String get referralCode => 'Referral code';

  @override
  String get referralCopied => 'Code copied';

  @override
  String get referralWaiting => 'Waiting for a clinic';

  @override
  String get referralClaimed => 'Being checked by the clinic';

  @override
  String get referralAccepted => 'Accepted';

  @override
  String get referralRejected => 'Rejected';

  @override
  String get referralExpired => 'Expired';

  @override
  String referralRejectReason(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get byOwner => 'Issued by me';

  @override
  String get byClinic => 'Issued by the clinic';

  @override
  String get notificationsTitle => 'Notifications';

  @override
  String get notificationsEmpty => 'No notifications';

  @override
  String get notifLatest => 'Latest';

  @override
  String get notifNew => 'New';

  @override
  String get notifView => 'View';

  @override
  String get notifAllPets => 'All pets';

  @override
  String get notifFilter => 'Filter by type';

  @override
  String get notifFilterAll => 'All';

  @override
  String get notifFilterVaccine => 'Vaccines';

  @override
  String get notifFilterAppointment => 'Appointments';

  @override
  String get notifFilterReferral => 'Referrals';

  @override
  String get notifNoneHere => 'Nothing here';

  @override
  String get notifVaccineTime => 'Time for a vaccine';

  @override
  String notifOverdueDays(int n) {
    return '$n days overdue';
  }

  @override
  String get notifApptCreated => 'Appointment made';

  @override
  String get notifApptConfirmed => 'Appointment confirmed';

  @override
  String get notifApptCancelled => 'Appointment cancelled';

  @override
  String get notifApptRescheduled => 'Appointment moved';

  @override
  String get notifApptRejected => 'Appointment declined';

  @override
  String get notifApptReminder => 'Appointment soon';

  @override
  String get notifFollowup => 'Did you go?';

  @override
  String get notifVaccineSoon => 'Vaccine due soon';

  @override
  String get notifVaccineOverdue => 'Vaccine overdue';

  @override
  String get notifReferralReady => 'Referral ready';

  @override
  String get notifReferralAccepted => 'Records accepted';

  @override
  String get notifReferralRejected => 'Records declined';

  @override
  String get historyTitle => 'All medical history';

  @override
  String get profileSection => 'Account';

  @override
  String get editProfile => 'Edit profile';

  @override
  String get profileTitle => 'Profile';

  @override
  String get profileOpen => 'View and edit profile';

  @override
  String profileSince(String date) {
    return 'Using Pawbean since $date';
  }

  @override
  String get profilePhotoPrivate => 'Only you see this photo. Clinics don\'t.';

  @override
  String get profileStatPets => 'Pets';

  @override
  String get profileStatClinics => 'Linked clinics';

  @override
  String get profileStatUpcoming => 'Upcoming';

  @override
  String get profileEmailLogin => 'E-mail · used to sign in';

  @override
  String get profileEmailLocked =>
      'Your e-mail is how you sign in, so it can\'t be changed.';

  @override
  String get profileEmailLockedShort => 'Can\'t be changed';

  @override
  String get profileGoogleOn => 'You can sign in with Google';

  @override
  String get profileGoogleOff => 'Not linked';

  @override
  String get profileClinicNote =>
      'Changes here don\'t update what your clinics keep on file. If your number changes, let your clinic know too.';

  @override
  String get profileNoPhone => 'No phone number';

  @override
  String get avatarTitle => 'Profile photo';

  @override
  String get avatarChange => 'Change photo';

  @override
  String get avatarDeleteTitle => 'Remove your profile photo?';

  @override
  String get avatarDeleteLoss => 'The photo is deleted. It cannot be restored.';

  @override
  String get avatarDeleteSafe =>
      'Your account and pets\' details stay as they are';

  @override
  String get avatarDelete => 'Remove profile photo';

  @override
  String get linkedClinicsTitle => 'Linked clinics';

  @override
  String get noLinkedClinics => 'Not linked to a clinic yet';

  @override
  String hnAt(String hn) {
    return 'HN $hn';
  }

  @override
  String get notifySection => 'Notifications';

  @override
  String get prefAppointmentUpdates =>
      'When the clinic confirms or changes an appointment';

  @override
  String get prefAppointmentReminder => 'Remind me before appointments';

  @override
  String get prefReminderHours => 'Remind me';

  @override
  String hoursBefore(int n) {
    return '$n hours before';
  }

  @override
  String get prefVaccineReminder => 'Vaccine due reminders';

  @override
  String get prefEmail => 'Also by e-mail';

  @override
  String get prefPush => 'Phone notifications';

  @override
  String get pushBlocked =>
      'Notifications for this app are off in the phone\'s settings';

  @override
  String get pushAskTitle => 'Get notifications on this phone';

  @override
  String get pushAskBody =>
      'When a clinic confirms or changes an appointment, before appointments, and when a vaccine is due.\n\nYou can change this later in More → Settings & privacy.';

  @override
  String get pushAllow => 'Allow';

  @override
  String get pushLater => 'Not now';

  @override
  String get pushView => 'View';

  @override
  String get pushJustNow => 'just now';

  @override
  String get privacySection => 'Privacy';

  @override
  String get aiScanSetting => 'Let AI read slip photos';

  @override
  String get aiScanSettingSub =>
      'Photos are sent to an AI provider abroad to fill in forms';

  @override
  String get aboutSection => 'App';
}
