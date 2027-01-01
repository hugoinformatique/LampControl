/** Faits partagés par toutes les pages. Chaque valeur vient du dépôt (voir DESIGN-BRIEF.md). */
export const SITE = 'https://lampcontrol.app';
export const REPO = 'https://github.com/hugoinformatique/LampControl';
export const DOWNLOAD = `${REPO}/releases/latest`;
export const CHECKOUT = 'https://buy.polar.sh/polar_cl_noD3PCwR1KwI1IjUMjaVs1jwcJC5NiqlcEla42IKkh3';
export const SUPPORT = 'support@lampcontrol.app';
/** Doit rester égal à CFBundleShortVersionString (contrôlé par scripts/site.test.mjs). */
export const VERSION = '2.0.1';
export const PRICE = '5.99';
/** Limites de l'offre gratuite et nombre de Mac par licence (LicenseEntitlements.swift). */
export const FREE = { lights: 2, entities: 3 };
export const LICENCE_MACS = 3;
/**
 * Mentions légales, communes aux trois langues. Une valeur `null` s'affiche « À compléter » :
 * la renseigner avec l'information officielle, jamais avec une supposition.
 */
export const LEGAL: { publisher: Record<'name' | 'form' | 'address' | 'siret' | 'vat' | 'phone' | 'email' | 'director', string | null>; host: Record<'name' | 'address', string | null> } = {
  publisher: { name: 'Hugo Informatique (Hugo Laurent)', form: 'Entrepreneur individuel (micro-entreprise)', address: '377 avenue de Provence, 07500 Guilherand-Granges, France', siret: '929 893 246 00025', vat: 'FR05 929 893 246', phone: '+33 7 66 76 73 67', email: SUPPORT, director: 'Hugo Laurent' },
  host: { name: 'Hostinger International Ltd.', address: '61 Lordou Vironos Street, 6023 Larnaca, Chypre' },
};
export const TERMINAL =
  `curl -fsSL https://api.github.com/repos/hugoinformatique/LampControl/releases/latest | grep browser_download_url | cut -d '"' -f 4 | xargs curl -L -o ~/Downloads/LampControl.dmg && open ~/Downloads/LampControl.dmg`;
