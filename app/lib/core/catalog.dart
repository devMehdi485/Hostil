import 'package:material_ui/material_ui.dart';

import '../design/tokens.dart';
import 'models.dart';

/// Tout ce que la boutique et les écrans de choix affichent.
class PackInfo {
  const PackInfo(this.id, this.name, this.pitch, this.sample, this.color, this.icon, {this.free = false, this.price = '2,99 €'});
  final String id, name, pitch, sample, price;
  final Color color;
  final PackIcon icon;
  final bool free;
}

enum PackIcon { mix, party, culture, foot, office, retro, cinema }

const packs = [
  PackInfo('grand_mix', 'Le Grand Mix', 'Un peu de tout, beaucoup de n’importe quoi.', 'L’avis une étoile qu’un pigeon laisserait sur ta ville.', Mire.yellow, PackIcon.mix, free: true),
  PackInfo('pack_soiree', 'Soirée', 'Apéro, karaoké, voisins et textos regrettables.', 'Qui de nous disparaît toujours au moment de l’addition ?', Mire.pink, PackIcon.party),
  PackInfo('pack_culture', 'Culture', 'Briller en société, ou faire semblant.', 'La citation de Socrate que ses élèves ont préféré oublier.', Mire.cyan, PackIcon.culture),
  PackInfo('pack_foot', 'Foot', 'Mauvaise foi, simulations et cartons rouges.', 'Le pire discours de mi-temps, à 0-6.', Mire.green, PackIcon.foot),
  PackInfo('pack_collegues', 'Entre collègues', 'La réunion qui aurait dû être un jeu.', 'Le mail le plus passif-agressif à propos d’une tasse sale.', Mire.blue, PackIcon.office),
  PackInfo('pack_annees2000', 'Années 2000', 'MSN, sonneries polyphoniques et taille basse.', 'Le statut MSN le plus dramatique de 2005.', Color(0xFFA974FF), PackIcon.retro),
  PackInfo('pack_cine', 'Ciné & séries', 'Clichés, suites de trop et spoilers assumés.', 'Le pitch de « Titanic 2 ».', Mire.red, PackIcon.cinema),
];

class HostInfo {
  const HostInfo(this.id, this.name, this.role, this.quote, this.color, {this.free = false, this.price = '1,99 €', this.pitch = 1, this.rate = 0.5});
  final String id, name, role, quote, price;
  final Color color;
  final bool free;

  /// Réglages de la voix de synthèse.
  final double pitch, rate;

  String get productId => 'host_$id';
}

const hosts = [
  // « victor » : son premier nom. L'identifiant reste, les apps déjà installées l'envoient au serveur.
  HostInfo('victor', 'Mehdi Hostil', 'Présentateur viré de toutes les chaînes', 'J’ai connu des plantes vertes plus charismatiques que vous.', Mire.yellow, free: true, pitch: 0.8, rate: 0.54),
  HostInfo('josette', 'Mamie Josette', 'Championne de passif-agressif', 'C’est très bien, mon lapin. Tout le monde ne peut pas être doué.', Mire.green, pitch: 1.35, rate: 0.44),
  HostInfo('kevin', 'Coach Kévin', 'Motivateur que personne n’a appelé', 'Ce n’est pas un échec, c’est un succès qui a raté !', Mire.blue, pitch: 1.1, rate: 0.62),
  HostInfo('baronne', 'La Baronne', 'Aristocrate ruinée, mépris intact', 'Je me suis évanouie deux fois. La seconde par politesse.', Color(0xFFA974FF), pitch: 1.05, rate: 0.46),
];

PackInfo packOf(String id) => packs.firstWhere((p) => p.id == id, orElse: () => packs.first);
HostInfo hostOf(String id) => hosts.firstWhere((h) => h.id == id, orElse: () => hosts.first);

class ModeInfo {
  const ModeInfo(this.name, this.color, this.rule, this.points);
  final String name, rule, points;
  final Color color;
}

const modeInfos = {
  Mode.quiz: ModeInfo('Quiz éclair', Mire.yellow, 'Trois questions. Plus tu réponds vite, plus tu marques.', 'Jusqu’à 330 points par question'),
  Mode.punchline: ModeInfo('Punchline', Mire.pink, 'Une amorce, ta meilleure vanne. L’animateur note tout.', 'De 100 à 1000 points'),
  Mode.who: ModeInfo('Qui de nous ?', Mire.cyan, 'Vote en secret. Tu marques si tu penses comme la majorité.', '700 points pour la majorité, 300 pour l’élu'),
  Mode.draw: ModeInfo('Dessin express', Mire.green, 'Une minute, un doigt, un sujet absurde.', 'De 100 à 1000 points'),
  Mode.debate: ModeInfo('Débat de comptoir', Mire.red, 'Ton camp est tiré au sort. Défends-le avec aplomb.', 'Vanne, votes et camp vainqueur'),
  Mode.bluff: ModeInfo('Bluff', Mire.blue, 'Invente une fausse réponse, puis trouve la vraie.', '500 pour la vérité, jusqu’à 500 par mensonge'),
};

abstract final class Products {
  static const pass = 'pass_soir', unlimited = 'illimite', everything = 'la_totale';
  static const fallbackPrices = {pass: '1,99 €', unlimited: '9,99 €', everything: '19,99 €'};

  static Set<String> get all => {
        for (final p in packs)
          if (!p.free) p.id,
        for (final h in hosts)
          if (!h.free) h.productId,
        pass, unlimited, everything,
      };

  static String priceOf(String id) =>
      fallbackPrices[id] ?? packs.where((p) => p.id == id).firstOrNull?.price ?? hosts.where((h) => h.productId == id).firstOrNull?.price ?? '';
}
