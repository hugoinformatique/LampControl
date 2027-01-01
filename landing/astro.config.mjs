import { defineConfig } from 'astro/config';
import sitemap from '@astrojs/sitemap';
import { ALTERNATES } from './src/lib/routes.ts';
import { SITE } from './src/lib/site.ts';
import { markdownPages } from './src/lib/markdown.ts';

export default defineConfig({
  site: SITE,
  trailingSlash: 'always',
  output: 'static',
  build: { format: 'directory', inlineStylesheets: 'always' },
  devToolbar: { enabled: false },
  integrations: [
    markdownPages(),
    sitemap({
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
