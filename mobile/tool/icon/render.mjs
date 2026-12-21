// Renders app_icon.svg into the Android launcher icons, the 512 px store icon and the logo shown inside the app.
// Run from the repo root: node mobile/tool/icon/render.mjs  (uses the web app's sharp)
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import sharp from 'sharp';

const here = dirname(fileURLToPath(import.meta.url));
const res = join(here, '../../android/app/src/main/res');
const svg = readFileSync(join(here, 'app_icon.svg'), 'utf8');

// Adaptive icons are 108dp but launchers show only the middle 72dp, so the
// drawing keeps its size and the cream paper continues around it.
const swap = (text, from, to) => {
  if (!text.includes(from)) throw new Error(`app_icon.svg changed, not found: ${from}`);
  return text.replaceAll(from, to);
};
let wide = swap(svg, 'viewBox="0 0 512 512"', 'viewBox="-128 -128 768 768"');
wide = swap(wide, '<rect x="-10" y="-10" width="532" height="532"', '<rect x="-160" y="-160" width="832" height="832"');
wide = swap(wide, '<rect x="-160" y="-160" width="832" height="832" filter', '<rect x="-320" y="-320" width="1152" height="1152" filter');

const render = (text, size) => sharp(Buffer.from(text), { density: 108 }).resize(size, size).png().toBuffer();
const [full, adaptive] = await Promise.all([render(svg, 768), render(wide, 864)]);

const densities = { mdpi: 1, hdpi: 1.5, xhdpi: 2, xxhdpi: 3, xxxhdpi: 4 };
await Promise.all(
  Object.entries(densities).map(async ([name, scale]) => {
    const dir = join(res, `mipmap-${name}`);
    mkdirSync(dir, { recursive: true });
    await sharp(adaptive).resize(108 * scale).webp({ quality: 90 }).toFile(join(dir, 'ic_launcher_foreground.webp'));
    const s = 48 * scale;
    const mask = Buffer.from(`<svg width="${s}" height="${s}"><rect width="${s}" height="${s}" rx="${s * 0.22}"/></svg>`);
    const legacy = await sharp(full).resize(s).composite([{ input: mask, blend: 'dest-in' }]).png().toBuffer();
    writeFileSync(join(dir, 'ic_launcher.png'), legacy);
  }),
);
await sharp(full).resize(512).flatten({ background: '#FFF0D6' }).png().toFile(join(here, 'store_icon_512.png'));

// AppLogo in lib/core/app_logo.dart (96dp, which rounds the corners itself)
const images = join(here, '../../assets/images');
await Promise.all(
  [['', 1], ['2.0x', 2], ['3.0x', 3]].map(([dir, scale]) => sharp(full).resize(96 * scale).webp({ quality: 90 }).toFile(join(images, dir, 'app_logo.webp'))),
);
