import { config } from './config.js';

const esc = (s: string) => s.replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]!);

const shell = (title: string, body: string) => `<!DOCTYPE html>
<html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>${title}</title><style>
:root{--ink:#17112B;--paper:#F3EFFA;--card:#fff;--soft:#5B5376}
@media (prefers-color-scheme:dark){:root{--ink:#F6F2FF;--paper:#17112B;--card:#241C3F;--soft:#B5ABD3}}
*{box-sizing:border-box}body{margin:0;background:var(--paper);color:var(--ink);font:17px/1.6 system-ui,sans-serif}
.bars{display:flex;height:14px}.bars i{flex:1}
main{max-width:720px;margin:0 auto;padding:40px 20px 80px}
h1{font-size:clamp(34px,8vw,56px);line-height:1.05;margin:0 0 16px;letter-spacing:-.02em}h2{font-size:22px;margin:36px 0 8px}
a{color:inherit}p,li{color:var(--soft)}strong{color:var(--ink)}
.code{display:inline-block;font:900 64px/1 ui-monospace,monospace;letter-spacing:.14em;background:#FFC629;color:#17112B;padding:20px 14px 20px 26px;border-radius:20px;margin:12px 0}
.btn{display:inline-block;background:#FF4B3A;color:#17112B;font-weight:800;text-decoration:none;padding:16px 26px;border-radius:18px;margin:16px 0}
nav{margin-top:48px;font-size:15px}nav a{margin-right:18px}
</style></head><body><div class="bars"><i style="background:#FFC629"></i><i style="background:#2EC4E6"></i><i style="background:#1FBF75"></i><i style="background:#FF5FAE"></i><i style="background:#FF4B3A"></i><i style="background:#2F45F0"></i></div>
<main>${body}<nav><a href="/">Hostil</a><a href="/confidentialite">Confidentialité</a><a href="/conditions">Conditions</a><a href="/aide">Aide</a></nav></main></body></html>`;

const store = () => `https://play.google.com/store/apps/details?id=${config.billing.packageName}`;

export function landingPage(code?: string): string {
  return code
    ? shell(`Rejoins la partie ${code}`, `<h1>On t’attend en plateau.</h1><p>Ouvre Hostil, touche « Rejoindre » et tape ce code :</p><div class="code">${code}</div><p><a class="btn" href="${store()}">Installer Hostil</a></p>`)
    : shell('Hostil, le jeu de soirée animé par une IA', `<h1>L’animateur est une IA. Et elle vous juge.</h1><p>Hostil est un jeu de soirée pour 3 à 8 amis. Un code à 4 lettres, chacun son téléphone, et un présentateur qui invente les manches, note vos réponses et vous chambre en direct.</p><p><a class="btn" href="${store()}">Installer Hostil</a></p>`);
}

/** Qui reçoit les réponses des joueurs : dépend du service d'IA branché. */
const aiProvider = () =>
  config.ai.a2agent.apiKey
    ? `<li><strong>A2Agent</strong> (Omnimodel Technology Limited, Hong Kong) relie le jeu à l’intelligence artificielle : il transmet chaque demande à l’entreprise qui fait tourner le modèle (actuellement ${esc(config.ai.a2agent.model)}). Ces prestataires, situés hors de l’Union européenne, reçoivent les pseudos, les réponses et les dessins de la partie, sans votre identifiant ni votre adresse IP. A2Agent déclare ne pas conserver ces contenus en usage normal ; l’entreprise qui fait tourner le modèle applique ses propres règles de conservation.</li>`
    : `<li><strong>Anthropic</strong> (États-Unis) fournit le modèle d’IA. Il reçoit les pseudos, les réponses et les dessins de la partie, sans votre identifiant ni votre adresse IP, et peut les conserver un temps limité pour la sécurité, selon ses propres conditions. Les transferts hors de l’Union européenne sont encadrés par les clauses contractuelles types.</li>`;

export function legalPage(slug: string): string | null {
  const mail = config.supportEmail ? `<a href="mailto:${esc(config.supportEmail)}">${esc(config.supportEmail)}</a>` : 'l’adresse de contact indiquée sur la fiche Google Play';
  const who = esc(config.publisherName);
  switch (slug) {
    case 'confidentialite':
      return shell('Confidentialité · Hostil', `<h1>Confidentialité</h1><p>Dernière mise à jour : 27 décembre 2026.</p>
<p><strong>En bref :</strong> pas de compte, pas d’adresse mail, pas de publicité, pas de revente de données. Ce que vous écrivez pendant une partie sert à jouer, puis disparaît de nos serveurs.</p>
<h2>Qui est responsable</h2><p>${who}. Contact : ${mail}.</p>
<h2>Ce que nous traitons</h2><ul>
<li><strong>Un identifiant aléatoire</strong>, créé au premier lancement. Il sert à retrouver votre partie après une coupure, vos achats et votre partie gratuite du jour. Il n’est lié ni à votre nom ni à votre compte Google.</li>
<li><strong>Votre pseudo et votre avatar</strong>, visibles par les joueurs de votre salon. Ils restent sur votre téléphone et en mémoire le temps de la partie.</li>
<li><strong>Vos réponses, votes et dessins</strong>, montrés aux joueurs du salon et envoyés à l’intelligence artificielle qui anime le jeu. Ils sont gardés en mémoire pendant la partie, puis effacés.</li>
<li><strong>Les sujets de manche déjà joués</strong>, pendant 120 jours, pour ne pas vous les reproposer. Ce sont nos questions, pas vos réponses.</li>
<li><strong>Vos achats</strong> : la preuve d’achat fournie par Google Play. Nous ne voyons jamais vos moyens de paiement.</li>
<li><strong>Votre adresse IP</strong>, le temps de la connexion, et sous forme brouillée pendant deux jours au plus pour limiter les abus de parties gratuites.</li>
<li><strong>Vos signalements</strong>, si vous en envoyez, pendant 180 jours.</li></ul>
<h2>Pourquoi nous en avons le droit</h2><p>Pour fournir le jeu que vous lancez et les achats que vous faites (exécution du contrat), et pour protéger le service des abus (intérêt légitime).</p>
<h2>Nos prestataires</h2><ul>
${aiProvider()}
<li><strong>Google Play</strong> gère les paiements.</li><li><strong>Notre hébergeur</strong> fait fonctionner le serveur de jeu.</li></ul>
<p>N’écrivez pas d’informations personnelles sensibles dans vos réponses : c’est un jeu, et tout le salon les lit.</p>
<h2>Vos droits</h2><p>Dans l’application, <strong>Réglages, puis « Supprimer mes données »</strong> efface aussitôt votre identifiant et tout ce qui s’y rattache. Vous pouvez aussi demander l’accès, la rectification, la limitation ou l’effacement de vos données en écrivant à ${mail}, et saisir la CNIL (cnil.fr).</p>
<h2>Âge</h2><p>Hostil s’adresse aux personnes de 16 ans et plus. Nous ne collectons pas sciemment de données d’enfants plus jeunes.</p>
<h2>Autorisations du téléphone</h2><p>Internet et achats intégrés. Rien d’autre : ni micro, ni caméra, ni contacts, ni position.</p>`);
    case 'conditions':
      return shell('Conditions · Hostil', `<h1>Conditions d’utilisation</h1><p>Dernière mise à jour : 25 décembre 2026.</p>
<h2>Le jeu</h2><p>Hostil est édité par ${who}. Il est réservé aux personnes de 16 ans et plus. L’animateur est une intelligence artificielle : ses vannes sont automatiques, ses faits peuvent être faux et ses notes sont sans appel, mais aussi sans valeur.</p>
<h2>Bonne conduite</h2><p>Sont interdits : les propos haineux, sexuels, menaçants ou harcelants, les informations privées sur quelqu’un, et les tentatives de détourner le service. La personne qui a créé la partie peut exclure un joueur. Chaque réponse ou réplique peut être signalée depuis l’écran de jeu. Nous pouvons bloquer un accès en cas d’abus.</p>
<h2>Achats</h2><p>Une partie par jour est offerte à la personne qui crée le salon ; rejoindre une partie est toujours gratuit. Les packs, les animateurs et les parties illimitées sont des achats définitifs, liés à votre compte Google Play et récupérables avec « Restaurer mes achats ». Le Pass du soir est valable 24 heures. Les remboursements suivent les règles de Google Play et la loi applicable.</p>
<h2>Disponibilité</h2><p>Nous faisons de notre mieux pour que le jeu fonctionne sans interruption, sans pouvoir le garantir. Si l’IA est indisponible, un animateur de secours prend le relais.</p>
<h2>Droit applicable</h2><p>Droit français. Contact : ${mail}.</p>`);
    case 'aide':
      return shell('Aide · Hostil', `<h1>Un souci en régie ?</h1>
<h2>Impossible de rejoindre une partie</h2><p>Vérifiez les 4 lettres et votre connexion. Une partie accueille 8 joueurs au maximum.</p>
<h2>J’ai perdu le réseau</h2><p>Gardez l’application ouverte : elle se reconnecte toute seule et vous retrouvez votre place et vos points.</p>
<h2>Mes achats ont disparu</h2><p>Ouvrez la boutique et touchez « Restaurer mes achats », avec le même compte Google.</p>
<h2>Supprimer mes données</h2><p>Dans l’application : Réglages, puis « Supprimer mes données ». Sans l’application : écrivez à ${mail}.</p>
<h2>Autre chose</h2><p>Écrivez-nous : ${mail}.</p>`);
    default:
      return null;
  }
}
