import { execFileSync } from 'node:child_process';
import { defineConfig } from 'astro/config';
import sitemap from '@astrojs/sitemap';
import { ALTERNATES } from './src/lib/routes.ts';
import { SITE } from './src/lib/site.ts';
import { markdownPages } from './src/lib/markdown.ts';

/** Date du dernier commit qui touche les pages. Sans Git, le sitemap n'annonce aucune date. */
function lastChange() {
  try {
    return new Date(execFileSync('git', ['log', '-1', '--format=%cI', '--', 'src'], { encoding: 'utf8' }).trim());
  } catch {
    return undefined;
  }
}
const lastmod = lastChange();

export default defineConfig({
  site: SITE,
  trailingSlash: 'always',
  output: 'static',
  build: { format: 'directory', inlineStylesheets: 'always' },
  devToolbar: { enabled: false },
  integrations: [
    markdownPages(),
    sitemap({
      lastmod,
      filter: (page) => !page.includes('/404'),
      // Les slugs sont traduits : l'option i18n du plugin ne sait pas les relier,
      // on fournit donc les équivalences nous-mêmes.
      serialize(item) {
        const links = ALTERNATES[new URL(item.url).pathname];
        return links ? { ...item, links } : item;
      },
    }),
  ],
});
