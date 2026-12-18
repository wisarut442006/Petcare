import "server-only";
import { join } from "node:path";
import PDFDocument from "pdfkit";
import QRCode from "qrcode";
import sharp from "sharp";
import { MEDIA_CATEGORY } from "../medical";
import { storage } from "../storage";
import { formatCode, verifyUrl, type Snapshot } from "./referrals";

const FONT = join(process.cwd(), "assets", "fonts", "Sarabun-Regular.ttf");
const FONT_BOLD = join(process.cwd(), "assets", "fonts", "Sarabun-Bold.ttf");
const TEAL = "#0D9488";
const SLATE900 = "#0F172A";
const SLATE600 = "#475569";
const SLATE400 = "#94A3B8";

const SPECIES: Record<string, string> = { dog: "สุนัข", cat: "แมว", rabbit: "กระต่าย", bird: "นก", other: "อื่น ๆ" };
const SEX: Record<string, string> = { male: "ผู้", female: "เมีย", unknown: "ไม่ระบุ" };
const thDate = (d: string | null | undefined) =>
  d ? new Date(/^\d{4}-\d{2}-\d{2}$/.test(d) ? `${d}T00:00:00+07:00` : d).toLocaleDateString("th-TH", { timeZone: "Asia/Bangkok", day: "numeric", month: "short", year: "numeric" }) : "-";

/**
 * ใบส่งตัว / สรุปประวัติการรักษา (A4). Content = the frozen snapshot only: no prices, no internal notes.
 * The code + QR sit small in the top-right corner; the QR opens the public verification page.
 */
export async function referralPdf(r: { code: string; created_at: string; expires_at: string; snapshot_sha256: string; snapshot: Snapshot }) {
  const s = r.snapshot;
  const code = formatCode(r.code);
  const qr = await QRCode.toBuffer(verifyUrl(r.code), { errorCorrectionLevel: "M", margin: 1, width: 240, color: { dark: "#0F172A", light: "#FFFFFF" } });
  const fingerprint = r.snapshot_sha256.slice(0, 16).toUpperCase();

  // image thumbnails → PNG (pdfkit draws JPEG/PNG only)
  const thumbs = new Map<number, Buffer>();
  for (const f of s.files) {
    if (!f.thumb_key) continue;
    const data = await storage().get(f.thumb_key).catch(() => null);
    if (data) thumbs.set(f.n, await sharp(data).png().toBuffer());
  }

  const doc = new PDFDocument({ size: "A4", margin: 48, bufferPages: true, info: { Title: `ใบส่งตัว ${code}` } });
  doc.registerFont("th", FONT);
  doc.registerFont("th-bold", FONT_BOLD);
  const chunks: Buffer[] = [];
  doc.on("data", (c: Buffer) => chunks.push(c));
  const done = new Promise<Buffer>((resolve) => doc.on("end", () => resolve(Buffer.concat(chunks))));

  const L = 48;
  const R = doc.page.width - 48;
  const W = R - L;
  const BOTTOM = doc.page.height - 70;
  let y = 0;
  const ensure = (h: number) => {
    if (y + h > BOTTOM) {
      doc.addPage();
      y = 48;
    }
  };
  const heading = (t: string) => {
    ensure(40);
    y += 8;
    doc.font("th-bold").fontSize(13).fillColor(TEAL).text(t, L, y);
    y = doc.y + 2;
    doc.moveTo(L, y).lineTo(R, y).strokeColor("#CCFBF1").lineWidth(1).stroke();
    y += 6;
  };
  const para = (label: string, value: unknown, x = L, w = W) => {
    if (value == null || value === "") return;
    const text = String(value);
    doc.font("th").fontSize(10);
    const h = doc.heightOfString(`${label}: ${text}`, { width: w });
    ensure(h + 2);
    doc.font("th-bold").fillColor(SLATE600).text(`${label}: `, x, y, { width: w, continued: true });
    doc.font("th").fillColor(SLATE900).text(text);
    y = doc.y + 2;
  };

  // header band (source clinic)
  doc.rect(0, 0, doc.page.width, 84).fill(TEAL);
  doc.fillColor("#FFFFFF").font("th-bold").fontSize(18).text(s.source_clinic.name, L, 20, { width: W - 150, lineBreak: false, ellipsis: true });
  const contact = [s.source_clinic.address, s.source_clinic.province, s.source_clinic.phone && `โทร ${s.source_clinic.phone}`].filter(Boolean).join(" · ");
  doc.font("th").fontSize(9).text(contact, L, 48, { width: W - 150, lineBreak: false, ellipsis: true });
  doc.font("th-bold").fontSize(14).text("ใบส่งตัว / สรุปประวัติการรักษา", L, 24, { width: W, align: "right" });
  doc.font("th").fontSize(8).text("REFERRAL · MEDICAL HISTORY SUMMARY", L, 46, { width: W, align: "right" });

  // code + QR, small, top-right corner
  const qrSize = 64;
  doc.image(qr, R - qrSize, 94, { width: qrSize, height: qrSize });
  doc.fillColor(SLATE600).font("th").fontSize(8).text("รหัสใบส่งตัว", R - qrSize - 112, 98, { width: 104, align: "right" });
  doc.fillColor(SLATE900).font("th-bold").fontSize(13).text(code, R - qrSize - 112, 110, { width: 104, align: "right" });
  doc.fillColor(SLATE400).font("th").fontSize(7).text(`ใช้ได้ถึง ${thDate(r.expires_at)}`, R - qrSize - 112, 130, { width: 104, align: "right" });
  doc.text("สแกนเพื่อตรวจสอบเอกสาร", R - qrSize - 112, 140, { width: 104, align: "right" });

  // pet & owner
  y = 96;
  const p = s.pet as any;
  doc.fillColor(SLATE900).font("th-bold").fontSize(16).text(`${p.name}`, L, y, { width: W - 190 });
  y = doc.y;
  doc.font("th").fontSize(10).fillColor(SLATE600);
  const line1 = [SPECIES[p.species] ?? p.species, p.breed, SEX[p.sex] ?? null, p.neutered ? "ทำหมันแล้ว" : null, p.color && `สี${p.color}`].filter(Boolean).join(" · ");
  doc.text(line1, L, y, { width: W - 190 });
  y = doc.y;
  doc.text(`วันเกิด ${thDate(p.birth_date)} · น้ำหนักล่าสุด ${p.weight_kg ? `${p.weight_kg} กก.` : "-"} · ไมโครชิป ${p.microchip ?? "-"}`, L, y, { width: W - 190 });
  y = doc.y;
  doc.text(`เจ้าของ ${s.owner.full_name} · ${s.owner.phone}${s.owner.email ? ` · ${s.owner.email}` : ""}`, L, y, { width: W - 190 });
  y = Math.max(doc.y, 94 + qrSize) + 10;

  if (p.allergies) {
    doc.font("th-bold").fontSize(10);
    const h = doc.heightOfString(`ประวัติแพ้ยา / ข้อควรระวัง: ${p.allergies}`, { width: W - 20 }) + 12;
    doc.roundedRect(L, y, W, h, 6).fill("#FFF1F2");
    doc.fillColor("#BE123C").text(`ประวัติแพ้ยา / ข้อควรระวัง: ${p.allergies}`, L + 10, y + 6, { width: W - 20 });
    y += h + 6;
  }

  // treatment history
  heading(`ประวัติการรักษา (${s.visits.length} ครั้ง)`);
  if (!s.visits.length) para("หมายเหตุ", "ยังไม่มีบันทึกการตรวจรักษา");
  for (const v of s.visits as any[]) {
    ensure(46);
    // Two columns: the row ends below the taller one (an empty column must not pull it back up).
    const top = y;
    doc.font("th-bold").fontSize(11).fillColor(SLATE900).text(`${thDate(v.visit_date)} · ${v.diagnosis ?? v.chief_complaint ?? "-"}`, L, top, { width: W * 0.7 });
    let bottom = doc.y;
    if (v.doctor_name) {
      doc.font("th").fontSize(9).fillColor(SLATE600).text(v.doctor_name, L + W * 0.7, top + 2, { width: W * 0.3, align: "right" });
      bottom = Math.max(bottom, doc.y);
    }
    y = bottom + 2;
    const vitals = [v.weight_kg && `${v.weight_kg} กก.`, v.temperature_c && `${v.temperature_c}°C`, v.heart_rate && `HR ${v.heart_rate}`, v.respiratory_rate && `RR ${v.respiratory_rate}`].filter(Boolean).join(" · ");
    para("อาการ", v.symptoms, L + 10, W - 10);
    para("ตรวจร่างกาย", v.examination, L + 10, W - 10);
    para("สัญญาณชีพ", vitals || null, L + 10, W - 10);
    para("หัตถการ", v.procedures, L + 10, W - 10);
    para("แผนการรักษา", v.plan, L + 10, W - 10);
    para("คำแนะนำ", v.advice, L + 10, W - 10);
    const rx = (v.prescriptions ?? []) as any[];
    if (rx.length) para("ยา", rx.map((x) => `${x.name} × ${x.quantity} ${x.unit}${x.dosage ? ` (${x.dosage})` : ""}`).join("; "), L + 10, W - 10);
    y += 6;
    doc.moveTo(L, y - 3).lineTo(R, y - 3).strokeColor("#E2E8F0").lineWidth(0.5).stroke();
  }

  // vaccinations
  heading(`วัคซีน (${s.vaccinations.length})`);
  if (!s.vaccinations.length) para("หมายเหตุ", "ยังไม่มีประวัติวัคซีน");
  for (const v of s.vaccinations as any[]) {
    ensure(16);
    doc.font("th").fontSize(10).fillColor(SLATE900);
    const top = y;
    doc.text(`${thDate(v.vaccinated_at)}  ${v.vaccine_name} (เข็มที่ ${v.dose_no})`, L, top, { width: W * 0.62 });
    let bottom = doc.y;
    if (v.next_due_date) {
      doc.fillColor(SLATE600).text(`เข็มถัดไป ${thDate(v.next_due_date)}`, L + W * 0.62, top, { width: W * 0.38, align: "right" });
      bottom = Math.max(bottom, doc.y);
    }
    y = bottom + 2;
  }

  // images (thumbnails)
  if (s.files.length) {
    heading(`รูป / ผลตรวจ (${s.files.length})`);
    const cols = 4;
    const gap = 10;
    const cw = (W - gap * (cols - 1)) / cols;
    const ih = cw * 0.75;
    for (let i = 0; i < s.files.length; i += cols) {
      ensure(ih + 34);
      s.files.slice(i, i + cols).forEach((f, j) => {
        const x = L + j * (cw + gap);
        const t = thumbs.get(f.n);
        doc.roundedRect(x, y, cw, ih, 4).fill("#F1F5F9");
        if (t) doc.image(t, x, y, { fit: [cw, ih], align: "center", valign: "center" });
        else doc.fillColor(SLATE400).font("th-bold").fontSize(12).text(f.mime === "application/pdf" ? "PDF" : "ไฟล์", x, y + ih / 2 - 8, { width: cw, align: "center" });
        doc.fillColor(SLATE900).font("th").fontSize(8)
          .text(f.label || MEDIA_CATEGORY[f.category]?.label || f.category, x, y + ih + 3, { width: cw, lineBreak: false, ellipsis: true });
        doc.fillColor(SLATE600).text(thDate(f.taken_at), x, y + ih + 14, { width: cw, lineBreak: false });
      });
      y += ih + 30;
    }
  }

  // footer on every page
  const range = doc.bufferedPageRange();
  for (let i = range.start; i < range.start + range.count; i++) {
    doc.switchToPage(i);
    doc.page.margins.bottom = 0; // writing below the bottom margin must not start a new page
    const fy = doc.page.height - 52;
    doc.moveTo(L, fy - 6).lineTo(R, fy - 6).strokeColor("#E2E8F0").lineWidth(0.5).stroke();
    doc.font("th").fontSize(7.5).fillColor(SLATE600);
    doc.text(`ออกเมื่อ ${thDate(r.created_at)} · รหัส ${code} · ใช้ได้ถึง ${thDate(r.expires_at)} · ลายนิ้วมือเอกสาร ${fingerprint}`, L, fy, { width: W - 60, lineBreak: false });
    doc.text(`หน้า ${i - range.start + 1}/${range.count}`, R - 60, fy, { width: 60, align: "right", lineBreak: false });
    doc.fillColor(SLATE400).text(`ตรวจสอบได้ที่ ${verifyUrl(r.code)} · เอกสารนี้ไม่มีข้อมูลค่าใช้จ่ายและบันทึกภายในของคลินิก`, L, fy + 11, { width: W, lineBreak: false, ellipsis: true });
  }
  doc.end();
  return done;
}
