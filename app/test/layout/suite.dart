import 'package:flutter_test/flutter_test.dart';
import 'package:hostil/core/models.dart';
import 'package:hostil/core/room_client.dart';
import 'package:hostil/game/game_screen.dart';
import 'package:hostil/game/share_card.dart';
import 'package:hostil/screens/create.dart';
import 'package:hostil/screens/home.dart';
import 'package:hostil/screens/join.dart';
import 'package:hostil/screens/onboarding.dart';
import 'package:hostil/screens/rules.dart';
import 'package:hostil/screens/settings.dart';
import 'package:hostil/screens/shop.dart';
import 'package:hostil/screens/splash.dart';
import 'package:material_ui/material_ui.dart';

import '../support.dart';

/// Chaque écran, sur un format donné : rien ne déborde, rien ne plante, rien ne survit à la fermeture.
void layoutSuite(Phone phone, {List<int> crowds = const [4, 8]}) {
  setUpAll(loadFonts);

  void check(String name, Widget Function() home, {Map<String, Object> prefs = const {}, Future<void> Function(WidgetTester)? then, bool keyboard = false}) {
    for (final b in Brightness.values) {
      testWidgets('${phone.name}, ${b.name} : $name', (t) async {
        final session = await testSession(prefs: prefs);
        await session.ensureAccount();
        final p = keyboard ? Phone(phone.name, phone.size, scale: phone.scale, padding: phone.padding, keyboard: phone.size.height * 0.42) : phone;
        await show(t, session, home(), p, brightness: b);
        await settle(t);
        if (then != null) await then(t);
        await clear(t);
      });
    }
  }

  check('ouverture', () => const SplashScreen());
  check('accueil', () => const HomeScreen(), prefs: {'room': 'RFKT', 'name': 'Tonton Marcel'});
  check('création', () => const CreateScreen());
  check('rejoindre', () => const JoinScreen(), keyboard: true);
  check('boutique', () => const ShopScreen(), then: (t) async {
    await t.drag(find.byType(ListView).first, const Offset(0, -1500));
    await settle(t, 1200);
  });
  check('fiche produit et offre', () => const HomeScreen(), then: (t) async {
    final context = t.element(find.byType(HomeScreen));
    for (final open in [() => showProduct(context, 'host_baronne'), () => showProduct(context, 'pack_foot'), () => showPaywall(context)]) {
      open();
      await settle(t, 1200);
      Navigator.of(context).pop();
      await settle(t, 800);
    }
  });
  check('réglages', () => const SettingsScreen(), then: (t) async {
    await t.drag(find.byType(ListView).first, const Offset(0, -900));
    await settle(t, 800);
  });
  check('manches', () => const RulesScreen());
  check('arrivée', () => const OnboardingScreen(), then: (t) async {
    for (var i = 0; i < 3; i++) {
      await t.tap(find.text('Suivant'));
      await settle(t, 1200);
    }
    expect(find.text('C’est moi'), findsOneWidget);
  });
  check('connexion', () => GameScreen(room: FakeRoom(null, link: Link.connecting)));
  check('plateau fermé', () => GameScreen(room: FakeRoom(null, link: Link.closed, ending: (code: 'expired', message: 'Le plateau est fermé. Tout le monde est rentré.'))));
  check('coupure', () => GameScreen(room: FakeRoom(fresh(fixtures(4)['reveal-who-who']!), link: Link.lost)), then: (t) async {
    expect(find.text('Perte du signal'), findsOneWidget);
  });
  check('pause', () => GameScreen(room: FakeRoom(fresh(fixtures(8)['scores']!, paused: true))));

  for (final crowd in crowds) {
    for (final MapEntry(:key, :value) in fixtures(crowd).entries) {
      check('$key à $crowd', () => GameScreen(room: FakeRoom(fresh(value))));
      if (const {'play-punchline', 'play-debate', 'play-bluff'}.contains(key)) {
        check('$key à $crowd, clavier ouvert', () => GameScreen(room: FakeRoom(fresh(value))), keyboard: true, then: (t) async {
          await t.enterText(find.byType(TextField), 'Une réponse assez longue pour occuper deux lignes');
          await settle(t, 600);
        });
      }
    }
    // Un invité n'a pas les mêmes boutons que la personne qui crée la partie.
    final Json podium = fixtures(crowd)['podium']!;
    final guest = (podium['players'] as List).map((p) => (p as Json)['id'] as String).firstWhere((id) => id != podium['creatorId']);
    check('podium à $crowd, vu par un invité', () => GameScreen(room: FakeRoom(fresh(podium, me: guest))), then: (t) async {
      final context = t.element(find.byType(GameScreen));
      showShareCard(context, fresh(podium));
      await settle(t, 1200);
    });
    check('salon à $crowd, vu par un invité', () => GameScreen(room: FakeRoom(fresh(fixtures(crowd)['lobby']!, me: guest))));
  }

  // Le pire des cas : noms et textes aux longueurs maximales.
  check('textes au maximum', () {
    final Json j = Map.of(fixtures(8)['reveal-punchline-text']!);
    final long = 'Parce que mon beau-frère a encore réparé la chaudière tout seul avec du scotch, un tutoriel en polonais et une confiance absolument terrifiante';
    j['players'] = [for (final p in j['players'] as List) {...p as Json, 'name': 'WWWWWWWWWWWWWW', 'score': 88888}];
    final r = Map.of(j['round'] as Json), item = Map.of(((r['reveal'] as Json)['items'] as List).last as Json);
    r['prompt'] = 'La pire excuse à donner au commissariat quand on te retrouve à 4 h du matin déguisé en homard sur le toit d’une piscine municipale';
    r['reveal'] = {...r['reveal'] as Json, 'items': [{...item, 'text': long, 'comment': 'Cent quarante signes pour ça. J’ai vu des modes d’emploi de micro-ondes avec plus de tension dramatique, et une bien meilleure chute.'}]};
    j['round'] = r;
    return GameScreen(room: FakeRoom(fresh(j)));
  });
}
