/**
 * Premier filtre, volontairement court et strict : injures haineuses et contenu sexuel explicite.
 * Il s'applique au texte normalisé (voir moderation.ts), entouré d'espaces.
 * Les mots à double sens (tapette à mouches, pédale de vélo…) ne sont bloqués qu'en contexte insultant ;
 * le second filtre, l'IA, juge le reste.
 */
const insult = '(?:sale|sales|gros|grosse|petit|petite|espece de|bande de|sous)';

export const BLOCKED_PATTERNS: RegExp[] = [
  // Racisme, antisémitisme, xénophobie
  / n[ei]gr[aeo]\w* /, / nigg\w+ /, / bougnoul\w* /, / bicots? /, / youpins? /, / youtres? /, / chinetoques? /, / niakou\w* /,
  / bamboulas? /, / sales? (?:arabe|noir|juif|juive|blanc|chinois|rom|gitan|musulman|immigre)\w* /,
  / heil hitler /, / sieg heil /, / vive (?:hitler|les nazis|le nazisme) /, / gaz(?:er|ez) les /,
  // Homophobie, transphobie, validisme
  / (?:pede|pedes|tarlouz\w*|tafioles?|fiottes?|gouin\w*|travelos?) /, new RegExp(` ${insult} (?:pedales?|tapettes?|mongols?|mongoles?) `),
  / (?:mongolien\w*|triso) /,
  // Sexe explicite
  / (?:bites?|teubs?|nichons?|sperme|ejac\w*|sodom\w*|fellations?|cunni\w*|levrette|gangbang|bukkake|porno?|pornos|porno\w+|masturb\w*|orgasm\w*|partouz\w*) /,
  / (?:ta|sa|ma) chatte /, / (?:se|te|me) branl\w+ /, / suc(?:e|er|ez) (?:moi|ma|mon|ta|sa) /, / baise(?:r|z)? (?:moi|toi|la|ta|sa|ma|ton) /,
  / encul\w+ /, / nique(?:r|z)? (?:ta|ton|tes|sa|vos|la) /,
  / pedophil\w* /, / incest\w* /, / viol(?:er|e moi|ee?s?|eurs?) /, / zoophil\w* /,
  // Appels à la violence et à l'automutilation
  / (?:suicide|pends|bute|tue) toi /, / va (?:te pendre|crever) /, / kill yourself /, / kys /,
];
