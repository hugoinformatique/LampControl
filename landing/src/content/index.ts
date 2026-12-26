import type { Lang } from '../lib/routes.ts';
import type { Content } from './types.ts';
import { fr } from './fr.ts';
import { en } from './en.ts';
import { es } from './es.ts';

export const CONTENT: Record<Lang, Content> = { fr, en, es };
export type { Content } from './types.ts';
