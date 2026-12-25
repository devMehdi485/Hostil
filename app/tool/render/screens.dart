// Capture tous les écrans : `flutter test tool/render/screens.dart`, images dans build/render/.
// Filtre par nom : `--dart-define=ONLY=play-` ; téléphone : `--dart-define=PHONE=mini` ; sombre : `--dart-define=DARK=true`.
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
import 'package:material_ui/material_ui.dart';

import '../../test/support.dart';

const only = String.fromEnvironment('ONLY');
const phoneName = String.fromEnvironment('PHONE', defaultValue: 'grand');
const dark = bool.fromEnvironment('DARK');
const players = int.fromEnvironment('PLAYERS', defaultValue: 8);

void main() {
  final phone = phones.firstWhere((p) => p.name == phoneName);
  final suffix = '${phoneName == 'grand' ? '' : '_$phoneName'}${dark ? '_dark' : ''}';

  void shot(String name, Widget Function() home, {Map<String, Object> prefs = const {}, Future<void> Function(WidgetTester)? then}) {
    if (only.isNotEmpty && !name.contains(only)) return;
    testWidgets(name, (t) async {
      await loadFonts();
      final key = GlobalKey();
      final session = await testSession(prefs: prefs);
      await session.ensureAccount();
      await show(t, session, home(), phone, brightness: dark ? Brightness.dark : Brightness.light, capture: key);
      await settle(t);
      if (then != null) {
        await then(t);
        await settle(t, 1600);
      }
      await snap(t, key, 'screens$suffix/$name');
      await clear(t);
    });
  }

  shot('menu-accueil', () => const HomeScreen(), prefs: {'room': 'RFKT'});
  shot('menu-creer', () => const CreateScreen());
  shot('menu-rejoindre', () => const JoinScreen());
  shot('menu-boutique', () => const ShopScreen());
  shot('menu-reglages', () => const SettingsScreen());
  shot('menu-manches', () => const RulesScreen());
  for (var i = 0; i < 4; i++) {
    shot('arrivee-$i', () => const OnboardingScreen(), then: (t) async {
      for (var k = 0; k < i; k++) {
        await t.tap(find.text('Suivant'));
        await settle(t, 1000);
      }
      await settle(t, 1600);
    });
  }
  shot('etat-connexion', () => GameScreen(room: FakeRoom(null, link: Link.connecting)));
  shot('etat-coupure', () => GameScreen(room: FakeRoom(fresh(fixtures(4)['play-punchline'] ?? fixtures(8)['play-punchline']!), link: Link.lost)));
  shot('etat-pause', () => GameScreen(room: FakeRoom(fresh(fixtures(4)['scores']!, paused: true))));
  shot('etat-fin', () => GameScreen(room: FakeRoom(null, link: Link.closed, ending: (code: 'not_found', message: 'Aucune partie avec ce code. Vérifie les quatre lettres.'))));
  for (final crowd in [4, 8]) {
    shot('carte-$crowd', () => Material(child: FittedBox(child: ShareCard(fresh(fixtures(crowd)['podium']!)))));
  }
  for (final (name, id) in [('fiche-animateur', 'host_baronne'), ('fiche-pack', 'pack_foot'), ('fiche-offre', null)]) {
    shot(name, () => const HomeScreen(), then: (t) async {
      final context = t.element(find.byType(HomeScreen));
      id == null ? showPaywall(context) : showProduct(context, id);
    });
  }
  for (final MapEntry(:key, :value) in fixtures(players).entries) {
    if (key == 'lobby' && players == 8) {
      final Json few = {...value, 'players': (value['players'] as List).take(2).toList()};
      shot('$key-deux', () => GameScreen(room: FakeRoom(fresh(few))));
    }
    shot(key, () => GameScreen(room: FakeRoom(fresh(value))));
  }
}
