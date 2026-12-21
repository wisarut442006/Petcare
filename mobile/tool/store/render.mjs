// Renders Play Store phone screenshots (1080x1920, captioned) and the
// 1024x500 feature graphic into mobile/store/.
//   node mobile/tool/store/render.mjs <folder of raw 1080x2400 screenshots>
// Raw files: 01_home.png … 07_bills.png (see SHOTS below).
import sharp from "sharp";
import { readFileSync, mkdirSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const out = join(here, "..", "..", "store");
const raw = process.argv[2];
if (!raw) throw new Error("usage: node render.mjs <raw screenshot folder>");

const BLUE = "#3F78E0", INK = "#231F2B", CREAM = "#FFF0D6";
const FONT = "Leelawadee";
const esc = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;");

const SHOTS = [
  ["01_home", "สัตว์เลี้ยงทุกตัว ในหน้าเดียว", "วัคซีนที่ใกล้ครบ และนัดที่จะถึง"],
  ["02_pet", "ประวัติการรักษา จากทุกคลินิก", "ดูย้อนหลังได้ทุกครั้งที่ไปหาหมอ"],
  ["03_vaccine", "ไม่พลาดวัคซีนอีกต่อไป", "เตือนก่อนครบกำหนด จองนัดฉีดได้ทันที"],
  ["04_weight", "ติดตามน้ำหนัก", "เห็นแนวโน้มจากทุกครั้งที่ตรวจ"],
  ["05_appts", "นัดหมายทั้งหมด ในที่เดียว", "รู้สถานะว่าคลินิกยืนยันแล้วหรือยัง"],
  ["06_book", "จองนัดกับคลินิก จากแอป", "เลือกวัน เวลา และแพทย์ที่ต้องการ"],
  ["07_bills", "ใบเสร็จและค่ารักษา", "ย้อนดูได้ทุกใบ ทุกเมื่อ"],
];

const W = 1080, H = 1920;
const TOP = 84, BOTTOM = 70;          // cut the status bar and gesture bar
const PW = 900, PX = (W - PW) / 2, PY = 420, R = 56, BORDER = 10;

mkdirSync(out, { recursive: true });

for (const [name, title, sub] of SHOTS) {
  const src = sharp(join(raw, `${name}.png`));
  const { width, height } = await src.metadata();
  const scale = PW / width;
  const ph = Math.round((height - TOP - BOTTOM) * scale);
  const visible = H - PY;               // the phone runs off the bottom edge
  const shot = await src
    .extract({ left: 0, top: TOP, width, height: height - TOP - BOTTOM })
    .resize(PW, ph)
    .extract({ left: 0, top: 0, width: PW, height: Math.min(ph, visible) })
    .composite([{
      input: Buffer.from(`<svg width="${PW}" height="${visible}"><rect width="${PW}" height="${visible + R}" rx="${R}" fill="#fff"/></svg>`),
      blend: "dest-in",
    }])
    .png().toBuffer();

  const bg = `<svg width="${W}" height="${H}" xmlns="http://www.w3.org/2000/svg">
    <defs><linearGradient id="g" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="${BLUE}"/><stop offset="1" stop-color="#2F5FC0"/></linearGradient></defs>
    <rect width="${W}" height="${H}" fill="url(#g)"/>
    <circle cx="1040" cy="-40" r="200" fill="#fff" opacity=".06"/>
    <circle cx="90" cy="1500" r="260" fill="#fff" opacity=".05"/>
    <text x="${W / 2}" y="190" text-anchor="middle" font-family="${FONT}" font-weight="700" font-size="76" fill="#fff">${esc(title)}</text>
    <text x="${W / 2}" y="285" text-anchor="middle" font-family="${FONT}" font-size="46" fill="${CREAM}">${esc(sub)}</text>
    <rect x="${PX - BORDER}" y="${PY - BORDER}" width="${PW + BORDER * 2}" height="${H}" rx="${R + BORDER}" fill="${INK}"/>
  </svg>`;

  await sharp(Buffer.from(bg))
    .composite([{ input: shot, left: PX, top: PY }])
    .removeAlpha()   // Play wants 24-bit PNG, no alpha
    .png().toFile(join(out, `screenshot_${name}.png`));
  console.log("screenshot", name);
}

// Feature graphic 1024x500: icon on the left, name and tagline on the right.
const icon = await sharp(readFileSync(join(here, "..", "icon", "store_icon_512.png")))
  .resize(300, 300)
  // keep only the rounded tile: drop the cream paper corners
  .composite([{ input: Buffer.from(`<svg width="300" height="300"><rect x="14" y="14" width="272" height="272" rx="56" fill="#fff"/></svg>`), blend: "dest-in" }])
  .png().toBuffer();
const fg = `<svg width="1024" height="500" xmlns="http://www.w3.org/2000/svg">
  <defs><linearGradient id="g" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="${BLUE}"/><stop offset="1" stop-color="#2F5FC0"/></linearGradient></defs>
  <rect width="1024" height="500" fill="url(#g)"/>
  <circle cx="960" cy="40" r="200" fill="#fff" opacity=".06"/>
  <circle cx="60" cy="480" r="160" fill="#fff" opacity=".05"/>
  <text x="420" y="205" font-family="${FONT}" font-weight="700" font-size="104" fill="#fff">Pawbean</text>
  <text x="424" y="275" font-family="${FONT}" font-weight="700" font-size="36" fill="${CREAM}">ประวัติรักษา วัคซีน นัดหมาย</text>
  <text x="424" y="330" font-family="${FONT}" font-size="36" fill="${CREAM}">ของสัตว์เลี้ยง จากทุกคลินิก ในแอปเดียว</text>
</svg>`;
await sharp(Buffer.from(fg))
  .composite([{ input: icon, left: 80, top: 100 }])
  .removeAlpha()
  .png().toFile(join(out, "feature_graphic_1024x500.png"));
console.log("feature graphic");
