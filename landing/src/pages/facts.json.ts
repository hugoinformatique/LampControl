import { CONTENT } from '../content/index.ts';
import { BRANDS, ROUTES, abs } from '../lib/routes.ts';
import { BRAND_NAME, LOCAL } from '../lib/light.ts';
import { CHECKOUT, DOWNLOAD, FREE, LICENCE_MACS, PRICE, REPO, SUPPORT, VERSION } from '../lib/site.ts';

/** Faits essentiels en JSON, lus par les outils WebMCP (src/lib/webmcp.client.ts). */
export function GET() {
  const t = CONTENT.en;
  const connect = `${abs(ROUTES.support.en)}#connect`;
  return Response.json({
    name: 'LampControl',
    version: VERSION,
    platform: 'macOS 13 or later',
    download: DOWNLOAD,
    sourceCode: REPO,
    support: SUPPORT,
    plans: [
      { name: 'Free', price: 0, currency: 'EUR', limits: `${FREE.lights} lights and ${FREE.entities} Home Assistant entities` },
      { name: 'Premium', price: Number(PRICE), currency: 'EUR', billing: `one payment, lifetime licence, ${LICENCE_MACS} Macs`, buy: CHECKOUT },
    ],
    pricingPage: abs(ROUTES.pricing.en),
    brands: [
      ...BRANDS.map((b) => ({ name: BRAND_NAME[b], internetNeeded: !LOCAL[b], guide: abs(ROUTES[b].en) })),
      ...t.home.brands.direct.map((d) => ({ name: d.name, internetNeeded: false, guide: connect })),
    ],
    otherBrands: { note: 'Not connected directly. LampControl can show the lights and devices already present in Home Assistant.', guide: connect },
  });
}
