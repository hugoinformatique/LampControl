/**
 * Outils WebMCP : un agent intégré au navigateur lit les faits du site sans analyser la page.
 * Lecture seule. Chrome expose `document.modelContext` ; `navigator.modelContext` est l'ancien nom.
 * https://developer.chrome.com/docs/ai/webmcp/imperative-api
 */
interface Tool {
  name: string;
  description: string;
  inputSchema: object;
  annotations: { readOnlyHint: boolean };
  execute: (input: { brand?: unknown }) => Promise<unknown>;
}
interface ModelContext { registerTool(tool: Tool): Promise<void> | void }
interface Facts { brands: { name: string; internetNeeded: boolean; guide: string }[]; otherBrands: object; [key: string]: unknown }

const facts = async (): Promise<Facts> => {
  const res = await fetch('/facts.json');
  if (!res.ok) throw new Error(`facts.json: HTTP ${res.status}`);
  return res.json();
};
const plain = (s: unknown) => String(s ?? '').toLowerCase().replace(/[^a-z0-9]/g, '');

const tools: Tool[] = [
  {
    name: 'get_pricing_and_download',
    description: 'Get LampControl’s current version, macOS requirement, free and Premium plans with prices, and the download and purchase links.',
    inputSchema: { type: 'object', properties: {} },
    annotations: { readOnlyHint: true },
    async execute() {
      const { brands, otherBrands, ...offer } = await facts();
      return offer;
    },
  },
  {
    name: 'check_brand_support',
    description: 'Check whether LampControl controls a smart light or device brand directly, whether it needs Internet, and where the setup guide is.',
    inputSchema: {
      type: 'object',
      properties: { brand: { type: 'string', description: 'Brand name, for example "Philips Hue" or "Govee"' } },
      required: ['brand'],
    },
    annotations: { readOnlyHint: true },
    async execute({ brand }) {
      const wanted = plain(brand);
      if (wanted.length < 3) throw new Error('Give a brand name of at least 3 letters.');
      const { brands, otherBrands } = await facts();
      const found = brands.filter((b) => plain(b.name).includes(wanted) || b.name.split(' / ').some((n) => wanted.includes(plain(n))));
      return found.length ? { direct: true, brands: found } : { direct: false, ...otherBrands };
    },
  },
];

const context = (document as { modelContext?: ModelContext }).modelContext
  ?? (navigator as { modelContext?: ModelContext }).modelContext;
// Une API encore en essai ne doit jamais gêner la page.
if (context) for (const tool of tools) (async () => context.registerTool(tool))().catch(() => {});
