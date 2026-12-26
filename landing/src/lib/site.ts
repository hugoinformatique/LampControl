/** Faits partagés par toutes les pages. Chaque valeur vient du dépôt (voir DESIGN-BRIEF.md). */
export const SITE = 'https://lampcontrol.app';
export const REPO = 'https://github.com/hugoinformatique/LampControl';
export const DOWNLOAD = `${REPO}/releases/latest`;
export const CHECKOUT = 'https://buy.polar.sh/polar_cl_noD3PCwR1KwI1IjUMjaVs1jwcJC5NiqlcEla42IKkh3';
export const SUPPORT = 'support@lampcontrol.app';
/** Doit rester égal à CFBundleShortVersionString (contrôlé par scripts/site.test.mjs). */
export const VERSION = '1.4.0';
export const PRICE = '5.99';
export const TERMINAL =
  `curl -fsSL https://api.github.com/repos/hugoinformatique/LampControl/releases/latest | grep browser_download_url | cut -d '"' -f 4 | xargs curl -L -o ~/Downloads/LampControl.dmg && open ~/Downloads/LampControl.dmg`;
