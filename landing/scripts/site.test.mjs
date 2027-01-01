/** Contrôles du site construit. Lancer après le build : npm run build && npm test */
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { existsSync, readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { join, relative } from 'node:path';

const root = fileURLToPath(new URL('..', import.meta.url));
const dist = join(root, 'dist');
const SITE = 'https://lampcontrol.app';
const CHECKOUT = 'https://buy.polar.sh/polar_cl_noD3PCwR1KwI1IjUMjaVs1jwcJC5NiqlcEla42IKkh3';
const DOWNLOAD = 'https://github.com/hugoinformatique/LampControl/releases/latest';

const read = (p) => readFileSync(join(dist, p), 'utf8');
const files = readdirSync(dist, { recursive: true }).map(String);
const decode = (s) => s.replace(/&#39;/g, "'").replace(/&#34;|&quot;/g, '"').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&');
const attrs = (tag) => Object.fromEntries([...tag.matchAll(/([\w:-]+)="([^"]*)"/g)].map((m) => [m[1], decode(m[2])]));
const tags = (html, name) => [...html.matchAll(new RegExp(`<${name}\\b[^>]*>`, 'g'))].map((m) => attrs(m[0]));

const pages = files.filter((f) => f.endsWith('index.html')).map((f) => {
  const html = read(f);
  const path = `/${relative('.', f).replace(/index\.html$/, '')}`;
  const links = tags(html, 'link');
  const meta = Object.fromEntries(tags(html, 'meta').map((m) => [m.name ?? m.property, m.content]));
  return {
    path, html, meta,
    lang: html.match(/<html lang="([^"]+)"/)?.[1],
    title: decode(html.match(/<title>([^<]*)</)?.[1] ?? ''),
    canonical: links.filter((l) => l.rel === 'canonical').map((l) => l.href),
    alternates: links.filter((l) => l.rel === 'alternate' && l.hreflang).map((l) => [l.hreflang, l.href]),
    ids: new Set([...html.matchAll(/\sid="([^"]+)"/g)].map((m) => m[1])),
    hrefs: tags(html, 'a').map((a) => a.href),
    graph: [...html.matchAll(/<script type="application\/ld\+json">(.*?)<\/script>/gs)].flatMap((m) => JSON.parse(m[1])['@graph']),
    // Texte visible : sans scripts, styles ni balises.
    text: decode(html.replace(/<(script|style)\b.*?<\/\1>/gs, ' ').replace(/<[^>]+>/g, ' ')).replace(/\s+/g, ' '),
  };
});
const byPath = new Map(pages.map((p) => [p.path, p]));
const each = (fn) => { for (const p of pages) fn(p); };
const node = (p, type) => p.graph.find((n) => n['@type'] === type);

test('15 pages dans chacune des 3 langues', () => {
  for (const lang of ['fr', 'en', 'es']) assert.equal(pages.filter((p) => p.lang === lang).length, 15, lang);
});

test('la version affichée est celle de l’app', () => {
  const plist = readFileSync(join(root, '../Info.plist'), 'utf8');
  const version = plist.match(/CFBundleShortVersionString<\/key>\s*<string>([^<]+)/)[1];
  each((p) => { const app = node(p, 'SoftwareApplication'); if (app) assert.equal(app.softwareVersion, version, p.path); });
  for (const path of ['/changelog/', '/en/changelog/', '/es/changelog/']) assert.ok(byPath.get(path).text.includes(version), path);
});

test('titres et descriptions : uniques et assez courts pour les résultats de recherche', () => {
  for (const [name, get, max] of [['titre', (p) => p.title, 62], ['description', (p) => p.meta.description, 160]]) {
    const seen = new Map();
    each((p) => {
      const v = get(p);
      assert.ok(v && v.length <= max, `${p.path} : ${name} de ${v?.length} caractères`);
      assert.ok(!seen.has(v), `${name} partagé par ${p.path} et ${seen.get(v)}`);
      seen.set(v, p.path);
    });
  }
});

test('un seul h1 par page', () => each((p) => assert.equal(p.html.match(/<h1\b/g)?.length, 1, p.path)));

test('canonique et hreflang réciproques', () => each((p) => {
  assert.deepEqual(p.canonical, [SITE + p.path]);
  assert.deepEqual(p.alternates.map(([l]) => l), ['fr', 'en', 'es', 'x-default'], p.path);
  for (const [lang, url] of p.alternates) {
    const target = byPath.get(url.replace(SITE, ''));
    assert.ok(target, `${p.path} vise ${url}, qui n’existe pas`);
    if (lang !== 'x-default') assert.equal(target.lang, lang, url);
    assert.deepEqual(target.alternates, p.alternates, `${p.path} et ${url} ne se répondent pas`);
  }
}));

test('liens internes et ancres existants', () => each((p) => {
  for (const href of p.hrefs) {
    if (/^(https?:|mailto:)/.test(href)) continue;
    const url = new URL(href, SITE + p.path);
    const target = byPath.get(url.pathname);
    if (!target) { assert.ok(existsSync(join(dist, url.pathname)) && !url.pathname.endsWith('/'), `${p.path} → ${href}`); continue; }
    if (url.hash) assert.ok(target.ids.has(decodeURIComponent(url.hash.slice(1))), `${p.path} → ancre ${href}`);
  }
}));

test('liens d’achat et de téléchargement exacts', () => {
  each((p) => {
    for (const h of p.hrefs.filter((x) => x.includes('polar.sh'))) assert.equal(h, CHECKOUT, p.path);
  });
  for (const path of ['/', '/en/', '/es/', '/tarif/', '/en/pricing/', '/es/precio/']) {
    assert.ok(byPath.get(path).hrefs.some((h) => h === CHECKOUT), `achat absent de ${path}`);
    assert.ok(byPath.get(path).hrefs.some((h) => h === DOWNLOAD), `téléchargement absent de ${path}`);
  }
});

test('JSON-LD : offres à 0 et 5,99 EUR, macOS, aucune note', () => {
  each((p) => {
    assert.doesNotMatch(p.html, /aggregateRating|ratingValue|reviewCount/, p.path);
    assert.ok(node(p, 'Organization'), `${p.path} sans Organization`);
    if (!/^\/(en\/|es\/)?$/.test(p.path)) assert.ok(node(p, 'BreadcrumbList'), `${p.path} sans fil d’Ariane`);
  });
  for (const path of ['/', '/en/', '/es/', '/tarif/', '/en/pricing/', '/es/precio/']) {
    const app = node(byPath.get(path), 'SoftwareApplication');
    assert.match(app.operatingSystem, /^macOS/);
    assert.deepEqual(app.offers.map((o) => [Number(o.price), o.priceCurrency]), [[0, 'EUR'], [5.99, 'EUR']], path);
  }
});

test('JSON-LD : chaque question balisée est lisible dans la page', () => {
  const withFaq = pages.filter((p) => node(p, 'FAQPage'));
  assert.equal(withFaq.length, 24, '7 marques et la FAQ, en 3 langues');
  const norm = (s) => s.replace(/\s+/g, ' ');
  for (const p of withFaq) for (const q of node(p, 'FAQPage').mainEntity) {
    assert.ok(p.text.includes(norm(q.name)), `${p.path} : ${q.name}`);
    assert.ok(p.text.includes(norm(q.acceptedAnswer.text)), `${p.path} : réponse à ${q.name}`);
  }
});

test('sitemap : les 45 pages, rien d’autre', () => {
  const locs = [...read('sitemap-0.xml').matchAll(/<loc>([^<]+)</g)].map((m) => m[1]);
  assert.deepEqual(locs.sort(), pages.map((p) => SITE + p.path).sort());
  assert.match(read('robots.txt'), /Sitemap: https:\/\/lampcontrol\.app\/sitemap-index\.xml/);
  for (const f of ['sitemap-index.xml', 'sitemap-0.xml']) assert.match(read(f), /<lastmod>20\d\d-\d\d-\d\dT/, `${f} sans date`);
  assert.match(read('robots.txt'), /^User-agent: \*\nContent-Signal: search=yes, ai-input=yes, ai-train=yes\nAllow: \/$/m);
});

test('llms.txt : liens valides ; llms-full.txt : toutes les pages', () => {
  const urls = [...read('llms.txt').matchAll(/\((https:\/\/lampcontrol\.app[^)]*)\)/g)].map((m) => m[1].replace(SITE, ''));
  assert.ok(urls.length > 10);
  for (const u of urls) assert.ok(byPath.has(u) || existsSync(join(dist, u)), u);
  assert.ok(read('llms-full.txt').length > read('llms.txt').length);
});

test('images Open Graph présentes, en PNG 1200 × 630', () => each((p) => {
  const buf = readFileSync(join(dist, p.meta['og:image'].replace(SITE, '')));
  assert.equal(buf.toString('latin1', 1, 4), 'PNG');
  assert.deepEqual([buf.readUInt32BE(16), buf.readUInt32BE(20)], [1200, 630]);
}));

test('roadmap : ce qui est à l’étude n’a ni date ni promesse de sortie', () => {
  const version = readFileSync(join(root, '../Info.plist'), 'utf8').match(/CFBundleShortVersionString<\/key>\s*<string>([^<]+)/)[1];
  for (const path of ['/roadmap/', '/en/roadmap/', '/es/hoja-de-ruta/']) {
    const main = byPath.get(path).html.match(/<main\b.*?<\/main>/s)[0];
    const text = decode(main.replace(/<[^>]+>/g, ' '));
    for (const name of ['Home Assistant', 'Shelly', 'Elgato', 'Matter', 'HomeKit']) assert.ok(text.includes(name), `${path} sans ${name}`);
    // Aucune année ni trimestre, et aucune version au-delà de celle de l'app.
    assert.doesNotMatch(text, /\b20\d\d\b|\b[QT][1-4]\b|<time/, path);
    for (const [v] of text.matchAll(/\b\d+\.\d+\b/g)) assert.ok(version.startsWith(v), `${path} annonce la version ${v}`);
  }
});

test('mentions légales : chaque valeur absente est marquée, à l’identique dans les 3 langues', (t) => {
  const site = readFileSync(join(root, 'src/lib/site.ts'), 'utf8');
  const missing = site.match(/export const LEGAL[\s\S]*?\n};/)[0].split('= {')[1].match(/\bnull\b/g)?.length ?? 0;
  for (const [path, todo] of [['/mentions-legales/', 'À compléter'], ['/en/legal-notice/', 'To be completed'], ['/es/aviso-legal/', 'Por completar']]) {
    const marks = [...byPath.get(path).html.matchAll(/<mark\b[^>]*>([^<]*)<\/mark>/g)].map((m) => m[1]);
    assert.deepEqual(marks, Array(missing).fill(todo), path);
  }
  each((p) => assert.ok(p.hrefs.some((h) => /mentions-legales|legal-notice|aviso-legal/.test(h)), `${p.path} sans lien vers les mentions légales`));
  if (missing) t.diagnostic(`${missing} mentions légales à compléter dans src/lib/site.ts avant la mise en ligne`);
});

test('textes : ni ancien vendeur, ni ancien prix, ni tiret long', () => each((p) => {
  assert.doesNotMatch(p.text, /Lemon ?Squeezy|\b10 ?€|€ ?10\b|9,99|9\.99/, p.path);
  assert.doesNotMatch(`${p.text} ${p.title} ${p.meta.description}`, /[—–]/, p.path);
}));

test('aucune ressource chargée depuis un autre domaine', () => each((p) => {
  const loaded = [...tags(p.html, 'script'), ...tags(p.html, 'img')].map((t) => t.src)
    .concat(tags(p.html, 'link').filter((l) => !['canonical', 'alternate'].includes(l.rel)).map((l) => l.href)).filter(Boolean);
  for (const src of loaded) assert.doesNotMatch(src, /^(https?:)?\/\//, `${p.path} charge ${src}`);
}));

test('Markdown : un index.md fidèle et annoncé pour chaque page', () => each((p) => {
  const md = read(`${p.path.slice(1)}index.md`);
  const flat = (s) => s.replace(/[\s\u00a0\u202f]+/g, ' ').trim();
  const h1 = flat(decode(p.html.match(/<h1\b[^>]*>(.*?)<\/h1>/s)[1].replace(/<[^>]+>/g, '')));
  assert.ok(flat(md).includes(`# ${h1}`), `${p.path} : titre absent du Markdown`);
  assert.doesNotMatch(md.replace(/```[\s\S]*?```/g, ''), /<\/?[a-z][^>]*>|\]\((?!https:|mailto:)|\)\[/, `${p.path} : balise, lien relatif ou liens collés`);
  for (const q of node(p, 'FAQPage')?.mainEntity ?? []) assert.ok(flat(md).includes(flat(q.name)), `${p.path} : ${q.name}`);
  assert.ok(tags(p.html, 'link').some((l) => l.type === 'text/markdown' && l.href === `${SITE}${p.path}index.md`), p.path);
}));

test('.htaccess : aucun guillemet échappé, LiteSpeed les envoie tels quels', () => {
  assert.doesNotMatch(read('.htaccess').replace(/^\s*#.*$/gm, ''), /\\"/);
});

test('JSON-LD : site, page et contact décrits partout', () => each((p) => {
  const site = node(p, 'WebSite');
  const page = node(p, 'WebPage') ?? node(p, 'ContactPage');
  assert.equal(page?.url, SITE + p.path);
  assert.equal(page.isPartOf['@id'], site['@id']);
  const org = node(p, 'Organization');
  assert.equal(org.contactPoint.email, org.email);
  assert.ok(byPath.has(org.contactPoint.url.replace(SITE, '')));
}));

test('facts.json : même version et mêmes prix que les pages, guides existants', () => {
  const facts = JSON.parse(read('facts.json'));
  const app = node(byPath.get('/'), 'SoftwareApplication');
  assert.equal(facts.version, app.softwareVersion);
  assert.deepEqual(facts.plans.map((x) => x.price), app.offers.map((o) => Number(o.price)));
  assert.equal(facts.download, DOWNLOAD);
  assert.equal(facts.plans[1].buy, CHECKOUT);
  assert.equal(facts.brands.length, 9);
  for (const { guide } of [...facts.brands, facts.otherBrands]) {
    const url = new URL(guide);
    const target = byPath.get(url.pathname);
    assert.ok(target && (!url.hash || target.ids.has(url.hash.slice(1))), guide);
  }
});

test('WebMCP : outils enregistrés sous les deux noms de l’API, réponses exactes', async () => {
  const load = async (owner, run) => {
    const tools = new Map();
    const modelContext = { registerTool: async (tool) => { tools.set(tool.name, tool); } };
    const before = Object.getOwnPropertyDescriptor(globalThis, 'navigator');
    globalThis.document = owner === 'document' ? { modelContext } : {};
    Object.defineProperty(globalThis, 'navigator', { configurable: true, value: owner === 'navigator' ? { modelContext } : {} });
    const realFetch = globalThis.fetch;
    globalThis.fetch = async (path) => new Response(read(path.slice(1)));
    try {
      await import(`../src/lib/webmcp.client.ts?${owner}`);
      await run(tools);
    } finally {
      globalThis.fetch = realFetch;
      delete globalThis.document;
      if (before) Object.defineProperty(globalThis, 'navigator', before); else delete globalThis.navigator;
    }
  };
  for (const owner of ['document', 'navigator']) await load(owner, async (tools) => {
    assert.deepEqual([...tools.keys()], ['get_pricing_and_download', 'check_brand_support'], owner);
    for (const tool of tools.values()) assert.ok(tool.description && tool.inputSchema.type === 'object' && tool.annotations.readOnlyHint);
    const offer = await tools.get('get_pricing_and_download').execute({});
    assert.deepEqual(offer.plans.map((x) => x.price), [0, 5.99]);
    const check = (brand) => tools.get('check_brand_support').execute({ brand });
    assert.deepEqual((await check('hue')).brands.map((b) => [b.name, b.internetNeeded]), [['Philips Hue', false]]);
    assert.deepEqual((await check('Govee lights')).brands.map((b) => [b.name, b.internetNeeded]), [['Govee', true]]);
    assert.equal((await check('Smart Life')).brands[0].name, 'Tuya / Smart Life');
    assert.equal((await check('IKEA')).direct, false);
    await assert.rejects(check(''));
  });
  await load('aucun', async (tools) => assert.equal(tools.size, 0));
});
