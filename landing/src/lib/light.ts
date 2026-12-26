/**
 * Modèle de lumière du site. Les ambiances et la courbe adaptative reprennent les
 * valeurs de l'app : LightScenePreset.swift et CircadianTypes.swift.
 */
import type { BrandKey } from './routes.ts';

export type Rgb = [number, number, number];
export const css = ([r, g, b]: Rgb) => `rgb(${r} ${g} ${b})`;
const clamp = (v: number) => Math.round(Math.min(255, Math.max(0, v)));

/** Approximation du corps noir (T. Helland), suffisante pour un rendu écran. */
export function kelvin(k: number): Rgb {
  const t = k / 100;
  return [
    clamp(t <= 66 ? 255 : 329.698727446 * (t - 60) ** -0.1332047592),
    clamp(t <= 66 ? 99.4708025861 * Math.log(t) - 161.1195681661 : 288.1221695283 * (t - 60) ** -0.0755148492),
    clamp(t >= 66 ? 255 : t <= 19 ? 0 : 138.5177312231 * Math.log(t - 10) - 305.0447927307),
  ];
}

/** Teinte et saturation à pleine valeur : la valeur V devient l'intensité du faisceau. */
export function hueSat(h: number, s: number): Rgb {
  const f = (n: number) => {
    const k = (n + h / 60) % 6;
    return clamp(255 * (1 - s * Math.max(0, Math.min(k, 4 - k, 1))));
  };
  return [f(5), f(3), f(1)];
}

export const SCENES = [
  { id: 'focus', key: '1', color: css(hueSat(42, 0.36)), level: 1 },
  { id: 'relax', key: '2', color: css(hueSat(24, 0.76)), level: 0.78 },
  { id: 'neon', key: '3', color: css(hueSat(278, 0.86)), level: 1 },
  { id: 'night', key: '4', color: css(hueSat(220, 0.72)), level: 0.32 },
] as const;
export type SceneId = (typeof SCENES)[number]['id'];

export const KEYFRAMES = [
  { hour: 6, brightness: 50, temperature: 4000 },
  { hour: 9, brightness: 90, temperature: 5000 },
  { hour: 12, brightness: 100, temperature: 5500 },
  { hour: 17, brightness: 80, temperature: 4000 },
  { hour: 20, brightness: 55, temperature: 3000 },
  { hour: 22, brightness: 25, temperature: 2400 },
];

/** Même interpolation que CircadianSettings.values(at:), bouclage de minuit compris. */
export function adaptiveAt(minute: number) {
  const day = 1440;
  const n = KEYFRAMES.length;
  for (let i = 0; i < n; i++) {
    const a = KEYFRAMES[i];
    const b = KEYFRAMES[(i + 1) % n];
    const start = a.hour * 60;
    const span = (b.hour * 60 - start + day) % day;
    const elapsed = (minute - start + day) % day;
    if (elapsed <= span) {
      const t = elapsed / span;
      return {
        brightness: Math.round(a.brightness + t * (b.brightness - a.brightness)),
        temperature: Math.round(a.temperature + t * (b.temperature - a.temperature)),
      };
    }
  }
  return { brightness: 80, temperature: 4000 };
}

/** Bornes de blanc envoyées par chaque fournisseur (LightProvider.swift). null : selon le modèle. */
export const WHITE_RANGE: Record<BrandKey, [number, number] | null> = {
  hue: [2000, 6500], lifx: [1500, 9000], nanoleaf: [1200, 6500], govee: null,
  wiz: [2200, 6500], yeelight: [1700, 6500], tuya: null,
};
export const LOCAL: Record<BrandKey, boolean> = {
  hue: true, nanoleaf: true, wiz: true, yeelight: true, lifx: false, govee: false, tuya: false,
};
export const BRAND_NAME: Record<BrandKey, string> = {
  hue: 'Philips Hue', lifx: 'LIFX', nanoleaf: 'Nanoleaf', govee: 'Govee',
  wiz: 'WiZ', yeelight: 'Yeelight', tuya: 'Tuya / Smart Life',
};
