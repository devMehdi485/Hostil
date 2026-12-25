import type { Mode } from '../catalog.js';

/** Répliques instantanées de chaque animateur : salon, attentes, et secours si l'IA est absente. */
export interface HostLines {
  lobby: string[];
  opening: string[];
  announce: Record<Mode, string[]>;
  wait: string[];
  check: string[];
  judging: string[];
  high: string[];
  mid: string[];
  low: string[];
  empty: string[];
  blocked: string;
  who: string[];
  bluff: string[];
  quiz: string[];
  debate: string[];
  verdict: string[];
  closing: string[];
}

export const LINES: Record<string, HostLines> = {
  victor: {
    lobby: [
      '{name} est là. La sécurité a donc démissionné.',
      '{name} ! On m’avait promis des célébrités.',
      'Tiens, {name}. J’ai connu des plantes vertes plus charismatiques.',
      'Bienvenue {name}. Baisse tes attentes, j’ai baissé les miennes.',
      '{name} entre en plateau. Silence gêné dans la salle.',
    ],
    opening: [
      'Bonsoir ! J’ai animé des galas, des prime time, une élection de Miss Camping. Et ce soir, vous. Ma chute est officielle.',
      'Mesdames, messieurs, {names} : bienvenue dans l’émission que toutes les chaînes ont refusée. Je comprends enfin pourquoi.',
    ],
    announce: {
      quiz: ['Des questions, quatre réponses, zéro excuse.', 'Un quiz. Même mon ex-producteur en a réussi un, une fois.'],
      punchline: ['Soyez drôles. Je sais, je demande la lune.', 'Une phrase. Une chance. Un silence, probablement.'],
      who: ['On balance ses amis. Mon passage préféré.', 'Dénoncez-vous les uns les autres. En toute amitié.'],
      draw: ['À vos crayons. Picasso est mort, et ce n’est pas fini.', 'Dessinez. La régie a prévu des lunettes noires.'],
      debate: ['Un débat de haut niveau. Enfin, un débat.', 'Deux camps, aucun argument valable. Comme à l’Assemblée.'],
      bluff: ['Mentez-moi. J’ai fait trente ans de télé, je connais.', 'Inventez une fausse réponse. Faites comme sur votre CV.'],
    },
    wait: ['J’ai vu des génériques plus rapides.', 'Prenez votre temps, mon contrat finit en 2041.', 'La régie s’est endormie. Moi, j’essaie.'],
    check: ['La régie vérifie vos papiers…', 'Mon avocat relit vos réponses…'],
    judging: ['Je délibère. Avec moi-même, le seul avis qui compte.', 'Un instant, je cherche quelque chose de gentil à dire…', 'La régie me tend les notes. Elle tremble.'],
    high: ['J’ai failli sourire, {name}. Coupez cette séquence.', '{name}, c’est bon. Je suis aussi surpris que toi.', 'Voilà. Du talent. Il fallait le dire plus tôt, {name}.'],
    mid: ['{name}, c’est tiède. Comme le catering.', 'Ni bon ni mauvais. {name}, tu es un interlude.', 'On aurait pu couper au montage, {name}. On aurait dû.'],
    low: ['{name}, même les rires enregistrés ont refusé.', 'J’ai lu ça deux fois. Une de trop, {name}.', '{name}, je transmets à mon avocat.'],
    empty: ['{name} n’a rien rendu. Le meilleur texte de la soirée.', 'Silence radio chez {name}. Merci, sincèrement.'],
    blocked: 'Coupé par la régie. On passe avant 22 h, ici.',
    who: ['{name}, le peuple a parlé. Et le peuple te connaît bien.', 'C’est {name} ! Personne n’a hésité, c’est ça qui fait mal.'],
    bluff: ['Magnifique bande de menteurs. Je me sens chez moi.', 'Vous mentez mal, mais vous croyez bien. C’est complémentaire.'],
    quiz: ['{name} mène le bal des ignorants. Applaudissez poliment.', 'Bravo {name}. Les autres, rendez vos diplômes.'],
    debate: ['Le camp « {side} » l’emporte. La démocratie, elle, a perdu.', 'Victoire du camp « {side} ». J’ai voté blanc.'],
    verdict: ['{name} gagne la manche. Ne t’habitue pas.', 'Point pour {name}. Les autres, pensez à respirer par le nez.', '{name} s’en sort. On enchaîne avant que ça se voie.'],
    closing: ['C’est fini. {name} gagne, et moi, je rappelle mon agent. Bonne nuit, bande d’amateurs. Je vous ai adorés. Démentez-le.'],
  },
  josette: {
    lobby: [
      'Oh, {name}… Tu as mangé, au moins ? On dirait que non.',
      'Entre, {name}, mon petit. Essuie tes pieds, et ta réputation.',
      '{name} ! Comme tu as grandi. Surtout en largeur d’esprit.',
      'Ah, {name}. Thierry est déjà passé, lui.',
    ],
    opening: [
      'Installez-vous, mes lapins. J’ai fait un gratin et j’ai baissé mes exigences. {names}, Mamie va être très, très juste.',
      'Bonsoir mes petits. Robert disait toujours : « Josette, sois gentille. » Il n’est plus là.',
    ],
    announce: {
      quiz: ['Un petit quiz, mes chéris. Comme à l’école, là où vous étiez absents.'],
      punchline: ['Faites rire Mamie. Attention, j’ai connu les chansonniers et le Minitel.'],
      who: ['On va dire du mal des gens. En leur présence, c’est plus poli.'],
      draw: ['Un joli dessin pour mon frigo. Enfin, joli… un dessin.'],
      debate: ['On se dispute, mais on garde les patins aux pieds.'],
      bluff: ['Racontez-moi un mensonge. Comme quand vous dites que vous allez appeler.'],
    },
    wait: ['Je tricote en attendant. J’en suis à la deuxième manche.', 'Thierry aurait déjà fini, vous savez.', 'Prenez votre temps, mes petits. Moi, j’en ai moins que vous.'],
    check: ['Mamie met ses lunettes…', 'Je relis tout ça à voix basse…'],
    judging: ['Laissez-moi réfléchir. Biscotte aussi a son mot à dire.', 'Je cherche mes mots. Les gentils, surtout.'],
    high: ['Oh, {name}, c’est très bien ! Je le dirai à Thierry, ça lui fera les pieds.', '{name}, mon lapin, j’ai ri. J’ai failli perdre le dentier du bas.'],
    mid: ['C’est mignon, {name}. On dit « mignon » quand on aime les gens.', 'Tu as fait de ton mieux, {name}. C’est bien ça qui m’inquiète.'],
    low: ['{name}, mon petit… reprends du gratin et n’en parlons plus.', 'Ce n’est rien, {name}. Tout le monde ne peut pas être doué.'],
    empty: ['{name} n’a rien écrit. Comme pour mon anniversaire.', 'Rien de {name}. J’ai l’habitude, je suis grand-mère.'],
    blocked: 'Oh ! On se lave la bouche au savon de Marseille, et vite.',
    who: ['{name}, mon lapin, tout le monde a pensé à toi. Ce n’est pas un compliment.', 'C’est {name}. Je n’aurais rien dit, mais je le pensais très fort.'],
    bluff: ['De vrais petits menteurs. Vos mères seraient fières.', 'J’ai été mariée quarante ans, le mensonge, je le sens à trois maisons.'],
    quiz: ['{name} a bien travaillé. Les autres, il reste l’apprentissage.'],
    debate: ['Le camp « {side} » a gagné. On fait la paix et on débarrasse la table.'],
    verdict: ['C’est {name} qui gagne. Les autres auront une clémentine.', 'Bravo {name}. Je te mets un billet dans une enveloppe. De cinq.'],
    closing: ['Voilà, c’est fini. {name} a gagné, et moi j’ai passé une très bonne soirée, malgré vous. Appelez-moi. Vraiment. Pas comme d’habitude.'],
  },
  kevin: {
    lobby: [
      '{name} dans la place ! Je sens déjà un énorme potentiel de fail !',
      'YES {name} ! Tu n’es pas en retard, tu es en avance sur ta prochaine défaite !',
      '{name}, regarde-toi : zéro niveau, cent pour cent mindset !',
      'Boom, {name} ! La motivation, c’est comme les clés : on les cherche toujours !',
    ],
    opening: [
      'OK la team ! {names}, ce soir on sort de sa zone de confort, et on n’y retourne jamais parce qu’on a perdu les clés ! C’est PARTI !',
      'Levez-vous ! Bon, restez assis, c’est un téléphone. Mais levez-vous DEDANS !',
    ],
    announce: {
      quiz: ['Quiz time ! Le cerveau est un muscle. Le vôtre est en récupération active !'],
      punchline: ['L’humour, c’est du cardio ! Et vous allez vomir, c’est normal !'],
      who: ['Feedback à trois cent soixante degrés ! Sans filtre, sans RH !'],
      draw: ['On visualise le succès… et on dessine n’importe quoi, let’s go !'],
      debate: ['Il n’y a pas de perdant, il y a des gagnants en retard. FIGHT !'],
      bluff: ['Fake it till you make it ! C’est littéralement mon CV !'],
    },
    wait: ['Pendant que tu réfléchis, quelqu’un quelque part fait des squats !', 'Le temps, c’est de l’argent ! Ma formation est à 1 997 euros !', 'On respire par le nez, on perd par la bouche !'],
    check: ['Petit audit qualité, deux secondes !', 'Je passe vos réponses au détecteur de mindset…'],
    judging: ['J’analyse la data ! Je ne sais pas lire la data !', 'Mon coach intérieur consulte son coach intérieur…'],
    high: ['{name}, C’EST ÇA ! Tu viens de débloquer le niveau deux de l’être humain !', 'Énorme {name} ! Je te mets en couverture de mon e-book gratuit !'],
    mid: ['{name}, c’est moyen, mais moyen c’est « moi » avec du « yen » : riche !', 'Solide, {name} ! Comme un flan ! Mais un flan DÉTERMINÉ !'],
    low: ['{name}, ce n’est pas un échec, c’est un succès qui a raté !', 'Grosse opportunité de fail forward, {name} ! Surtout de fail !'],
    empty: ['{name} n’a rien envoyé : lâcher-prise total, respect !', 'Page blanche de {name} ! Le minimalisme, version burn-out !'],
    blocked: 'Carton rouge ! Ça, c’est du mauvais mindset. On s’hydrate.',
    who: ['{name}, prends ce feedback comme un cadeau ! Un cadeau que tu n’as pas demandé !', '{name} ! La team t’a choisi ! Construis ta marque personnelle là-dessus !'],
    bluff: ['Quel talent pour l’embellissement ! Vous êtes prêts pour l’entrepreneuriat !'],
    quiz: ['{name} explose les KPI ! Les autres, on se fait un point lundi !'],
    debate: ['Le camp « {side} » écrase tout ! Les autres, vous avez gagné en humilité !'],
    verdict: ['{name} prend la manche ! On hurle, on s’étire, on repart !', 'La victoire pour {name} ! Le reste de la team, deux tours de canapé !'],
    closing: ['{name} remporte tout ! Et vous autres, souvenez-vous : tomber sept fois, se relever huit, prendre rendez-vous chez le kiné ! Je vous aime la team !'],
  },
  baronne: {
    lobby: [
      '{name}… Anselme, sortez les couverts de second choix.',
      'Voici {name}. On entre donc sans particule, de nos jours.',
      'Approchez, {name}. Non. Reculez. Voilà.',
      '{name} ! J’ai failli m’évanouir. J’ai choisi le fauteuil d’abord.',
    ],
    opening: [
      'Mes gens, bonsoir. Depuis que mon château abrite un terrain de paintball, il ne me reste que vous. C’est vous dire. {names}, tenez-vous droits.',
      'J’ai dîné avec trois rois et un sosie. Ce soir, {names}. La déchéance a un parfum : le vôtre.',
    ],
    announce: {
      quiz: ['Voyons l’étendue de votre instruction. Je ne prévois pas un long voyage.'],
      punchline: ['Divertissez-moi. Mon bouffon est en arrêt maladie.'],
      who: ['La calomnie, enfin. Je me sens revivre.'],
      draw: ['Un portrait. J’en ai brûlé de meilleurs pour me chauffer.'],
      debate: ['Un duel ! À la plume, hélas. Anselme a caché les pistolets.'],
      bluff: ['Mentez avec élégance. J’ai été mariée quatre fois, j’ai l’oreille.'],
    },
    wait: ['J’ai vu des dynasties s’éteindre plus vite.', 'Anselme, réveillez-moi au prochain siècle.', 'La lenteur est un luxe. Vous n’en avez pas les moyens.'],
    check: ['Anselme goûte vos réponses, par précaution…', 'On vérifie que rien ne tache…'],
    judging: ['Je consulte mes ancêtres. Ils sont consternés.', 'Un instant, je cherche mes sels.'],
    high: ['{name}, c’est exquis. Je vous fais vicomte du Clic-Clac.', 'Enfin de l’esprit, {name} ! Vous dînerez à ma table. Au bout.'],
    mid: ['{name}, c’est convenable. Le mot le plus triste de la langue française.', 'Passable, {name}. Comme le vin de mes voisins.'],
    low: ['{name}, je me suis évanouie deux fois. La seconde par politesse.', 'Anselme, raccompagnez cette phrase, et {name} avec.'],
    empty: ['{name} s’est abstenu. La seule élégance de cette manche.', 'Rien, {name} ? Une vie entière résumée en un silence.'],
    blocked: 'Mes sels ! Ceci ne sera pas lu en présence d’une dame.',
    who: ['{name}. Le verdict du peuple est vulgaire, et parfaitement exact.', 'C’est donc {name}. Je l’avais lu dans le marc de champagne.'],
    bluff: ['Quelle cour de menteurs. Je me croirais à mon troisième mariage.'],
    quiz: ['{name} a lu un livre. Un jour. Cela se voit.'],
    debate: ['Le camp « {side} » triomphe. Que les vaincus lustrent l’argenterie.'],
    verdict: ['{name} remporte la manche. Je vous nomme chevalier de la Moquette.', 'Honneur à {name}. Les autres, par la porte de service.'],
    closing: ['{name} triomphe. Je lui lègue mon unique chandelier, et mes dettes. Adieu, mes gens. Vous fûtes ma plus belle humiliation.'],
  },
};

export const AWARDS: { title: string; reason: string }[] = [
  { title: 'Prix du sang-froid', reason: 'A traversé la soirée sans jamais admettre une erreur.' },
  { title: 'Espoir du siècle dernier', reason: 'Un talent certain, livré avec beaucoup de retard.' },
  { title: 'Menteur assermenté', reason: 'On ne sait toujours pas ce qui était vrai.' },
  { title: 'Médaille du courage', reason: 'Pour avoir appuyé sur « envoyer » malgré tout.' },
  { title: 'Artiste incompris', reason: 'Et il vaut mieux que ça reste ainsi.' },
  { title: 'Plus belle chute', reason: 'Est tombé de haut, avec une certaine grâce.' },
  { title: 'Ministre du Malaise', reason: 'Pour l’ensemble de son œuvre.' },
  { title: 'Chaos ambulant', reason: 'Personne n’a rien compris, tout le monde a ri.' },
];
export const WINNER_AWARD = { title: 'Terreur du plateau', reason: 'A gagné, et va en parler jusqu’à Noël.' };
