import type { Lang } from '../lib/routes.ts';
import type { Content } from './types.ts';
import { fr } from './fr.ts';
import { en } from './en.ts';
import { es } from './es.ts';

/** Espaces insécables posées ici : les textes restent lisibles et faciles à corriger. */
function typeset<T>(value: T, rule: RegExp): T {
  if (typeof value === 'string') return value.replace(rule, '\u00a0$1') as T;
  if (Array.isArray(value)) return value.map((v) => typeset(v, rule)) as T;
  if (value && typeof value === 'object')
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k, typeset(v, rule)])) as T;
  return value;
}

export const CONTENT: Record<Lang, Content> = {
  fr: typeset(fr, / ([?!:;€%]|Mac(?=[.,]|$))/g),
  en: typeset(en, / ([€%])/g),
  es: typeset(es, / ([€%])/g),
};
export type { Content } from './types.ts';
