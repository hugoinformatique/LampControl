import type { BrandKey } from './routes.ts';
import { css, hueSat, kelvin } from './light.ts';

/** État de départ de la démonstration : sept blancs différents, un ruban coloré. */
export const DEMO_LAMPS: Record<BrandKey, { c: string; b: number }> = {
  hue: { c: css(kelvin(2700)), b: 90 },
  lifx: { c: css(kelvin(4200)), b: 78 },
  nanoleaf: { c: css(kelvin(3300)), b: 88 },
  govee: { c: css(hueSat(16, 0.68)), b: 82 },
  wiz: { c: css(kelvin(5600)), b: 84 },
  yeelight: { c: css(kelvin(2400)), b: 72 },
  tuya: { c: css(kelvin(3000)), b: 94 },
};
