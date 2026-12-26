/** Faits partagés par toutes les pages. Chaque valeur vient du dépôt (voir DESIGN-BRIEF.md). */
export const SITE = 'https://lampcontrol.app';
export const REPO = 'https://github.com/hugoinformatique/LampControl';
export const DOWNLOAD = `${REPO}/releases/latest`;
export const CHECKOUT = 'https://buy.polar.sh/polar_cl_noD3PCwR1KwI1IjUMjaVs1jwcJC5NiqlcEla42IKkh3';
export const SUPPORT = 'support@lampcontrol.app';
/** Doit rester égal à CFBundleShortVersionString (contrôlé par scripts/site.test.mjs). */
export const VERSION = '2.0.0';
export const PRICE = '5.99';
/**
 * Mentions légales, communes aux trois langues. Une valeur `null` s'affiche « À compléter » :
 * la renseigner avec l'information officielle, jamais avec une supposition.
 */
export const LEGAL: { publisher: Record<'name' | 'form' | 'address' | 'siret' | 'vat' | 'phone' | 'email' | 'director', string | null>; host: Record<'name' | 'address' | 'phone', string | null> } = {
  publisher: { name: 'Hugo Informatique', form: null, address: null, siret: null, vat: null, phone: null, email: SUPPORT, director: null },
  host: { name: 'Hostinger', address: null, phone: null },
};
export const TERMINAL =
  `curl -fsSL https://api.github.com/repos/hugoinformatique/LampControl/releases/latest | grep browser_download_url | cut -d '"' -f 4 | xargs curl -L -o ~/Downloads/LampControl.dmg && open ~/Downloads/LampControl.dmg`;
