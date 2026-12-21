import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_th.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('th'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In th, this message translates to:
  /// **'Pawbean'**
  String get appTitle;

  /// No description provided for @retry.
  ///
  /// In th, this message translates to:
  /// **'ลองอีกครั้ง'**
  String get retry;

  /// No description provided for @cancel.
  ///
  /// In th, this message translates to:
  /// **'ยกเลิก'**
  String get cancel;

  /// No description provided for @ok.
  ///
  /// In th, this message translates to:
  /// **'ตกลง'**
  String get ok;

  /// No description provided for @save.
  ///
  /// In th, this message translates to:
  /// **'บันทึก'**
  String get save;

  /// No description provided for @delete.
  ///
  /// In th, this message translates to:
  /// **'ลบ'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In th, this message translates to:
  /// **'แก้ไข'**
  String get edit;

  /// No description provided for @close.
  ///
  /// In th, this message translates to:
  /// **'ปิด'**
  String get close;

  /// No description provided for @seeAll.
  ///
  /// In th, this message translates to:
  /// **'ดูทั้งหมด'**
  String get seeAll;

  /// No description provided for @required.
  ///
  /// In th, this message translates to:
  /// **'กรุณากรอกช่องนี้'**
  String get required;

  /// No description provided for @optional.
  ///
  /// In th, this message translates to:
  /// **'ไม่บังคับ'**
  String get optional;

  /// No description provided for @saved.
  ///
  /// In th, this message translates to:
  /// **'บันทึกแล้ว'**
  String get saved;

  /// No description provided for @deleted.
  ///
  /// In th, this message translates to:
  /// **'ลบแล้ว'**
  String get deleted;

  /// No description provided for @unitKg.
  ///
  /// In th, this message translates to:
  /// **'กก.'**
  String get unitKg;

  /// No description provided for @errorNetwork.
  ///
  /// In th, this message translates to:
  /// **'เชื่อมต่อเซิร์ฟเวอร์ไม่ได้ ตรวจสอบอินเทอร์เน็ตแล้วลองอีกครั้ง'**
  String get errorNetwork;

  /// No description provided for @errorServer.
  ///
  /// In th, this message translates to:
  /// **'เซิร์ฟเวอร์ขัดข้อง กรุณาลองใหม่ภายหลัง'**
  String get errorServer;

  /// No description provided for @errorUnknown.
  ///
  /// In th, this message translates to:
  /// **'เกิดข้อผิดพลาด กรุณาลองใหม่'**
  String get errorUnknown;

  /// No description provided for @settingsTitle.
  ///
  /// In th, this message translates to:
  /// **'ตั้งค่า'**
  String get settingsTitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In th, this message translates to:
  /// **'ภาษา'**
  String get settingsLanguage;

  /// No description provided for @languageThai.
  ///
  /// In th, this message translates to:
  /// **'ไทย'**
  String get languageThai;

  /// No description provided for @languagePickTitle.
  ///
  /// In th, this message translates to:
  /// **'เลือกภาษา'**
  String get languagePickTitle;

  /// No description provided for @languageThaiSub.
  ///
  /// In th, this message translates to:
  /// **'Thai'**
  String get languageThaiSub;

  /// No description provided for @languageEnglishSub.
  ///
  /// In th, this message translates to:
  /// **'อังกฤษ'**
  String get languageEnglishSub;

  /// No description provided for @languageLaterNote.
  ///
  /// In th, this message translates to:
  /// **'เปลี่ยนภายหลังได้ที่ เพิ่มเติม › การตั้งค่าและความเป็นส่วนตัว › ภาษา'**
  String get languageLaterNote;

  /// No description provided for @languageEnglish.
  ///
  /// In th, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @settingsPrivacyGroup.
  ///
  /// In th, this message translates to:
  /// **'การตั้งค่าและความเป็นส่วนตัว'**
  String get settingsPrivacyGroup;

  /// No description provided for @notifySettingsTitle.
  ///
  /// In th, this message translates to:
  /// **'ตั้งค่าการแจ้งเตือน'**
  String get notifySettingsTitle;

  /// No description provided for @notifySettingsIntro.
  ///
  /// In th, this message translates to:
  /// **'เลือกเรื่องที่อยากให้ Pawbean แจ้ง'**
  String get notifySettingsIntro;

  /// No description provided for @privacyCenter.
  ///
  /// In th, this message translates to:
  /// **'ศูนย์ความเป็นส่วนตัว'**
  String get privacyCenter;

  /// No description provided for @signInSecurity.
  ///
  /// In th, this message translates to:
  /// **'รหัสผ่านและการเข้าสู่ระบบ'**
  String get signInSecurity;

  /// No description provided for @aboutApp.
  ///
  /// In th, this message translates to:
  /// **'เกี่ยวกับแอป'**
  String get aboutApp;

  /// No description provided for @deleteAccount.
  ///
  /// In th, this message translates to:
  /// **'ลบบัญชี'**
  String get deleteAccount;

  /// No description provided for @deleteAccountSub.
  ///
  /// In th, this message translates to:
  /// **'ลบบัญชีและข้อมูลของคุณถาวร'**
  String get deleteAccountSub;

  /// No description provided for @deleteWarn.
  ///
  /// In th, this message translates to:
  /// **'ลบแล้วกู้คืนไม่ได้ และเข้าสู่ระบบด้วยบัญชีนี้ไม่ได้อีก'**
  String get deleteWarn;

  /// No description provided for @deleteGoneTitle.
  ///
  /// In th, this message translates to:
  /// **'สิ่งที่จะถูกลบ'**
  String get deleteGoneTitle;

  /// No description provided for @deleteGone1.
  ///
  /// In th, this message translates to:
  /// **'บัญชี ชื่อ อีเมล เบอร์โทร และรหัสผ่าน'**
  String get deleteGone1;

  /// No description provided for @deleteGone2.
  ///
  /// In th, this message translates to:
  /// **'สัตว์เลี้ยงที่บันทึกเอง รูปโปรไฟล์ และน้ำหนัก'**
  String get deleteGone2;

  /// No description provided for @deleteGone3.
  ///
  /// In th, this message translates to:
  /// **'นัดหมายและวัคซีนนอกคลินิก รูปสลิป'**
  String get deleteGone3;

  /// No description provided for @deleteGone4.
  ///
  /// In th, this message translates to:
  /// **'ใบส่งตัวที่ยังไม่ถูกใช้ การแจ้งเตือน และอุปกรณ์ที่ผูกไว้'**
  String get deleteGone4;

  /// No description provided for @deleteKeptTitle.
  ///
  /// In th, this message translates to:
  /// **'สิ่งที่คลินิกยังเก็บไว้'**
  String get deleteKeptTitle;

  /// No description provided for @deleteKept1.
  ///
  /// In th, this message translates to:
  /// **'ประวัติการรักษา วัคซีน และใบเสร็จที่คลินิกบันทึก (เป็นเวชระเบียนของคลินิก ติดต่อคลินิกโดยตรงหากต้องการให้ลบ)'**
  String get deleteKept1;

  /// No description provided for @deleteUnderstand.
  ///
  /// In th, this message translates to:
  /// **'ฉันเข้าใจว่าลบแล้วกู้คืนไม่ได้'**
  String get deleteUnderstand;

  /// No description provided for @continueAction.
  ///
  /// In th, this message translates to:
  /// **'ดำเนินการต่อ'**
  String get continueAction;

  /// No description provided for @deleteFinalTitle.
  ///
  /// In th, this message translates to:
  /// **'ยืนยันครั้งสุดท้าย'**
  String get deleteFinalTitle;

  /// No description provided for @deleteTypeHint.
  ///
  /// In th, this message translates to:
  /// **'พิมพ์คำว่า {word} เพื่อยืนยัน'**
  String deleteTypeHint(String word);

  /// No description provided for @deleteWord.
  ///
  /// In th, this message translates to:
  /// **'ลบบัญชี'**
  String get deleteWord;

  /// No description provided for @deleteConfirmLabel.
  ///
  /// In th, this message translates to:
  /// **'คำยืนยัน'**
  String get deleteConfirmLabel;

  /// No description provided for @deleteAccountForever.
  ///
  /// In th, this message translates to:
  /// **'ลบบัญชีถาวร'**
  String get deleteAccountForever;

  /// No description provided for @deletedTitle.
  ///
  /// In th, this message translates to:
  /// **'ลบบัญชีแล้ว'**
  String get deletedTitle;

  /// No description provided for @deletedBody.
  ///
  /// In th, this message translates to:
  /// **'ข้อมูลของคุณถูกลบออกจาก Pawbean แล้ว\nขอบคุณที่ใช้บริการ'**
  String get deletedBody;

  /// No description provided for @backToLogin.
  ///
  /// In th, this message translates to:
  /// **'กลับหน้าเข้าสู่ระบบ'**
  String get backToLogin;

  /// No description provided for @loginTitle.
  ///
  /// In th, this message translates to:
  /// **'แอปสำหรับเจ้าของสัตว์เลี้ยง'**
  String get loginTitle;

  /// No description provided for @email.
  ///
  /// In th, this message translates to:
  /// **'อีเมล'**
  String get email;

  /// No description provided for @password.
  ///
  /// In th, this message translates to:
  /// **'รหัสผ่าน'**
  String get password;

  /// No description provided for @newPassword.
  ///
  /// In th, this message translates to:
  /// **'รหัสผ่านใหม่'**
  String get newPassword;

  /// No description provided for @confirmPassword.
  ///
  /// In th, this message translates to:
  /// **'ยืนยันรหัสผ่าน'**
  String get confirmPassword;

  /// No description provided for @loginButton.
  ///
  /// In th, this message translates to:
  /// **'เข้าสู่ระบบ'**
  String get loginButton;

  /// No description provided for @forgotPassword.
  ///
  /// In th, this message translates to:
  /// **'ลืมรหัสผ่าน?'**
  String get forgotPassword;

  /// No description provided for @noAccount.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่มีบัญชี?'**
  String get noAccount;

  /// No description provided for @registerLink.
  ///
  /// In th, this message translates to:
  /// **'สมัครสมาชิก'**
  String get registerLink;

  /// No description provided for @invalidEmail.
  ///
  /// In th, this message translates to:
  /// **'รูปแบบอีเมลไม่ถูกต้อง'**
  String get invalidEmail;

  /// No description provided for @invalidPhone.
  ///
  /// In th, this message translates to:
  /// **'รูปแบบเบอร์โทรศัพท์ไม่ถูกต้อง'**
  String get invalidPhone;

  /// No description provided for @passwordRule.
  ///
  /// In th, this message translates to:
  /// **'อย่างน้อย 8 ตัวอักษร มีทั้งตัวอักษรและตัวเลข'**
  String get passwordRule;

  /// No description provided for @passwordMismatch.
  ///
  /// In th, this message translates to:
  /// **'รหัสผ่านไม่ตรงกัน'**
  String get passwordMismatch;

  /// No description provided for @staffAccount.
  ///
  /// In th, this message translates to:
  /// **'บัญชีนี้เป็นบัญชีพนักงานคลินิก กรุณาใช้งานผ่านเว็บไซต์ แอปนี้สำหรับเจ้าของสัตว์เลี้ยง'**
  String get staffAccount;

  /// No description provided for @sessionExpired.
  ///
  /// In th, this message translates to:
  /// **'เซสชันหมดอายุ กรุณาเข้าสู่ระบบอีกครั้ง'**
  String get sessionExpired;

  /// No description provided for @logout.
  ///
  /// In th, this message translates to:
  /// **'ออกจากระบบ'**
  String get logout;

  /// No description provided for @logoutConfirm.
  ///
  /// In th, this message translates to:
  /// **'ออกจากระบบบนเครื่องนี้?'**
  String get logoutConfirm;

  /// No description provided for @registerTitle.
  ///
  /// In th, this message translates to:
  /// **'สมัครสมาชิก'**
  String get registerTitle;

  /// No description provided for @registerIntro.
  ///
  /// In th, this message translates to:
  /// **'สมัครด้วยอีเมลเดียวกับที่ให้ไว้กับคลินิก ระบบจะเชื่อมข้อมูลสัตว์เลี้ยงของคุณจากคลินิกให้อัตโนมัติ'**
  String get registerIntro;

  /// No description provided for @stepEmail.
  ///
  /// In th, this message translates to:
  /// **'อีเมล'**
  String get stepEmail;

  /// No description provided for @stepOtp.
  ///
  /// In th, this message translates to:
  /// **'ยืนยันรหัส'**
  String get stepOtp;

  /// No description provided for @stepDetails.
  ///
  /// In th, this message translates to:
  /// **'ข้อมูลบัญชี'**
  String get stepDetails;

  /// No description provided for @stepOf.
  ///
  /// In th, this message translates to:
  /// **'ขั้นที่ {n}/{total} · {name}'**
  String stepOf(int n, int total, String name);

  /// No description provided for @sendOtp.
  ///
  /// In th, this message translates to:
  /// **'ส่งรหัส OTP'**
  String get sendOtp;

  /// No description provided for @verifyOtp.
  ///
  /// In th, this message translates to:
  /// **'ยืนยันรหัส'**
  String get verifyOtp;

  /// No description provided for @otpLabel.
  ///
  /// In th, this message translates to:
  /// **'รหัส OTP 6 หลัก'**
  String get otpLabel;

  /// No description provided for @otpInvalid.
  ///
  /// In th, this message translates to:
  /// **'กรอกรหัส 6 หลัก'**
  String get otpInvalid;

  /// No description provided for @otpSent.
  ///
  /// In th, this message translates to:
  /// **'ส่งรหัสไปที่ {email} แล้ว (อาจอยู่ในโฟลเดอร์สแปม)'**
  String otpSent(String email);

  /// No description provided for @devOtp.
  ///
  /// In th, this message translates to:
  /// **'เซิร์ฟเวอร์ทดสอบ (ไม่ได้ส่งอีเมล): รหัสคือ {code}'**
  String devOtp(String code);

  /// No description provided for @changeEmailOrResend.
  ///
  /// In th, this message translates to:
  /// **'เปลี่ยนอีเมล / ขอรหัสใหม่'**
  String get changeEmailOrResend;

  /// No description provided for @emailVerified.
  ///
  /// In th, this message translates to:
  /// **'ยืนยันอีเมล {email} แล้ว'**
  String emailVerified(String email);

  /// No description provided for @fullName.
  ///
  /// In th, this message translates to:
  /// **'ชื่อ-นามสกุล'**
  String get fullName;

  /// No description provided for @phone.
  ///
  /// In th, this message translates to:
  /// **'เบอร์โทรศัพท์'**
  String get phone;

  /// No description provided for @acceptPrivacyPrefix.
  ///
  /// In th, this message translates to:
  /// **'ฉันได้อ่านและยอมรับ'**
  String get acceptPrivacyPrefix;

  /// No description provided for @privacyNotice.
  ///
  /// In th, this message translates to:
  /// **'นโยบายความเป็นส่วนตัว'**
  String get privacyNotice;

  /// No description provided for @mustAcceptPrivacy.
  ///
  /// In th, this message translates to:
  /// **'กรุณาอ่านและยอมรับนโยบายความเป็นส่วนตัวก่อนสมัคร'**
  String get mustAcceptPrivacy;

  /// No description provided for @registerButton.
  ///
  /// In th, this message translates to:
  /// **'สมัครและเข้าสู่ระบบ'**
  String get registerButton;

  /// No description provided for @forgotTitle.
  ///
  /// In th, this message translates to:
  /// **'ลืมรหัสผ่าน'**
  String get forgotTitle;

  /// No description provided for @forgotIntro.
  ///
  /// In th, this message translates to:
  /// **'กรอกอีเมลของบัญชี ระบบจะส่งรหัส OTP สำหรับตั้งรหัสผ่านใหม่'**
  String get forgotIntro;

  /// No description provided for @forgotOtpNote.
  ///
  /// In th, this message translates to:
  /// **'หากอีเมลนี้มีบัญชีอยู่ ระบบได้ส่งรหัสไปแล้ว'**
  String get forgotOtpNote;

  /// No description provided for @resetSignsOutOthers.
  ///
  /// In th, this message translates to:
  /// **'เครื่องอื่นที่เข้าสู่ระบบไว้จะถูกออกจากระบบ'**
  String get resetSignsOutOthers;

  /// No description provided for @saveNewPassword.
  ///
  /// In th, this message translates to:
  /// **'ตั้งรหัสผ่านใหม่'**
  String get saveNewPassword;

  /// No description provided for @consentTitle.
  ///
  /// In th, this message translates to:
  /// **'นโยบายความเป็นส่วนตัว'**
  String get consentTitle;

  /// No description provided for @consentBody.
  ///
  /// In th, this message translates to:
  /// **'นโยบายความเป็นส่วนตัวมีฉบับใหม่ กรุณาอ่านและกดยอมรับก่อนใช้งานต่อ นโยบายอธิบายว่าเราเก็บข้อมูลอะไร ใช้ทำอะไร และสิทธิ์ของคุณตาม พ.ร.บ.คุ้มครองข้อมูลส่วนบุคคล'**
  String get consentBody;

  /// No description provided for @readPrivacyNotice.
  ///
  /// In th, this message translates to:
  /// **'อ่านนโยบายความเป็นส่วนตัว'**
  String get readPrivacyNotice;

  /// No description provided for @acceptPrivacy.
  ///
  /// In th, this message translates to:
  /// **'ฉันได้อ่านและยอมรับ'**
  String get acceptPrivacy;

  /// No description provided for @consentDecline.
  ///
  /// In th, this message translates to:
  /// **'หากไม่ยอมรับ สามารถติดต่อขอลบบัญชีได้ตามช่องทางในนโยบาย'**
  String get consentDecline;

  /// No description provided for @navHome.
  ///
  /// In th, this message translates to:
  /// **'หน้าแรก'**
  String get navHome;

  /// No description provided for @navPets.
  ///
  /// In th, this message translates to:
  /// **'สัตว์เลี้ยง'**
  String get navPets;

  /// No description provided for @navAppointments.
  ///
  /// In th, this message translates to:
  /// **'นัดหมาย'**
  String get navAppointments;

  /// No description provided for @navMore.
  ///
  /// In th, this message translates to:
  /// **'เพิ่มเติม'**
  String get navMore;

  /// No description provided for @homeGreeting.
  ///
  /// In th, this message translates to:
  /// **'สวัสดี {name}'**
  String homeGreeting(String name);

  /// No description provided for @homeUpcoming.
  ///
  /// In th, this message translates to:
  /// **'นัดหมายที่จะถึง'**
  String get homeUpcoming;

  /// No description provided for @homeNoUpcoming.
  ///
  /// In th, this message translates to:
  /// **'ไม่มีนัดหมายที่จะถึง'**
  String get homeNoUpcoming;

  /// No description provided for @homeMyPets.
  ///
  /// In th, this message translates to:
  /// **'สัตว์เลี้ยงของฉัน'**
  String get homeMyPets;

  /// No description provided for @seeHistory.
  ///
  /// In th, this message translates to:
  /// **'ดูประวัติทั้งหมด'**
  String get seeHistory;

  /// No description provided for @historyShort.
  ///
  /// In th, this message translates to:
  /// **'ประวัติ'**
  String get historyShort;

  /// No description provided for @inDays.
  ///
  /// In th, this message translates to:
  /// **'อีก {n} วัน'**
  String inDays(int n);

  /// No description provided for @dueToday.
  ///
  /// In th, this message translates to:
  /// **'วันนี้'**
  String get dueToday;

  /// No description provided for @dueTomorrow.
  ///
  /// In th, this message translates to:
  /// **'พรุ่งนี้'**
  String get dueTomorrow;

  /// No description provided for @ageYM.
  ///
  /// In th, this message translates to:
  /// **'{y} ปี {m} เดือน'**
  String ageYM(int y, int m);

  /// No description provided for @ageY.
  ///
  /// In th, this message translates to:
  /// **'{y} ปี'**
  String ageY(int y);

  /// No description provided for @ageM.
  ///
  /// In th, this message translates to:
  /// **'{m} เดือน'**
  String ageM(int m);

  /// No description provided for @clinicsCount.
  ///
  /// In th, this message translates to:
  /// **'{n} คลินิก'**
  String clinicsCount(int n);

  /// No description provided for @homeLinkedCount.
  ///
  /// In th, this message translates to:
  /// **'ผูกไว้ {n} คลินิก'**
  String homeLinkedCount(int n);

  /// No description provided for @openProfile.
  ///
  /// In th, this message translates to:
  /// **'เปิดโปรไฟล์'**
  String get openProfile;

  /// No description provided for @homeNoClinic.
  ///
  /// In th, this message translates to:
  /// **'บัญชียังไม่ได้ผูกกับคลินิก — แจ้งอีเมลหรือเบอร์โทรที่ใช้สมัครกับเคาน์เตอร์คลินิก ระหว่างนี้เพิ่มสัตว์เลี้ยงและบันทึกนัดของคลินิกอื่นเองได้'**
  String get homeNoClinic;

  /// No description provided for @homeLinkedClinics.
  ///
  /// In th, this message translates to:
  /// **'คลินิกที่เชื่อมต่อ: {names}'**
  String homeLinkedClinics(String names);

  /// No description provided for @homeOutcomePending.
  ///
  /// In th, this message translates to:
  /// **'มีนัดคลินิกอื่น {count} รายการ รอบอกว่าไปตามนัดหรือไม่'**
  String homeOutcomePending(int count);

  /// No description provided for @homeSuggestions.
  ///
  /// In th, this message translates to:
  /// **'พบ {count} รายการที่อาจเป็นสัตว์ตัวเดียวกัน แตะเพื่อตรวจสอบ'**
  String homeSuggestions(int count);

  /// No description provided for @quickBook.
  ///
  /// In th, this message translates to:
  /// **'จองนัด'**
  String get quickBook;

  /// No description provided for @quickAddPet.
  ///
  /// In th, this message translates to:
  /// **'เพิ่มสัตว์เลี้ยง'**
  String get quickAddPet;

  /// No description provided for @speciesDog.
  ///
  /// In th, this message translates to:
  /// **'สุนัข'**
  String get speciesDog;

  /// No description provided for @speciesCat.
  ///
  /// In th, this message translates to:
  /// **'แมว'**
  String get speciesCat;

  /// No description provided for @speciesRabbit.
  ///
  /// In th, this message translates to:
  /// **'กระต่าย'**
  String get speciesRabbit;

  /// No description provided for @speciesBird.
  ///
  /// In th, this message translates to:
  /// **'นก'**
  String get speciesBird;

  /// No description provided for @speciesOther.
  ///
  /// In th, this message translates to:
  /// **'อื่น ๆ'**
  String get speciesOther;

  /// No description provided for @sexMale.
  ///
  /// In th, this message translates to:
  /// **'ผู้'**
  String get sexMale;

  /// No description provided for @sexFemale.
  ///
  /// In th, this message translates to:
  /// **'เมีย'**
  String get sexFemale;

  /// No description provided for @sexUnknown.
  ///
  /// In th, this message translates to:
  /// **'ไม่ระบุ'**
  String get sexUnknown;

  /// No description provided for @typeCheckup.
  ///
  /// In th, this message translates to:
  /// **'ตรวจทั่วไป'**
  String get typeCheckup;

  /// No description provided for @typeVaccine.
  ///
  /// In th, this message translates to:
  /// **'ฉีดวัคซีน'**
  String get typeVaccine;

  /// No description provided for @typeFollowup.
  ///
  /// In th, this message translates to:
  /// **'ติดตามอาการ'**
  String get typeFollowup;

  /// No description provided for @typeSurgery.
  ///
  /// In th, this message translates to:
  /// **'ผ่าตัด'**
  String get typeSurgery;

  /// No description provided for @typeGrooming.
  ///
  /// In th, this message translates to:
  /// **'อาบน้ำ-ตัดขน'**
  String get typeGrooming;

  /// No description provided for @statusPending.
  ///
  /// In th, this message translates to:
  /// **'รอคลินิกยืนยัน'**
  String get statusPending;

  /// No description provided for @statusConfirmed.
  ///
  /// In th, this message translates to:
  /// **'ยืนยันแล้ว'**
  String get statusConfirmed;

  /// No description provided for @statusCheckedIn.
  ///
  /// In th, this message translates to:
  /// **'มาถึงแล้ว'**
  String get statusCheckedIn;

  /// No description provided for @statusCompleted.
  ///
  /// In th, this message translates to:
  /// **'เสร็จสิ้น'**
  String get statusCompleted;

  /// No description provided for @statusCancelled.
  ///
  /// In th, this message translates to:
  /// **'ยกเลิก'**
  String get statusCancelled;

  /// No description provided for @statusNoShow.
  ///
  /// In th, this message translates to:
  /// **'ไม่มาตามนัด'**
  String get statusNoShow;

  /// No description provided for @statusScheduled.
  ///
  /// In th, this message translates to:
  /// **'นัดไว้'**
  String get statusScheduled;

  /// No description provided for @statusDone.
  ///
  /// In th, this message translates to:
  /// **'ไปแล้ว'**
  String get statusDone;

  /// No description provided for @statusMissed.
  ///
  /// In th, this message translates to:
  /// **'ไม่ได้ไป'**
  String get statusMissed;

  /// No description provided for @petsEmpty.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่มีสัตว์เลี้ยง เพิ่มเองได้ หรือรอคลินิกเชื่อมข้อมูลให้'**
  String get petsEmpty;

  /// No description provided for @addPet.
  ///
  /// In th, this message translates to:
  /// **'เพิ่มสัตว์เลี้ยง'**
  String get addPet;

  /// No description provided for @editPet.
  ///
  /// In th, this message translates to:
  /// **'แก้ไขข้อมูลสัตว์เลี้ยง'**
  String get editPet;

  /// No description provided for @atHome.
  ///
  /// In th, this message translates to:
  /// **'ที่บ้าน'**
  String get atHome;

  /// No description provided for @addedByMe.
  ///
  /// In th, this message translates to:
  /// **'เพิ่มเอง'**
  String get addedByMe;

  /// No description provided for @petName.
  ///
  /// In th, this message translates to:
  /// **'ชื่อสัตว์เลี้ยง'**
  String get petName;

  /// No description provided for @species.
  ///
  /// In th, this message translates to:
  /// **'ชนิดสัตว์'**
  String get species;

  /// No description provided for @breed.
  ///
  /// In th, this message translates to:
  /// **'สายพันธุ์'**
  String get breed;

  /// No description provided for @sex.
  ///
  /// In th, this message translates to:
  /// **'เพศ'**
  String get sex;

  /// No description provided for @neutered.
  ///
  /// In th, this message translates to:
  /// **'ทำหมันแล้ว'**
  String get neutered;

  /// No description provided for @birthDate.
  ///
  /// In th, this message translates to:
  /// **'วันเกิด'**
  String get birthDate;

  /// No description provided for @color.
  ///
  /// In th, this message translates to:
  /// **'สี'**
  String get color;

  /// No description provided for @note.
  ///
  /// In th, this message translates to:
  /// **'หมายเหตุ'**
  String get note;

  /// No description provided for @deceased.
  ///
  /// In th, this message translates to:
  /// **'เสียชีวิตแล้ว'**
  String get deceased;

  /// No description provided for @notSet.
  ///
  /// In th, this message translates to:
  /// **'ไม่ระบุ'**
  String get notSet;

  /// No description provided for @deletePetConfirm.
  ///
  /// In th, this message translates to:
  /// **'ลบ {name}? ข้อมูลน้ำหนักที่บันทึกเองจะถูกลบด้วย ข้อมูลของคลินิกไม่ได้รับผลกระทบ'**
  String deletePetConfirm(String name);

  /// No description provided for @homePetNote.
  ///
  /// In th, this message translates to:
  /// **'รูปและข้อมูลที่คุณเพิ่มเองเก็บไว้ในบัญชีของคุณเท่านั้น คลินิกไม่เห็น'**
  String get homePetNote;

  /// No description provided for @clinicPetNote.
  ///
  /// In th, this message translates to:
  /// **'ข้อมูลของคลินิก แก้ไขได้ที่คลินิก'**
  String get clinicPetNote;

  /// No description provided for @recordsFrom.
  ///
  /// In th, this message translates to:
  /// **'ข้อมูลจาก'**
  String get recordsFrom;

  /// No description provided for @tabVisits.
  ///
  /// In th, this message translates to:
  /// **'การรักษา'**
  String get tabVisits;

  /// No description provided for @tabVaccines.
  ///
  /// In th, this message translates to:
  /// **'วัคซีน'**
  String get tabVaccines;

  /// No description provided for @tabAppointments.
  ///
  /// In th, this message translates to:
  /// **'นัดหมาย'**
  String get tabAppointments;

  /// No description provided for @tabWeights.
  ///
  /// In th, this message translates to:
  /// **'น้ำหนัก'**
  String get tabWeights;

  /// No description provided for @noVisits.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่มีประวัติการรักษา'**
  String get noVisits;

  /// No description provided for @noVaccines.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่มีประวัติวัคซีน'**
  String get noVaccines;

  /// No description provided for @noAppointments.
  ///
  /// In th, this message translates to:
  /// **'ไม่มีนัดหมาย'**
  String get noAppointments;

  /// No description provided for @noWeights.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่มีข้อมูลน้ำหนัก'**
  String get noWeights;

  /// No description provided for @nextDue.
  ///
  /// In th, this message translates to:
  /// **'ครั้งถัดไป {date}'**
  String nextDue(String date);

  /// No description provided for @doseNo.
  ///
  /// In th, this message translates to:
  /// **'เข็มที่ {n}'**
  String doseNo(int n);

  /// No description provided for @recordedByMe.
  ///
  /// In th, this message translates to:
  /// **'บันทึกเอง'**
  String get recordedByMe;

  /// No description provided for @addWeight.
  ///
  /// In th, this message translates to:
  /// **'บันทึกน้ำหนัก'**
  String get addWeight;

  /// No description provided for @weightKg.
  ///
  /// In th, this message translates to:
  /// **'น้ำหนัก (กก.)'**
  String get weightKg;

  /// No description provided for @measuredOn.
  ///
  /// In th, this message translates to:
  /// **'วันที่ชั่ง'**
  String get measuredOn;

  /// No description provided for @invalidNumber.
  ///
  /// In th, this message translates to:
  /// **'กรอกตัวเลขที่ถูกต้อง'**
  String get invalidNumber;

  /// No description provided for @deleteWeightConfirm.
  ///
  /// In th, this message translates to:
  /// **'ลบน้ำหนักนี้?'**
  String get deleteWeightConfirm;

  /// No description provided for @weightAtClinicNote.
  ///
  /// In th, this message translates to:
  /// **'น้ำหนักที่บันทึกบนข้อมูลของคลินิกจะเก็บไว้กับคลินิกนั้น'**
  String get weightAtClinicNote;

  /// No description provided for @weightRecord.
  ///
  /// In th, this message translates to:
  /// **'บันทึกไว้กับ'**
  String get weightRecord;

  /// No description provided for @latestWeight.
  ///
  /// In th, this message translates to:
  /// **'ล่าสุด {kg}'**
  String latestWeight(String kg);

  /// No description provided for @suggestionTitle.
  ///
  /// In th, this message translates to:
  /// **'อาจเป็นสัตว์ตัวเดียวกัน'**
  String get suggestionTitle;

  /// No description provided for @suggestionBody.
  ///
  /// In th, this message translates to:
  /// **'{a} และ {b} ชื่อและชนิดเดียวกัน เป็นตัวเดียวกันไหม? ถ้าใช่ แอปจะแสดงข้อมูลรวมกัน (ไม่มีการคัดลอกข้อมูลและคลินิกจะไม่รู้)'**
  String suggestionBody(String a, String b);

  /// No description provided for @suggestionYes.
  ///
  /// In th, this message translates to:
  /// **'ใช่ ตัวเดียวกัน'**
  String get suggestionYes;

  /// No description provided for @suggestionNo.
  ///
  /// In th, this message translates to:
  /// **'ไม่ใช่'**
  String get suggestionNo;

  /// No description provided for @linkedDone.
  ///
  /// In th, this message translates to:
  /// **'รวมข้อมูลแล้ว'**
  String get linkedDone;

  /// No description provided for @unlink.
  ///
  /// In th, this message translates to:
  /// **'แยกออกจากกลุ่ม'**
  String get unlink;

  /// No description provided for @unlinkConfirm.
  ///
  /// In th, this message translates to:
  /// **'แยก {place} ออก? ข้อมูลไม่หาย แค่ไม่แสดงรวมกัน'**
  String unlinkConfirm(String place);

  /// No description provided for @linkSameAs.
  ///
  /// In th, this message translates to:
  /// **'เป็นตัวเดียวกับ…'**
  String get linkSameAs;

  /// No description provided for @linkPickTitle.
  ///
  /// In th, this message translates to:
  /// **'เลือกสัตว์ที่เป็นตัวเดียวกัน'**
  String get linkPickTitle;

  /// No description provided for @linkNoOthers.
  ///
  /// In th, this message translates to:
  /// **'ไม่มีสัตว์ชนิดเดียวกันตัวอื่น'**
  String get linkNoOthers;

  /// No description provided for @sourcesCount.
  ///
  /// In th, this message translates to:
  /// **'{n} แหล่งข้อมูล'**
  String sourcesCount(int n);

  /// No description provided for @sourcesMenu.
  ///
  /// In th, this message translates to:
  /// **'แหล่งข้อมูล ({n})…'**
  String sourcesMenu(int n);

  /// No description provided for @sourcesMenuSub.
  ///
  /// In th, this message translates to:
  /// **'ใบส่งตัว · แยกออก · ลบ'**
  String get sourcesMenuSub;

  /// No description provided for @sourcesTitle.
  ///
  /// In th, this message translates to:
  /// **'แหล่งข้อมูลของ {name}'**
  String sourcesTitle(String name);

  /// No description provided for @sourcesSub.
  ///
  /// In th, this message translates to:
  /// **'ประวัติจาก {n} ที่ แสดงรวมกันในหน้านี้'**
  String sourcesSub(int n);

  /// No description provided for @sourceVisits.
  ///
  /// In th, this message translates to:
  /// **'{n} ครั้ง · ล่าสุด {date}'**
  String sourceVisits(int n, String date);

  /// No description provided for @sourceNoVisits.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่มีประวัติการรักษา'**
  String get sourceNoVisits;

  /// No description provided for @sourceHome.
  ///
  /// In th, this message translates to:
  /// **'ที่บ้าน · เพิ่มเอง'**
  String get sourceHome;

  /// No description provided for @sourceHomeSub.
  ///
  /// In th, this message translates to:
  /// **'น้ำหนักและข้อมูลที่คุณบันทึกเอง'**
  String get sourceHomeSub;

  /// No description provided for @sourceRefer.
  ///
  /// In th, this message translates to:
  /// **'ออกใบส่งตัว / ย้ายประวัติ'**
  String get sourceRefer;

  /// No description provided for @unlinkShort.
  ///
  /// In th, this message translates to:
  /// **'แยกออก'**
  String get unlinkShort;

  /// No description provided for @unlinkTitle.
  ///
  /// In th, this message translates to:
  /// **'แยก “{place}” ออกจาก {name}?'**
  String unlinkTitle(String place, String name);

  /// No description provided for @unlinkPointSeparate.
  ///
  /// In th, this message translates to:
  /// **'ประวัติจากที่นี่จะแสดงเป็นสัตว์อีกตัวแยกต่างหาก'**
  String get unlinkPointSeparate;

  /// No description provided for @unlinkPointKept.
  ///
  /// In th, this message translates to:
  /// **'ไม่มีข้อมูลถูกลบ'**
  String get unlinkPointKept;

  /// No description provided for @unlinkPointRelink.
  ///
  /// In th, this message translates to:
  /// **'เชื่อมกลับได้ทีหลังที่ “{action}”'**
  String unlinkPointRelink(String action);

  /// No description provided for @deleteHomeTitle.
  ///
  /// In th, this message translates to:
  /// **'ลบ {name} ที่คุณเพิ่มเอง?'**
  String deleteHomeTitle(String name);

  /// No description provided for @deleteHomePointGone.
  ///
  /// In th, this message translates to:
  /// **'น้ำหนักและข้อมูลที่คุณบันทึกเองจะถูกลบถาวร กู้คืนไม่ได้'**
  String get deleteHomePointGone;

  /// No description provided for @deleteHomePointKept.
  ///
  /// In th, this message translates to:
  /// **'ประวัติจากคลินิกยังอยู่ครบ'**
  String get deleteHomePointKept;

  /// No description provided for @deleteForever.
  ///
  /// In th, this message translates to:
  /// **'ลบถาวร'**
  String get deleteForever;

  /// No description provided for @billsTitle.
  ///
  /// In th, this message translates to:
  /// **'ใบเสร็จ / ค่ารักษา'**
  String get billsTitle;

  /// No description provided for @billsPaid.
  ///
  /// In th, this message translates to:
  /// **'ชำระแล้ว'**
  String get billsPaid;

  /// No description provided for @billsOpen.
  ///
  /// In th, this message translates to:
  /// **'รอชำระ'**
  String get billsOpen;

  /// No description provided for @billsCount.
  ///
  /// In th, this message translates to:
  /// **'{n} ใบ'**
  String billsCount(int n);

  /// No description provided for @billsEmpty.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่มีใบเสร็จ'**
  String get billsEmpty;

  /// No description provided for @billsAllClinics.
  ///
  /// In th, this message translates to:
  /// **'ทุกคลินิก'**
  String get billsAllClinics;

  /// No description provided for @billsLimitNote.
  ///
  /// In th, this message translates to:
  /// **'แสดง 50 ใบล่าสุดของแต่ละคลินิก'**
  String get billsLimitNote;

  /// No description provided for @baht.
  ///
  /// In th, this message translates to:
  /// **'{amount} บาท'**
  String baht(String amount);

  /// No description provided for @tabResults.
  ///
  /// In th, this message translates to:
  /// **'ผลตรวจ'**
  String get tabResults;

  /// No description provided for @examRecord.
  ///
  /// In th, this message translates to:
  /// **'บันทึกการตรวจ'**
  String get examRecord;

  /// No description provided for @vitalTemp.
  ///
  /// In th, this message translates to:
  /// **'อุณหภูมิ'**
  String get vitalTemp;

  /// No description provided for @vitalPulse.
  ///
  /// In th, this message translates to:
  /// **'ชีพจร /นาที'**
  String get vitalPulse;

  /// No description provided for @vitalBreath.
  ///
  /// In th, this message translates to:
  /// **'หายใจ /นาที'**
  String get vitalBreath;

  /// No description provided for @latestOn.
  ///
  /// In th, this message translates to:
  /// **'ล่าสุด {date}'**
  String latestOn(String date);

  /// No description provided for @weightUpSince.
  ///
  /// In th, this message translates to:
  /// **'เพิ่มขึ้น {kg} ตั้งแต่ {date}'**
  String weightUpSince(String kg, String date);

  /// No description provided for @weightDownSince.
  ///
  /// In th, this message translates to:
  /// **'ลดลง {kg} ตั้งแต่ {date}'**
  String weightDownSince(String kg, String date);

  /// No description provided for @vaccinesInYear.
  ///
  /// In th, this message translates to:
  /// **'ฉีดแล้ว ปี {year}'**
  String vaccinesInYear(String year);

  /// No description provided for @addVaccineShort.
  ///
  /// In th, this message translates to:
  /// **'เพิ่มวัคซีน'**
  String get addVaccineShort;

  /// No description provided for @bookShort.
  ///
  /// In th, this message translates to:
  /// **'จองนัด'**
  String get bookShort;

  /// No description provided for @vaccineTimeFor.
  ///
  /// In th, this message translates to:
  /// **'ถึงเวลาฉีด {name}'**
  String vaccineTimeFor(String name);

  /// No description provided for @vaccineSoonFor.
  ///
  /// In th, this message translates to:
  /// **'ใกล้ถึงเวลาฉีด {name}'**
  String vaccineSoonFor(String name);

  /// No description provided for @vaccineBooked.
  ///
  /// In th, this message translates to:
  /// **'มีนัดฉีดวัคซีนแล้ว'**
  String get vaccineBooked;

  /// No description provided for @vaccineWaiting.
  ///
  /// In th, this message translates to:
  /// **'ขอนัดฉีดแล้ว รอคลินิกยืนยัน'**
  String get vaccineWaiting;

  /// No description provided for @vaccineBookAgain.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่ได้ฉีดวัคซีนตามนัด'**
  String get vaccineBookAgain;

  /// No description provided for @vaccineApptPassed.
  ///
  /// In th, this message translates to:
  /// **'เลยนัด {date} ไม่มีบันทึกการฉีด'**
  String vaccineApptPassed(String date);

  /// No description provided for @vaccineApptCancelled.
  ///
  /// In th, this message translates to:
  /// **'นัดฉีดวันที่ {date} ถูกยกเลิก'**
  String vaccineApptCancelled(String date);

  /// No description provided for @bookVaccineFull.
  ///
  /// In th, this message translates to:
  /// **'จองนัดฉีดวัคซีน'**
  String get bookVaccineFull;

  /// No description provided for @bookAgain.
  ///
  /// In th, this message translates to:
  /// **'จองนัดใหม่'**
  String get bookAgain;

  /// No description provided for @filesCount.
  ///
  /// In th, this message translates to:
  /// **'{n} รายการ'**
  String filesCount(int n);

  /// No description provided for @fileCatRapid.
  ///
  /// In th, this message translates to:
  /// **'ชุดตรวจเร็ว'**
  String get fileCatRapid;

  /// No description provided for @fileCatImaging.
  ///
  /// In th, this message translates to:
  /// **'X-ray / อัลตราซาวด์'**
  String get fileCatImaging;

  /// No description provided for @fileCatMicroscopy.
  ///
  /// In th, this message translates to:
  /// **'กล้องจุลทรรศน์'**
  String get fileCatMicroscopy;

  /// No description provided for @fileCatProgression.
  ///
  /// In th, this message translates to:
  /// **'ติดตามรอยโรค'**
  String get fileCatProgression;

  /// No description provided for @tabFiles.
  ///
  /// In th, this message translates to:
  /// **'รูป / ผลตรวจ'**
  String get tabFiles;

  /// No description provided for @noFiles.
  ///
  /// In th, this message translates to:
  /// **'คลินิกยังไม่ได้แชร์รูปหรือผลตรวจ'**
  String get noFiles;

  /// No description provided for @fileOpening.
  ///
  /// In th, this message translates to:
  /// **'กำลังเปิดไฟล์…'**
  String get fileOpening;

  /// No description provided for @fileNoApp.
  ///
  /// In th, this message translates to:
  /// **'ไม่พบแอปในเครื่องที่เปิดไฟล์ชนิดนี้ได้'**
  String get fileNoApp;

  /// No description provided for @billPdf.
  ///
  /// In th, this message translates to:
  /// **'ดู PDF'**
  String get billPdf;

  /// No description provided for @fileCatExam.
  ///
  /// In th, this message translates to:
  /// **'ตรวจร่างกาย'**
  String get fileCatExam;

  /// No description provided for @fileCatProcedure.
  ///
  /// In th, this message translates to:
  /// **'หัตถการ'**
  String get fileCatProcedure;

  /// No description provided for @fileCatLab.
  ///
  /// In th, this message translates to:
  /// **'ผลแล็บ'**
  String get fileCatLab;

  /// No description provided for @fileCatGrooming.
  ///
  /// In th, this message translates to:
  /// **'อาบน้ำ-ตัดขน'**
  String get fileCatGrooming;

  /// No description provided for @fileCatOther.
  ///
  /// In th, this message translates to:
  /// **'อื่น ๆ'**
  String get fileCatOther;

  /// No description provided for @petPhotoAdd.
  ///
  /// In th, this message translates to:
  /// **'เพิ่มรูปน้อง'**
  String get petPhotoAdd;

  /// No description provided for @petPhotoAddSub.
  ///
  /// In th, this message translates to:
  /// **'ไม่บังคับ เพิ่มทีหลังได้'**
  String get petPhotoAddSub;

  /// No description provided for @petPhotoClear.
  ///
  /// In th, this message translates to:
  /// **'เอารูปออก'**
  String get petPhotoClear;

  /// No description provided for @petSavedPhotoFailed.
  ///
  /// In th, this message translates to:
  /// **'บันทึกข้อมูลแล้ว แต่อัปโหลดรูปไม่สำเร็จ แตะที่รูปเพื่อลองใหม่'**
  String get petSavedPhotoFailed;

  /// No description provided for @petNameHint.
  ///
  /// In th, this message translates to:
  /// **'เช่น มะลิ'**
  String get petNameHint;

  /// No description provided for @breedHint.
  ///
  /// In th, this message translates to:
  /// **'เช่น Scottish Fold'**
  String get breedHint;

  /// No description provided for @homeVaccinesDue.
  ///
  /// In th, this message translates to:
  /// **'วัคซีนที่ใกล้ถึงกำหนด'**
  String get homeVaccinesDue;

  /// No description provided for @vaccineDueOn.
  ///
  /// In th, this message translates to:
  /// **'ครบกำหนด {date}'**
  String vaccineDueOn(String date);

  /// No description provided for @vaccineOverdue.
  ///
  /// In th, this message translates to:
  /// **'เลยกำหนด {date}'**
  String vaccineOverdue(String date);

  /// No description provided for @bookVaccine.
  ///
  /// In th, this message translates to:
  /// **'จองนัดฉีด'**
  String get bookVaccine;

  /// No description provided for @addOutsideVaccine.
  ///
  /// In th, this message translates to:
  /// **'บันทึกวัคซีนจากคลินิกอื่น'**
  String get addOutsideVaccine;

  /// No description provided for @outsideVaccineIntro.
  ///
  /// In th, this message translates to:
  /// **'สำหรับวัคซีนที่ฉีดที่คลินิกนอกระบบ เก็บไว้ในบัญชีของคุณเท่านั้น'**
  String get outsideVaccineIntro;

  /// No description provided for @vaccineName.
  ///
  /// In th, this message translates to:
  /// **'ชื่อวัคซีน'**
  String get vaccineName;

  /// No description provided for @vaccineGivenOn.
  ///
  /// In th, this message translates to:
  /// **'วันที่ฉีด'**
  String get vaccineGivenOn;

  /// No description provided for @vaccineNextDueOptional.
  ///
  /// In th, this message translates to:
  /// **'กำหนดเข็มถัดไป (ไม่บังคับ)'**
  String get vaccineNextDueOptional;

  /// No description provided for @vaccineNextAfterGiven.
  ///
  /// In th, this message translates to:
  /// **'กำหนดเข็มถัดไปต้องหลังวันที่ฉีด'**
  String get vaccineNextAfterGiven;

  /// No description provided for @deleteOutsideVaccineTitle.
  ///
  /// In th, this message translates to:
  /// **'ลบบันทึกวัคซีน {name}?'**
  String deleteOutsideVaccineTitle(String name);

  /// No description provided for @deleteOutsideVaccinePoint.
  ///
  /// In th, this message translates to:
  /// **'ลบเฉพาะบันทึกที่คุณเพิ่มเอง กู้คืนไม่ได้'**
  String get deleteOutsideVaccinePoint;

  /// No description provided for @securitySection.
  ///
  /// In th, this message translates to:
  /// **'ความปลอดภัย'**
  String get securitySection;

  /// No description provided for @changePassword.
  ///
  /// In th, this message translates to:
  /// **'เปลี่ยนรหัสผ่าน'**
  String get changePassword;

  /// No description provided for @setPassword.
  ///
  /// In th, this message translates to:
  /// **'ตั้งรหัสผ่าน'**
  String get setPassword;

  /// No description provided for @noPasswordYet.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่ได้ตั้งรหัสผ่าน (เข้าด้วย Google)'**
  String get noPasswordYet;

  /// No description provided for @currentPassword.
  ///
  /// In th, this message translates to:
  /// **'รหัสผ่านปัจจุบัน'**
  String get currentPassword;

  /// No description provided for @passwordChanged.
  ///
  /// In th, this message translates to:
  /// **'เปลี่ยนรหัสผ่านแล้ว'**
  String get passwordChanged;

  /// No description provided for @googleAccount.
  ///
  /// In th, this message translates to:
  /// **'บัญชี Google'**
  String get googleAccount;

  /// No description provided for @googleLinked.
  ///
  /// In th, this message translates to:
  /// **'เชื่อมแล้ว'**
  String get googleLinked;

  /// No description provided for @googleNotLinked.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่เชื่อม'**
  String get googleNotLinked;

  /// No description provided for @googleLinkHint.
  ///
  /// In th, this message translates to:
  /// **'แตะเพื่อเชื่อมบัญชี Google ของ {email}'**
  String googleLinkHint(String email);

  /// No description provided for @googleLinkDone.
  ///
  /// In th, this message translates to:
  /// **'เชื่อมบัญชี Google แล้ว ครั้งหน้าเข้าสู่ระบบด้วย Google ได้เลย'**
  String get googleLinkDone;

  /// No description provided for @googleNotConfigured.
  ///
  /// In th, this message translates to:
  /// **'เซิร์ฟเวอร์ยังไม่ได้ตั้งค่าการเข้าสู่ระบบด้วย Google'**
  String get googleNotConfigured;

  /// No description provided for @continueWithGoogle.
  ///
  /// In th, this message translates to:
  /// **'เข้าสู่ระบบด้วย Google'**
  String get continueWithGoogle;

  /// No description provided for @orDivider.
  ///
  /// In th, this message translates to:
  /// **'หรือ'**
  String get orDivider;

  /// No description provided for @googleSignupTitle.
  ///
  /// In th, this message translates to:
  /// **'สมัครด้วย Google'**
  String get googleSignupTitle;

  /// No description provided for @googleSignupIntro.
  ///
  /// In th, this message translates to:
  /// **'บัญชี Google นี้ยังไม่มีบัญชี Pawbean กรอกชื่อและเบอร์โทรเพื่อสร้างบัญชีใหม่ (คลินิกใช้เบอร์โทรผูกบัญชีให้)'**
  String get googleSignupIntro;

  /// No description provided for @petPhotoTitle.
  ///
  /// In th, this message translates to:
  /// **'รูปโปรไฟล์ของ {pet}'**
  String petPhotoTitle(String pet);

  /// No description provided for @petPhotoWhere.
  ///
  /// In th, this message translates to:
  /// **'รูปนี้เห็นเฉพาะคุณ คลินิกไม่เห็น'**
  String get petPhotoWhere;

  /// No description provided for @petPhotoChange.
  ///
  /// In th, this message translates to:
  /// **'เปลี่ยนรูป'**
  String get petPhotoChange;

  /// No description provided for @petPhotoView.
  ///
  /// In th, this message translates to:
  /// **'ดูรูป'**
  String get petPhotoView;

  /// No description provided for @petPhotoTake.
  ///
  /// In th, this message translates to:
  /// **'ถ่ายรูป'**
  String get petPhotoTake;

  /// No description provided for @petPhotoPick.
  ///
  /// In th, this message translates to:
  /// **'เลือกจากคลังภาพ'**
  String get petPhotoPick;

  /// No description provided for @petPhotoDelete.
  ///
  /// In th, this message translates to:
  /// **'ลบรูป'**
  String get petPhotoDelete;

  /// No description provided for @petPhotoSaved.
  ///
  /// In th, this message translates to:
  /// **'อัปเดตรูปแล้ว'**
  String get petPhotoSaved;

  /// No description provided for @petPhotoDeleted.
  ///
  /// In th, this message translates to:
  /// **'ลบรูปแล้ว'**
  String get petPhotoDeleted;

  /// No description provided for @petPhotoDeleteTitle.
  ///
  /// In th, this message translates to:
  /// **'ลบรูปโปรไฟล์ของ {pet}?'**
  String petPhotoDeleteTitle(String pet);

  /// No description provided for @petPhotoDeleteLoss.
  ///
  /// In th, this message translates to:
  /// **'รูปจะถูกลบ กู้คืนไม่ได้'**
  String get petPhotoDeleteLoss;

  /// No description provided for @petPhotoDeleteSafe.
  ///
  /// In th, this message translates to:
  /// **'ประวัติการรักษาและข้อมูลอื่นยังอยู่ครบ'**
  String get petPhotoDeleteSafe;

  /// No description provided for @allergiesTitle.
  ///
  /// In th, this message translates to:
  /// **'ประวัติแพ้ยา / ข้อควรระวัง'**
  String get allergiesTitle;

  /// No description provided for @moveHistory.
  ///
  /// In th, this message translates to:
  /// **'ย้ายประวัติไปคลินิกอื่น'**
  String get moveHistory;

  /// No description provided for @moveHistoryFrom.
  ///
  /// In th, this message translates to:
  /// **'ออกใบส่งตัวจาก {clinic}'**
  String moveHistoryFrom(String clinic);

  /// No description provided for @moveHistoryBody.
  ///
  /// In th, this message translates to:
  /// **'ระบบจะออกรหัสและ QR ให้คุณนำไปแสดงที่คลินิกใหม่ เพื่อให้คลินิกใหม่ดึงประวัติการรักษาของ {pet} จาก {clinic} ได้ {clinic} จะได้รับแจ้ง'**
  String moveHistoryBody(String pet, String clinic);

  /// No description provided for @moveHistoryIssue.
  ///
  /// In th, this message translates to:
  /// **'ออกใบส่งตัว'**
  String get moveHistoryIssue;

  /// No description provided for @visitTitle.
  ///
  /// In th, this message translates to:
  /// **'รายละเอียดการรักษา'**
  String get visitTitle;

  /// No description provided for @doctor.
  ///
  /// In th, this message translates to:
  /// **'แพทย์'**
  String get doctor;

  /// No description provided for @chiefComplaint.
  ///
  /// In th, this message translates to:
  /// **'อาการที่มา'**
  String get chiefComplaint;

  /// No description provided for @symptoms.
  ///
  /// In th, this message translates to:
  /// **'อาการ'**
  String get symptoms;

  /// No description provided for @examination.
  ///
  /// In th, this message translates to:
  /// **'การตรวจร่างกาย'**
  String get examination;

  /// No description provided for @diagnosis.
  ///
  /// In th, this message translates to:
  /// **'การวินิจฉัย'**
  String get diagnosis;

  /// No description provided for @procedures.
  ///
  /// In th, this message translates to:
  /// **'หัตถการ'**
  String get procedures;

  /// No description provided for @plan.
  ///
  /// In th, this message translates to:
  /// **'แผนการรักษา'**
  String get plan;

  /// No description provided for @advice.
  ///
  /// In th, this message translates to:
  /// **'คำแนะนำ'**
  String get advice;

  /// No description provided for @prescriptions.
  ///
  /// In th, this message translates to:
  /// **'ยาที่ได้รับ'**
  String get prescriptions;

  /// No description provided for @vitals.
  ///
  /// In th, this message translates to:
  /// **'สัญญาณชีพ'**
  String get vitals;

  /// No description provided for @temperature.
  ///
  /// In th, this message translates to:
  /// **'อุณหภูมิ {v} °C'**
  String temperature(String v);

  /// No description provided for @heartRate.
  ///
  /// In th, this message translates to:
  /// **'ชีพจร {v} /นาที'**
  String heartRate(String v);

  /// No description provided for @respRate.
  ///
  /// In th, this message translates to:
  /// **'การหายใจ {v} /นาที'**
  String respRate(String v);

  /// No description provided for @visitNotFound.
  ///
  /// In th, this message translates to:
  /// **'ไม่พบรายละเอียดการรักษานี้'**
  String get visitNotFound;

  /// No description provided for @upcoming.
  ///
  /// In th, this message translates to:
  /// **'ที่จะถึง'**
  String get upcoming;

  /// No description provided for @past.
  ///
  /// In th, this message translates to:
  /// **'ที่ผ่านมา'**
  String get past;

  /// No description provided for @apptEmptyUpcoming.
  ///
  /// In th, this message translates to:
  /// **'ไม่มีนัดหมายที่จะถึง'**
  String get apptEmptyUpcoming;

  /// No description provided for @apptEmptyPast.
  ///
  /// In th, this message translates to:
  /// **'ไม่มีนัดหมายที่ผ่านมา'**
  String get apptEmptyPast;

  /// No description provided for @newAppointment.
  ///
  /// In th, this message translates to:
  /// **'เพิ่มนัด'**
  String get newAppointment;

  /// No description provided for @bookClinic.
  ///
  /// In th, this message translates to:
  /// **'จองนัดกับคลินิก'**
  String get bookClinic;

  /// No description provided for @bookClinicSub.
  ///
  /// In th, this message translates to:
  /// **'ส่งคำขอ คลินิกจะยืนยันเวลา'**
  String get bookClinicSub;

  /// No description provided for @addExternal.
  ///
  /// In th, this message translates to:
  /// **'บันทึกนัดของคลินิก'**
  String get addExternal;

  /// No description provided for @addExternalSub.
  ///
  /// In th, this message translates to:
  /// **'คลินิกที่ไม่ได้ใช้ระบบนี้ เก็บไว้ในบัญชีคุณเท่านั้น'**
  String get addExternalSub;

  /// No description provided for @scanSlip.
  ///
  /// In th, this message translates to:
  /// **'สแกนใบนัด'**
  String get scanSlip;

  /// No description provided for @scanSlipSub.
  ///
  /// In th, this message translates to:
  /// **'ถ่ายรูปใบนัด ให้ AI กรอกให้'**
  String get scanSlipSub;

  /// No description provided for @outsideClinic.
  ///
  /// In th, this message translates to:
  /// **'คลินิกนอกระบบ'**
  String get outsideClinic;

  /// No description provided for @cancelAppt.
  ///
  /// In th, this message translates to:
  /// **'ยกเลิกนัด'**
  String get cancelAppt;

  /// No description provided for @cancelApptConfirm.
  ///
  /// In th, this message translates to:
  /// **'ยกเลิกนัดนี้? คลินิกจะได้รับแจ้ง'**
  String get cancelApptConfirm;

  /// No description provided for @cancelReason.
  ///
  /// In th, this message translates to:
  /// **'เหตุผล (ไม่บังคับ)'**
  String get cancelReason;

  /// No description provided for @apptCancelled.
  ///
  /// In th, this message translates to:
  /// **'ยกเลิกนัดแล้ว'**
  String get apptCancelled;

  /// No description provided for @keepAppt.
  ///
  /// In th, this message translates to:
  /// **'ไม่ยกเลิก'**
  String get keepAppt;

  /// No description provided for @outcomeAsk.
  ///
  /// In th, this message translates to:
  /// **'ไปตามนัดนี้หรือไม่?'**
  String get outcomeAsk;

  /// No description provided for @outcomeYes.
  ///
  /// In th, this message translates to:
  /// **'ไปแล้ว'**
  String get outcomeYes;

  /// No description provided for @outcomeNo.
  ///
  /// In th, this message translates to:
  /// **'ไม่ได้ไป'**
  String get outcomeNo;

  /// No description provided for @outcomeVaccinesNote.
  ///
  /// In th, this message translates to:
  /// **'วัคซีนในนัดนี้จะถูกบันทึกเป็นประวัติวัคซีน (บันทึกเอง)'**
  String get outcomeVaccinesNote;

  /// No description provided for @deleteApptConfirm.
  ///
  /// In th, this message translates to:
  /// **'ลบนัดนี้?'**
  String get deleteApptConfirm;

  /// No description provided for @clinic.
  ///
  /// In th, this message translates to:
  /// **'คลินิก'**
  String get clinic;

  /// No description provided for @pet.
  ///
  /// In th, this message translates to:
  /// **'สัตว์เลี้ยง'**
  String get pet;

  /// No description provided for @date.
  ///
  /// In th, this message translates to:
  /// **'วันที่'**
  String get date;

  /// No description provided for @time.
  ///
  /// In th, this message translates to:
  /// **'เวลา'**
  String get time;

  /// No description provided for @timeOptional.
  ///
  /// In th, this message translates to:
  /// **'เวลา (ไม่บังคับ)'**
  String get timeOptional;

  /// No description provided for @apptType.
  ///
  /// In th, this message translates to:
  /// **'ประเภทนัด'**
  String get apptType;

  /// No description provided for @reason.
  ///
  /// In th, this message translates to:
  /// **'อาการ / เหตุผล'**
  String get reason;

  /// No description provided for @anyDoctor.
  ///
  /// In th, this message translates to:
  /// **'ไม่ระบุแพทย์'**
  String get anyDoctor;

  /// No description provided for @bookSent.
  ///
  /// In th, this message translates to:
  /// **'ส่งคำขอนัดแล้ว รอคลินิกยืนยัน'**
  String get bookSent;

  /// No description provided for @bookNeedsClinic.
  ///
  /// In th, this message translates to:
  /// **'ต้องผูกบัญชีกับคลินิกก่อนจึงจะจองนัดได้ — แจ้งอีเมลหรือเบอร์โทรกับเคาน์เตอร์คลินิก'**
  String get bookNeedsClinic;

  /// No description provided for @noPetsAtClinic.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่มีสัตว์เลี้ยงที่คลินิกนี้'**
  String get noPetsAtClinic;

  /// No description provided for @pickTime.
  ///
  /// In th, this message translates to:
  /// **'เลือกเวลา'**
  String get pickTime;

  /// No description provided for @pickDate.
  ///
  /// In th, this message translates to:
  /// **'เลือกวันที่'**
  String get pickDate;

  /// No description provided for @timeInPast.
  ///
  /// In th, this message translates to:
  /// **'เลือกเวลาในอนาคต'**
  String get timeInPast;

  /// No description provided for @clinicName.
  ///
  /// In th, this message translates to:
  /// **'ชื่อคลินิก'**
  String get clinicName;

  /// No description provided for @clinicPhone.
  ///
  /// In th, this message translates to:
  /// **'เบอร์โทรคลินิก'**
  String get clinicPhone;

  /// No description provided for @clinicHn.
  ///
  /// In th, this message translates to:
  /// **'HN ที่คลินิก'**
  String get clinicHn;

  /// No description provided for @vaccinesList.
  ///
  /// In th, this message translates to:
  /// **'วัคซีน (คั่นด้วยเครื่องหมายจุลภาค)'**
  String get vaccinesList;

  /// No description provided for @linkToPet.
  ///
  /// In th, this message translates to:
  /// **'เป็นนัดของ (ผูกกับสัตว์เลี้ยง)'**
  String get linkToPet;

  /// No description provided for @noPetLink.
  ///
  /// In th, this message translates to:
  /// **'ไม่ผูก — พิมพ์ชื่อเอง'**
  String get noPetLink;

  /// No description provided for @externalSaved.
  ///
  /// In th, this message translates to:
  /// **'บันทึกนัดแล้ว'**
  String get externalSaved;

  /// No description provided for @externalNote.
  ///
  /// In th, this message translates to:
  /// **'นัดที่บันทึกเองเก็บไว้ในบัญชีของคุณเท่านั้น คลินิกไม่เห็น แม้เป็นคลินิกในระบบ'**
  String get externalNote;

  /// No description provided for @clinicInSystem.
  ///
  /// In th, this message translates to:
  /// **'ในระบบ'**
  String get clinicInSystem;

  /// No description provided for @clinicMatched.
  ///
  /// In th, this message translates to:
  /// **'ผูกกับคลินิกนี้ในระบบ · คลินิกไม่เห็นนัดนี้'**
  String get clinicMatched;

  /// No description provided for @editAppointment.
  ///
  /// In th, this message translates to:
  /// **'แก้ไขนัด'**
  String get editAppointment;

  /// No description provided for @slipPhoto.
  ///
  /// In th, this message translates to:
  /// **'รูปใบนัด'**
  String get slipPhoto;

  /// No description provided for @scanTakePhoto.
  ///
  /// In th, this message translates to:
  /// **'ถ่ายรูป'**
  String get scanTakePhoto;

  /// No description provided for @scanPickGallery.
  ///
  /// In th, this message translates to:
  /// **'เลือกจากคลังรูป'**
  String get scanPickGallery;

  /// No description provided for @scanUploading.
  ///
  /// In th, this message translates to:
  /// **'กำลังอัปโหลดรูป…'**
  String get scanUploading;

  /// No description provided for @scanReading.
  ///
  /// In th, this message translates to:
  /// **'AI กำลังอ่านใบนัด อาจใช้เวลา 1–2 นาที'**
  String get scanReading;

  /// No description provided for @scanNotAvailable.
  ///
  /// In th, this message translates to:
  /// **'เซิร์ฟเวอร์ยังไม่ได้เปิดการสแกนด้วย AI — กรอกเองได้ รูปจะแนบไว้กับนัด'**
  String get scanNotAvailable;

  /// No description provided for @scanAttachOnly.
  ///
  /// In th, this message translates to:
  /// **'ไม่ส่งรูปให้ AI อ่าน — กรุณากรอกข้อมูลเอง รูปที่แนบจะเก็บไว้ดูภายหลัง'**
  String get scanAttachOnly;

  /// No description provided for @scanFailed.
  ///
  /// In th, this message translates to:
  /// **'อ่านใบนัดไม่สำเร็จ — กรอกเองได้ รูปแนบไว้แล้ว'**
  String get scanFailed;

  /// No description provided for @scanNothing.
  ///
  /// In th, this message translates to:
  /// **'ไม่พบข้อมูลนัดในรูป — กรอกเองได้'**
  String get scanNothing;

  /// No description provided for @scanPickOne.
  ///
  /// In th, this message translates to:
  /// **'พบ {count} นัดในรูป เลือกนัดที่จะบันทึก'**
  String scanPickOne(int count);

  /// No description provided for @scanFilled.
  ///
  /// In th, this message translates to:
  /// **'กรอกจากใบนัดแล้ว กรุณาตรวจสอบก่อนบันทึก'**
  String get scanFilled;

  /// No description provided for @scanUncertain.
  ///
  /// In th, this message translates to:
  /// **'AI อ่านไม่ชัด กรุณาตรวจสอบ'**
  String get scanUncertain;

  /// No description provided for @aiConsentTitle.
  ///
  /// In th, this message translates to:
  /// **'ขอความยินยอมให้ AI อ่านรูปใบนัด'**
  String get aiConsentTitle;

  /// No description provided for @aiConsentBody.
  ///
  /// In th, this message translates to:
  /// **'• รูปใบนัดจะถูกส่งไปให้ {provider} อ่าน ซึ่งประมวลผลที่ต่างประเทศ (ส่วนใหญ่สหรัฐอเมริกา) และอาจเก็บไว้ตามนโยบายของผู้ให้บริการ\n• ในรูปอาจมีชื่อคุณ ชื่อสัตว์ HN และเบอร์คลินิก — ระบบลบข้อมูลแฝงในรูป (เช่น GPS) ก่อนส่ง\n• ไม่ยินยอมก็บันทึกนัดได้ตามปกติ (แนบรูปและกรอกเอง) · ถอนความยินยอมได้ที่แท็บเพิ่มเติม › ความเป็นส่วนตัว'**
  String aiConsentBody(String provider);

  /// No description provided for @aiConsentDecline.
  ///
  /// In th, this message translates to:
  /// **'ไม่ยินยอม — แนบรูปอย่างเดียว'**
  String get aiConsentDecline;

  /// No description provided for @aiConsentAccept.
  ///
  /// In th, this message translates to:
  /// **'ยินยอม แล้วเลือกรูป'**
  String get aiConsentAccept;

  /// No description provided for @aiProviderUnknown.
  ///
  /// In th, this message translates to:
  /// **'ผู้ให้บริการ AI'**
  String get aiProviderUnknown;

  /// No description provided for @referralPdf.
  ///
  /// In th, this message translates to:
  /// **'เปิด PDF ใบส่งตัว'**
  String get referralPdf;

  /// No description provided for @referralSent.
  ///
  /// In th, this message translates to:
  /// **'ประวัติที่ส่งไปกับใบส่งตัว'**
  String get referralSent;

  /// No description provided for @referralSentNote.
  ///
  /// In th, this message translates to:
  /// **'ข้อมูลชุดนี้ถูกบันทึกไว้ตอนออกใบส่งตัว คลินิกใหม่จะเห็นตามนี้'**
  String get referralSentNote;

  /// No description provided for @referralSentSummary.
  ///
  /// In th, this message translates to:
  /// **'การรักษา {visits} ครั้ง · วัคซีน {vaccines} รายการ · รูป/ผลตรวจ {files} รายการ'**
  String referralSentSummary(int visits, int vaccines, int files);

  /// No description provided for @referralsTitle.
  ///
  /// In th, this message translates to:
  /// **'ใบส่งตัว / ย้ายประวัติ'**
  String get referralsTitle;

  /// No description provided for @referralsEmpty.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่มีใบส่งตัว — ออกได้จากหน้าสัตว์เลี้ยง'**
  String get referralsEmpty;

  /// No description provided for @referralFrom.
  ///
  /// In th, this message translates to:
  /// **'จาก {clinic}'**
  String referralFrom(String clinic);

  /// No description provided for @referralTo.
  ///
  /// In th, this message translates to:
  /// **'รับโดย {clinic}'**
  String referralTo(String clinic);

  /// No description provided for @referralExpires.
  ///
  /// In th, this message translates to:
  /// **'ใช้ได้ถึง {date}'**
  String referralExpires(String date);

  /// No description provided for @referralShow.
  ///
  /// In th, this message translates to:
  /// **'ให้คลินิกใหม่สแกน QR นี้ หรือกรอกรหัสด้านล่าง'**
  String get referralShow;

  /// No description provided for @referralCode.
  ///
  /// In th, this message translates to:
  /// **'รหัสใบส่งตัว'**
  String get referralCode;

  /// No description provided for @referralCopied.
  ///
  /// In th, this message translates to:
  /// **'คัดลอกรหัสแล้ว'**
  String get referralCopied;

  /// No description provided for @referralWaiting.
  ///
  /// In th, this message translates to:
  /// **'รอคลินิกใหม่รับ'**
  String get referralWaiting;

  /// No description provided for @referralClaimed.
  ///
  /// In th, this message translates to:
  /// **'คลินิกใหม่กำลังตรวจสอบ'**
  String get referralClaimed;

  /// No description provided for @referralAccepted.
  ///
  /// In th, this message translates to:
  /// **'ย้ายประวัติแล้ว'**
  String get referralAccepted;

  /// No description provided for @referralRejected.
  ///
  /// In th, this message translates to:
  /// **'ถูกปฏิเสธ'**
  String get referralRejected;

  /// No description provided for @referralExpired.
  ///
  /// In th, this message translates to:
  /// **'หมดอายุ'**
  String get referralExpired;

  /// No description provided for @referralRejectReason.
  ///
  /// In th, this message translates to:
  /// **'เหตุผล: {reason}'**
  String referralRejectReason(String reason);

  /// No description provided for @byOwner.
  ///
  /// In th, this message translates to:
  /// **'ออกโดยฉัน'**
  String get byOwner;

  /// No description provided for @byClinic.
  ///
  /// In th, this message translates to:
  /// **'ออกโดยคลินิก'**
  String get byClinic;

  /// No description provided for @notificationsTitle.
  ///
  /// In th, this message translates to:
  /// **'การแจ้งเตือน'**
  String get notificationsTitle;

  /// No description provided for @notificationsEmpty.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่มีการแจ้งเตือน'**
  String get notificationsEmpty;

  /// No description provided for @notifLatest.
  ///
  /// In th, this message translates to:
  /// **'ล่าสุด'**
  String get notifLatest;

  /// No description provided for @notifNew.
  ///
  /// In th, this message translates to:
  /// **'ใหม่'**
  String get notifNew;

  /// No description provided for @notifView.
  ///
  /// In th, this message translates to:
  /// **'ดู'**
  String get notifView;

  /// No description provided for @notifAllPets.
  ///
  /// In th, this message translates to:
  /// **'ทุกตัว'**
  String get notifAllPets;

  /// No description provided for @notifFilter.
  ///
  /// In th, this message translates to:
  /// **'กรองประเภท'**
  String get notifFilter;

  /// No description provided for @notifFilterAll.
  ///
  /// In th, this message translates to:
  /// **'ทั้งหมด'**
  String get notifFilterAll;

  /// No description provided for @notifFilterVaccine.
  ///
  /// In th, this message translates to:
  /// **'วัคซีน'**
  String get notifFilterVaccine;

  /// No description provided for @notifFilterAppointment.
  ///
  /// In th, this message translates to:
  /// **'นัดหมาย'**
  String get notifFilterAppointment;

  /// No description provided for @notifFilterReferral.
  ///
  /// In th, this message translates to:
  /// **'ใบส่งตัว'**
  String get notifFilterReferral;

  /// No description provided for @notifNoneHere.
  ///
  /// In th, this message translates to:
  /// **'ไม่มีการแจ้งเตือนในส่วนนี้'**
  String get notifNoneHere;

  /// No description provided for @notifVaccineTime.
  ///
  /// In th, this message translates to:
  /// **'ถึงเวลาฉีดวัคซีน'**
  String get notifVaccineTime;

  /// No description provided for @notifOverdueDays.
  ///
  /// In th, this message translates to:
  /// **'เลยมา {n} วัน'**
  String notifOverdueDays(int n);

  /// No description provided for @notifApptCreated.
  ///
  /// In th, this message translates to:
  /// **'คลินิกนัดหมายให้'**
  String get notifApptCreated;

  /// No description provided for @notifApptConfirmed.
  ///
  /// In th, this message translates to:
  /// **'ยืนยันนัดแล้ว'**
  String get notifApptConfirmed;

  /// No description provided for @notifApptCancelled.
  ///
  /// In th, this message translates to:
  /// **'นัดถูกยกเลิก'**
  String get notifApptCancelled;

  /// No description provided for @notifApptRescheduled.
  ///
  /// In th, this message translates to:
  /// **'นัดเปลี่ยนเวลา'**
  String get notifApptRescheduled;

  /// No description provided for @notifApptRejected.
  ///
  /// In th, this message translates to:
  /// **'คลินิกรับนัดไม่ได้'**
  String get notifApptRejected;

  /// No description provided for @notifApptReminder.
  ///
  /// In th, this message translates to:
  /// **'ใกล้ถึงนัด'**
  String get notifApptReminder;

  /// No description provided for @notifFollowup.
  ///
  /// In th, this message translates to:
  /// **'ไปตามนัดแล้วหรือยัง?'**
  String get notifFollowup;

  /// No description provided for @notifVaccineSoon.
  ///
  /// In th, this message translates to:
  /// **'ใกล้ถึงกำหนดวัคซีน'**
  String get notifVaccineSoon;

  /// No description provided for @notifVaccineOverdue.
  ///
  /// In th, this message translates to:
  /// **'เลยกำหนดวัคซีน'**
  String get notifVaccineOverdue;

  /// No description provided for @notifReferralReady.
  ///
  /// In th, this message translates to:
  /// **'ใบส่งตัวพร้อมแล้ว'**
  String get notifReferralReady;

  /// No description provided for @notifReferralAccepted.
  ///
  /// In th, this message translates to:
  /// **'คลินิกรับประวัติแล้ว'**
  String get notifReferralAccepted;

  /// No description provided for @notifReferralRejected.
  ///
  /// In th, this message translates to:
  /// **'คลินิกไม่รับประวัติ'**
  String get notifReferralRejected;

  /// No description provided for @historyTitle.
  ///
  /// In th, this message translates to:
  /// **'ประวัติการรักษาทั้งหมด'**
  String get historyTitle;

  /// No description provided for @profileSection.
  ///
  /// In th, this message translates to:
  /// **'บัญชี'**
  String get profileSection;

  /// No description provided for @editProfile.
  ///
  /// In th, this message translates to:
  /// **'แก้ไขโปรไฟล์'**
  String get editProfile;

  /// No description provided for @profileTitle.
  ///
  /// In th, this message translates to:
  /// **'โปรไฟล์'**
  String get profileTitle;

  /// No description provided for @profileOpen.
  ///
  /// In th, this message translates to:
  /// **'ดูและแก้ไขโปรไฟล์'**
  String get profileOpen;

  /// No description provided for @profileSince.
  ///
  /// In th, this message translates to:
  /// **'ใช้ Pawbean ตั้งแต่ {date}'**
  String profileSince(String date);

  /// No description provided for @profilePhotoPrivate.
  ///
  /// In th, this message translates to:
  /// **'รูปนี้เห็นเฉพาะคุณ คลินิกไม่เห็น'**
  String get profilePhotoPrivate;

  /// No description provided for @profileStatPets.
  ///
  /// In th, this message translates to:
  /// **'สัตว์เลี้ยง'**
  String get profileStatPets;

  /// No description provided for @profileStatClinics.
  ///
  /// In th, this message translates to:
  /// **'คลินิกที่เชื่อม'**
  String get profileStatClinics;

  /// No description provided for @profileStatUpcoming.
  ///
  /// In th, this message translates to:
  /// **'นัดที่จะถึง'**
  String get profileStatUpcoming;

  /// No description provided for @profileEmailLogin.
  ///
  /// In th, this message translates to:
  /// **'อีเมล · ใช้เข้าสู่ระบบ'**
  String get profileEmailLogin;

  /// No description provided for @profileEmailLocked.
  ///
  /// In th, this message translates to:
  /// **'อีเมลใช้เข้าสู่ระบบ จึงเปลี่ยนไม่ได้'**
  String get profileEmailLocked;

  /// No description provided for @profileEmailLockedShort.
  ///
  /// In th, this message translates to:
  /// **'เปลี่ยนไม่ได้'**
  String get profileEmailLockedShort;

  /// No description provided for @profileGoogleOn.
  ///
  /// In th, this message translates to:
  /// **'เข้าสู่ระบบด้วย Google ได้'**
  String get profileGoogleOn;

  /// No description provided for @profileGoogleOff.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่ได้เชื่อม'**
  String get profileGoogleOff;

  /// No description provided for @profileClinicNote.
  ///
  /// In th, this message translates to:
  /// **'เปลี่ยนในแอปแล้ว ข้อมูลที่คลินิกเก็บไว้จะไม่เปลี่ยนตาม ถ้าย้ายเบอร์ แจ้งคลินิกด้วยนะ'**
  String get profileClinicNote;

  /// No description provided for @profileNoPhone.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่ได้ใส่เบอร์'**
  String get profileNoPhone;

  /// No description provided for @avatarTitle.
  ///
  /// In th, this message translates to:
  /// **'รูปโปรไฟล์'**
  String get avatarTitle;

  /// No description provided for @avatarChange.
  ///
  /// In th, this message translates to:
  /// **'เปลี่ยนรูป'**
  String get avatarChange;

  /// No description provided for @avatarDeleteTitle.
  ///
  /// In th, this message translates to:
  /// **'ลบรูปโปรไฟล์?'**
  String get avatarDeleteTitle;

  /// No description provided for @avatarDeleteLoss.
  ///
  /// In th, this message translates to:
  /// **'รูปจะถูกลบ กู้คืนไม่ได้'**
  String get avatarDeleteLoss;

  /// No description provided for @avatarDeleteSafe.
  ///
  /// In th, this message translates to:
  /// **'บัญชีและข้อมูลสัตว์เลี้ยงยังอยู่ครบ'**
  String get avatarDeleteSafe;

  /// No description provided for @avatarDelete.
  ///
  /// In th, this message translates to:
  /// **'ลบรูปโปรไฟล์'**
  String get avatarDelete;

  /// No description provided for @linkedClinicsTitle.
  ///
  /// In th, this message translates to:
  /// **'คลินิกที่เชื่อมต่อ'**
  String get linkedClinicsTitle;

  /// No description provided for @noLinkedClinics.
  ///
  /// In th, this message translates to:
  /// **'ยังไม่ได้ผูกกับคลินิก'**
  String get noLinkedClinics;

  /// No description provided for @hnAt.
  ///
  /// In th, this message translates to:
  /// **'HN {hn}'**
  String hnAt(String hn);

  /// No description provided for @notifySection.
  ///
  /// In th, this message translates to:
  /// **'การแจ้งเตือน'**
  String get notifySection;

  /// No description provided for @prefAppointmentUpdates.
  ///
  /// In th, this message translates to:
  /// **'เมื่อคลินิกยืนยันหรือเปลี่ยนนัด'**
  String get prefAppointmentUpdates;

  /// No description provided for @prefAppointmentReminder.
  ///
  /// In th, this message translates to:
  /// **'เตือนก่อนถึงนัด'**
  String get prefAppointmentReminder;

  /// No description provided for @prefReminderHours.
  ///
  /// In th, this message translates to:
  /// **'เตือนล่วงหน้า'**
  String get prefReminderHours;

  /// No description provided for @hoursBefore.
  ///
  /// In th, this message translates to:
  /// **'{n} ชั่วโมงก่อน'**
  String hoursBefore(int n);

  /// No description provided for @prefVaccineReminder.
  ///
  /// In th, this message translates to:
  /// **'เตือนเมื่อใกล้ถึงกำหนดวัคซีน'**
  String get prefVaccineReminder;

  /// No description provided for @prefEmail.
  ///
  /// In th, this message translates to:
  /// **'ส่งทางอีเมลด้วย'**
  String get prefEmail;

  /// No description provided for @prefPush.
  ///
  /// In th, this message translates to:
  /// **'แจ้งเตือนบนมือถือ'**
  String get prefPush;

  /// No description provided for @pushBlocked.
  ///
  /// In th, this message translates to:
  /// **'การแจ้งเตือนของแอปถูกปิดในการตั้งค่าเครื่อง'**
  String get pushBlocked;

  /// No description provided for @pushAskTitle.
  ///
  /// In th, this message translates to:
  /// **'รับการแจ้งเตือนบนมือถือ'**
  String get pushAskTitle;

  /// No description provided for @pushAskBody.
  ///
  /// In th, this message translates to:
  /// **'แจ้งเมื่อคลินิกยืนยันหรือเปลี่ยนนัด เตือนก่อนถึงนัด และเมื่อใกล้ถึงกำหนดวัคซีน\n\nเปลี่ยนได้ภายหลังที่ เพิ่มเติม → การตั้งค่าและความเป็นส่วนตัว'**
  String get pushAskBody;

  /// No description provided for @pushAllow.
  ///
  /// In th, this message translates to:
  /// **'อนุญาต'**
  String get pushAllow;

  /// No description provided for @pushLater.
  ///
  /// In th, this message translates to:
  /// **'ไว้ทีหลัง'**
  String get pushLater;

  /// No description provided for @pushView.
  ///
  /// In th, this message translates to:
  /// **'ดู'**
  String get pushView;

  /// No description provided for @pushJustNow.
  ///
  /// In th, this message translates to:
  /// **'เมื่อสักครู่'**
  String get pushJustNow;

  /// No description provided for @privacySection.
  ///
  /// In th, this message translates to:
  /// **'ความเป็นส่วนตัว'**
  String get privacySection;

  /// No description provided for @aiScanSetting.
  ///
  /// In th, this message translates to:
  /// **'ให้ AI อ่านรูปใบนัด'**
  String get aiScanSetting;

  /// No description provided for @aiScanSettingSub.
  ///
  /// In th, this message translates to:
  /// **'ส่งรูปไปยังผู้ให้บริการ AI ต่างประเทศเพื่อกรอกฟอร์ม'**
  String get aiScanSettingSub;

  /// No description provided for @aboutSection.
  ///
  /// In th, this message translates to:
  /// **'แอป'**
  String get aboutSection;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'th'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'th':
      return AppLocalizationsTh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
