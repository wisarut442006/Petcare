# Pawbean — ระบบโรงพยาบาลสัตว์

ระบบบริหารจัดการโรงพยาบาลสัตว์ครบวงจร พัฒนาด้วย **Next.js 16 (App Router) + React 19 + Tailwind CSS 4 + PostgreSQL**

- หลายคลินิกในระบบเดียว (SaaS) แยกข้อมูลด้วย PostgreSQL Row-Level Security
- 5 บทบาท (RBAC): เจ้าของสัตว์, พนักงานต้อนรับ, พยาบาล/ผู้ช่วย, สัตวแพทย์, ผู้จัดการ
- หน้าจอเจ้าหน้าที่ + พอร์ทัลเจ้าของสัตว์ (ออกแบบสำหรับ Desktop, ใช้บนมือถือได้) — บัญชีเจ้าของสัตว์ผูกได้หลายคลินิก เห็นข้อมูลรวมทุกคลินิกในหน้าเดียว
- เวชระเบียน SOAP, สั่งยาตามน้ำหนัก, รูปผลตรวจ, โปรแกรมวัคซีน, ใบส่งตัวระหว่างคลินิก, แจ้งเตือนทางอีเมล
- เจ้าของบันทึกนัด/วัคซีนจากคลินิกนอกระบบ (สแกนใบนัดด้วย AI), เพิ่มสัตว์เลี้ยงเอง และลิงก์ "สัตว์ตัวเดียวกัน" ข้ามคลินิก (กราฟน้ำหนักรวม)
- PDPA: หน้านโยบายความเป็นส่วนตัว `/privacy`, ขอความยินยอมตอนสมัคร, เก็บหลักฐานการยินยอม
- JWT Access Token (30 นาที) + Refresh Token (7 วัน, หมุนเวียนใช้ครั้งเดียว, เก็บ hash ใน DB) / bcrypt
- ACID Transactions: ตัดสต็อก FEFO + Rollback, รวมบิลเดียว, ล็อกกรงป้องกันจองซ้อน

## เริ่มต้นใช้งาน

```bash
npm install
cp .env.example .env.local      # แก้ DATABASE_URL / JWT secrets ตามต้องการ
npm run db:up                   # (ทางเลือก) เปิด PostgreSQL 17 ผ่าน Docker ที่พอร์ต 5544
npm run db:reset                # สร้างตาราง (db/schema.sql + db/migrations) + ข้อมูลตัวอย่าง
npm run dev                     # http://localhost:3000
npm run db:demo                 # (ทางเลือก, ขณะ dev server เปิดอยู่) คำขอนัด / ใบส่งตัว / การแจ้งเตือนตัวอย่าง
# หรือ HTTPS (สร้าง certificate ด้วย mkcert ให้อัตโนมัติในครั้งแรก, เก็บใน ./certificates)
npm run dev:https               # https://localhost:3100  → ตั้ง APP_URL=https://localhost:3100
```

ใช้ PostgreSQL ที่ติดตั้งในเครื่องก็ได้ ให้แก้ `DATABASE_URL` ใน `.env.local` ให้ชี้ไปยังฐานข้อมูลนั้น (ต้องมี extension `btree_gist` ซึ่งมาพร้อม PostgreSQL)

### เว็บทดลอง

**https://petcare-eta-plum.vercel.app** — ข้อมูลตัวอย่าง (ชั่วคราว จะถูกลบก่อนใช้งานจริง) · โหลดใหม่ 22 ธ.ค. 2569 วันที่ของนัด/วัคซีน/ประวัติการรักษานับจากวันนั้น
ในเครื่องสร้างข้อมูลชุดเดียวกันได้ด้วย `npm run db:reset` แล้ว `npm run db:demo` (ขณะ dev server เปิดอยู่)

### บัญชีทดลอง (รหัสผ่าน `password123` ทุกบัญชี)

| บทบาท | คลินิก 1: โรงพยาบาลสัตว์ ตัวอย่าง | คลินิก 2: คลินิกรักษ์สัตว์ นนทบุรี |
|---|---|---|
| ผู้จัดการ / Admin | manager@vet.local | c2-manager@vet.local |
| สัตวแพทย์ | vet@vet.local, vet2@vet.local | c2-vet@vet.local |
| พนักงานต้อนรับ | reception@vet.local | c2-reception@vet.local |
| พยาบาล | nurse@vet.local | c2-nurse@vet.local |
| เจ้าของสัตว์ (ผูกกับทั้ง 2 คลินิก) | owner@vet.local | |

สิ่งที่ลองดูได้:
- **คำขอนัดหมายที่รอยืนยัน** — เข้าด้วย reception@vet.local หรือ c2-reception@vet.local
- **ใบส่งตัว** — ข้าวปั้นย้ายประวัติไปคลินิก 2 แล้ว (ดูที่ c2-reception@vet.local) / มะลิมีใบส่งตัวรอเจ้าของรับ (ดูที่ owner@vet.local)
- **พอร์ทัลเจ้าของสัตว์** — owner@vet.local เห็นสัตว์ นัด และประวัติจากทั้ง 2 คลินิกรวมในหน้าเดียว (กรองตามคลินิกได้)

หมายเหตุเว็บทดลอง: อีเมลของบัญชีทดลอง (`@vet.local`) ไม่มีอยู่จริง — ฟีเจอร์ที่ส่งอีเมลจะไม่ถึงใคร.
เข้าสู่ระบบครั้งแรกของแต่ละบัญชีจะพบหน้ายอมรับนโยบายความเป็นส่วนตัว (PDPA) กดยอมรับครั้งเดียวแล้วใช้งานได้ตามปกติ

### ทดสอบระบบส่วนหลัง (ตารางที่ 6.2)

```bash
npm run db:reset && npm run dev        # terminal 1
npm run test:api                       # terminal 2  (ใช้ BASE_URL หรือ APP_URL, ค่าเริ่มต้น http://localhost:3000)
npm run test:api:https                 # เมื่อรันด้วย dev:https (เชื่อถือ certificate ของ mkcert)
```

ให้รันเทสต์กับเซิร์ฟเวอร์ที่**ไม่ได้ตั้งค่าส่งอีเมล** — เทสต์อ่าน OTP จากหน้าจอโหมดพัฒนา (ถ้าตั้ง SMTP ไว้ OTP จะถูกส่งเป็นอีเมลจริงไปยังที่อยู่ทดสอบ และเทสต์ที่ใช้ OTP จะไม่ผ่าน)

ครอบคลุม TC-BE-01 … TC-BE-06 และกรณีเพิ่มเติม (32 เทสต์): การจองกรงพร้อมกัน (double booking), การนำ refresh token เก่ามาใช้ซ้ำ, เจ้าของสัตว์ดูข้อมูลสัตว์ของผู้อื่น, สมัครสมาชิก + OTP, ลืมรหัสผ่าน, OTP ผิดเกินกำหนด, Google OAuth state, คลินิกภายนอก, สัตว์เลี้ยงที่เจ้าของเพิ่มเอง + การลิงก์ข้ามคลินิก, ความยินยอม PDPA

บัญชีทดลอง `owner@vet.local` ผูกกับ 2 คลินิก — เทสต์จึงส่ง header `X-Clinic-Id` (คลินิกของ reception) กับทุกคำขอของบัญชีนี้ เหมือนที่พอร์ทัลทำ

## สมัครสมาชิก / ลืมรหัสผ่าน (OTP) / Google

| หน้า | ขั้นตอน |
|---|---|
| `/register` | กรอกชื่อ อีเมล เบอร์โทร รหัสผ่าน → รับ OTP 6 หลักทางอีเมล → ยืนยัน → ติ๊กยอมรับนโยบายความเป็นส่วนตัว → สร้างบัญชีเจ้าของสัตว์ (OWNER) แล้วเข้าสู่ระบบทันที (ถ้าคลินิกเคยลงทะเบียนเจ้าของด้วยอีเมลเดียวกันไว้ จะเชื่อมกับทะเบียนเดิม) |
| `/forgot-password` | กรอกอีเมล → รับ OTP → ตั้งรหัสผ่านใหม่ → ออกจากระบบทุกอุปกรณ์เดิม แล้วเข้าสู่ระบบ |
| ปุ่ม Google | OAuth 2.0 + PKCE: บัญชีที่มีอีเมลตรงกันจะถูกเชื่อมอัตโนมัติ, ผู้ใช้ใหม่กรอกเบอร์โทร + ยอมรับนโยบาย เพื่อสร้างบัญชีเจ้าของสัตว์ |

ความปลอดภัยของ OTP: เก็บเฉพาะ HMAC ของรหัส, หมดอายุ 10 นาที, ใช้ได้ครั้งเดียว, ผิดได้ 5 ครั้ง, ขอใหม่ได้ทุก 60 วินาที (สูงสุด 5 ครั้ง/ชั่วโมง), ลืมรหัสผ่านตอบเหมือนกันทุกอีเมล (ไม่บอกว่ามีบัญชีหรือไม่)
- เก็บรหัสที่ใช้ได้อยู่เพียง 1 รหัสต่ออีเมล: ขอใหม่ → ลบรหัสเก่า, ใช้แล้ว/ผิดครบ 5 ครั้ง → ลบ, หมดอายุ → ลบทุกครั้งที่มีคำขอ OTP และทุก 5 นาที (`src/instrumentation.ts`)

ล็อกอินผิด: ใส่รหัสผ่านผิดติดกัน 5 ครั้ง → ล็อกอีเมลนั้น 15 นาที (HTTP 429 แม้ใส่รหัสถูก) ปลดล็อกได้ด้วย "ลืมรหัสผ่าน" หรือผู้จัดการตั้งรหัสผ่านใหม่ให้ในหน้าผู้ใช้งาน ปรับค่าได้ที่ `src/lib/services/loginThrottle.ts`

อัปเกรดฐานข้อมูลเดิมโดยไม่ลบข้อมูล: `npm run db:migrate` (ไฟล์ใน `db/migrations`)

**ส่งอีเมล:** เลือกอย่างใดอย่างหนึ่งใน `.env.local` (ตัวแรกที่ตั้งไว้จะถูกใช้) + `MAIL_FROM`
- `RESEND_API_KEY` — Resend HTTP API
- `BREVO_API_KEY` — Brevo HTTP API (ใช้ได้แม้โฮสต์บล็อกพอร์ต SMTP)
- `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS` — SMTP ใดก็ได้ (Gmail App Password, Brevo SMTP relay …)

ถ้าไม่ตั้งค่า ระบบจะพิมพ์อีเมลใน console ของเซิร์ฟเวอร์ และแสดง OTP บนหน้าจอ (เฉพาะโหมดพัฒนา). ผู้ให้บริการแบบ API ต้องยืนยันโดเมนผู้ส่งก่อน

`MAIL_FROM` ใส่ในรูป `ชื่อ <อีเมล>` (บน Vercel ไม่ต้องครอบด้วยเครื่องหมายคำพูด — ถ้าครอบมา ระบบตัดออกให้). ที่อยู่นี้ต้องยืนยันเป็นผู้ส่งกับผู้ให้บริการก่อน ไม่อย่างนั้น SMTP ตอบ `451 Invalid from`. อีเมลทุกฉบับใส่ Reply-To เป็น `MAIL_REPLY_TO` (ไม่บังคับ) หรือที่อยู่ใน `MAIL_FROM` — ผู้ให้บริการอาจเปลี่ยนที่อยู่ผู้ส่งที่เป็น Gmail (เช่น Brevo เปลี่ยนเป็น `…@<id>.brevosend.com`) แต่การตอบกลับยังมาที่อีเมลของเรา; อีเมลในนามคลินิกใช้ Reply-To ที่คลินิกตั้งไว้

**Google:** Google Cloud Console → APIs & Services → Credentials → Create OAuth client ID (Web application) → Authorized redirect URI: `<APP_URL>/api/auth/google/callback` ให้ตรงทุกตัวอักษร เช่น `https://localhost:3100/api/auth/google/callback` (ลงทะเบียนได้หลาย URI) → ใส่ `GOOGLE_CLIENT_ID` / `GOOGLE_CLIENT_SECRET` ใน `.env.local` แล้วรีสตาร์ท `npm run dev`

## หลายคลินิก (SaaS) และการยืนยันใบอนุญาต

- คลินิกสมัครที่ `/register/clinic` (ยืนยันอีเมลด้วย OTP) → ต้องแนบใบอนุญาตที่ `/onboarding` ก่อนใช้งาน (แบบ สส.๓, สส.๔, ใบประกอบวิชาชีพ)
- กฎตรวจสอบ + Gatekeeper: `src/lib/license.ts` · วิเคราะห์เอกสาร/Regex/กฎ: `docs/clinic-license-verification.md` · JSON Schema: `docs/license-extraction.schema.json`
- แยกข้อมูลแต่ละคลินิกด้วย PostgreSQL Row-Level Security (`db/migrations/002_multi_clinic.sql`, `src/lib/db.ts` → `runAsClinic`) — ข้อมูลเดิมและบัญชีทดลองอยู่ในคลินิก #1
- QR พร้อมเพย์ในหน้าคิดเงิน: ตั้งเลขพร้อมเพย์ที่ ผู้ใช้งานและสิทธิ์ → ข้อมูลคลินิก (ระบบไม่ได้รับแจ้งเมื่อเงินเข้า ต้องตรวจยอดก่อนกดปิดบิล)
- บัญชีเจ้าของสัตว์ไม่ผูกกับคลินิกใด — ต้อนรับเชื่อมบัญชีกับทะเบียนเจ้าของที่เคาน์เตอร์ (หรือเชื่อมอัตโนมัติด้วยอีเมล) ได้หลายคลินิก แต่ละคลินิกเห็นเฉพาะข้อมูลของตน; พอร์ทัลอ่านทีละคลินิก (ใน context ของคลินิกนั้น) แล้วแสดงรวมกัน — คำขอที่เจาะจงคลินิกส่ง header `X-Clinic-Id` (หรือ `?as_clinic=` สำหรับรูป/PDF)
- โลโก้คลินิก: ตั้งที่ ผู้ใช้งานและสิทธิ์ → ข้อมูลคลินิก (แสดงบนเมนู พอร์ทัล ใบเสร็จ และอีเมล)

## ใบส่งตัว, การแจ้งเตือน, คำขอนัดหมาย

- **ใบส่งตัว** (`/referrals`) — 2 ทาง: เจ้าของโอนประวัติออกจากพอร์ทัล หรือคลินิกออกใบส่งตัวให้. ได้รหัส + QR + PDF (ตรวจสอบได้ที่ `/verify/<code>`); คลินิกปลายทางกรอกรหัสเพื่อรับ แล้วกดรับ/ปฏิเสธ — ประวัติที่รับเข้ามาเป็นแบบอ่านอย่างเดียว
- **การแจ้งเตือน** — กระดิ่งสำหรับเจ้าหน้าที่ และ `/portal/notifications` สำหรับเจ้าของ (คำขอนัด, เปลี่ยนเวลานัด, ใบส่งตัว)
- **คำขอนัดหมาย** — เจ้าของขอนัดจากพอร์ทัล → ต้อนรับยืนยันตามเวลาที่ขอ / เปลี่ยนเวลาแล้วยืนยัน / ปฏิเสธ (เจ้าของได้รับแจ้งทุกครั้ง)
- **รูปสัตว์และน้ำหนัก** — เจ้าของอัปโหลดรูป ดูน้ำหนักจากคลินิก และบันทึกน้ำหนักที่บ้านได้ (การคำนวณยาใช้น้ำหนักจากคลินิกเท่านั้น)

## นัดหมายรวมทุกคลินิก และคลินิกภายนอก (ฝั่งเจ้าของ)

- **หน้านัดหมายรวม** (`/portal/appointments`) — นัดจากทุกคลินิกในระบบที่บัญชีผูกไว้ และนัดจากคลินิกภายนอกที่เจ้าของบันทึกเอง อยู่ในรายการเดียว เรียงตามวัน กรองตามคลินิก (ในระบบ / ภายนอก) และสัตว์เลี้ยงได้. ทุกแถวแสดงชื่อคลินิกพร้อมป้าย “ในระบบ” หรือ “คลินิกภายนอก”. ยกเลิกนัดของคลินิกในระบบได้จากหน้านี้โดยไม่ต้องสลับคลินิก
- **นัดคลินิกภายนอก** — ต้องระบุชื่อคลินิกทุกครั้ง, เวลาไม่บังคับ (ใบนัดส่วนใหญ่มีแค่วันที่), บริการใช้ประเภทเดิม และระบุชนิดวัคซีนเพิ่มได้ (ไม่บังคับ). ใช้ได้แม้บัญชียังไม่ผูกกับคลินิกใด
- **ชื่อคลินิกที่อยู่ในระบบ** — ช่องชื่อคลินิกแนะนำคลินิกในระบบ (`suggest.system_clinics`) ก่อนชื่อที่เคยพิมพ์. ถ้าชื่อตรงกับคลินิกในระบบ (ไม่สนตัวพิมพ์ ช่องว่าง จุด) นัดจะเก็บ `clinic_id` ของคลินิกนั้นและผูกกับประวัติสัตว์ตัวนั้นที่คลินิกนั้น (migration 018, ส่งออกเป็น `linked_clinic_id`) — ยังเป็นนัดของเจ้าของเท่านั้น คลินิกไม่เห็นและไม่ได้รับแจ้ง
- **แยกจากคลินิกเด็ดขาด** — เก็บในตาราง `external_*` ของบัญชีเจ้าของ (migration 013; `external_appointments.clinic_id` ใช้แค่ระบุชื่อคลินิก ตามข้อบน). ไม่มี API ฝั่งเจ้าหน้าที่ และ role `petcare_tenant` ของคลินิกไม่มีสิทธิ์อ่านตารางเลย. ไม่ถูกเขียนลง `appointments` / `vaccinations` ของคลินิกใด
- **สแกนใบนัด** — ถ่ายรูปใบนัด → AI (Claude `claude-opus-5-5` หรือ Gemini `gemini-3.5-flash-lite` — ถ้าโมเดลไม่ว่างจะลอง `gemini-3.8-flash`, `gemini-3.6-flash` ต่อ) อ่าน HN, ชื่อสัตว์, วันที่ (แปลง พ.ศ. ย่อ เช่น “6 มี.ค. 70” → 2027-03-06), บริการที่ติ๊ก/ไฮไลต์ แล้ว**กรอกฟอร์มให้ตรวจ** ไม่บันทึกเอง; ช่องที่อ่านไม่ชัดจะไฮไลต์ไว้. รูปเดียวหลายใบนัดได้ (กรอกทีละใบ). HN ที่เคยบันทึกจะเติมชื่อสัตว์/คลินิกให้. ต้องตั้ง `ANTHROPIC_API_KEY` หรือ `GEMINI_API_KEY` (ขอได้ที่ https://aistudio.google.com/apikey; ตั้งทั้งคู่ = ใช้ Claude เว้นแต่ `SLIP_SCAN_PROVIDER=gemini`; เปลี่ยนรุ่นด้วย `GEMINI_MODEL`) — ไม่ตั้ง = ซ่อนปุ่มสแกน (ยังแนบรูปและกรอกเองได้). รูปถูกลบ metadata และเก็บในฐานข้อมูล
- **แจ้งเตือน** — เตือนก่อนนัดตามที่ตั้งไว้ (24 / 3 ชม.; นัดที่ไม่มีเวลานับจาก 09:00) ในแอป + push เท่านั้น ไม่ส่งอีเมล (ระบบส่งอีเมลในนามคลินิกในระบบ). หัวข้อระบุชื่อคลินิกและ “(คลินิกภายนอก)” เสมอ. เลยวันนัดแล้วถาม “ไปตามนัดแล้วหรือยัง?” → บันทึกผล และวัคซีนที่ได้รับเข้า**ประวัติวัคซีนคลินิกภายนอก**ของเจ้าของ (แสดงรวมในหน้าประวัติการรักษา กรองตามคลินิกได้)

## สัตว์เลี้ยงของเจ้าของ: เพิ่มเอง และ “สัตว์ตัวเดียวกัน” ข้ามคลินิก

- **เพิ่มสัตว์เลี้ยงเอง** (`/portal/pets` → “เพิ่มสัตว์เลี้ยง”) — ใช้ได้แม้บัญชียังไม่ผูกคลินิก: ชื่อ ชนิด พันธุ์ เพศ วันเกิด สี หมายเหตุ และบันทึกน้ำหนักที่บ้าน (ยังไม่มีรูป — รอที่เก็บไฟล์ R2)
- **ลิงก์สัตว์ตัวเดียวกัน** — สัตว์ 1 ตัวอาจมีหลายทะเบียน (แต่ละคลินิก + ที่เจ้าของเพิ่มเอง) ระบุด้วย key `p<pet_id>` / `h<home_pet_id>`. ลิงก์ได้ 3 ทาง:
  - คลินิกลงทะเบียนสัตว์ให้บัญชีที่มีสัตว์**ชื่อและชนิดเดียวกัน**อยู่แล้ว → **เจ้าของ**ได้แจ้งเตือน + กล่อง “เป็นตัวเดียวกันไหม?” (ใช่ = ลิงก์, ไม่ใช่ = ไม่ถามซ้ำ) — คลินิกไม่รู้และไม่ได้รับข้อมูลใดเพิ่ม
  - เจ้าของกด “เป็นตัวเดียวกับ…” ในหน้าสัตว์ (แยกออกได้ด้วยปุ่ม ×)
  - ใบส่งตัวที่คลินิกปลายทางรับแล้ว (ลิงก์ให้อัตโนมัติ รวมใบเก่าที่รับก่อน migration 014)
- **ข้อมูลรวม** — หน้าสัตว์ (`/portal/pets/<pet_id>` หรือ `/portal/pets/h<id>`) แสดงกราฟน้ำหนักรวมทุกที่ (สีจุดตามคลินิก, จุดกลวง = ชั่งที่บ้าน), วัคซีน นัดหมาย และการตรวจจากทุกทะเบียนที่ลิงก์ — อ่านสดจากแต่ละคลินิก **ไม่คัดลอกข้อมูล**
- **ฟอร์มนัด/วัคซีนคลินิกภายนอก** — ช่องสัตว์เลี้ยงเป็น dropdown (สัตว์ทุกตัวแสดงครั้งเดียว + ชื่อที่เคยบันทึก + “พิมพ์ชื่อใหม่”); รายการที่บันทึกผูกกับสัตว์ตัวที่เลือก (`pet_key`) และแสดงในหน้าสัตว์ตัวนั้น
- เก็บในตารางของบัญชีเจ้าของ (`home_pets`, `home_pet_weights`, `pet_links`, `pet_match_dismissals` — migration 014) ไม่มี `clinic_id` และ role ของคลินิกเข้าไม่ได้ (เหมือน `external_*`)

## ความเป็นส่วนตัว (PDPA)

- **หน้า `/privacy`** (เปิดได้โดยไม่ต้องเข้าสู่ระบบ) — ผู้ควบคุมข้อมูล “ทีมผู้พัฒนา Pawbean”, ข้อมูลที่เก็บ, วัตถุประสงค์และฐานทางกฎหมาย, ผู้ให้บริการที่ได้รับข้อมูลและการส่งไปต่างประเทศ (Vercel, Supabase สิงคโปร์, Brevo, Google, Gemini/Anthropic), ระยะเวลาเก็บ, สิทธิของเจ้าของข้อมูล, การแจ้งเหตุละเมิด และข้อ 10 การประมวลผลข้อมูลแทนคลินิก. อีเมลติดต่อตั้งที่ `NEXT_PUBLIC_PRIVACY_EMAIL` (ฝังตอน build — เปลี่ยนแล้วต้อง redeploy)
- **ขอความยินยอม** — ทุกทางสมัคร (เจ้าของ, Google, คลินิก) ต้องติ๊กยอมรับ (`accept_privacy: true`, ไม่ติ๊ก → 400); คลินิกยอมรับข้อตกลงผู้ประมวลผลข้อมูลด้วย. บัญชีที่ยังไม่ยอมรับฉบับปัจจุบันจะพบหน้ายอมรับก่อนหน้าอื่นทุกหน้า — แก้นโยบายแล้วเปลี่ยน `PRIVACY_VERSION` ใน `src/lib/privacy.ts` ทุกคนจะถูกถามใหม่
- **วิธีลบบัญชี** — กล่อง `/privacy#delete-account` บอกขั้นตอน (ลบเองในบัญชี หรืออีเมลมาขอ ลบภายใน 30 วัน) สิ่งที่ถูกลบ และข้อมูลที่คลินิกยังเก็บ; ใช้เป็นลิงก์ขอลบบัญชีบนเว็บได้
- **AI อ่านใบนัด** — ต้องได้ความยินยอมแยก (ถามก่อนสแกนครั้งแรก; ไม่ยินยอม = แนบรูปและกรอกเอง). server ปฏิเสธด้วย 403 `AI_CONSENT_REQUIRED`; ถอนได้ที่หน้าตั้งค่าบัญชี
- **หลักฐาน** — ทุกการให้/ถอนความยินยอมบันทึกใน `consent_events` (migration 015)
- นโยบายนี้ยังไม่ผ่านการตรวจของนักกฎหมาย — ควรตรวจก่อนใช้งานเชิงพาณิชย์

## วัคซีนและอีเมลถึงเจ้าของสัตว์

- **โปรแกรมวัคซีนแยกชนิดสัตว์** — ตั้งที่หน้าคลังยา (เข็มแรก/ระยะห่าง/กระตุ้น) → บันทึกวัคซีนแล้วนัดเข็มถัดไปให้อัตโนมัติ. ค่าใน `db/demo-vaccine-protocols.sql` เป็น**ตัวอย่างสำหรับเดโมเท่านั้น** ต้องให้สัตวแพทย์ตรวจสอบก่อนใช้งานจริง
- **อีเมลถึงเจ้าของ** — เตือนนัด, เตือนวัคซีน, ใบเสร็จ PDF, แจ้งเปลี่ยน/ยกเลิกนัด. แต่ละคลินิกเปิด/ปิดได้ที่ ผู้ใช้งานและสิทธิ์ → อีเมลแจ้งเตือน (ชื่อผู้ส่ง, อีเมลตอบกลับ, จำนวนวันเตือนวัคซีนล่วงหน้า, ปุ่มส่งอีเมลทดสอบ)
- **งานตามเวลา** (ลบ OTP หมดอายุ + ส่งอีเมลเตือน) — เซิร์ฟเวอร์ที่เปิดค้างไว้จะรันเองทุก 5 นาที. โฮสต์แบบ serverless ให้ตั้ง `INTERNAL_CRON=off` + `CRON_SECRET` แล้วเรียก `GET /api/cron/reminders` เป็นระยะ (header `Authorization: Bearer <CRON_SECRET>` หรือ `?key=<CRON_SECRET>`) — การเตือนแต่ละรายการส่งครั้งเดียวเสมอ

## เวชระเบียน: คัดกรอง, SOAP, สั่งยา, รูปผลตรวจ
- **คัดกรอง (พยาบาล/ผู้ช่วย, role `NURSE`)** — ปุ่ม “คัดกรอง” ที่หน้าคิว: น้ำหนัก, T, HR, RR, อาการสำคัญ, HPI พร้อมเตือนค่าผิดปกติตามชนิดสัตว์ → ค่าถูกดึงไปหน้า OPD อัตโนมัติ (`PUT /api/visits/:id/triage`)
- **OPD แบบ SOAP** — วินิจฉัยแยกโรค (หลายรายการ) + วินิจฉัยสุดท้าย, คำแนะนำเจ้าของ, บันทึกภายใน (ไม่แสดงให้เจ้าของ/ไม่ส่งต่อ)
- **สั่งยาแบบโครงสร้าง + ค่าตั้งต้นแยกชนิดสัตว์** — ตั้งที่หน้าคลังยา (ความแรง mg/หน่วย + ตาราง หมา/แมว/กระต่าย: mg/kg, สูงสุด, วิธีให้, ความถี่, มื้อ, วัน, หมายเหตุฉลาก).
  หน้า OPD เลือกยาแล้วคำนวณ น้ำหนัก × mg/kg ปัดเป็น ¼ เม็ด และกรอกวิธีใช้/จำนวนจ่ายให้ โดย **ไม่ใช้ค่าข้ามชนิดสัตว์** และเตือนเมื่อ: ไม่มีน้ำหนัก, ไม่มีค่าตั้งต้นของชนิดนั้น, เกินขนาดสูงสุด, ปัดต่างเกิน 15%, น้ำหนักเปลี่ยนหลังคำนวณ, ชื่อยาตรงกับประวัติแพ้ยา (`PUT /api/medicines/:id/presets`).
  ค่าใน `db/demo-dose-presets.sql` เป็น **ตัวอย่างสำหรับเดโมเท่านั้น**
- **รูปผลตรวจ 5 หมวด** (Lab, Rapid test, X-ray/US, กล้องจุลทรรศน์, ติดตามอาการ) — อัปโหลดจากคัดกรอง/OPD/หน้าประวัติสัตว์, กรองตามหมวด, เทียบก่อน/หลัง.
  ระบบลบ EXIF/GPS, ทำรูปย่อ, ตรวจชนิดไฟล์จากเนื้อไฟล์, ลบแบบซ่อน (ต้องมีเหตุผล). ไฟล์เก็บที่ `.media/` (`MEDIA_DIR`) หรือ Supabase Storage (`STORAGE_DRIVER=supabase`) ผ่าน `src/lib/storage`; ไฟล์เกิน 4 MB เบราว์เซอร์อัปโหลดตรงไปที่ storage ด้วยลิงก์ใช้ครั้งเดียว
- ฐานข้อมูลเดิม: `npm run db:migrate` แล้ว `psql … -f db/demo-dose-presets.sql` ถ้าต้องการค่าตัวอย่าง

## ฐานข้อมูล

| คำสั่ง | ใช้ทำอะไร |
|---|---|
| `npm run db:reset` | **ลบทุกตาราง** แล้วสร้างใหม่ + ข้อมูลตัวอย่าง (`DATABASE_URL`) — ใช้กับฐานข้อมูลทดลองเท่านั้น |
| `npm run db:demo` | เล่น flow ตัวอย่างผ่าน API (คำขอนัด, ใบส่งตัว, การแจ้งเตือน) — หลัง `db:reset` ขณะ dev server เปิดอยู่ |
| `npm run db:migrate` | อัปเกรดฐานข้อมูลเดิมโดยไม่ลบข้อมูล — รันเฉพาะไฟล์ใน `db/migrations` ที่ยังไม่เคยรัน (บันทึกในตาราง `schema_migrations`) |
| `npm run db:setup` | เตรียมฐานข้อมูล production ที่**ว่างเปล่า** (`PROD_DATABASE_URL`): ตาราง + บทบาท ไม่มีข้อมูลตัวอย่าง; บน Supabase ปิดการเข้าถึงผ่าน Data API ให้ด้วย. รันซ้ำ = อัปเกรด migration ใหม่ — **รันก่อน deploy โค้ดที่มี migration ใหม่ทุกครั้ง** |

## Deploy (ตัวอย่าง: Vercel + Supabase)

1. สร้างโปรเจกต์ Supabase → ใส่ connection string ใน `PROD_DATABASE_URL` (`.env.local`) → `npm run db:setup`
2. Import repo ใน Vercel แล้วตั้ง Environment Variables:
   - `DATABASE_URL` — Supabase **Transaction pooler** (พอร์ต 6543)
   - `JWT_ACCESS_SECRET`, `JWT_REFRESH_SECRET`, `CRON_SECRET` — สุ่มใหม่ ห้ามใช้ค่าเดียวกับเครื่องพัฒนา
     (`node -e "console.log(require('crypto').randomBytes(48).toString('base64url'))"`)
   - `APP_URL` — URL ของเว็บ (ไม่มี `/` ท้าย), `INTERNAL_CRON=off`
   - ค่าส่งอีเมล + `MAIL_FROM` (+ `MAIL_REPLY_TO` ถ้าต้องการ), และ `GOOGLE_CLIENT_ID` / `GOOGLE_CLIENT_SECRET` ถ้าใช้
   - `ANTHROPIC_API_KEY` หรือ `GEMINI_API_KEY` ถ้าจะเปิดสแกนใบนัดคลินิกภายนอก (+ `SLIP_SCAN_PROVIDER=gemini` ถ้าตั้งทั้งคู่แต่จะใช้ Gemini)
   - `STORAGE_DRIVER=supabase`, `SUPABASE_URL`, `SUPABASE_SECRET_KEY` — ที่เก็บรูปผลตรวจ: สร้าง bucket `petcare-media` แบบ **private** จำกัดไฟล์ 20 MB
   - `FCM_PROJECT_ID`, `FCM_CLIENT_EMAIL`, `FCM_PRIVATE_KEY` ถ้าใช้แจ้งเตือนบนมือถือ
   - `NEXT_PUBLIC_PRIVACY_EMAIL` — อีเมลติดต่อเรื่องข้อมูลส่วนบุคคลในหน้า `/privacy` (ตั้งเป็นแบบ Config ได้ ไม่ใช่ความลับ)
3. Google Cloud Console: เพิ่ม redirect URI `<APP_URL>/api/auth/google/callback` และ JavaScript origin `<APP_URL>`
4. ตั้ง Function Region ใกล้ฐานข้อมูล แล้ว Redeploy

งานตามเวลา: `vercel.json` เรียก `/api/cron/reminders` วันละครั้ง ราว 18:00 น. (Vercel Hobby ได้วันละครั้ง) จึงเตือนนัดของวันถัดไปได้ แต่ตัวเลือก “เตือนก่อน 3 ชั่วโมง” ต้องใช้ cron ภายนอกเรียก endpoint เดียวกันทุก 5–15 นาที

ห้าม commit ไฟล์ `.env*` (มี secret) — ดูชื่อตัวแปรทั้งหมดได้ที่ `.env.example`

## หน้าจอ

| # | หน้าจอ | Path | บทบาท |
|---|---|---|---|
| 1 | เข้าสู่ระบบ / สมัครสมาชิก / ลืมรหัสผ่าน | `/login`, `/register`, `/forgot-password` | Public |
| 2 | พอร์ทัลเจ้าของสัตว์ (Desktop) | `/portal` | Owner |
| 3 | Dashboard ภาพรวมคลินิก | `/dashboard` | Staff (ยอดขายเฉพาะ Manager) |
| 4 | ทะเบียนเจ้าของและสัตว์เลี้ยง | `/patients`, `/patients/[id]` | Staff |
| 5 | ระบบนัดหมาย (ปฏิทินรายสัปดาห์) | `/appointments` | Staff |
| 6 | คิวตรวจรายวัน (State board) | `/queue` | Staff |
| 7 | บันทึกการตรวจรักษา (OPD) | `/opd` | Vet, Manager (บันทึกได้เฉพาะ Vet) |
| 8 | ตารางและประวัติวัคซีน | `/vaccines` | Staff |
| 9 | คลังยาแยกล็อต | `/inventory` | Staff (รับเข้า/แก้ไขเฉพาะ Manager) |
| 10 | รับฝากเลี้ยง (Pet Hotel) | `/hotel` | Receptionist, Manager |
| 11 | คิดเงินและออกใบเสร็จ (POS) | `/billing` | Receptionist, Manager |
| 12 | รายงาน | `/reports` | Manager |
| 13 | ผู้ใช้งานและสิทธิ์ / ข้อมูลคลินิก / อีเมลแจ้งเตือน | `/settings` | Manager |
| 14 | ใบส่งตัว | `/referrals` | Staff |
| 15 | สมัครคลินิก + ส่งใบอนุญาต | `/register/clinic`, `/onboarding` | Public / Manager |
| 16 | ตรวจสอบใบส่งตัว | `/verify/[code]` | Public |
| 17 | นโยบายความเป็นส่วนตัว | `/privacy` | Public |

พอร์ทัลเจ้าของสัตว์: `/portal`, `/portal/pets`, `/portal/pets/[id]` (สัตว์ของคลินิก) / `/portal/pets/h[id]` (สัตว์ที่เพิ่มเอง), `/portal/history`, `/portal/appointments`, `/portal/bills`, `/portal/referrals`, `/portal/notifications`, `/portal/settings`

## Workflow & State Machine

```
นัดหมาย / Walk-in → [ต้อนรับ] ลงทะเบียน + เปิดคิว  ─────────────► WAITING
                    [สัตวแพทย์] เรียกคิว  PATCH /visits/:id/call ─► IN_PROGRESS
                    [สัตวแพทย์] บันทึกการรักษา POST /visits/:id/treatment
                       └ 1 transaction: treatment + prescriptions + ตัดสต็อก FEFO
                         + vaccinations (นัดเข็มถัดไป) + บิล + นัดติดตาม ────► DISPENSING
                    [การเงิน] รับชำระ POST /invoices/pay ───────────────────► COMPLETED
```

Pet Hotel: เลือกช่วงวันที่ → ดูกรงว่าง → check-in (ล็อกแถวกรง `FOR UPDATE` + exclusion constraint `no_cage_overlap`) → บันทึกการดูแลรายวัน → check-out (คำนวณจำนวนคืน → ส่งยอดเข้าบิลค้างชำระของเจ้าของ)

## API (prefix `/api`)

| Method | Endpoint | Roles |
|---|---|---|
| POST | /auth/login · /auth/refresh · /auth/logout | Public |
| POST | /auth/register/send-otp · /auth/register/verify-otp · /auth/register · /auth/register/clinic | Public |
| POST | /auth/forgot-password · /auth/forgot-password/verify-otp · /auth/reset-password | Public |
| GET | /auth/google → /auth/google/callback · GET /auth/google/pending · POST /auth/google/complete | Public |
| GET | /auth/providers | Public |
| GET | /auth/me | ทุก Role |
| GET / POST | /auth/consent (ยอมรับนโยบาย / ยินยอม-ถอน AI อ่านใบนัด) | ทุก Role (ai_scan เฉพาะ Owner) |
| GET / POST | /owners | Staff / Receptionist, Manager |
| GET / POST | /pets | Staff / Receptionist, Manager |
| GET | /pets/:id | ทุก Role (Owner เฉพาะสัตว์ของตน) |
| GET / POST | /appointments | ทุก Role |
| PATCH | /appointments/:id/status | Receptionist, Vet, Manager |
| GET | /visits/today | Receptionist, Vet, Manager |
| POST | /visits | Receptionist, Manager |
| PATCH | /visits/:id/call | Veterinarian |
| POST | /visits/:id/treatment | Veterinarian |
| GET | /medicines | Receptionist, Vet, Manager |
| POST | /stock-lots | Manager |
| POST | /stock-lots/dispense | Receptionist, Vet, Manager |
| GET | /boardings/cages?from&to | Receptionist, Manager |
| POST | /boardings/check-in · /boardings/:id/check-out | Receptionist, Manager |
| GET | /invoices/pending | Receptionist, Manager |
| POST | /invoices/pay | Receptionist, Manager |
| GET | /invoices/:id/pdf | Receptionist, Manager, Owner |
| GET | /reports/dashboard · /reports/low-stock | Manager |

เพิ่มเติม: `/auth/switch-clinic`, `/appointments/requests`, `/referrals` (+ `/claim`, `/:id/accept|reject|pdf`), `/notifications`, `/pets/:id/photo|weights`, `/medicines/:id/protocols`, `/medical-files`, `/clinic` (+ `/logo`, `/mail-settings`, `/license`), `/invoices/:id/email|qr`, `/cron/reminders`, `/portal`, `/portal/appointments` (นัดรวมทุกคลินิก), `/portal/external-appointments` (+ `/:id`, `/:id/outcome`), `/portal/external-slips` (+ `/:id`, `/:id/scan`), `/portal/external-vaccinations` (+ `/:id`), `/portal/pets` (+ `/:key`, `/:key/weights`, `/:key/weights/:wid`), `/portal/pet-links` (+ `/:key`, `/dismiss`), `/doctors`, `/vaccinations`, `/services`, `/cages`, `/users`, `/roles`, `/boardings/:id/logs|arrive|cancel`, `/invoices/:id/items`, `/reports/revenue`, `/reports/operations`

การตอบกลับข้อผิดพลาด: `{ "error": "ข้อความ", "details": ... }` — 400 ข้อมูลไม่ถูกต้อง/สต็อกไม่พอ · 401 ไม่ได้เข้าสู่ระบบ · 403 นอกสิทธิ์ · 404 ไม่พบ · 409 สถานะขัดแย้ง/จองซ้อน · 429 ทำรายการบ่อยเกินไป/บัญชีถูกล็อก

### เอกสาร API (Swagger / OpenAPI 3.0)

เอกสาร API (156 operation ใน 119 เส้นทาง ครบทุก endpoint รวมนัดรวม/คลินิกภายนอก, สัตว์เลี้ยงที่เพิ่มเอง/ลิงก์ และ `/auth/consent`) อยู่ที่ [`word/swagger/`](word/swagger/) แยกจากระบบหลัก ไม่ถูก build และไม่ถูก deploy

- `openapi.yaml` / `openapi.json` — นำเข้า Swagger Editor, Postman หรือ Insomnia ได้
- `index.html` — ดับเบิลคลิกเปิดด้วยเบราว์เซอร์เพื่ออ่านเอกสารได้ทันที (ต้องต่ออินเทอร์เน็ต)
- ทดลองยิง API จริงจากหน้า Swagger: คัดลอก `index.html` + `openapi.yaml` ไปที่ `public/swagger/` ชั่วคราว → `npm run dev` → เปิด http://localhost:3000/swagger/index.html → เสร็จแล้วลบ `public/swagger/` ทิ้ง (ห้าม commit) — ขั้นตอนเต็มอยู่ใน [`word/swagger/README.md`](word/swagger/README.md)

## โครงสร้างโปรเจกต์

```
db/schema.sql            ตารางพื้นฐาน + constraints (CHECK, EXCLUDE, partial unique)
db/migrations/           การเปลี่ยนแปลงตาราง 001–018 (หลายคลินิก/RLS, เวชระเบียน, ใบส่งตัว, วัคซีน, คลินิกภายนอก, สัตว์เลี้ยงของเจ้าของ, PDPA, รูปของเจ้าของ …)
db/seed.ts · db/demo.ts  ข้อมูลตัวอย่าง · flow ตัวอย่างผ่าน API
db/setup.ts              เตรียมฐานข้อมูล production ว่าง
src/proxy.ts             ป้องกันหน้าเว็บตามบทบาท (Next 16 "proxy" = middleware เดิม)
src/lib/api.ts           route() wrapper: ตรวจ JWT + RBAC (403) + แปลง error
src/lib/auth.ts          JWT sign/verify
src/lib/db.ts            pg Pool + withTransaction()
src/lib/services/        stock.ts (FEFO), billing.ts (รวมบิล), referrals.ts, mail.ts, jobs.ts (งานตามเวลา),
                         externalClinics.ts, slipScan.ts, ownerPets.ts (สัตว์ของเจ้าของ/ลิงก์), consent.ts (PDPA), ...
src/lib/privacy.ts       เวอร์ชันนโยบายความเป็นส่วนตัว + ผู้ควบคุมข้อมูล + อีเมลติดต่อ
src/lib/storage/         ที่เก็บไฟล์รูป (local / Supabase Storage)
src/app/api/**           RESTful route handlers
src/app/(staff)/**       หน้าจอเจ้าหน้าที่ (sidebar)
src/app/portal           พอร์ทัลเจ้าของสัตว์
tests/backend.test.ts    integration tests
word/                    เอกสารโครงงาน (ไม่เกี่ยวกับการ build) — ดูหัวข้อถัดไป
```

## เอกสารโครงงาน (`word/`)

| ไฟล์ / โฟลเดอร์ | เนื้อหา |
|---|---|
| `ระบบโรงพยาบาลสัตว์.docx` | รายงานโครงงานฉบับรวม 4 สัปดาห์: Requirement, Use Case, State Machine, ER Diagram, หน้าจอ, API Spec, Backend, Frontend + บริการภายนอก, การทดสอบ และการ deploy |
| `ระบบโรงพยาบาลสัตว์ - สไลด์นำเสนอ.pptx` | สไลด์นำเสนอ |
| `swagger/` | เอกสาร API แบบ OpenAPI 3.0 + Swagger UI (ดูหัวข้อ API ด้านบน) |
| `diagrams/` | Use Case, State Machine, ER Diagram 4 กลุ่ม และสถาปัตยกรรมระบบ (PNG) |
| `screenshots/` | ภาพหน้าจอจากเว็บทดลอง ทั้งหน้าจอคอมพิวเตอร์และมือถือ |

## โทนสี

| ใช้กับ | สี |
|---|---|
| Primary — ปุ่มหลัก, แถบเมนู | Teal `#0D9488` (teal-600) |
| Accent — ไฮไลต์, แจ้งเตือนนัด, Badge | Amber `#F59E0B` (amber-500) |
| พื้นหลัง / การ์ด | `#F8FAFC` (slate-50) / `#FFFFFF` |
| หัวข้อ / เนื้อหา | `#0F172A` (slate-900) / `#475569` (slate-600) |

ฟอนต์ใบเสร็จ PDF: Sarabun (SIL Open Font License) ใน `assets/fonts`
