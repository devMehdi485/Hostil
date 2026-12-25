import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostil/app.dart';
import 'package:hostil/core/api.dart';
import 'package:hostil/core/fx.dart';
import 'package:hostil/core/models.dart';
import 'package:hostil/core/room_client.dart';
import 'package:hostil/core/session.dart';
import 'package:hostil/design/avatar.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> loadFonts() async {
  for (final (family, file) in [('Rammetto', 'RammettoOne-Regular'), ('Bricolage', 'BricolageGrotesque')]) {
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(File('assets/fonts/$file.ttf').readAsBytesSync())))).load();
  }
}

/// Écrans réels d'une émission complète, enregistrés par `npm run bots -- --show 8 --record`.
Map<String, Json> fixtures(int players) => (jsonDecode(File('test/fixtures/show_$players.json').readAsStringSync()) as Json).cast<String, Json>();

/// Ramène un instantané enregistré au présent, au tiers de son étape.
Snapshot fresh(Json raw, {String? me, bool paused = false}) {
  final j = jsonDecode(typo(jsonEncode(raw))) as Json;
  final now = DateTime.now().millisecondsSinceEpoch;
  if (j['deadline'] != null) {
    j['startedAt'] = now - 14000;
    j['deadline'] = now + 28000;
  }
  if (me != null) j['me'] = me;
  if (paused) j['paused'] = {'until': now + 95000};
  return Snapshot(j);
}

class FakeRoom extends RoomClient {
  FakeRoom(Snapshot? s, {Link link = Link.online, Notice? ending}) : super(uri: Uri.parse('ws://test'), token: 't', code: s?.code ?? 'RFKT', name: 'Léa', avatar: const Avatar()) {
    state = s;
    this.link = link;
    this.ending = ending;
  }
  final sent = <String>[];

  void push(Snapshot s) {
    state = s;
    notifyListeners();
  }

  @override
  void submitChoice(String choice) => sent.add('choix $choice');
  @override
  void submitText(String text) => sent.add('texte $text');
  @override
  void submitDrawing(List<Stroke> s) => sent.add('dessin ${s.length}');
  @override
  void vote(String option) => sent.add('vote $option');
  @override
  void start() => sent.add('start');
  @override
  void skip() => sent.add('skip');
}

const accountJson = {
  'freeGame': true,
  'entitlements': {'packs': <String>[], 'hosts': <String>[], 'unlimited': false, 'passUntil': 0},
};

Future<Session> testSession({Map<String, Object> prefs = const {}, Json account = accountJson}) async {
  Fx.available = false;
  SharedPreferences.setMockInitialValues({'name': 'Léa', 'onboarded': true, 'token': 't', 'avatar': '{"shape":3,"color":3,"face":1,"extra":4}', ...prefs});
  final client = MockClient((r) async {
    final body = r.url.path == '/v1/players' ? {'playerId': 'p', 'token': 't', ...account} : r.url.path == '/v1/rooms' ? {'code': 'RFKT'} : account;
    return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
  });
  return Session(await SharedPreferences.getInstance(), api: Api(Uri.parse('http://test'), client: client));
}

/// Un format de téléphone.
class Phone {
  const Phone(this.name, this.size, {this.scale = 1, this.padding = const EdgeInsets.only(top: 30, bottom: 20), this.keyboard = 0});
  final String name;
  final Size size;
  final double scale, keyboard;
  final EdgeInsets padding;
}

const phones = [
  Phone('mini', Size(320, 568), padding: EdgeInsets.only(top: 24)),
  Phone('compact', Size(360, 640), scale: 1.3, padding: EdgeInsets.only(top: 24, bottom: 16)),
  Phone('grand', Size(412, 915)),
  Phone('tablette', Size(800, 1180)),
];

Future<void> show(WidgetTester t, Session session, Widget home, Phone phone, {Brightness brightness = Brightness.light, double ratio = 1, GlobalKey? capture}) async {
  t.view.physicalSize = phone.size * ratio;
  t.view.devicePixelRatio = ratio;
  FakeViewPadding pad(EdgeInsets e) => FakeViewPadding(top: e.top * ratio, bottom: e.bottom * ratio);
  t.view.padding = pad(phone.keyboard > 0 ? phone.padding.copyWith(bottom: 0) : phone.padding);
  t.view.viewPadding = pad(phone.padding);
  t.view.viewInsets = FakeViewPadding(bottom: phone.keyboard * ratio);
  t.platformDispatcher.textScaleFactorTestValue = phone.scale;
  t.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(() {
    t.view.reset();
    t.platformDispatcher.clearAllTestValues();
  });
  await t.pumpWidget(RepaintBoundary(key: capture, child: HostilApp(key: UniqueKey(), session: session, home: home)));
}

/// Laisse jouer les animations d'arrivée sans attendre les boucles infinies.
Future<void> settle(WidgetTester t, [int ms = 5200]) async {
  for (var i = 0; i < ms; i += 200) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

/// Démonte tout : aucun minuteur ne doit survivre à l'écran.
Future<void> clear(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 1));
}

Future<void> snap(WidgetTester t, GlobalKey key, String name, {double ratio = 1}) => t.runAsync(() async {
      final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: ratio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('build/render/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });
