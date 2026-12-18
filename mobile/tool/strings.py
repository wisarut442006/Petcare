"""Source of the app's UI text. Run `python tool/strings.py` to rewrite
lib/l10n/app_th.arb and app_en.arb, then `flutter gen-l10n` (or any flutter
build) regenerates the Dart classes. Edit text here, not in the .arb files.

Each entry: key: (thai, english) — placeholders in {braces}; their types are
listed in PLACEHOLDER_TYPES (default String).
"""
import json
import pathlib
import re

S = {
    # app & common
    "appTitle": ("PetCare", "PetCare"),
    "retry": ("ลองอีกครั้ง", "Retry"),
    "cancel": ("ยกเลิก", "Cancel"),
    "ok": ("ตกลง", "OK"),
    "save": ("บันทึก", "Save"),
    "delete": ("ลบ", "Delete"),
    "edit": ("แก้ไข", "Edit"),
    "close": ("ปิด", "Close"),
    "seeAll": ("ดูทั้งหมด", "See all"),
    "required": ("กรุณากรอกช่องนี้", "Required"),
    "optional": ("ไม่บังคับ", "optional"),
    "saved": ("บันทึกแล้ว", "Saved"),
    "deleted": ("ลบแล้ว", "Deleted"),
    "unitKg": ("กก.", "kg"),
    "errorNetwork": ("เชื่อมต่อเซิร์ฟเวอร์ไม่ได้ ตรวจสอบอินเทอร์เน็ตแล้วลองอีกครั้ง", "Cannot reach the server. Check your connection and try again."),
    "errorServer": ("เซิร์ฟเวอร์ขัดข้อง กรุณาลองใหม่ภายหลัง", "Server error. Please try again later."),
    "errorUnknown": ("เกิดข้อผิดพลาด กรุณาลองใหม่", "Something went wrong. Please try again."),

    # settings (phase 1)
    "settingsTitle": ("ตั้งค่า", "Settings"),
    "settingsLanguage": ("ภาษา", "Language"),
    "languageThai": ("ไทย", "ไทย"),
    "languageEnglish": ("English", "English"),
    "serverSection": ("การเชื่อมต่อเซิร์ฟเวอร์", "Server connection"),
    "serverChecking": ("กำลังตรวจสอบ…", "Checking…"),
    "serverOnline": ("เชื่อมต่อได้", "Connected"),
    "serverOffline": ("เชื่อมต่อไม่ได้", "Cannot connect"),

    # sign-in
    "loginTitle": ("แอปสำหรับเจ้าของสัตว์เลี้ยง", "For pet owners"),
    "email": ("อีเมล", "E-mail"),
    "password": ("รหัสผ่าน", "Password"),
    "newPassword": ("รหัสผ่านใหม่", "New password"),
    "confirmPassword": ("ยืนยันรหัสผ่าน", "Confirm password"),
    "loginButton": ("เข้าสู่ระบบ", "Sign in"),
    "forgotPassword": ("ลืมรหัสผ่าน?", "Forgot password?"),
    "noAccount": ("ยังไม่มีบัญชี?", "No account yet?"),
    "registerLink": ("สมัครสมาชิก", "Sign up"),
    "invalidEmail": ("รูปแบบอีเมลไม่ถูกต้อง", "Invalid e-mail address"),
    "invalidPhone": ("รูปแบบเบอร์โทรศัพท์ไม่ถูกต้อง", "Invalid phone number"),
    "passwordRule": ("อย่างน้อย 8 ตัวอักษร มีทั้งตัวอักษรและตัวเลข", "At least 8 characters with letters and digits"),
    "passwordMismatch": ("รหัสผ่านไม่ตรงกัน", "Passwords do not match"),
    "staffAccount": ("บัญชีนี้เป็นบัญชีพนักงานคลินิก กรุณาใช้งานผ่านเว็บไซต์ แอปนี้สำหรับเจ้าของสัตว์เลี้ยง", "This is a clinic staff account. Please use the website; this app is for pet owners."),
    "sessionExpired": ("เซสชันหมดอายุ กรุณาเข้าสู่ระบบอีกครั้ง", "Your session has ended. Please sign in again."),
    "logout": ("ออกจากระบบ", "Sign out"),
    "logoutConfirm": ("ออกจากระบบบนเครื่องนี้?", "Sign out on this device?"),
    "registerTitle": ("สมัครสมาชิก", "Sign up"),
    "registerIntro": ("สมัครด้วยอีเมลเดียวกับที่ให้ไว้กับคลินิก ระบบจะเชื่อมข้อมูลสัตว์เลี้ยงของคุณจากคลินิกให้อัตโนมัติ", "Use the e-mail you gave your clinic: your pets' records there are linked automatically."),
    "stepEmail": ("อีเมล", "E-mail"),
    "stepOtp": ("ยืนยันรหัส", "Verify code"),
    "stepDetails": ("ข้อมูลบัญชี", "Account details"),
    "stepOf": ("ขั้นที่ {n}/{total} · {name}", "Step {n} of {total} · {name}"),
    "sendOtp": ("ส่งรหัส OTP", "Send code"),
    "verifyOtp": ("ยืนยันรหัส", "Verify"),
    "otpLabel": ("รหัส OTP 6 หลัก", "6-digit code"),
    "otpInvalid": ("กรอกรหัส 6 หลัก", "Enter the 6-digit code"),
    "otpSent": ("ส่งรหัสไปที่ {email} แล้ว (อาจอยู่ในโฟลเดอร์สแปม)", "We sent a code to {email} (check your spam folder too)."),
    "devOtp": ("เซิร์ฟเวอร์ทดสอบ (ไม่ได้ส่งอีเมล): รหัสคือ {code}", "Test server (no e-mail sent): the code is {code}"),
    "changeEmailOrResend": ("เปลี่ยนอีเมล / ขอรหัสใหม่", "Change e-mail / send a new code"),
    "emailVerified": ("ยืนยันอีเมล {email} แล้ว", "{email} verified"),
    "fullName": ("ชื่อ-นามสกุล", "Full name"),
    "phone": ("เบอร์โทรศัพท์", "Phone"),
    "acceptPrivacyPrefix": ("ฉันได้อ่านและยอมรับ", "I have read and accept the "),
    "privacyNotice": ("นโยบายความเป็นส่วนตัว", "privacy notice"),
    "mustAcceptPrivacy": ("กรุณาอ่านและยอมรับนโยบายความเป็นส่วนตัวก่อนสมัคร", "Please read and accept the privacy notice first."),
    "registerButton": ("สมัครและเข้าสู่ระบบ", "Create account"),
    "forgotTitle": ("ลืมรหัสผ่าน", "Forgot password"),
    "forgotIntro": ("กรอกอีเมลของบัญชี ระบบจะส่งรหัส OTP สำหรับตั้งรหัสผ่านใหม่", "Enter your account e-mail and we will send a code to set a new password."),
    "forgotOtpNote": ("หากอีเมลนี้มีบัญชีอยู่ ระบบได้ส่งรหัสไปแล้ว", "If this e-mail has an account, a code is on its way."),
    "resetSignsOutOthers": ("เครื่องอื่นที่เข้าสู่ระบบไว้จะถูกออกจากระบบ", "Other devices will be signed out."),
    "saveNewPassword": ("ตั้งรหัสผ่านใหม่", "Set new password"),
    "consentTitle": ("นโยบายความเป็นส่วนตัว", "Privacy notice"),
    "consentBody": ("นโยบายความเป็นส่วนตัวมีฉบับใหม่ กรุณาอ่านและกดยอมรับก่อนใช้งานต่อ นโยบายอธิบายว่าเราเก็บข้อมูลอะไร ใช้ทำอะไร และสิทธิ์ของคุณตาม พ.ร.บ.คุ้มครองข้อมูลส่วนบุคคล", "Please read and accept the current privacy notice to continue. It explains what we keep, why, and your rights under Thailand's PDPA."),
    "readPrivacyNotice": ("อ่านนโยบายความเป็นส่วนตัว", "Read the privacy notice"),
    "acceptPrivacy": ("ฉันได้อ่านและยอมรับ", "I have read and accept"),
    "consentDecline": ("หากไม่ยอมรับ สามารถติดต่อขอลบบัญชีได้ตามช่องทางในนโยบาย", "If you do not accept, you can ask for your account to be deleted (contact details in the notice)."),

    # navigation
    "navHome": ("หน้าแรก", "Home"),
    "navPets": ("สัตว์เลี้ยง", "Pets"),
    "navAppointments": ("นัดหมาย", "Appointments"),
    "navMore": ("เพิ่มเติม", "More"),

    # home
    "homeGreeting": ("สวัสดี {name}", "Hello, {name}"),
    "homeUpcoming": ("นัดหมายที่จะถึง", "Upcoming appointments"),
    "homeNoUpcoming": ("ไม่มีนัดหมายที่จะถึง", "No upcoming appointments"),
    "homeMyPets": ("สัตว์เลี้ยงของฉัน", "My pets"),
    "homeNoClinic": ("บัญชียังไม่ได้ผูกกับคลินิก — แจ้งอีเมลหรือเบอร์โทรที่ใช้สมัครกับเคาน์เตอร์คลินิก ระหว่างนี้เพิ่มสัตว์เลี้ยงและบันทึกนัดของคลินิกอื่นเองได้", "Your account is not linked to a clinic yet — give the clinic counter the e-mail or phone you signed up with. Meanwhile you can add pets and outside appointments yourself."),
    "homeLinkedClinics": ("คลินิกที่เชื่อมต่อ: {names}", "Linked clinics: {names}"),
    "homeOutcomePending": ("มีนัดคลินิกอื่น {count} รายการ รอบอกว่าไปตามนัดหรือไม่", "{count} outside appointment(s) waiting for you to say whether you went"),
    "homeSuggestions": ("พบ {count} รายการที่อาจเป็นสัตว์ตัวเดียวกัน แตะเพื่อตรวจสอบ", "{count} record(s) may be the same animal — tap to check"),
    "quickBook": ("จองนัด", "Book"),
    "quickScan": ("สแกนใบนัด", "Scan slip"),
    "quickAddPet": ("เพิ่มสัตว์เลี้ยง", "Add pet"),

    # species, sex
    "speciesDog": ("สุนัข", "Dog"),
    "speciesCat": ("แมว", "Cat"),
    "speciesRabbit": ("กระต่าย", "Rabbit"),
    "speciesBird": ("นก", "Bird"),
    "speciesOther": ("อื่น ๆ", "Other"),
    "sexMale": ("ผู้", "Male"),
    "sexFemale": ("เมีย", "Female"),
    "sexUnknown": ("ไม่ระบุ", "Unknown"),

    # appointment types & statuses
    "typeCheckup": ("ตรวจทั่วไป", "Check-up"),
    "typeVaccine": ("ฉีดวัคซีน", "Vaccination"),
    "typeFollowup": ("ติดตามอาการ", "Follow-up"),
    "typeSurgery": ("ผ่าตัด", "Surgery"),
    "typeGrooming": ("อาบน้ำ-ตัดขน", "Grooming"),
    "statusPending": ("รอคลินิกยืนยัน", "Awaiting clinic"),
    "statusConfirmed": ("ยืนยันแล้ว", "Confirmed"),
    "statusCheckedIn": ("มาถึงแล้ว", "Checked in"),
    "statusCompleted": ("เสร็จสิ้น", "Completed"),
    "statusCancelled": ("ยกเลิก", "Cancelled"),
    "statusNoShow": ("ไม่มาตามนัด", "No-show"),
    "statusScheduled": ("นัดไว้", "Scheduled"),
    "statusDone": ("ไปแล้ว", "Attended"),
    "statusMissed": ("ไม่ได้ไป", "Missed"),

    # pets
    "petsEmpty": ("ยังไม่มีสัตว์เลี้ยง เพิ่มเองได้ หรือรอคลินิกเชื่อมข้อมูลให้", "No pets yet. Add one yourself, or wait for your clinic to link its records."),
    "addPet": ("เพิ่มสัตว์เลี้ยง", "Add pet"),
    "editPet": ("แก้ไขข้อมูลสัตว์เลี้ยง", "Edit pet"),
    "atHome": ("ที่บ้าน", "At home"),
    "addedByMe": ("เพิ่มเอง", "Added by me"),
    "petName": ("ชื่อสัตว์เลี้ยง", "Pet name"),
    "species": ("ชนิดสัตว์", "Species"),
    "breed": ("สายพันธุ์", "Breed"),
    "sex": ("เพศ", "Sex"),
    "neutered": ("ทำหมันแล้ว", "Neutered"),
    "birthDate": ("วันเกิด", "Date of birth"),
    "color": ("สี", "Colour"),
    "note": ("หมายเหตุ", "Note"),
    "deceased": ("เสียชีวิตแล้ว", "Deceased"),
    "notSet": ("ไม่ระบุ", "Not set"),
    "deletePetConfirm": ("ลบ {name}? ข้อมูลน้ำหนักที่บันทึกเองจะถูกลบด้วย ข้อมูลของคลินิกไม่ได้รับผลกระทบ", "Delete {name}? Weights you recorded for it are deleted too. Clinic records are not affected."),
    "homePetNote": ("ข้อมูลที่คุณเพิ่มเองเก็บไว้ในบัญชีของคุณเท่านั้น คลินิกไม่เห็น", "Pets you add are kept in your account only; no clinic sees them."),
    "clinicPetNote": ("ข้อมูลของคลินิก แก้ไขได้ที่คลินิก", "Clinic record — changes are made at the clinic."),
    "recordsFrom": ("ข้อมูลจาก", "Records from"),
    "tabVisits": ("การรักษา", "Visits"),
    "tabVaccines": ("วัคซีน", "Vaccines"),
    "tabAppointments": ("นัดหมาย", "Appointments"),
    "tabWeights": ("น้ำหนัก", "Weight"),
    "noVisits": ("ยังไม่มีประวัติการรักษา", "No visits yet"),
    "noVaccines": ("ยังไม่มีประวัติวัคซีน", "No vaccinations yet"),
    "noAppointments": ("ไม่มีนัดหมาย", "No appointments"),
    "noWeights": ("ยังไม่มีข้อมูลน้ำหนัก", "No weights yet"),
    "nextDue": ("ครั้งถัดไป {date}", "Next due {date}"),
    "doseNo": ("เข็มที่ {n}", "Dose {n}"),
    "recordedByMe": ("บันทึกเอง", "Recorded by me"),
    "addWeight": ("บันทึกน้ำหนัก", "Add weight"),
    "weightKg": ("น้ำหนัก (กก.)", "Weight (kg)"),
    "measuredOn": ("วันที่ชั่ง", "Date weighed"),
    "invalidNumber": ("กรอกตัวเลขที่ถูกต้อง", "Enter a valid number"),
    "deleteWeightConfirm": ("ลบน้ำหนักนี้?", "Delete this weight?"),
    "weightAtClinicNote": ("น้ำหนักที่บันทึกบนข้อมูลของคลินิกจะเก็บไว้กับคลินิกนั้น", "A weight added to a clinic record is kept with that clinic."),
    "weightRecord": ("บันทึกไว้กับ", "Keep with"),
    "latestWeight": ("ล่าสุด {kg}", "Latest {kg}"),
    "suggestionTitle": ("อาจเป็นสัตว์ตัวเดียวกัน", "May be the same animal"),
    "suggestionBody": ("{a} และ {b} ชื่อและชนิดเดียวกัน เป็นตัวเดียวกันไหม? ถ้าใช่ แอปจะแสดงข้อมูลรวมกัน (ไม่มีการคัดลอกข้อมูลและคลินิกจะไม่รู้)", "{a} and {b} have the same name and species. Same animal? If so the app shows them together (nothing is copied and no clinic is told)."),
    "suggestionYes": ("ใช่ ตัวเดียวกัน", "Yes, same animal"),
    "suggestionNo": ("ไม่ใช่", "No"),
    "linkedDone": ("รวมข้อมูลแล้ว", "Linked"),
    "unlink": ("แยกออกจากกลุ่ม", "Unlink"),
    "unlinkConfirm": ("แยก {place} ออก? ข้อมูลไม่หาย แค่ไม่แสดงรวมกัน", "Unlink {place}? Nothing is deleted; it is just no longer shown together."),
    "linkSameAs": ("เป็นตัวเดียวกับ…", "Same animal as…"),
    "linkPickTitle": ("เลือกสัตว์ที่เป็นตัวเดียวกัน", "Choose the same animal"),
    "linkNoOthers": ("ไม่มีสัตว์ชนิดเดียวกันตัวอื่น", "No other animal of the same species"),
    "moveHistory": ("ย้ายประวัติไปคลินิกอื่น", "Move history to another clinic"),
    "moveHistoryFrom": ("ออกใบส่งตัวจาก {clinic}", "Issue a referral from {clinic}"),
    "moveHistoryBody": ("ระบบจะออกรหัสและ QR ให้คุณนำไปแสดงที่คลินิกใหม่ เพื่อให้คลินิกใหม่ดึงประวัติการรักษาของ {pet} จาก {clinic} ได้ {clinic} จะได้รับแจ้ง", "You get a code and QR to show at the new clinic so it can import {pet}'s history from {clinic}. {clinic} is told."),
    "moveHistoryIssue": ("ออกใบส่งตัว", "Issue referral"),

    # visit detail
    "visitTitle": ("รายละเอียดการรักษา", "Visit details"),
    "doctor": ("แพทย์", "Vet"),
    "chiefComplaint": ("อาการที่มา", "Reason for visit"),
    "symptoms": ("อาการ", "Symptoms"),
    "examination": ("การตรวจร่างกาย", "Examination"),
    "diagnosis": ("การวินิจฉัย", "Diagnosis"),
    "procedures": ("หัตถการ", "Procedures"),
    "plan": ("แผนการรักษา", "Plan"),
    "advice": ("คำแนะนำ", "Advice"),
    "prescriptions": ("ยาที่ได้รับ", "Medicines"),
    "vitals": ("สัญญาณชีพ", "Vital signs"),
    "temperature": ("อุณหภูมิ {v} °C", "Temperature {v} °C"),
    "heartRate": ("ชีพจร {v} /นาที", "Heart rate {v} /min"),
    "respRate": ("การหายใจ {v} /นาที", "Breathing {v} /min"),
    "visitNotFound": ("ไม่พบรายละเอียดการรักษานี้", "Visit details not found"),

    # appointments
    "upcoming": ("ที่จะถึง", "Upcoming"),
    "past": ("ที่ผ่านมา", "Past"),
    "apptEmptyUpcoming": ("ไม่มีนัดหมายที่จะถึง", "No upcoming appointments"),
    "apptEmptyPast": ("ไม่มีนัดหมายที่ผ่านมา", "No past appointments"),
    "newAppointment": ("เพิ่มนัด", "New"),
    "bookClinic": ("จองนัดกับคลินิก", "Book with my clinic"),
    "bookClinicSub": ("ส่งคำขอ คลินิกจะยืนยันเวลา", "Send a request; the clinic confirms"),
    "addExternal": ("บันทึกนัดของคลินิกอื่น", "Record an outside appointment"),
    "addExternalSub": ("คลินิกที่ไม่ได้ใช้ระบบนี้ เก็บไว้ในบัญชีคุณเท่านั้น", "A clinic not on PetCare; kept in your account only"),
    "scanSlip": ("สแกนใบนัด", "Scan an appointment slip"),
    "scanSlipSub": ("ถ่ายรูปใบนัด ให้ AI กรอกให้", "Take a photo; AI fills the form"),
    "outsideClinic": ("คลินิกนอกระบบ", "Outside clinic"),
    "cancelAppt": ("ยกเลิกนัด", "Cancel appointment"),
    "cancelApptConfirm": ("ยกเลิกนัดนี้? คลินิกจะได้รับแจ้ง", "Cancel this appointment? The clinic is told."),
    "cancelReason": ("เหตุผล (ไม่บังคับ)", "Reason (optional)"),
    "apptCancelled": ("ยกเลิกนัดแล้ว", "Appointment cancelled"),
    "keepAppt": ("ไม่ยกเลิก", "Keep"),
    "outcomeAsk": ("ไปตามนัดนี้หรือไม่?", "Did you go to this appointment?"),
    "outcomeYes": ("ไปแล้ว", "I went"),
    "outcomeNo": ("ไม่ได้ไป", "I did not go"),
    "outcomeVaccinesNote": ("วัคซีนในนัดนี้จะถูกบันทึกเป็นประวัติวัคซีน (บันทึกเอง)", "The vaccines of this appointment are added to the vaccine history (recorded by you)."),
    "deleteApptConfirm": ("ลบนัดนี้?", "Delete this appointment?"),
    "clinic": ("คลินิก", "Clinic"),
    "pet": ("สัตว์เลี้ยง", "Pet"),
    "date": ("วันที่", "Date"),
    "time": ("เวลา", "Time"),
    "timeOptional": ("เวลา (ไม่บังคับ)", "Time (optional)"),
    "apptType": ("ประเภทนัด", "Type"),
    "reason": ("อาการ / เหตุผล", "Reason"),
    "anyDoctor": ("ไม่ระบุแพทย์", "Any vet"),
    "bookSent": ("ส่งคำขอนัดแล้ว รอคลินิกยืนยัน", "Request sent — waiting for the clinic to confirm"),
    "bookNeedsClinic": ("ต้องผูกบัญชีกับคลินิกก่อนจึงจะจองนัดได้ — แจ้งอีเมลหรือเบอร์โทรกับเคาน์เตอร์คลินิก", "Link your account at a clinic counter first (give them your e-mail or phone)."),
    "noPetsAtClinic": ("ยังไม่มีสัตว์เลี้ยงที่คลินิกนี้", "No pets registered at this clinic"),
    "pickTime": ("เลือกเวลา", "Choose a time"),
    "pickDate": ("เลือกวันที่", "Choose a date"),
    "timeInPast": ("เลือกเวลาในอนาคต", "Choose a time in the future"),
    "clinicName": ("ชื่อคลินิก", "Clinic name"),
    "clinicPhone": ("เบอร์โทรคลินิก", "Clinic phone"),
    "clinicHn": ("HN ที่คลินิก", "HN at the clinic"),
    "vaccinesList": ("วัคซีน (คั่นด้วยเครื่องหมายจุลภาค)", "Vaccines (comma separated)"),
    "linkToPet": ("เป็นนัดของ (ผูกกับสัตว์เลี้ยง)", "For which pet"),
    "noPetLink": ("ไม่ผูก — พิมพ์ชื่อเอง", "Not linked — type a name"),
    "externalSaved": ("บันทึกนัดแล้ว", "Appointment saved"),
    "externalNote": ("นัดของคลินิกนอกระบบเก็บไว้ในบัญชีของคุณเท่านั้น ไม่มีคลินิกใดในระบบเห็น", "Outside appointments are kept in your account only; no clinic on PetCare sees them."),
    "editAppointment": ("แก้ไขนัด", "Edit appointment"),
    "slipPhoto": ("รูปใบนัด", "Slip photo"),

    # slip scan
    "scanTakePhoto": ("ถ่ายรูป", "Take photo"),
    "scanPickGallery": ("เลือกจากคลังรูป", "Choose from gallery"),
    "scanUploading": ("กำลังอัปโหลดรูป…", "Uploading the photo…"),
    "scanReading": ("AI กำลังอ่านใบนัด อาจใช้เวลา 1–2 นาที", "AI is reading the slip; this can take 1–2 minutes"),
    "scanNotAvailable": ("เซิร์ฟเวอร์ยังไม่ได้เปิดการสแกนด้วย AI — กรอกเองได้ รูปจะแนบไว้กับนัด", "AI reading is not set up on the server — fill in the form yourself; the photo stays attached."),
    "scanAttachOnly": ("ไม่ส่งรูปให้ AI อ่าน — กรุณากรอกข้อมูลเอง รูปที่แนบจะเก็บไว้ดูภายหลัง", "Photo not sent to AI — please fill in the form; the photo stays attached."),
    "scanFailed": ("อ่านใบนัดไม่สำเร็จ — กรอกเองได้ รูปแนบไว้แล้ว", "Could not read the slip — fill in the form yourself; the photo is attached."),
    "scanNothing": ("ไม่พบข้อมูลนัดในรูป — กรอกเองได้", "No appointment found in the photo — fill it in yourself."),
    "scanPickOne": ("พบ {count} นัดในรูป เลือกนัดที่จะบันทึก", "Found {count} appointments in the photo — choose one"),
    "scanFilled": ("กรอกจากใบนัดแล้ว กรุณาตรวจสอบก่อนบันทึก", "Filled in from the slip — please check before saving."),
    "scanUncertain": ("AI อ่านไม่ชัด กรุณาตรวจสอบ", "AI was unsure — please check"),
    "aiConsentTitle": ("ขอความยินยอมให้ AI อ่านรูปใบนัด", "Allow AI to read slip photos"),
    "aiConsentBody": ("• รูปใบนัดจะถูกส่งไปให้ {provider} อ่าน ซึ่งประมวลผลที่ต่างประเทศ (ส่วนใหญ่สหรัฐอเมริกา) และอาจเก็บไว้ตามนโยบายของผู้ให้บริการ\n• ในรูปอาจมีชื่อคุณ ชื่อสัตว์ HN และเบอร์คลินิก — ระบบลบข้อมูลแฝงในรูป (เช่น GPS) ก่อนส่ง\n• ไม่ยินยอมก็บันทึกนัดได้ตามปกติ (แนบรูปและกรอกเอง) · ถอนความยินยอมได้ที่แท็บเพิ่มเติม › ความเป็นส่วนตัว", "• The slip photo is sent to {provider} to be read. It is processed abroad (mostly in the USA) and may be kept under the provider's own policy.\n• The photo may show your name, the pet's name, HN and the clinic's phone — hidden photo data (such as GPS) is removed before sending.\n• Without consent you can still save the appointment (photo attached, filled in by hand). Withdraw any time in More › Privacy."),
    "aiConsentDecline": ("ไม่ยินยอม — แนบรูปอย่างเดียว", "No — attach the photo only"),
    "aiConsentAccept": ("ยินยอม แล้วเลือกรูป", "Agree and choose photo"),
    "aiProviderUnknown": ("ผู้ให้บริการ AI", "the AI provider"),

    # more, referrals, notifications, settings
    "referralsTitle": ("ใบส่งตัว / ย้ายประวัติ", "Referrals"),
    "referralsEmpty": ("ยังไม่มีใบส่งตัว — ออกได้จากหน้าสัตว์เลี้ยง", "No referrals yet — issue one from a pet's page."),
    "referralFrom": ("จาก {clinic}", "From {clinic}"),
    "referralTo": ("รับโดย {clinic}", "Received by {clinic}"),
    "referralExpires": ("ใช้ได้ถึง {date}", "Valid until {date}"),
    "referralShow": ("ให้คลินิกใหม่สแกน QR นี้ หรือกรอกรหัสด้านล่าง", "Let the new clinic scan this QR or enter the code below."),
    "referralCode": ("รหัสใบส่งตัว", "Referral code"),
    "referralCopied": ("คัดลอกรหัสแล้ว", "Code copied"),
    "referralWaiting": ("รอคลินิกใหม่รับ", "Waiting for a clinic"),
    "referralClaimed": ("คลินิกใหม่กำลังตรวจสอบ", "Being checked by the clinic"),
    "referralAccepted": ("ย้ายประวัติแล้ว", "Accepted"),
    "referralRejected": ("ถูกปฏิเสธ", "Rejected"),
    "referralExpired": ("หมดอายุ", "Expired"),
    "referralRejectReason": ("เหตุผล: {reason}", "Reason: {reason}"),
    "byOwner": ("ออกโดยฉัน", "Issued by me"),
    "byClinic": ("ออกโดยคลินิก", "Issued by the clinic"),
    "notificationsTitle": ("การแจ้งเตือน", "Notifications"),
    "notificationsEmpty": ("ยังไม่มีการแจ้งเตือน", "No notifications"),
    "markAllRead": ("อ่านทั้งหมด", "Mark all read"),
    "historyTitle": ("ประวัติการรักษาทั้งหมด", "All medical history"),
    "profileSection": ("บัญชี", "Account"),
    "editProfile": ("แก้ไขชื่อ / เบอร์โทร", "Edit name / phone"),
    "linkedClinicsTitle": ("คลินิกที่เชื่อมต่อ", "Linked clinics"),
    "noLinkedClinics": ("ยังไม่ได้ผูกกับคลินิก", "Not linked to a clinic yet"),
    "hnAt": ("HN {hn}", "HN {hn}"),
    "notifySection": ("การแจ้งเตือน", "Notifications"),
    "prefAppointmentUpdates": ("เมื่อคลินิกยืนยันหรือเปลี่ยนนัด", "When the clinic confirms or changes an appointment"),
    "prefAppointmentReminder": ("เตือนก่อนถึงนัด", "Remind me before appointments"),
    "prefReminderHours": ("เตือนล่วงหน้า", "Remind me"),
    "hoursBefore": ("{n} ชั่วโมงก่อน", "{n} hours before"),
    "prefVaccineReminder": ("เตือนเมื่อใกล้ถึงกำหนดวัคซีน", "Vaccine due reminders"),
    "prefEmail": ("ส่งทางอีเมลด้วย", "Also by e-mail"),
    "privacySection": ("ความเป็นส่วนตัว", "Privacy"),
    "aiScanSetting": ("ให้ AI อ่านรูปใบนัด", "Let AI read slip photos"),
    "aiScanSettingSub": ("ส่งรูปไปยังผู้ให้บริการ AI ต่างประเทศเพื่อกรอกฟอร์ม", "Photos are sent to an AI provider abroad to fill in forms"),
    "aboutSection": ("แอป", "App"),
}

PLACEHOLDER_TYPES = {"n": "int", "total": "int", "count": "int"}


def arb(lang_index: int, locale: str) -> dict:
    out = {"@@locale": locale}
    for key, texts in S.items():
        text = texts[lang_index]
        out[key] = text
        names = re.findall(r"{(\w+)}", texts[0])
        if lang_index == 0 and names:
            out["@" + key] = {
                "placeholders": {n: {"type": PLACEHOLDER_TYPES.get(n, "String")} for n in dict.fromkeys(names)}
            }
    return out


def main():
    root = pathlib.Path(__file__).resolve().parent.parent / "lib" / "l10n"
    for i, loc in enumerate(["th", "en"]):
        for key, texts in S.items():
            a, b = set(re.findall(r"{(\w+)}", texts[0])), set(re.findall(r"{(\w+)}", texts[1]))
            if a != b:
                raise SystemExit(f"placeholder mismatch in {key}: {a} vs {b}")
        (root / f"app_{loc}.arb").write_text(
            json.dumps(arb(i, loc), ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
    print(f"wrote {len(S)} strings")


if __name__ == "__main__":
    main()
