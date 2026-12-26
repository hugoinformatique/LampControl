import { CONTENT } from '../content/index.ts';
import { BRANDS, ROUTES, abs } from '../lib/routes.ts';
import { BRAND_NAME, KEYFRAMES, LOCAL, WHITE_RANGE } from '../lib/light.ts';
import { CHECKOUT, DOWNLOAD, REPO, SUPPORT, VERSION } from '../lib/site.ts';
import type { QA, Row } from '../content/types.ts';

const rows = (r: Row[]) => r.map((x) => `- ${x.label}: ${x.value}`).join('\n');
const steps = (s: { title: string; text: string }[]) => s.map((x, i) => `${i + 1}. ${x.title}. ${x.text}`).join('\n');
const qa = (q: QA[], h: string) => q.map((x) => `${h} ${x.q}\n\n${x.a}`).join('\n\n');

export function GET() {
  const t = CONTENT.en;
  const p = t.pricing;
  const cell = (v: string | boolean) => (v === true ? 'yes' : v === false ? 'no' : v);
  const body = `# LampControl, full reference

> ${t.home.answer}

Version ${VERSION}. macOS 13 or later. Source: ${abs(ROUTES.home.en)}

## Pricing

${p.answer}

| Feature | Free (EUR 0) | Premium (EUR 5.99, once) |
| --- | --- | --- |
${p.table.rows.map((r) => `| ${r.label} | ${cell(r.free)} | ${cell(r.premium)} |`).join('\n')}

${rows(p.details.rows)}
- Buy: ${CHECKOUT}

## Features

${t.home.brands.text} ${t.home.brands.oem}

### Keyboard shortcuts

${t.home.keys.text} Option+0 turns everything off, Option+1 Focus, Option+2 Relax, Option+3 Neon, Option+4 Night.

### Adaptive lighting

${t.home.day.text} ${t.home.day.limit} Default control points: ${KEYFRAMES.map((k) => `${String(k.hour).padStart(2, '0')}:00 at ${k.brightness}% and ${k.temperature} K`).join('; ')}.

### Security

${t.home.trust.text}

## Supported brands

${BRANDS.map((b) => {
    const c = t.brands[b];
    const w = WHITE_RANGE[b];
    return `### ${BRAND_NAME[b]}

${c.answer}

${rows(c.facts)}
- Internet needed: ${LOCAL[b] ? 'no' : 'yes'}
- White range sent by the app: ${w ? `${w[0]} to ${w[1]} K` : 'depends on the model'}
- Page: ${abs(ROUTES[b].en)}

${steps(c.steps)}

${rows(c.fixes)}

${qa(c.faq, '####')}`;
  }).join('\n\n')}

## Installation

${steps(t.support.install.steps)}
- Download: ${DOWNLOAD}

## Troubleshooting

${rows([...t.support.issues.rows, ...t.support.licence.rows])}

## Frequently asked questions

${qa(t.faq.items, '###')}

## Coming soon

${t.soon.answer}

## Release notes

${t.changelog.releases.map((r) => `- ${r.version} (${r.date}): ${r.items.join(' ')}`).join('\n')}

## Contact

- Support: ${SUPPORT}
- Source code: ${REPO}
`;
  return new Response(body, { headers: { 'Content-Type': 'text/plain; charset=utf-8' } });
}
