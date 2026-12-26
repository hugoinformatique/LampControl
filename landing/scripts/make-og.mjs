/**
 * Images Open Graph (1200 × 630) tirées de la vraie page d'accueil, une par langue.
 * À relancer après un changement de titre ou d'éclairage : npm run build && npm run og
 *
 * Playwright n'est pas une dépendance du site. Le script prend celui de PLAYWRIGHT_FROM
 * (dossier qui contient node_modules/playwright), sinon celui du projet s'il existe.
 */
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { statSync } from 'node:fs';
import { preview } from 'astro';
import sharp from 'sharp';

const root = fileURLToPath(new URL('..', import.meta.url));
const from = process.env.PLAYWRIGHT_FROM ?? root;
const { chromium } = createRequire(`${from.replace(/\/?$/, '/')}index.js`)('playwright');

const frame = `
  .bar, .demo, .actions, .hero .lead, .hero .note, .skip { display: none !important; }
  .hero { width: 1200px; height: 630px !important; min-height: 0 !important; margin: 0 !important; padding: 0 !important; --fall: 500px !important; }
  .hero .wrap { display: block !important; position: absolute; inset: auto 0 0; max-width: none; min-height: 0 !important; padding: 0 64px 56px !important; }
  .hero h1 { max-width: 11em !important; font-size: 92px !important; margin: 0 !important; }
  .hero .say { max-width: none !important; }
  .mark { display: flex; align-items: center; gap: 14px; margin-top: 30px; font: 500 34px/1 var(--display); letter-spacing: -.02em; }
  .mark svg { width: 34px; height: 34px; }`;

const server = await preview({ root, logLevel: 'error', server: { port: 4399, host: '127.0.0.1' } });
const browser = await chromium.launch();
try {
  for (const [lang, path] of [['fr', '/'], ['en', '/en/'], ['es', '/es/']]) {
    const page = await browser.newPage({ viewport: { width: 1200, height: 630 }, colorScheme: 'dark', reducedMotion: 'reduce' });
    await page.goto(`http://127.0.0.1:${server.port}${path}`, { waitUntil: 'networkidle' });
    await page.addStyleTag({ content: frame });
    await page.evaluate(() => {
      const mark = document.createElement('p');
      mark.className = 'mark';
      mark.innerHTML = document.querySelector('.brand').innerHTML;
      document.querySelector('.hero .say').append(mark);
    });
    await page.evaluate(() => document.fonts.ready);
    const shot = await page.screenshot({ clip: { x: 0, y: 0, width: 1200, height: 630 } });
    const out = `${root}public/og-${lang}.png`;
    await sharp(shot).png({ palette: true, colours: 256, dither: 1, compressionLevel: 9, effort: 10 }).toFile(out);
    console.log(`og-${lang}.png`, Math.round(statSync(out).size / 1024), 'Ko');
    await page.close();
  }
} finally {
  await browser.close();
  await server.stop();
}
