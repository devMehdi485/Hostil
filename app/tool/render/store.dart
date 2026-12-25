// Captures de la fiche Play Store : `flutter test tool/render/store.dart`, images dans ../store/images.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostil/core/models.dart';
import 'package:hostil/design/tokens.dart';
import 'package:hostil/game/game_screen.dart';
import 'package:hostil/screens/create.dart';
import 'package:hostil/screens/home.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/support.dart';
import 'brand.dart' show draw, save;

final show8 = fixtures(8);
const phone = Phone('fiche', Size(412, 860), padding: EdgeInsets.only(top: 30, bottom: 14));

/// Reprend un écran enregistré, avec un texte choisi pour la vitrine.
Json edit(String key, {Json? item, Map<String, String>? options, int? who}) {
  final Json j = Map.of(show8[key]!);
  final Json r = Map.of(j['round'] as Json);
  if (item != null) {
    final Json reveal = Map.of(r['reveal'] as Json);
    final id = ((j['players'] as List)[who ?? 0] as Json)['id'];
    reveal['items'] = [
      {...(reveal['items'] as List).last as Json, 'playerId': id, ...item},
    ];
    r['reveal'] = reveal;
  }
  if (options != null) {
    r['options'] = [
      for (final o in r['options'] as List) {...o as Json, 'text': options[o['id']] ?? o['text']},
    ];
  }
  j['round'] = r;
  return j;
}

List<int> ring(double cx, double cy, double rx, double ry) => [
  for (var i = 0; i <= 36; i++) ...[(cx + rx * math.cos(i * math.pi / 18)).round(), (cy + ry * math.sin(i * math.pi / 18) + 4 * math.sin(i * 1.7)).round()],
];

/// Un grille-pain qui a peur du noir, dessiné avec le doigt.
final toaster = [
  {'c': 2, 'w': 2, 'p': [330, 330, 326, 220, 350, 150, 430, 132, 478, 160, 486, 240, 482, 330]},
  {'c': 2, 'w': 2, 'p': [540, 330, 536, 230, 556, 160, 630, 140, 684, 170, 694, 250, 690, 330]},
  {'c': 1, 'w': 2, 'p': [196, 356, 500, 338, 812, 350, 846, 400, 838, 600, 822, 772, 500, 792, 206, 780, 172, 730, 164, 560, 168, 400, 196, 356]},
  {'c': 0, 'w': 1, 'p': ring(390, 508, 62, 74)},
  {'c': 0, 'w': 1, 'p': ring(612, 502, 64, 76)},
  {'c': 0, 'w': 2, 'p': ring(404, 532, 12, 14)},
  {'c': 0, 'w': 2, 'p': ring(600, 530, 12, 14)},
  {'c': 0, 'w': 1, 'p': [420, 690, 452, 660, 480, 694, 512, 660, 544, 694, 574, 662, 602, 690]},
  {'c': 0, 'w': 1, 'p': [310, 420, 350, 392, 420, 396]},
  {'c': 0, 'w': 1, 'p': [580, 392, 650, 386, 694, 412]},
  {'c': 4, 'w': 1, 'p': [262, 470, 240, 512, 256, 540, 280, 518, 262, 470]},
  {'c': 0, 'w': 1, 'p': [838, 560, 900, 556, 926, 620, 916, 742, 940, 850, 900, 920]},
  {'c': 0, 'w': 1, 'p': [286, 784, 282, 846]},
  {'c': 0, 'w': 1, 'p': [716, 784, 722, 846]},
];

class Poster extends StatelessWidget {
  const Poster(this.title, this.shot, this.color, {super.key});
  final String title;
  final ui.Image shot;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ray = Color.lerp(color, Colors.white, 0.16)!;
    return CustomPaint(
      painter: _Rays(color, ray),
      child: Column(children: [
        SizedBox(
          height: 372,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(60, 40, 60, 0),
            child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: Text(title, textAlign: TextAlign.center, style: HType.show(78, color: Mire.on(color), height: 1.14)))),
          ),
        ),
        Expanded(
          child: OverflowBox(
            alignment: Alignment.topCenter,
            maxHeight: double.infinity,
            child: Container(
              width: 812,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Mire.ink, borderRadius: BorderRadius.circular(88), boxShadow: [BoxShadow(color: Mire.ink.withValues(alpha: 0.28), offset: const Offset(0, 22))]),
              child: ClipRRect(borderRadius: BorderRadius.circular(70), child: RawImage(image: shot, width: 772, fit: BoxFit.fitWidth, filterQuality: FilterQuality.high)),
            ),
          ),
        ),
      ]),
    );
  }
}

class _Rays extends CustomPainter {
  _Rays(this.a, this.b);
  final Color a, b;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = a);
    final o = Offset(size.width / 2, size.height * 0.62);
    for (var i = 0; i < 16; i += 2) {
      final t = i * math.pi / 8 + 0.2;
      canvas.drawPath(Path()..moveTo(o.dx, o.dy)..lineTo(o.dx + 2400 * math.cos(t), o.dy + 2400 * math.sin(t))..lineTo(o.dx + 2400 * math.cos(t + math.pi / 8), o.dy + 2400 * math.sin(t + math.pi / 8))..close(), Paint()..color = b);
    }
  }

  @override
  bool shouldRepaint(_Rays old) => false;
}

void main() {
  Widget game(Json j) => GameScreen(room: FakeRoom(fresh(j)));
  final shots = <(String, Color, Widget Function(), int)>[
    ('L’animateur est une IA.\nEt elle vous juge.', Mire.yellow, () => const HomeScreen(), 6200),
    ('Un code, 4 lettres,\ntout le monde joue', Mire.cyan, () => game({...show8['lobby']!, 'say': {'id': 999, 'text': 'Huit joueurs, zéro talent. On tient une émission.', 'mood': 'moqueur'}, 'aiLive': true}), 5200),
    ('Vos vannes,\nnotées sans pitié', Mire.pink, () => game(edit('reveal-punchline-text', item: {'text': 'Trop de statues, pas assez de frites', 'points': 900, 'comment': 'Zoé, c’est lamentable. J’ai ri deux fois. Neuf cents points, et je m’en veux.'}, who: 2)), 6400),
    ('Vos chefs-d’œuvre,\nmassacrés en direct', Mire.green, () => game(edit('reveal-draw-drawing', item: {'strokes': toaster, 'points': 850, 'saw': 'Mon banquier, un lundi', 'comment': 'Bastien, ce grille-pain a vécu des choses. Toi aussi, visiblement.'}, who: 3)), 7600),
    ('Balancez vos potes', Mire.cyan, () => game(show8['play-who']!), 5200),
    ('Mentez bien,\nmentez fort', Mire.blue, () => game(edit('vote-bluff', options: {'o0': 'Curé remplaçant', 'o1': 'Manchot', 'o2': 'Champion de luge', 'o3': 'Pâtissier', 'o4': 'Cheval'})), 5200),
    ('Un seul vainqueur.\nSept mauvais perdants.', Mire.red, () => game(show8['podium']!), 5600),
    ('Quatre animateurs,\nsept ambiances', Mire.yellow, () => const CreateScreen(), 3200),
  ];
  for (final (i, (title, color, home, ms)) in shots.indexed) {
    testWidgets(title.replaceAll('\n', ' '), (t) async {
      await loadFonts();
      final session = await testSession(prefs: {'name': 'Léa'});
      await session.ensureAccount();
      final key = GlobalKey();
      await show(t, session, home(), phone, capture: key);
      await settle(t, ms);
      final image = (await t.runAsync(() => (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2.2)))!;
      await clear(t);
      t.view.padding = t.view.viewPadding = FakeViewPadding.zero;
      await save(t, await draw(t, const Size(1080, 1920), Poster(title, image, color)), '../store/images/capture-${i + 1}.png');
      await clear(t);
    });
  }
}
