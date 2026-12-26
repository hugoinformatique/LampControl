import type { BrandKey } from '../lib/routes.ts';
import type { SceneId } from '../lib/light.ts';
import type { LEGAL } from '../lib/site.ts';

export type QA = { q: string; a: string };
export type Meta = { title: string; description: string };
export type Row = { label: string; value: string };
export type Topic = { name: string; text: string };

export type BrandCopy = Meta & {
  h1: string;
  /** Réponse directe, citable telle quelle. */
  answer: string;
  /** Ce qu'il faut fournir, en version courte pour l'accueil. */
  needs: string;
  facts: Row[];
  steps: { title: string; text: string }[];
  fixes: Row[];
  faq: QA[];
};

export type Content = {
  htmlLang: string;
  ogLocale: string;
  langName: string;
  nav: { brands: string; pricing: string; faq: string; changelog: string; support: string; roadmap: string; legal: string; privacy: string; menu: string; skip: string; main: string; language: string; theme: string; home: string; crumbs: string };
  cta: { download: string; downloadNote: string; buy: string; seePricing: string };
  footer: { trademarks: string; publisher: string; source: string; licence: string };
  org: string;
  demo: {
    title: string; auto: string; online: string; on: string; off: string; caption: string;
    lamps: Record<BrandKey, string>; toggle: string; brightness: string;
    scenes: Record<SceneId, string>; allOff: string;
  };
  home: Meta & {
    h1: string; answer: string;
    brands: { h2: string; text: string; local: string; localText: string; cloud: string; cloudText: string; oem: string; /** Marques sans page dédiée, sur le réseau local. */ direct: { name: string; needs: string }[] };
    house: { h2: string; text: string; rows: Row[]; plan: string; link: string };
    keys: { h2: string; text: string; try: string };
    day: { h2: string; text: string; slider: string; brightness: string; now: string; at: string; points: string; limit: string };
    offer: { h2: string; text: string; compare: string };
    trust: { h2: string; text: string; link: string };
    quote: { text: string; by: string };
    roadmap: { h2: string; text: string; link: string };
    start: { h2: string; steps: { title: string; text: string }[]; help: string };
    faq: { h2: string; all: string; pick: number[] };
  };
  brandUi: { sheet: string; steps: string; fixes: string; faq: string; others: string; range: (a: string, b: string) => string; rangeVaries: string; internet: string; no: string; yes: string };
  brands: Record<BrandKey, BrandCopy>;
  pricing: Meta & {
    h1: string; answer: string; free: string; freePrice: string; freeText: string; premium: string; premiumPrice: string; premiumText: string;
    table: { caption: string; feature: string; rows: { label: string; free: string | boolean; premium: string | boolean }[] };
    yes: string; no: string;
    after: { h2: string; steps: { title: string; text: string }[] };
    details: { h2: string; rows: Row[] };
    offerNames: { free: string; premium: string };
  };
  faq: Meta & { h1: string; answer: string; items: QA[] };
  support: Meta & {
    h1: string; answer: string;
    install: { h2: string; steps: { title: string; text: string }[]; terminal: string };
    connect: { h2: string; steps: { title: string; text: string }[]; rows: Row[] };
    issues: { h2: string; rows: Row[] };
    licence: { h2: string; rows: Row[] };
    write: { h2: string; text: string; list: string[]; mail: string; github: string };
  };
  changelog: Meta & { h1: string; answer: string; full: string; releases: { version: string; date: string; items: string[] }[] };
  roadmap: Meta & {
    h1: string; answer: string; caption: string;
    done: { h2: string; short: string; items: Topic[] };
    study: { h2: string; text: string; items: Topic[] };
    ask: { h2: string; text: string; mail: string };
  };
  legal: Meta & {
    h1: string; answer: string;
    /** Affiché à la place de chaque valeur absente de LEGAL (site.ts). */
    todo: string;
    publisher: { h2: string } & Record<keyof typeof LEGAL.publisher, string>;
    host: { h2: string } & Record<keyof typeof LEGAL.host, string>;
    sections: { h2: string; text: string }[];
    data: string;
  };
  privacy: Meta & { h1: string; answer: string; updated: string; sections: { h2: string; text?: string[]; rows?: Row[] }[] };
  notFound: { h1: string; text: string; home: string };
};
