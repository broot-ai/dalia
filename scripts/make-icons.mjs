// Генерирует SVG-знак и PNG-иконки PWA. Запуск: node scripts/make-icons.mjs (нужен пакет sharp).
import fs from 'node:fs';
const R8 = [0,45,90,135,180,225,270,315];
const C = { green:'#1E5B47', gold:'#C8A35A', ivory:'#F7F4EC', halo:'#DCE7DF' };
function mark({ halo = true, bg = null, pad = 0 } = {}) {
  const s = 200 + pad * 2;
  const g = (inner) => `<g transform="translate(${pad} ${pad})">${inner}</g>`;
  const rot = (d, fill, off = 0) => R8.map(a => `<path d="${d}" fill="${fill}" transform="rotate(${a + off} 100 100)"/>`).join('');
  let inner = '';
  if (halo) inner += R8.map(a => `<ellipse cx="100" cy="52" rx="24" ry="44" fill="${C.halo}" transform="rotate(${a + 22.5} 100 100)"/>`).join('');
  inner += rot('M100 100 L76 62 L100 12 L124 62 Z', C.green);
  inner += rot('M100 100 L84 76 L100 44 L116 76 Z', C.green, 22.5);
  inner += rot('M100 86 L86 62 L100 30 L114 62 Z', C.ivory);
  inner += rot('M100 78 L93 62 L100 44 L107 62 Z', C.green);
  inner += `<circle cx="100" cy="100" r="22" fill="${C.ivory}"/>`;
  inner += `<rect x="88" y="88" width="24" height="24" fill="${C.gold}"/><rect x="88" y="88" width="24" height="24" fill="${C.gold}" transform="rotate(45 100 100)"/>`;
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${s} ${s}" width="${s}" height="${s}">${bg ? `<rect width="${s}" height="${s}" fill="${bg}"/>` : ''}${g(inner)}</svg>`;
}
fs.writeFileSync('public/brand/dalia-mark.svg', mark());
fs.writeFileSync('public/brand/dalia-mark-no-halo.svg', mark({ halo: false }));
fs.writeFileSync('public/favicon.svg', mark({ halo: false }));
const full = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 330" width="400" height="330"><rect width="400" height="330" fill="${C.ivory}"/><g transform="translate(110 10) scale(0.9)">${mark().replace(/^<svg[^>]*>|<\/svg>$/g,'')}</g><text x="200" y="262" text-anchor="middle" font-family="Cormorant Garamond, Georgia, serif" font-size="64" letter-spacing="10" fill="${C.green}">DALIA</text><text x="200" y="302" text-anchor="middle" font-family="Cormorant Garamond, Georgia, serif" font-size="22" fill="${C.green}">Arabic begins here</text></svg>`;
fs.writeFileSync('public/brand/dalia-logo-full.svg', full);
const sharp = (await import('sharp')).default;
const icon = (size, file, opts) => sharp(Buffer.from(mark(opts))).resize(size, size).png().toFile('public/icons/' + file);
await icon(192, 'icon-192.png', { bg: C.ivory, pad: 14 });
await icon(512, 'icon-512.png', { bg: C.ivory, pad: 14 });
await icon(512, 'maskable-512.png', { bg: C.ivory, pad: 60, halo: false });
await icon(180, 'apple-touch-icon.png', { bg: C.ivory, pad: 18 });
await icon(32, 'favicon-32.png', { halo: false });
console.log('icons ok');
