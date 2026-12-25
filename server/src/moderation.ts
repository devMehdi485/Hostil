import { BLOCKED_PATTERNS } from './content/blocklist.js';

const LEET: Record<string, string> = { '0': 'o', '1': 'i', '3': 'e', '4': 'a', '5': 's', '7': 't', '@': 'a', $: 's', '€': 'e' };

/** Minuscules, sans accents, chiffres-lettres remplacés, répétitions réduites. */
export function normalize(text: string): string {
  return text
    .normalize('NFD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/œ/g, 'oe')
    .replace(/(?<=[a-z])!(?=[a-z])/g, 'i')
    .replace(/[013457@$€]/g, (c) => LEET[c] ?? c)
    .replace(/(.)\1{2,}/g, '$1$1')
    .replace(/[^a-z0-9]+/g, ' ')
    .trim();
}

/** Vrai si le texte contient une insulte haineuse ou un contenu sexuel explicite. */
export function isBlocked(text: string): boolean {
  const spaced = ` ${normalize(text)} `;
  if (BLOCKED_PATTERNS.some((re) => re.test(spaced))) return true;
  // « m o t » épelé avec des espaces ou des points.
  const letters = spaced.match(/(?:\b[a-z] ){3,}/g);
  return !!letters?.some((run) => BLOCKED_PATTERNS.some((re) => re.test(` ${run.replace(/ /g, '')} `)));
}

/** Nettoie une saisie libre : espaces, caractères de contrôle, longueur. */
export function cleanText(text: string, max: number): string {
  return [...text.replace(/[\u0000-\u001f\u007f\u200b-\u200f\u202a-\u202e\u2066-\u2069]/g, ' ').replace(/\s+/g, ' ').trim()]
    .slice(0, max)
    .join('');
}

/** Coupe un texte de l'IA proprement, à la fin d'un mot. */
export function clamp(text: string, max: number): string {
  const t = cleanText(text, 2000);
  if (t.length <= max) return t;
  const cut = t.slice(0, max - 1);
  const space = t[max - 1] === ' ' ? cut.length : cut.lastIndexOf(' ');
  return `${cut.slice(0, space > max * 0.6 ? space : max - 1).replace(/[\s,;:.!?-]+$/, '')}…`;
}

/** Comparaison tolérante de deux réponses courtes (articles, accents, pluriels). */
export function sameAnswer(a: string, b: string): boolean {
  const key = (s: string) =>
    normalize(s)
      .split(' ')
      .filter((w) => !['le', 'la', 'les', 'l', 'un', 'une', 'des', 'du', 'de', 'd'].includes(w))
      .map((w) => w.replace(/s$/, ''))
      .join('');
  const ka = key(a);
  return ka.length > 0 && ka === key(b);
}
