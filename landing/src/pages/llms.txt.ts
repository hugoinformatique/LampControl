import { CONTENT } from '../content/index.ts';
import { BRANDS, LANGS, ROUTES, abs } from '../lib/routes.ts';
import { BRAND_NAME, LOCAL } from '../lib/light.ts';
import { CHECKOUT, DOWNLOAD, REPO, SUPPORT, VERSION } from '../lib/site.ts';

/** Résumé factuel pour les moteurs IA (https://llmstxt.org), en anglais. */
export function GET() {
  const t = CONTENT.en;
  const body = `# LampControl

> ${t.home.answer}

- Platform: macOS 13 or later, Mac only
- Current version: ${VERSION}
- Price: free with up to 2 lights; Premium is a one-time EUR 5.99 lifetime licence (3 Macs), sold by Polar
- App languages: English, French, Spanish
- Source code: open, MIT licence
- Local network, no Internet needed for control: ${BRANDS.filter((b) => LOCAL[b]).map((b) => BRAND_NAME[b]).join(', ')}
- Through the maker's cloud: ${BRANDS.filter((b) => !LOCAL[b]).map((b) => BRAND_NAME[b]).join(', ')}
- Not available yet: Home Assistant, air conditioners, robot vacuums (planned, no date announced)

## Main pages

- [Home](${abs(ROUTES.home.en)}): ${t.home.description}
- [Pricing](${abs(ROUTES.pricing.en)}): ${t.pricing.description}
- [FAQ](${abs(ROUTES.faq.en)}): ${t.faq.description}
- [Support](${abs(ROUTES.support.en)}): ${t.support.description}
- [What's new](${abs(ROUTES.changelog.en)}): ${t.changelog.description}
- [Coming soon](${abs(ROUTES.soon.en)}): ${t.soon.description}
- [Privacy](${abs(ROUTES.privacy.en)}): ${t.privacy.description}

## Supported brands

${BRANDS.map((b) => `- [${BRAND_NAME[b]}](${abs(ROUTES[b].en)}): ${t.brands[b].answer}`).join('\n')}

## Links

- [Download](${DOWNLOAD}): latest DMG on GitHub Releases
- [Buy Premium](${CHECKOUT}): Polar checkout
- [Source code](${REPO})
- Support: ${SUPPORT}

## Optional

- [Full text version](${abs('/llms-full.txt')})
${LANGS.filter((l) => l !== 'en').map((l) => `- [${CONTENT[l].langName}](${abs(ROUTES.home[l])})`).join('\n')}
`;
  return new Response(body, { headers: { 'Content-Type': 'text/plain; charset=utf-8' } });
}
