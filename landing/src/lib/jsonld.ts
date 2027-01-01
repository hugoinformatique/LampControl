import type { Content } from '../content/index.ts';
import type { Meta, QA } from '../content/types.ts';
import { CHECKOUT, DOWNLOAD, PRICE, REPO, SITE, SUPPORT, VERSION } from './site.ts';
import { ROUTES, abs, type Lang, type PageKey } from './routes.ts';

const ORG = `${SITE}/#organization`;
const APP = `${SITE}/#app`;
const WEBSITE = `${SITE}/#website`;

export const organization = (t: Content) => ({
  '@type': 'Organization',
  '@id': ORG,
  name: t.org,
  url: `${SITE}/`,
  logo: `${SITE}/icon-512.png`,
  email: SUPPORT,
  contactPoint: { '@type': 'ContactPoint', contactType: 'customer support', email: SUPPORT, url: abs(ROUTES.support.en) },
  sameAs: ['https://github.com/hugoinformatique'],
});

export const webSite = (t: Content) => ({
  '@type': 'WebSite',
  '@id': WEBSITE,
  name: 'LampControl',
  url: `${SITE}/`,
  description: t.home.description,
  inLanguage: ['fr', 'en', 'es'],
  publisher: { '@id': ORG },
});

export const webPage = (lang: Lang, key: PageKey, meta: Meta) => ({
  '@type': key === 'support' ? 'ContactPage' : 'WebPage',
  '@id': `${abs(ROUTES[key][lang])}#webpage`,
  url: abs(ROUTES[key][lang]),
  name: meta.title,
  description: meta.description,
  inLanguage: lang,
  isPartOf: { '@id': WEBSITE },
  publisher: { '@id': ORG },
});

/** Pas d'aggregateRating ni d'avis : aucune donnée de ce type n'existe. */
export const softwareApplication = (t: Content, lang: Lang) => ({
  '@type': 'SoftwareApplication',
  '@id': APP,
  name: 'LampControl',
  url: abs(ROUTES.home[lang]),
  description: t.home.answer,
  applicationCategory: 'UtilitiesApplication',
  operatingSystem: 'macOS 13 or later',
  softwareVersion: VERSION,
  downloadUrl: DOWNLOAD,
  image: `${SITE}/og-${lang}.png`,
  inLanguage: ['fr', 'en', 'es'],
  license: `${REPO}/blob/main/LICENSE`,
  featureList: t.pricing.table.rows.map((r) => r.label),
  author: { '@id': ORG },
  publisher: { '@id': ORG },
  offers: [
    { '@type': 'Offer', name: t.pricing.offerNames.free, price: '0', priceCurrency: 'EUR', url: DOWNLOAD, availability: 'https://schema.org/InStock' },
    { '@type': 'Offer', name: t.pricing.offerNames.premium, price: PRICE, priceCurrency: 'EUR', url: CHECKOUT, availability: 'https://schema.org/InStock' },
  ],
});

export const breadcrumb = (t: Content, lang: Lang, key: PageKey, name: string) => ({
  '@type': 'BreadcrumbList',
  itemListElement: [
    { '@type': 'ListItem', position: 1, name: t.nav.home, item: abs(ROUTES.home[lang]) },
    { '@type': 'ListItem', position: 2, name, item: abs(ROUTES[key][lang]) },
  ],
});

export const faqPage = (items: QA[]) => ({
  '@type': 'FAQPage',
  mainEntity: items.map((x) => ({
    '@type': 'Question', name: x.q, acceptedAnswer: { '@type': 'Answer', text: x.a },
  })),
});
