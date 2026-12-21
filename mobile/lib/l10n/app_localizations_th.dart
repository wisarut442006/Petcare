// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Thai (`th`).
class AppLocalizationsTh extends AppLocalizations {
  AppLocalizationsTh([String locale = 'th']) : super(locale);

  @override
  String get appTitle => 'Pawbean';

  @override
  String get retry => 'ลองอีกครั้ง';

  @override
  String get cancel => 'ยกเลิก';

  @override
  String get ok => 'ตกลง';

  @override
  String get save => 'บันทึก';

  @override
  String get delete => 'ลบ';

  @override
  String get edit => 'แก้ไข';

  @override
  String get close => 'ปิด';

  @override
  String get seeAll => 'ดูทั้งหมด';

  @override
  String get required => 'กรุณากรอกช่องนี้';

  @override
  String get optional => 'ไม่บังคับ';

  @override
  String get saved => 'บันทึกแล้ว';

  @override
  String get deleted => 'ลบแล้ว';

  @override
  String get unitKg => 'กก.';

  @override
  String get errorNetwork =>
      'เชื่อมต่อเซิร์ฟเวอร์ไม่ได้ ตรวจสอบอินเทอร์เน็ตแล้วลองอีกครั้ง';

  @override
  String get errorServer => 'เซิร์ฟเวอร์ขัดข้อง กรุณาลองใหม่ภายหลัง';

  @override
  String get errorUnknown => 'เกิดข้อผิดพลาด กรุณาลองใหม่';

  @override
  String get settingsTitle => 'ตั้งค่า';

  @override
  String get settingsLanguage => 'ภาษา';

  @override
  String get languageThai => 'ไทย';

  @override
  String get languagePickTitle => 'เลือกภาษา';

  @override
  String get languageThaiSub => 'Thai';

  @override
  String get languageEnglishSub => 'อังกฤษ';

  @override
  String get languageLaterNote =>
      'เปลี่ยนภายหลังได้ที่ เพิ่มเติม › การตั้งค่าและความเป็นส่วนตัว › ภาษา';

  @override
  String get languageEnglish => 'English';

  @override
  String get settingsPrivacyGroup => 'การตั้งค่าและความเป็นส่วนตัว';

  @override
  String get notifySettingsTitle => 'ตั้งค่าการแจ้งเตือน';

  @override
  String get notifySettingsIntro => 'เลือกเรื่องที่อยากให้ Pawbean แจ้ง';

  @override
  String get privacyCenter => 'ศูนย์ความเป็นส่วนตัว';

  @override
  String get signInSecurity => 'รหัสผ่านและการเข้าสู่ระบบ';

  @override
  String get aboutApp => 'เกี่ยวกับแอป';

  @override
  String get deleteAccount => 'ลบบัญชี';

  @override
  String get deleteAccountSub => 'ลบบัญชีและข้อมูลของคุณถาวร';

  @override
  String get deleteWarn =>
      'ลบแล้วกู้คืนไม่ได้ และเข้าสู่ระบบด้วยบัญชีนี้ไม่ได้อีก';

  @override
  String get deleteGoneTitle => 'สิ่งที่จะถูกลบ';

  @override
  String get deleteGone1 => 'บัญชี ชื่อ อีเมล เบอร์โทร และรหัสผ่าน';

  @override
  String get deleteGone2 => 'สัตว์เลี้ยงที่บันทึกเอง รูปโปรไฟล์ และน้ำหนัก';

  @override
  String get deleteGone3 => 'นัดหมายและวัคซีนนอกคลินิก รูปสลิป';

  @override
  String get deleteGone4 =>
      'ใบส่งตัวที่ยังไม่ถูกใช้ การแจ้งเตือน และอุปกรณ์ที่ผูกไว้';

  @override
  String get deleteKeptTitle => 'สิ่งที่คลินิกยังเก็บไว้';

  @override
  String get deleteKept1 =>
      'ประวัติการรักษา วัคซีน และใบเสร็จที่คลินิกบันทึก (เป็นเวชระเบียนของคลินิก ติดต่อคลินิกโดยตรงหากต้องการให้ลบ)';

  @override
  String get deleteUnderstand => 'ฉันเข้าใจว่าลบแล้วกู้คืนไม่ได้';

  @override
  String get continueAction => 'ดำเนินการต่อ';

  @override
  String get deleteFinalTitle => 'ยืนยันครั้งสุดท้าย';

  @override
  String deleteTypeHint(String word) {
    return 'พิมพ์คำว่า $word เพื่อยืนยัน';
  }

  @override
  String get deleteWord => 'ลบบัญชี';

  @override
  String get deleteConfirmLabel => 'คำยืนยัน';

  @override
  String get deleteAccountForever => 'ลบบัญชีถาวร';

  @override
  String get deletedTitle => 'ลบบัญชีแล้ว';

  @override
  String get deletedBody =>
      'ข้อมูลของคุณถูกลบออกจาก Pawbean แล้ว\nขอบคุณที่ใช้บริการ';

  @override
  String get backToLogin => 'กลับหน้าเข้าสู่ระบบ';

  @override
  String get loginTitle => 'แอปสำหรับเจ้าของสัตว์เลี้ยง';

  @override
  String get email => 'อีเมล';

  @override
  String get password => 'รหัสผ่าน';

  @override
  String get newPassword => 'รหัสผ่านใหม่';

  @override
  String get confirmPassword => 'ยืนยันรหัสผ่าน';

  @override
  String get loginButton => 'เข้าสู่ระบบ';

  @override
  String get forgotPassword => 'ลืมรหัสผ่าน?';

  @override
  String get noAccount => 'ยังไม่มีบัญชี?';

  @override
  String get registerLink => 'สมัครสมาชิก';

  @override
  String get invalidEmail => 'รูปแบบอีเมลไม่ถูกต้อง';

  @override
  String get invalidPhone => 'รูปแบบเบอร์โทรศัพท์ไม่ถูกต้อง';

  @override
  String get passwordRule => 'อย่างน้อย 8 ตัวอักษร มีทั้งตัวอักษรและตัวเลข';

  @override
  String get passwordMismatch => 'รหัสผ่านไม่ตรงกัน';

  @override
  String get staffAccount =>
      'บัญชีนี้เป็นบัญชีพนักงานคลินิก กรุณาใช้งานผ่านเว็บไซต์ แอปนี้สำหรับเจ้าของสัตว์เลี้ยง';

  @override
  String get sessionExpired => 'เซสชันหมดอายุ กรุณาเข้าสู่ระบบอีกครั้ง';

  @override
  String get logout => 'ออกจากระบบ';

  @override
  String get logoutConfirm => 'ออกจากระบบบนเครื่องนี้?';

  @override
  String get registerTitle => 'สมัครสมาชิก';

  @override
  String get registerIntro =>
      'สมัครด้วยอีเมลเดียวกับที่ให้ไว้กับคลินิก ระบบจะเชื่อมข้อมูลสัตว์เลี้ยงของคุณจากคลินิกให้อัตโนมัติ';

  @override
  String get stepEmail => 'อีเมล';

  @override
  String get stepOtp => 'ยืนยันรหัส';

  @override
  String get stepDetails => 'ข้อมูลบัญชี';

  @override
  String stepOf(int n, int total, String name) {
    return 'ขั้นที่ $n/$total · $name';
  }

  @override
  String get sendOtp => 'ส่งรหัส OTP';

  @override
  String get verifyOtp => 'ยืนยันรหัส';

  @override
  String get otpLabel => 'รหัส OTP 6 หลัก';

  @override
  String get otpInvalid => 'กรอกรหัส 6 หลัก';

  @override
  String otpSent(String email) {
    return 'ส่งรหัสไปที่ $email แล้ว (อาจอยู่ในโฟลเดอร์สแปม)';
  }

  @override
  String devOtp(String code) {
    return 'เซิร์ฟเวอร์ทดสอบ (ไม่ได้ส่งอีเมล): รหัสคือ $code';
  }

  @override
  String get changeEmailOrResend => 'เปลี่ยนอีเมล / ขอรหัสใหม่';

  @override
  String emailVerified(String email) {
    return 'ยืนยันอีเมล $email แล้ว';
  }

  @override
  String get fullName => 'ชื่อ-นามสกุล';

  @override
  String get phone => 'เบอร์โทรศัพท์';

  @override
  String get acceptPrivacyPrefix => 'ฉันได้อ่านและยอมรับ';

  @override
  String get privacyNotice => 'นโยบายความเป็นส่วนตัว';

  @override
  String get mustAcceptPrivacy =>
      'กรุณาอ่านและยอมรับนโยบายความเป็นส่วนตัวก่อนสมัคร';

  @override
  String get registerButton => 'สมัครและเข้าสู่ระบบ';

  @override
  String get forgotTitle => 'ลืมรหัสผ่าน';

  @override
  String get forgotIntro =>
      'กรอกอีเมลของบัญชี ระบบจะส่งรหัส OTP สำหรับตั้งรหัสผ่านใหม่';

  @override
  String get forgotOtpNote => 'หากอีเมลนี้มีบัญชีอยู่ ระบบได้ส่งรหัสไปแล้ว';

  @override
  String get resetSignsOutOthers =>
      'เครื่องอื่นที่เข้าสู่ระบบไว้จะถูกออกจากระบบ';

  @override
  String get saveNewPassword => 'ตั้งรหัสผ่านใหม่';

  @override
  String get consentTitle => 'นโยบายความเป็นส่วนตัว';

  @override
  String get consentBody =>
      'นโยบายความเป็นส่วนตัวมีฉบับใหม่ กรุณาอ่านและกดยอมรับก่อนใช้งานต่อ นโยบายอธิบายว่าเราเก็บข้อมูลอะไร ใช้ทำอะไร และสิทธิ์ของคุณตาม พ.ร.บ.คุ้มครองข้อมูลส่วนบุคคล';

  @override
  String get readPrivacyNotice => 'อ่านนโยบายความเป็นส่วนตัว';

  @override
  String get acceptPrivacy => 'ฉันได้อ่านและยอมรับ';

  @override
  String get consentDecline =>
      'หากไม่ยอมรับ สามารถติดต่อขอลบบัญชีได้ตามช่องทางในนโยบาย';

  @override
  String get navHome => 'หน้าแรก';

  @override
  String get navPets => 'สัตว์เลี้ยง';

  @override
  String get navAppointments => 'นัดหมาย';

  @override
  String get navMore => 'เพิ่มเติม';

  @override
  String homeGreeting(String name) {
    return 'สวัสดี $name';
  }

  @override
  String get homeUpcoming => 'นัดหมายที่จะถึง';

  @override
  String get homeNoUpcoming => 'ไม่มีนัดหมายที่จะถึง';

  @override
  String get homeMyPets => 'สัตว์เลี้ยงของฉัน';

  @override
  String get seeHistory => 'ดูประวัติทั้งหมด';

  @override
  String get historyShort => 'ประวัติ';

  @override
  String inDays(int n) {
    return 'อีก $n วัน';
  }

  @override
  String get dueToday => 'วันนี้';

  @override
  String get dueTomorrow => 'พรุ่งนี้';

  @override
  String ageYM(int y, int m) {
    return '$y ปี $m เดือน';
  }

  @override
  String ageY(int y) {
    return '$y ปี';
  }

  @override
  String ageM(int m) {
    return '$m เดือน';
  }

  @override
  String clinicsCount(int n) {
    return '$n คลินิก';
  }

  @override
  String homeLinkedCount(int n) {
    return 'ผูกไว้ $n คลินิก';
  }

  @override
  String get openProfile => 'เปิดโปรไฟล์';

  @override
  String get homeNoClinic =>
      'บัญชียังไม่ได้ผูกกับคลินิก — แจ้งอีเมลหรือเบอร์โทรที่ใช้สมัครกับเคาน์เตอร์คลินิก ระหว่างนี้เพิ่มสัตว์เลี้ยงและบันทึกนัดของคลินิกอื่นเองได้';

  @override
  String homeLinkedClinics(String names) {
    return 'คลินิกที่เชื่อมต่อ: $names';
  }

  @override
  String homeOutcomePending(int count) {
    return 'มีนัดคลินิกอื่น $count รายการ รอบอกว่าไปตามนัดหรือไม่';
  }

  @override
  String homeSuggestions(int count) {
    return 'พบ $count รายการที่อาจเป็นสัตว์ตัวเดียวกัน แตะเพื่อตรวจสอบ';
  }

  @override
  String get quickBook => 'จองนัด';

  @override
  String get quickAddPet => 'เพิ่มสัตว์เลี้ยง';

  @override
  String get speciesDog => 'สุนัข';

  @override
  String get speciesCat => 'แมว';

  @override
  String get speciesRabbit => 'กระต่าย';

  @override
  String get speciesBird => 'นก';

  @override
  String get speciesOther => 'อื่น ๆ';

  @override
  String get sexMale => 'ผู้';

  @override
  String get sexFemale => 'เมีย';

  @override
  String get sexUnknown => 'ไม่ระบุ';

  @override
  String get typeCheckup => 'ตรวจทั่วไป';

  @override
  String get typeVaccine => 'ฉีดวัคซีน';

  @override
  String get typeFollowup => 'ติดตามอาการ';

  @override
  String get typeSurgery => 'ผ่าตัด';

  @override
  String get typeGrooming => 'อาบน้ำ-ตัดขน';

  @override
  String get statusPending => 'รอคลินิกยืนยัน';

  @override
  String get statusConfirmed => 'ยืนยันแล้ว';

  @override
  String get statusCheckedIn => 'มาถึงแล้ว';

  @override
  String get statusCompleted => 'เสร็จสิ้น';

  @override
  String get statusCancelled => 'ยกเลิก';

  @override
  String get statusNoShow => 'ไม่มาตามนัด';

  @override
  String get statusScheduled => 'นัดไว้';

  @override
  String get statusDone => 'ไปแล้ว';

  @override
  String get statusMissed => 'ไม่ได้ไป';

  @override
  String get petsEmpty =>
      'ยังไม่มีสัตว์เลี้ยง เพิ่มเองได้ หรือรอคลินิกเชื่อมข้อมูลให้';

  @override
  String get addPet => 'เพิ่มสัตว์เลี้ยง';

  @override
  String get editPet => 'แก้ไขข้อมูลสัตว์เลี้ยง';

  @override
  String get atHome => 'ที่บ้าน';

  @override
  String get addedByMe => 'เพิ่มเอง';

  @override
  String get petName => 'ชื่อสัตว์เลี้ยง';

  @override
  String get species => 'ชนิดสัตว์';

  @override
  String get breed => 'สายพันธุ์';

  @override
  String get sex => 'เพศ';

  @override
  String get neutered => 'ทำหมันแล้ว';

  @override
  String get birthDate => 'วันเกิด';

  @override
  String get color => 'สี';

  @override
  String get note => 'หมายเหตุ';

  @override
  String get deceased => 'เสียชีวิตแล้ว';

  @override
  String get notSet => 'ไม่ระบุ';

  @override
  String deletePetConfirm(String name) {
    return 'ลบ $name? ข้อมูลน้ำหนักที่บันทึกเองจะถูกลบด้วย ข้อมูลของคลินิกไม่ได้รับผลกระทบ';
  }

  @override
  String get homePetNote =>
      'รูปและข้อมูลที่คุณเพิ่มเองเก็บไว้ในบัญชีของคุณเท่านั้น คลินิกไม่เห็น';

  @override
  String get clinicPetNote => 'ข้อมูลของคลินิก แก้ไขได้ที่คลินิก';

  @override
  String get recordsFrom => 'ข้อมูลจาก';

  @override
  String get tabVisits => 'การรักษา';

  @override
  String get tabVaccines => 'วัคซีน';

  @override
  String get tabAppointments => 'นัดหมาย';

  @override
  String get tabWeights => 'น้ำหนัก';

  @override
  String get noVisits => 'ยังไม่มีประวัติการรักษา';

  @override
  String get noVaccines => 'ยังไม่มีประวัติวัคซีน';

  @override
  String get noAppointments => 'ไม่มีนัดหมาย';

  @override
  String get noWeights => 'ยังไม่มีข้อมูลน้ำหนัก';

  @override
  String nextDue(String date) {
    return 'ครั้งถัดไป $date';
  }

  @override
  String doseNo(int n) {
    return 'เข็มที่ $n';
  }

  @override
  String get recordedByMe => 'บันทึกเอง';

  @override
  String get addWeight => 'บันทึกน้ำหนัก';

  @override
  String get weightKg => 'น้ำหนัก (กก.)';

  @override
  String get measuredOn => 'วันที่ชั่ง';

  @override
  String get invalidNumber => 'กรอกตัวเลขที่ถูกต้อง';

  @override
  String get deleteWeightConfirm => 'ลบน้ำหนักนี้?';

  @override
  String get weightAtClinicNote =>
      'น้ำหนักที่บันทึกบนข้อมูลของคลินิกจะเก็บไว้กับคลินิกนั้น';

  @override
  String get weightRecord => 'บันทึกไว้กับ';

  @override
  String latestWeight(String kg) {
    return 'ล่าสุด $kg';
  }

  @override
  String get suggestionTitle => 'อาจเป็นสัตว์ตัวเดียวกัน';

  @override
  String suggestionBody(String a, String b) {
    return '$a และ $b ชื่อและชนิดเดียวกัน เป็นตัวเดียวกันไหม? ถ้าใช่ แอปจะแสดงข้อมูลรวมกัน (ไม่มีการคัดลอกข้อมูลและคลินิกจะไม่รู้)';
  }

  @override
  String get suggestionYes => 'ใช่ ตัวเดียวกัน';

  @override
  String get suggestionNo => 'ไม่ใช่';

  @override
  String get linkedDone => 'รวมข้อมูลแล้ว';

  @override
  String get unlink => 'แยกออกจากกลุ่ม';

  @override
  String unlinkConfirm(String place) {
    return 'แยก $place ออก? ข้อมูลไม่หาย แค่ไม่แสดงรวมกัน';
  }

  @override
  String get linkSameAs => 'เป็นตัวเดียวกับ…';

  @override
  String get linkPickTitle => 'เลือกสัตว์ที่เป็นตัวเดียวกัน';

  @override
  String get linkNoOthers => 'ไม่มีสัตว์ชนิดเดียวกันตัวอื่น';

  @override
  String sourcesCount(int n) {
    return '$n แหล่งข้อมูล';
  }

  @override
  String sourcesMenu(int n) {
    return 'แหล่งข้อมูล ($n)…';
  }

  @override
  String get sourcesMenuSub => 'ใบส่งตัว · แยกออก · ลบ';

  @override
  String sourcesTitle(String name) {
    return 'แหล่งข้อมูลของ $name';
  }

  @override
  String sourcesSub(int n) {
    return 'ประวัติจาก $n ที่ แสดงรวมกันในหน้านี้';
  }

  @override
  String sourceVisits(int n, String date) {
    return '$n ครั้ง · ล่าสุด $date';
  }

  @override
  String get sourceNoVisits => 'ยังไม่มีประวัติการรักษา';

  @override
  String get sourceHome => 'ที่บ้าน · เพิ่มเอง';

  @override
  String get sourceHomeSub => 'น้ำหนักและข้อมูลที่คุณบันทึกเอง';

  @override
  String get sourceRefer => 'ออกใบส่งตัว / ย้ายประวัติ';

  @override
  String get unlinkShort => 'แยกออก';

  @override
  String unlinkTitle(String place, String name) {
    return 'แยก “$place” ออกจาก $name?';
  }

  @override
  String get unlinkPointSeparate =>
      'ประวัติจากที่นี่จะแสดงเป็นสัตว์อีกตัวแยกต่างหาก';

  @override
  String get unlinkPointKept => 'ไม่มีข้อมูลถูกลบ';

  @override
  String unlinkPointRelink(String action) {
    return 'เชื่อมกลับได้ทีหลังที่ “$action”';
  }

  @override
  String deleteHomeTitle(String name) {
    return 'ลบ $name ที่คุณเพิ่มเอง?';
  }

  @override
  String get deleteHomePointGone =>
      'น้ำหนักและข้อมูลที่คุณบันทึกเองจะถูกลบถาวร กู้คืนไม่ได้';

  @override
  String get deleteHomePointKept => 'ประวัติจากคลินิกยังอยู่ครบ';

  @override
  String get deleteForever => 'ลบถาวร';

  @override
  String get billsTitle => 'ใบเสร็จ / ค่ารักษา';

  @override
  String get billsPaid => 'ชำระแล้ว';

  @override
  String get billsOpen => 'รอชำระ';

  @override
  String billsCount(int n) {
    return '$n ใบ';
  }

  @override
  String get billsEmpty => 'ยังไม่มีใบเสร็จ';

  @override
  String get billsAllClinics => 'ทุกคลินิก';

  @override
  String get billsLimitNote => 'แสดง 50 ใบล่าสุดของแต่ละคลินิก';

  @override
  String baht(String amount) {
    return '$amount บาท';
  }

  @override
  String get tabResults => 'ผลตรวจ';

  @override
  String get examRecord => 'บันทึกการตรวจ';

  @override
  String get vitalTemp => 'อุณหภูมิ';

  @override
  String get vitalPulse => 'ชีพจร /นาที';

  @override
  String get vitalBreath => 'หายใจ /นาที';

  @override
  String latestOn(String date) {
    return 'ล่าสุด $date';
  }

  @override
  String weightUpSince(String kg, String date) {
    return 'เพิ่มขึ้น $kg ตั้งแต่ $date';
  }

  @override
  String weightDownSince(String kg, String date) {
    return 'ลดลง $kg ตั้งแต่ $date';
  }

  @override
  String vaccinesInYear(String year) {
    return 'ฉีดแล้ว ปี $year';
  }

  @override
  String get addVaccineShort => 'เพิ่มวัคซีน';

  @override
  String get bookShort => 'จองนัด';

  @override
  String vaccineTimeFor(String name) {
    return 'ถึงเวลาฉีด $name';
  }

  @override
  String vaccineSoonFor(String name) {
    return 'ใกล้ถึงเวลาฉีด $name';
  }

  @override
  String get vaccineBooked => 'มีนัดฉีดวัคซีนแล้ว';

  @override
  String get vaccineWaiting => 'ขอนัดฉีดแล้ว รอคลินิกยืนยัน';

  @override
  String get vaccineBookAgain => 'ยังไม่ได้ฉีดวัคซีนตามนัด';

  @override
  String vaccineApptPassed(String date) {
    return 'เลยนัด $date ไม่มีบันทึกการฉีด';
  }

  @override
  String vaccineApptCancelled(String date) {
    return 'นัดฉีดวันที่ $date ถูกยกเลิก';
  }

  @override
  String get bookVaccineFull => 'จองนัดฉีดวัคซีน';

  @override
  String get bookAgain => 'จองนัดใหม่';

  @override
  String filesCount(int n) {
    return '$n รายการ';
  }

  @override
  String get fileCatRapid => 'ชุดตรวจเร็ว';

  @override
  String get fileCatImaging => 'X-ray / อัลตราซาวด์';

  @override
  String get fileCatMicroscopy => 'กล้องจุลทรรศน์';

  @override
  String get fileCatProgression => 'ติดตามรอยโรค';

  @override
  String get tabFiles => 'รูป / ผลตรวจ';

  @override
  String get noFiles => 'คลินิกยังไม่ได้แชร์รูปหรือผลตรวจ';

  @override
  String get fileOpening => 'กำลังเปิดไฟล์…';

  @override
  String get fileNoApp => 'ไม่พบแอปในเครื่องที่เปิดไฟล์ชนิดนี้ได้';

  @override
  String get billPdf => 'ดู PDF';

  @override
  String get fileCatExam => 'ตรวจร่างกาย';

  @override
  String get fileCatProcedure => 'หัตถการ';

  @override
  String get fileCatLab => 'ผลแล็บ';

  @override
  String get fileCatGrooming => 'อาบน้ำ-ตัดขน';

  @override
  String get fileCatOther => 'อื่น ๆ';

  @override
  String get petPhotoAdd => 'เพิ่มรูปน้อง';

  @override
  String get petPhotoAddSub => 'ไม่บังคับ เพิ่มทีหลังได้';

  @override
  String get petPhotoClear => 'เอารูปออก';

  @override
  String get petSavedPhotoFailed =>
      'บันทึกข้อมูลแล้ว แต่อัปโหลดรูปไม่สำเร็จ แตะที่รูปเพื่อลองใหม่';

  @override
  String get petNameHint => 'เช่น มะลิ';

  @override
  String get breedHint => 'เช่น Scottish Fold';

  @override
  String get homeVaccinesDue => 'วัคซีนที่ใกล้ถึงกำหนด';

  @override
  String vaccineDueOn(String date) {
    return 'ครบกำหนด $date';
  }

  @override
  String vaccineOverdue(String date) {
    return 'เลยกำหนด $date';
  }

  @override
  String get bookVaccine => 'จองนัดฉีด';

  @override
  String get addOutsideVaccine => 'บันทึกวัคซีนจากคลินิกอื่น';

  @override
  String get outsideVaccineIntro =>
      'สำหรับวัคซีนที่ฉีดที่คลินิกนอกระบบ เก็บไว้ในบัญชีของคุณเท่านั้น';

  @override
  String get vaccineName => 'ชื่อวัคซีน';

  @override
  String get vaccineGivenOn => 'วันที่ฉีด';

  @override
  String get vaccineNextDueOptional => 'กำหนดเข็มถัดไป (ไม่บังคับ)';

  @override
  String get vaccineNextAfterGiven => 'กำหนดเข็มถัดไปต้องหลังวันที่ฉีด';

  @override
  String deleteOutsideVaccineTitle(String name) {
    return 'ลบบันทึกวัคซีน $name?';
  }

  @override
  String get deleteOutsideVaccinePoint =>
      'ลบเฉพาะบันทึกที่คุณเพิ่มเอง กู้คืนไม่ได้';

  @override
  String get securitySection => 'ความปลอดภัย';

  @override
  String get changePassword => 'เปลี่ยนรหัสผ่าน';

  @override
  String get setPassword => 'ตั้งรหัสผ่าน';

  @override
  String get noPasswordYet => 'ยังไม่ได้ตั้งรหัสผ่าน (เข้าด้วย Google)';

  @override
  String get currentPassword => 'รหัสผ่านปัจจุบัน';

  @override
  String get passwordChanged => 'เปลี่ยนรหัสผ่านแล้ว';

  @override
  String get googleAccount => 'บัญชี Google';

  @override
  String get googleLinked => 'เชื่อมแล้ว';

  @override
  String get googleNotLinked => 'ยังไม่เชื่อม';

  @override
  String googleLinkHint(String email) {
    return 'แตะเพื่อเชื่อมบัญชี Google ของ $email';
  }

  @override
  String get googleLinkDone =>
      'เชื่อมบัญชี Google แล้ว ครั้งหน้าเข้าสู่ระบบด้วย Google ได้เลย';

  @override
  String get googleNotConfigured =>
      'เซิร์ฟเวอร์ยังไม่ได้ตั้งค่าการเข้าสู่ระบบด้วย Google';

  @override
  String get continueWithGoogle => 'เข้าสู่ระบบด้วย Google';

  @override
  String get orDivider => 'หรือ';

  @override
  String get googleSignupTitle => 'สมัครด้วย Google';

  @override
  String get googleSignupIntro =>
      'บัญชี Google นี้ยังไม่มีบัญชี Pawbean กรอกชื่อและเบอร์โทรเพื่อสร้างบัญชีใหม่ (คลินิกใช้เบอร์โทรผูกบัญชีให้)';

  @override
  String petPhotoTitle(String pet) {
    return 'รูปโปรไฟล์ของ $pet';
  }

  @override
  String get petPhotoWhere => 'รูปนี้เห็นเฉพาะคุณ คลินิกไม่เห็น';

  @override
  String get petPhotoChange => 'เปลี่ยนรูป';

  @override
  String get petPhotoView => 'ดูรูป';

  @override
  String get petPhotoTake => 'ถ่ายรูป';

  @override
  String get petPhotoPick => 'เลือกจากคลังภาพ';

  @override
  String get petPhotoDelete => 'ลบรูป';

  @override
  String get petPhotoSaved => 'อัปเดตรูปแล้ว';

  @override
  String get petPhotoDeleted => 'ลบรูปแล้ว';

  @override
  String petPhotoDeleteTitle(String pet) {
    return 'ลบรูปโปรไฟล์ของ $pet?';
  }

  @override
  String get petPhotoDeleteLoss => 'รูปจะถูกลบ กู้คืนไม่ได้';

  @override
  String get petPhotoDeleteSafe => 'ประวัติการรักษาและข้อมูลอื่นยังอยู่ครบ';

  @override
  String get allergiesTitle => 'ประวัติแพ้ยา / ข้อควรระวัง';

  @override
  String get moveHistory => 'ย้ายประวัติไปคลินิกอื่น';

  @override
  String moveHistoryFrom(String clinic) {
    return 'ออกใบส่งตัวจาก $clinic';
  }

  @override
  String moveHistoryBody(String pet, String clinic) {
    return 'ระบบจะออกรหัสและ QR ให้คุณนำไปแสดงที่คลินิกใหม่ เพื่อให้คลินิกใหม่ดึงประวัติการรักษาของ $pet จาก $clinic ได้ $clinic จะได้รับแจ้ง';
  }

  @override
  String get moveHistoryIssue => 'ออกใบส่งตัว';

  @override
  String get visitTitle => 'รายละเอียดการรักษา';

  @override
  String get doctor => 'แพทย์';

  @override
  String get chiefComplaint => 'อาการที่มา';

  @override
  String get symptoms => 'อาการ';

  @override
  String get examination => 'การตรวจร่างกาย';

  @override
  String get diagnosis => 'การวินิจฉัย';

  @override
  String get procedures => 'หัตถการ';

  @override
  String get plan => 'แผนการรักษา';

  @override
  String get advice => 'คำแนะนำ';

  @override
  String get prescriptions => 'ยาที่ได้รับ';

  @override
  String get vitals => 'สัญญาณชีพ';

  @override
  String temperature(String v) {
    return 'อุณหภูมิ $v °C';
  }

  @override
  String heartRate(String v) {
    return 'ชีพจร $v /นาที';
  }

  @override
  String respRate(String v) {
    return 'การหายใจ $v /นาที';
  }

  @override
  String get visitNotFound => 'ไม่พบรายละเอียดการรักษานี้';

  @override
  String get upcoming => 'ที่จะถึง';

  @override
  String get past => 'ที่ผ่านมา';

  @override
  String get apptEmptyUpcoming => 'ไม่มีนัดหมายที่จะถึง';

  @override
  String get apptEmptyPast => 'ไม่มีนัดหมายที่ผ่านมา';

  @override
  String get newAppointment => 'เพิ่มนัด';

  @override
  String get bookClinic => 'จองนัดกับคลินิก';

  @override
  String get bookClinicSub => 'ส่งคำขอ คลินิกจะยืนยันเวลา';

  @override
  String get addExternal => 'บันทึกนัดของคลินิก';

  @override
  String get addExternalSub =>
      'คลินิกที่ไม่ได้ใช้ระบบนี้ เก็บไว้ในบัญชีคุณเท่านั้น';

  @override
  String get scanSlip => 'สแกนใบนัด';

  @override
  String get scanSlipSub => 'ถ่ายรูปใบนัด ให้ AI กรอกให้';

  @override
  String get outsideClinic => 'คลินิกนอกระบบ';

  @override
  String get cancelAppt => 'ยกเลิกนัด';

  @override
  String get cancelApptConfirm => 'ยกเลิกนัดนี้? คลินิกจะได้รับแจ้ง';

  @override
  String get cancelReason => 'เหตุผล (ไม่บังคับ)';

  @override
  String get apptCancelled => 'ยกเลิกนัดแล้ว';

  @override
  String get keepAppt => 'ไม่ยกเลิก';

  @override
  String get outcomeAsk => 'ไปตามนัดนี้หรือไม่?';

  @override
  String get outcomeYes => 'ไปแล้ว';

  @override
  String get outcomeNo => 'ไม่ได้ไป';

  @override
  String get outcomeVaccinesNote =>
      'วัคซีนในนัดนี้จะถูกบันทึกเป็นประวัติวัคซีน (บันทึกเอง)';

  @override
  String get deleteApptConfirm => 'ลบนัดนี้?';

  @override
  String get clinic => 'คลินิก';

  @override
  String get pet => 'สัตว์เลี้ยง';

  @override
  String get date => 'วันที่';

  @override
  String get time => 'เวลา';

  @override
  String get timeOptional => 'เวลา (ไม่บังคับ)';

  @override
  String get apptType => 'ประเภทนัด';

  @override
  String get reason => 'อาการ / เหตุผล';

  @override
  String get anyDoctor => 'ไม่ระบุแพทย์';

  @override
  String get bookSent => 'ส่งคำขอนัดแล้ว รอคลินิกยืนยัน';

  @override
  String get bookNeedsClinic =>
      'ต้องผูกบัญชีกับคลินิกก่อนจึงจะจองนัดได้ — แจ้งอีเมลหรือเบอร์โทรกับเคาน์เตอร์คลินิก';

  @override
  String get noPetsAtClinic => 'ยังไม่มีสัตว์เลี้ยงที่คลินิกนี้';

  @override
  String get pickTime => 'เลือกเวลา';

  @override
  String get pickDate => 'เลือกวันที่';

  @override
  String get timeInPast => 'เลือกเวลาในอนาคต';

  @override
  String get clinicName => 'ชื่อคลินิก';

  @override
  String get clinicPhone => 'เบอร์โทรคลินิก';

  @override
  String get clinicHn => 'HN ที่คลินิก';

  @override
  String get vaccinesList => 'วัคซีน (คั่นด้วยเครื่องหมายจุลภาค)';

  @override
  String get linkToPet => 'เป็นนัดของ (ผูกกับสัตว์เลี้ยง)';

  @override
  String get noPetLink => 'ไม่ผูก — พิมพ์ชื่อเอง';

  @override
  String get externalSaved => 'บันทึกนัดแล้ว';

  @override
  String get externalNote =>
      'นัดที่บันทึกเองเก็บไว้ในบัญชีของคุณเท่านั้น คลินิกไม่เห็น แม้เป็นคลินิกในระบบ';

  @override
  String get clinicInSystem => 'ในระบบ';

  @override
  String get clinicMatched => 'ผูกกับคลินิกนี้ในระบบ · คลินิกไม่เห็นนัดนี้';

  @override
  String get editAppointment => 'แก้ไขนัด';

  @override
  String get slipPhoto => 'รูปใบนัด';

  @override
  String get scanTakePhoto => 'ถ่ายรูป';

  @override
  String get scanPickGallery => 'เลือกจากคลังรูป';

  @override
  String get scanUploading => 'กำลังอัปโหลดรูป…';

  @override
  String get scanReading => 'AI กำลังอ่านใบนัด อาจใช้เวลา 1–2 นาที';

  @override
  String get scanNotAvailable =>
      'เซิร์ฟเวอร์ยังไม่ได้เปิดการสแกนด้วย AI — กรอกเองได้ รูปจะแนบไว้กับนัด';

  @override
  String get scanAttachOnly =>
      'ไม่ส่งรูปให้ AI อ่าน — กรุณากรอกข้อมูลเอง รูปที่แนบจะเก็บไว้ดูภายหลัง';

  @override
  String get scanFailed => 'อ่านใบนัดไม่สำเร็จ — กรอกเองได้ รูปแนบไว้แล้ว';

  @override
  String get scanNothing => 'ไม่พบข้อมูลนัดในรูป — กรอกเองได้';

  @override
  String scanPickOne(int count) {
    return 'พบ $count นัดในรูป เลือกนัดที่จะบันทึก';
  }

  @override
  String get scanFilled => 'กรอกจากใบนัดแล้ว กรุณาตรวจสอบก่อนบันทึก';

  @override
  String get scanUncertain => 'AI อ่านไม่ชัด กรุณาตรวจสอบ';

  @override
  String get aiConsentTitle => 'ขอความยินยอมให้ AI อ่านรูปใบนัด';

  @override
  String aiConsentBody(String provider) {
    return '• รูปใบนัดจะถูกส่งไปให้ $provider อ่าน ซึ่งประมวลผลที่ต่างประเทศ (ส่วนใหญ่สหรัฐอเมริกา) และอาจเก็บไว้ตามนโยบายของผู้ให้บริการ\n• ในรูปอาจมีชื่อคุณ ชื่อสัตว์ HN และเบอร์คลินิก — ระบบลบข้อมูลแฝงในรูป (เช่น GPS) ก่อนส่ง\n• ไม่ยินยอมก็บันทึกนัดได้ตามปกติ (แนบรูปและกรอกเอง) · ถอนความยินยอมได้ที่แท็บเพิ่มเติม › ความเป็นส่วนตัว';
  }

  @override
  String get aiConsentDecline => 'ไม่ยินยอม — แนบรูปอย่างเดียว';

  @override
  String get aiConsentAccept => 'ยินยอม แล้วเลือกรูป';

  @override
  String get aiProviderUnknown => 'ผู้ให้บริการ AI';

  @override
  String get referralPdf => 'เปิด PDF ใบส่งตัว';

  @override
  String get referralSent => 'ประวัติที่ส่งไปกับใบส่งตัว';

  @override
  String get referralSentNote =>
      'ข้อมูลชุดนี้ถูกบันทึกไว้ตอนออกใบส่งตัว คลินิกใหม่จะเห็นตามนี้';

  @override
  String referralSentSummary(int visits, int vaccines, int files) {
    return 'การรักษา $visits ครั้ง · วัคซีน $vaccines รายการ · รูป/ผลตรวจ $files รายการ';
  }

  @override
  String get referralsTitle => 'ใบส่งตัว / ย้ายประวัติ';

  @override
  String get referralsEmpty => 'ยังไม่มีใบส่งตัว — ออกได้จากหน้าสัตว์เลี้ยง';

  @override
  String referralFrom(String clinic) {
    return 'จาก $clinic';
  }

  @override
  String referralTo(String clinic) {
    return 'รับโดย $clinic';
  }

  @override
  String referralExpires(String date) {
    return 'ใช้ได้ถึง $date';
  }

  @override
  String get referralShow => 'ให้คลินิกใหม่สแกน QR นี้ หรือกรอกรหัสด้านล่าง';

  @override
  String get referralCode => 'รหัสใบส่งตัว';

  @override
  String get referralCopied => 'คัดลอกรหัสแล้ว';

  @override
  String get referralWaiting => 'รอคลินิกใหม่รับ';

  @override
  String get referralClaimed => 'คลินิกใหม่กำลังตรวจสอบ';

  @override
  String get referralAccepted => 'ย้ายประวัติแล้ว';

  @override
  String get referralRejected => 'ถูกปฏิเสธ';

  @override
  String get referralExpired => 'หมดอายุ';

  @override
  String referralRejectReason(String reason) {
    return 'เหตุผล: $reason';
  }

  @override
  String get byOwner => 'ออกโดยฉัน';

  @override
  String get byClinic => 'ออกโดยคลินิก';

  @override
  String get notificationsTitle => 'การแจ้งเตือน';

  @override
  String get notificationsEmpty => 'ยังไม่มีการแจ้งเตือน';

  @override
  String get notifLatest => 'ล่าสุด';

  @override
  String get notifNew => 'ใหม่';

  @override
  String get notifView => 'ดู';

  @override
  String get notifAllPets => 'ทุกตัว';

  @override
  String get notifFilter => 'กรองประเภท';

  @override
  String get notifFilterAll => 'ทั้งหมด';

  @override
  String get notifFilterVaccine => 'วัคซีน';

  @override
  String get notifFilterAppointment => 'นัดหมาย';

  @override
  String get notifFilterReferral => 'ใบส่งตัว';

  @override
  String get notifNoneHere => 'ไม่มีการแจ้งเตือนในส่วนนี้';

  @override
  String get notifVaccineTime => 'ถึงเวลาฉีดวัคซีน';

  @override
  String notifOverdueDays(int n) {
    return 'เลยมา $n วัน';
  }

  @override
  String get notifApptCreated => 'คลินิกนัดหมายให้';

  @override
  String get notifApptConfirmed => 'ยืนยันนัดแล้ว';

  @override
  String get notifApptCancelled => 'นัดถูกยกเลิก';

  @override
  String get notifApptRescheduled => 'นัดเปลี่ยนเวลา';

  @override
  String get notifApptRejected => 'คลินิกรับนัดไม่ได้';

  @override
  String get notifApptReminder => 'ใกล้ถึงนัด';

  @override
  String get notifFollowup => 'ไปตามนัดแล้วหรือยัง?';

  @override
  String get notifVaccineSoon => 'ใกล้ถึงกำหนดวัคซีน';

  @override
  String get notifVaccineOverdue => 'เลยกำหนดวัคซีน';

  @override
  String get notifReferralReady => 'ใบส่งตัวพร้อมแล้ว';

  @override
  String get notifReferralAccepted => 'คลินิกรับประวัติแล้ว';

  @override
  String get notifReferralRejected => 'คลินิกไม่รับประวัติ';

  @override
  String get historyTitle => 'ประวัติการรักษาทั้งหมด';

  @override
  String get profileSection => 'บัญชี';

  @override
  String get editProfile => 'แก้ไขโปรไฟล์';

  @override
  String get profileTitle => 'โปรไฟล์';

  @override
  String get profileOpen => 'ดูและแก้ไขโปรไฟล์';

  @override
  String profileSince(String date) {
    return 'ใช้ Pawbean ตั้งแต่ $date';
  }

  @override
  String get profilePhotoPrivate => 'รูปนี้เห็นเฉพาะคุณ คลินิกไม่เห็น';

  @override
  String get profileStatPets => 'สัตว์เลี้ยง';

  @override
  String get profileStatClinics => 'คลินิกที่เชื่อม';

  @override
  String get profileStatUpcoming => 'นัดที่จะถึง';

  @override
  String get profileEmailLogin => 'อีเมล · ใช้เข้าสู่ระบบ';

  @override
  String get profileEmailLocked => 'อีเมลใช้เข้าสู่ระบบ จึงเปลี่ยนไม่ได้';

  @override
  String get profileEmailLockedShort => 'เปลี่ยนไม่ได้';

  @override
  String get profileGoogleOn => 'เข้าสู่ระบบด้วย Google ได้';

  @override
  String get profileGoogleOff => 'ยังไม่ได้เชื่อม';

  @override
  String get profileClinicNote =>
      'เปลี่ยนในแอปแล้ว ข้อมูลที่คลินิกเก็บไว้จะไม่เปลี่ยนตาม ถ้าย้ายเบอร์ แจ้งคลินิกด้วยนะ';

  @override
  String get profileNoPhone => 'ยังไม่ได้ใส่เบอร์';

  @override
  String get avatarTitle => 'รูปโปรไฟล์';

  @override
  String get avatarChange => 'เปลี่ยนรูป';

  @override
  String get avatarDeleteTitle => 'ลบรูปโปรไฟล์?';

  @override
  String get avatarDeleteLoss => 'รูปจะถูกลบ กู้คืนไม่ได้';

  @override
  String get avatarDeleteSafe => 'บัญชีและข้อมูลสัตว์เลี้ยงยังอยู่ครบ';

  @override
  String get avatarDelete => 'ลบรูปโปรไฟล์';

  @override
  String get linkedClinicsTitle => 'คลินิกที่เชื่อมต่อ';

  @override
  String get noLinkedClinics => 'ยังไม่ได้ผูกกับคลินิก';

  @override
  String hnAt(String hn) {
    return 'HN $hn';
  }

  @override
  String get notifySection => 'การแจ้งเตือน';

  @override
  String get prefAppointmentUpdates => 'เมื่อคลินิกยืนยันหรือเปลี่ยนนัด';

  @override
  String get prefAppointmentReminder => 'เตือนก่อนถึงนัด';

  @override
  String get prefReminderHours => 'เตือนล่วงหน้า';

  @override
  String hoursBefore(int n) {
    return '$n ชั่วโมงก่อน';
  }

  @override
  String get prefVaccineReminder => 'เตือนเมื่อใกล้ถึงกำหนดวัคซีน';

  @override
  String get prefEmail => 'ส่งทางอีเมลด้วย';

  @override
  String get prefPush => 'แจ้งเตือนบนมือถือ';

  @override
  String get pushBlocked => 'การแจ้งเตือนของแอปถูกปิดในการตั้งค่าเครื่อง';

  @override
  String get pushAskTitle => 'รับการแจ้งเตือนบนมือถือ';

  @override
  String get pushAskBody =>
      'แจ้งเมื่อคลินิกยืนยันหรือเปลี่ยนนัด เตือนก่อนถึงนัด และเมื่อใกล้ถึงกำหนดวัคซีน\n\nเปลี่ยนได้ภายหลังที่ เพิ่มเติม → การตั้งค่าและความเป็นส่วนตัว';

  @override
  String get pushAllow => 'อนุญาต';

  @override
  String get pushLater => 'ไว้ทีหลัง';

  @override
  String get pushView => 'ดู';

  @override
  String get pushJustNow => 'เมื่อสักครู่';

  @override
  String get privacySection => 'ความเป็นส่วนตัว';

  @override
  String get aiScanSetting => 'ให้ AI อ่านรูปใบนัด';

  @override
  String get aiScanSettingSub =>
      'ส่งรูปไปยังผู้ให้บริการ AI ต่างประเทศเพื่อกรอกฟอร์ม';

  @override
  String get aboutSection => 'แอป';
}
