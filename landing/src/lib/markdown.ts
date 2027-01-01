import { readFile, writeFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import type { AstroIntegration } from 'astro';
import TurndownService from 'turndown';
import { gfm } from '@truto/turndown-plugin-gfm';
import { LANGS, PAGE_KEYS, ROUTES, abs } from './routes.ts';

/** Convertit le <main> d'une page construite. Ce qui ne sert qu'à l'écran est retiré. */
export function toMarkdown(html: string, url: string) {
  const main = html.match(/<main\b[^>]*>([\s\S]*)<\/main>/)?.[1];
  if (!main) throw new Error(`Pas de <main> dans ${url}`);
  const td = new TurndownService({ headingStyle: 'atx', bulletListMarker: '-', codeBlockStyle: 'fenced' });
  td.use(gfm);
  td.remove(['script', 'style', 'input', 'nav']);
  // La démo, le cadran et les éléments décoratifs n'ont pas de sens hors de l'écran.
  td.addRule('screen', { filter: (n) => n.getAttribute('aria-hidden') === 'true' || ['demo', 'read'].some((c) => n.classList.contains(c)), replacement: () => '' });
  td.addRule('key', { filter: 'button', replacement: (text) => `\n- ${text.replace(/\s+/g, ' ').trim()}` });
  td.addRule('needs', { filter: (n) => n.classList.contains('needs'), replacement: (text) => `(${text.trim()})` });
  td.addRule('link', {
    filter: (n) => n.nodeName === 'A' && !!n.getAttribute('href'),
    replacement: (text, n) => `[${text.replace(/\s+/g, ' ').trim()}](${new URL((n as HTMLElement).getAttribute('href')!, url).href})`,
  });
  td.addRule('term', { filter: 'dt', replacement: (text) => `\n- **${text.trim()}**: ` });
  td.addRule('value', { filter: 'dd', replacement: (text) => `${text.trim()}\n` });
  // Des éléments en ligne collés dans le HTML sont écartés par le CSS : une espace les sépare ici.
  const spaced = main.replace(/(<\/(?:a|b|i|span|strong|time|kbd)>)(?=<(?:a|b|span|strong|time|kbd)\b)/g, '$1 ');
  return `${td.turndown(spaced).replace(/\u00a0|\u202f/g, ' ').trim()}\n`;
}

/** Écrit un index.md à côté de chaque index.html : .htaccess le sert à qui demande text/markdown. */
export const markdownPages = (): AstroIntegration => ({
  name: 'markdown-pages',
  hooks: {
    'astro:build:done': async ({ dir }) => {
      const paths = PAGE_KEYS.flatMap((key) => LANGS.map((lang) => ROUTES[key][lang]));
      await Promise.all(paths.map(async (path) => {
        const html = await readFile(fileURLToPath(new URL(`.${path}index.html`, dir)), 'utf8');
        await writeFile(fileURLToPath(new URL(`.${path}index.md`, dir)), toMarkdown(html, abs(path)));
      }));
    },
  },
});
