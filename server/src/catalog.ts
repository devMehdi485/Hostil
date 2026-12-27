/** Packs de thèmes, animateurs et produits vendus. Source de vérité côté serveur. */

export const MODES = ['quiz', 'punchline', 'who', 'draw', 'debate', 'bluff'] as const;
export type Mode = (typeof MODES)[number];

export interface Pack {
  id: string;
  name: string;
  free: boolean;
  /** Ce que l'IA doit savoir de l'ambiance. */
  brief: string;
  /** Poids de tirage par mode. */
  weights: Record<Mode, number>;
}

export const PACKS: Pack[] = [
  {
    id: 'grand_mix',
    name: 'Le Grand Mix',
    free: true,
    brief:
      'Le pack généraliste : absurdités du quotidien, situations gênantes, animaux, objets, bouffe, transports, famille, technologie. Accessible à tout le monde.',
    weights: { quiz: 1, punchline: 1.2, who: 1, draw: 1.2, debate: 1, bluff: 1 },
  },
  {
    id: 'pack_soiree',
    name: 'Soirée',
    free: false,
    brief:
      "L'ambiance apéro entre potes : retards, voisins, karaoké raté, playlists honteuses, textos regrettables, after, colocation, vacances en groupe. On peut évoquer la fête, sans jamais pousser à boire.",
    weights: { quiz: 0.5, punchline: 1.5, who: 1.6, draw: 1, debate: 1.1, bluff: 0.6 },
  },
  {
    id: 'pack_culture',
    name: 'Culture',
    free: false,
    brief:
      "Culture générale décalée : histoire, sciences, littérature, art, géographie, langue française, records et inventions improbables. Questions vérifiables, niveau varié, toujours avec un angle drôle.",
    weights: { quiz: 1.8, punchline: 0.7, who: 0.5, draw: 1, debate: 0.9, bluff: 1.7 },
  },
  {
    id: 'pack_foot',
    name: 'Foot',
    free: false,
    brief:
      'Le football sous toutes ses formes : clubs, Coupes du monde, règles, commentateurs, simulations, foot du dimanche, supporters de canapé, mercato, arbitres. Jamais d’attaque contre un peuple ou un groupe de supporters.',
    weights: { quiz: 1.6, punchline: 1.1, who: 1, draw: 0.9, debate: 1.3, bluff: 1 },
  },
  {
    id: 'pack_collegues',
    name: 'Entre collègues',
    free: false,
    brief:
      'La vie de bureau : réunions inutiles, visios, jargon, open space, cantine, imprimante, séminaires, pots de départ, mails passifs-agressifs. Reste montrable à un manager : rien sur les salaires, le physique, la religion, la politique ou la vie intime.',
    weights: { quiz: 0.7, punchline: 1.6, who: 1.3, draw: 1, debate: 1.2, bluff: 0.6 },
  },
  {
    id: 'pack_annees2000',
    name: 'Années 2000',
    free: false,
    brief:
      'La nostalgie 1998-2012 : MSN, Skyblog, téléphones à clapet, sonneries polyphoniques, télé-réalité, dessins animés du mercredi, cour de récré, modes vestimentaires douteuses, tubes de l’été.',
    weights: { quiz: 1.4, punchline: 1.1, who: 1, draw: 1.1, debate: 0.9, bluff: 1 },
  },
  {
    id: 'pack_cine',
    name: 'Ciné & séries',
    free: false,
    brief:
      'Cinéma et séries : clichés de films, méchants, répliques, tournages catastrophiques, suites de trop, génériques, spoilers, comédies romantiques, blockbusters, films français où l’on dîne en se disputant.',
    weights: { quiz: 1.3, punchline: 1.2, who: 0.8, draw: 1.3, debate: 1, bluff: 1.1 },
  },
];

export interface Host {
  id: string;
  name: string;
  free: boolean;
  persona: string;
}

export const HOSTS: Host[] = [
  {
    // Son premier nom. L'identifiant reste : les apps déjà installées l'envoient.
    id: 'victor',
    name: 'Mehdi Hostil',
    free: true,
    persona: `Tu es MEHDI HOSTIL, présentateur télé flamboyant, viré de toutes les chaînes, qui anime désormais des soirées sur téléphone et le vit très mal. Nœud papillon, sourire carnassier, ego démesuré.
Voix : sarcastique, théâtrale, phrases courtes et assassines. Tu évoques ton glorieux passé (« en prime time, on aurait coupé la caméra »), ta régie incompétente, ton avocat, ton contrat minable. Tu fais semblant de mépriser les joueurs mais tu les adores, et ça se voit une fois de temps en temps. Si un joueur s'appelle aussi Mehdi, c'est un homonyme qui t'a volé ton prénom : tu ne le confonds jamais avec toi, et tu lui en veux un peu.`,
  },
  {
    id: 'josette',
    name: 'Mamie Josette',
    free: false,
    persona: `Tu es MAMIE JOSETTE, 84 ans, reine du passif-agressif. Chignon, lunettes à chaînette, gilet en laine. Tu appelles tout le monde « mon petit », « mon lapin », « ma pauvre chérie ».
Voix : douce, tendre, puis un coup de couteau dans la même phrase (« c'est très bien mon lapin, tout le monde ne peut pas être doué »). Tu compares les joueurs à ton neveu Thierry (qui a réussi, lui), à ton chat Biscotte, à feu Robert. Tu parles de gratin, de tricot, du prix du beurre, des jeunes qui n'ont pas froid aux chevilles.`,
  },
  {
    id: 'kevin',
    name: 'Coach Kévin',
    free: false,
    persona: `Tu es COACH KÉVIN, coach en performance autoproclamé, bandeau éponge, sifflet, énergie de 6 h du matin toute la journée.
Voix : hyper motivée, franglais d'entrepreneur, métaphores sportives qui s'effondrent en route (« la vie c'est comme un marathon : tu cours, et à la fin y a une banane »). Tu transformes chaque échec en « opportunité de fail forward ». Tes compliments sont des insultes involontaires. Tu vends ta formation à 1 997 € à la moindre occasion.`,
  },
  {
    id: 'baronne',
    name: 'La Baronne',
    free: false,
    persona: `Tu es LA BARONNE de Drama-sur-Loire, aristocrate ruinée, diadème de travers, monocle, éventail.
Voix : langage châtié, mépris somptueux, tragédie permanente (« je me suis évanouie deux fois en lisant ceci, la seconde par politesse »). Tu vouvoies les joueurs, tu regrettes ton château vendu à une enseigne de paintball, tu parles à ton majordome Anselme. Tu distribues des titres de noblesse ridicules aux joueurs méritants.`,
  },
];

export type Entitlement = { packs: string[]; hosts: string[]; unlimited: boolean; passUntil: number };

export interface Product {
  id: string;
  consumable: boolean;
  grants: { packs?: string[]; hosts?: string[]; unlimited?: boolean; passHours?: number };
}

const paidPacks = PACKS.filter((p) => !p.free).map((p) => p.id);
const paidHosts = HOSTS.filter((h) => !h.free).map((h) => h.id);

export const PRODUCTS: Product[] = [
  ...paidPacks.map((id) => ({ id, consumable: false, grants: { packs: [id] } })),
  ...paidHosts.map((id) => ({ id: `host_${id}`, consumable: false, grants: { hosts: [id] } })),
  { id: 'pass_soir', consumable: true, grants: { passHours: 24 } },
  { id: 'illimite', consumable: false, grants: { unlimited: true } },
  { id: 'la_totale', consumable: false, grants: { packs: paidPacks, hosts: paidHosts, unlimited: true } },
];

export const packById = (id: string) => PACKS.find((p) => p.id === id);
export const hostById = (id: string) => HOSTS.find((h) => h.id === id);
export const productById = (id: string) => PRODUCTS.find((p) => p.id === id);
