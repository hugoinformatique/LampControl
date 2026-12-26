import { SITE } from './site.ts';

export const LANGS = ['fr', 'en', 'es'] as const;
export type Lang = (typeof LANGS)[number];

export const BRANDS = ['hue', 'lifx', 'nanoleaf', 'govee', 'wiz', 'yeelight', 'tuya'] as const;
export type BrandKey = (typeof BRANDS)[number];

export type PageKey =
  | 'home' | 'pricing' | 'faq' | 'support' | 'changelog' | 'roadmap' | 'privacy' | 'legal' | BrandKey;

const brandSlug: Record<BrandKey, string> = {
  hue: 'philips-hue', lifx: 'lifx', nanoleaf: 'nanoleaf', govee: 'govee',
  wiz: 'wiz', yeelight: 'yeelight', tuya: 'tuya-smart-life',
};

const brandRoute = (b: BrandKey): Record<Lang, string> => ({
  fr: `/controler-${brandSlug[b]}-mac/`,
  en: `/en/control-${brandSlug[b]}-mac/`,
  es: `/es/controlar-${brandSlug[b]}-mac/`,
});

export const ROUTES: Record<PageKey, Record<Lang, string>> = {
  home: { fr: '/', en: '/en/', es: '/es/' },
  hue: brandRoute('hue'),
  lifx: brandRoute('lifx'),
  nanoleaf: brandRoute('nanoleaf'),
  govee: brandRoute('govee'),
  wiz: brandRoute('wiz'),
  yeelight: brandRoute('yeelight'),
  tuya: brandRoute('tuya'),
  pricing: { fr: '/tarif/', en: '/en/pricing/', es: '/es/precio/' },
  faq: { fr: '/faq/', en: '/en/faq/', es: '/es/preguntas-frecuentes/' },
  support: { fr: '/support/', en: '/en/support/', es: '/es/soporte/' },
  changelog: { fr: '/changelog/', en: '/en/changelog/', es: '/es/changelog/' },
  roadmap: { fr: '/roadmap/', en: '/en/roadmap/', es: '/es/hoja-de-ruta/' },
  privacy: { fr: '/confidentialite/', en: '/en/privacy/', es: '/es/privacidad/' },
  legal: { fr: '/mentions-legales/', en: '/en/legal-notice/', es: '/es/aviso-legal/' },
};

export const PAGE_KEYS = Object.keys(ROUTES) as PageKey[];
export const isBrand = (k: PageKey): k is BrandKey => (BRANDS as readonly string[]).includes(k);
export const abs = (path: string) => new URL(path, SITE).href;

/** x-default vise l'anglais, comme sur l'ancienne page. */
export const alternatesFor = (key: PageKey) => [
  ...LANGS.map((lang) => ({ lang, url: abs(ROUTES[key][lang]) })),
  { lang: 'x-default', url: abs(ROUTES[key].en) },
];

export const ALTERNATES: Record<string, { lang: string; url: string }[]> = Object.fromEntries(
  PAGE_KEYS.flatMap((key) => LANGS.map((lang) => [ROUTES[key][lang], alternatesFor(key)])),
);
