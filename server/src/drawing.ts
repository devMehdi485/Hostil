import sharp from 'sharp';
import { z } from 'zod';

/**
 * Un dessin est une liste de traits dans un carré de 0 à 1000. On n'accepte jamais d'image
 * venant du téléphone : le serveur la recalcule, ce qui écarte les photos et les fichiers piégés.
 */
export const DRAW_COLORS = ['#17112B', '#FF4B3A', '#FFC629', '#1FBF75', '#2EC4E6', '#2F45F0', '#FF5FAE', '#FFFFFF'] as const;
export const DRAW_WIDTHS = [10, 22, 48] as const;

export const strokeSchema = z.object({
  c: z.number().int().min(0).max(DRAW_COLORS.length - 1),
  w: z.number().int().min(0).max(DRAW_WIDTHS.length - 1),
  p: z.array(z.number().int().min(-60).max(1060)).min(2).max(1200),
});
export type Stroke = z.infer<typeof strokeSchema>;

export const drawingSchema = z
  .array(strokeSchema)
  .max(220)
  .refine((s) => s.every((k) => k.p.length % 2 === 0), 'Coordonnées incomplètes')
  .refine((s) => s.reduce((n, k) => n + k.p.length, 0) <= 14_000, 'Dessin trop lourd');

export function toSvg(strokes: Stroke[], size = 512): string {
  const paths = strokes.map((s) => {
    const color = DRAW_COLORS[s.c]!;
    const width = DRAW_WIDTHS[s.w]!;
    if (s.p.length === 2) return `<circle cx="${s.p[0]}" cy="${s.p[1]}" r="${width / 2}" fill="${color}"/>`;
    let d = `M${s.p[0]} ${s.p[1]}`;
    for (let i = 2; i < s.p.length; i += 2) d += `L${s.p[i]} ${s.p[i + 1]}`;
    return `<path d="${d}" stroke="${color}" stroke-width="${width}" fill="none" stroke-linecap="round" stroke-linejoin="round"/>`;
  });
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${size}" height="${size}" viewBox="0 0 1000 1000"><rect width="1000" height="1000" fill="#fff"/>${paths.join('')}</svg>`;
}

export async function toPngBase64(strokes: Stroke[]): Promise<string> {
  const png = await sharp(Buffer.from(toSvg(strokes))).png({ palette: true }).toBuffer();
  return png.toString('base64');
}
