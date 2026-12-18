# เอกสาร API แบบ Swagger (OpenAPI 3.0)

เอกสาร API ของระบบโรงพยาบาลสัตว์ (เวอร์ชัน 1.1.0) ประกอบด้วย 156 operation ใน 119 เส้นทาง ตรงกับ Route Handler ทุกไฟล์ใน `src/app/api`
แบ่งหมวด (tag) ตามตารางที่ 5.1–5.11 ในไฟล์ Word — รวม endpoint ใหม่ของบัญชีเจ้าของ: นัดรวมทุกคลินิก, คลินิกภายนอก + สแกนใบนัดด้วย AI,
สัตว์เลี้ยงที่เพิ่มเอง + ลิงก์ตัวเดียวกัน (`/portal/...`) และความยินยอม PDPA (`/auth/consent`)

| ไฟล์ | ใช้ทำอะไร |
|---|---|
| `index.html` | ดับเบิลคลิกเปิดในเบราว์เซอร์ได้เลย ไม่ต้องรันเซิร์ฟเวอร์ (ต้องต่ออินเทอร์เน็ตเพื่อโหลด Swagger UI) |
| `openapi.yaml` | ไฟล์ข้อกำหนด: วางใน https://editor.swagger.io หรือนำเข้า Postman / Insomnia |
| `openapi.json` | เนื้อหาเดียวกับ `openapi.yaml` ในรูปแบบ JSON |

## สำหรับผู้ตรวจสอบ: ทดลองเรียก API จริงผ่าน Swagger

โฟลเดอร์ `word/` แยกจากระบบหลัก ไม่มีไฟล์ `.ts` / `.js` จึงไม่ถูกนำไป build, type-check หรือ lint
และ `npm run dev` จะไม่เปิดให้เข้าไฟล์ในโฟลเดอร์นี้ ถ้าจะทดลองยิง API จริงจากหน้า Swagger ให้คัดลอกไฟล์ไปไว้ที่โฟลเดอร์ `public/swagger/` ชั่วคราว

**1. คัดลอกไฟล์** (รันที่โฟลเดอร์รากของโปรเจกต์)

```bash
# Git Bash / macOS / Linux
mkdir -p public/swagger && cp word/swagger/index.html word/swagger/openapi.yaml public/swagger/
```

```powershell
# Windows PowerShell
New-Item -ItemType Directory -Force public\swagger; Copy-Item word\swagger\index.html, word\swagger\openapi.yaml public\swagger\
```

**2. รันระบบ** ตามขั้นตอนใน README หลัก (ฐานข้อมูล + `.env.local`) แล้วสั่ง `npm run dev`

**3. เปิด** http://localhost:3000/swagger/index.html

- เลือก Server `http://localhost:3000/api` (ตัวแรก)
- เปิด `POST /auth/login` → **Try it out** → ใส่อีเมลและรหัสผ่านของบัญชีตัวอย่าง (ดู README หลัก) → **Execute**
- ระบบตั้ง Cookie ให้อัตโนมัติ เรียก endpoint อื่นต่อได้เลย หรือคัดลอก `access_token` ไปใส่ที่ปุ่ม **Authorize** → `bearerAuth`
- หน้า Swagger กับ API อยู่บนเว็บเดียวกัน จึงไม่ติด CORS

**4. ทดลองเสร็จแล้วลบออก** เพื่อไม่ให้กระทบระบบหลัก และไม่ให้หน้า Swagger ขึ้นไปกับการ deploy

```bash
rm -rf public/swagger                         # Git Bash / macOS / Linux
Remove-Item -Recurse -Force public\swagger    # Windows PowerShell
```

> อย่า commit โฟลเดอร์ `public/swagger/` ไฟล์ทุกอย่างใน `public/` จะถูกเปิดเป็นหน้าเว็บสาธารณะเมื่อ deploy

**ไม่ต้องรันระบบ:** ดับเบิลคลิก `word/swagger/index.html` เพื่ออ่านเอกสารได้เลย
แต่ปุ่ม "Try it out" อาจถูกเบราว์เซอร์บล็อก (CORS) ถ้าต้องการยิงจริงแบบนี้ ให้นำเข้า `openapi.yaml` ใน Postman / Insomnia แทน

## ข้อตกลงร่วม

- ทุกเส้นทางขึ้นต้นด้วย `/api` รับ-ส่ง JSON ยกเว้นการอัปโหลดไฟล์ใช้ `multipart/form-data`
- Access Token อายุ 30 นาที, Refresh Token 7 วัน ใช้ได้ครั้งเดียว (`POST /auth/refresh`)
- ข้อผิดพลาด: `{ "error": "ข้อความ", "details": ... }` รหัส 400 / 401 / 403 / 404 / 409 / 429 / 500 (บาง endpoint มี 410 / 502 / 503 ระบุไว้ในแต่ละ operation)
- สมัครสมาชิก (`/auth/register`, `/auth/register/clinic`, `/auth/google/complete`) ต้องส่ง `accept_privacy: true`
- 5 บทบาท: OWNER, RECEPTIONIST, VET, NURSE, MANAGER — แต่ละ operation ระบุบทบาทที่เรียกได้ในคำอธิบาย

ไฟล์ในโฟลเดอร์นี้แยกจากโค้ดหลัก ไม่ได้ติดตั้ง Swagger ลงในแอป หากโค้ด API เปลี่ยน ต้องปรับไฟล์เหล่านี้ตาม
