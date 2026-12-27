// Vidéo de publicité, image par image : lancer `tool/pub.sh`, qui assemble plans et bande-son.
// Tout est une fonction du temps, compté en temps de musique : chaque effet tombe sur le rythme.
//   PLAN=dessin   ne rend qu'un plan        VUES=0.5,2,4   photos à ces temps au lieu du film
//   FIN=disponible   carton de fin pour le jour de la sortie
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostil/app.dart';
import 'package:hostil/core/models.dart';
import 'package:hostil/design/art.dart';
import 'package:hostil/design/avatar.dart';
import 'package:hostil/design/host_figure.dart';
import 'package:hostil/design/logo.dart';
import 'package:hostil/design/stage.dart';
import 'package:hostil/design/tokens.dart';
import 'package:hostil/design/widgets.dart';
import 'package:hostil/game/draw_pad.dart';
import 'package:hostil/game/game_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/support.dart';
import 'store.dart' show toaster;

const fps = 60, bpm = 128.0, beat = 60 / bpm;

/// Toile de 360 × 640, rendue en 1080 × 1920. Le texte utile reste entre 70 et 510 :
/// au-delà, TikTok, Reels et Shorts posent leurs boutons.
const canvas = Size(360, 640);

final released = Platform.environment['FIN'] == 'disponible';

// --- Mouvement ---------------------------------------------------------------------

double ease(double t, double at, [double d = 0.9, Curve c = Curves.easeOutCubic]) => c.transform(((t - at) / d).clamp(0.0, 1.0));
double mix(double a, double b, double k) => a + (b - a) * k;

/// Tombe sur l'image comme un tampon.
Widget slam(double t, double at, Widget child, {double from = 1.75, double turn = 0, double lean = 0, double d = 0.55}) {
  final k = ease(t, at, d);
  return Opacity(
    opacity: t < at ? 0 : math.min(1, 0.35 + k * 2),
    child: Transform.rotate(angle: lean + turn * (1 - k), child: Transform.scale(scale: mix(from, 1, k) - 0.05 * math.sin(k * math.pi), child: child)),
  );
}

/// Arrive de `from` et dépasse un peu avant de se poser.
Widget spring(double t, double at, Widget child, {Offset from = const Offset(0, 80), double scale = 0.6, double turn = 0, double d = 1.0, Curve curve = Curves.easeOutBack}) {
  final k = ease(t, at, d, curve);
  return Opacity(
    opacity: t < at ? 0 : 1,
    child: Transform.translate(offset: from * (1 - k), child: Transform.rotate(angle: turn * (1 - k), child: Transform.scale(scale: math.max(0, mix(scale, 1, k)), child: child))),
  );
}

Widget line(String s, double size, Color c) => Text(s, textAlign: TextAlign.center, softWrap: false, style: HType.show(size, color: c, height: 1.12));

/// Un mot sur une plaque penchée.
Widget plate(String s, double size, {Color color = Mire.yellow, double lean = -0.05}) => Transform.rotate(
  angle: lean,
  child: Block(color: color, depth: 6, padding: const EdgeInsets.fromLTRB(16, 6, 16, 8), child: line(s, size, Mire.on(color))),
);

Widget top(double y, List<Widget> children) => Positioned(left: 0, right: 0, top: y, child: Column(children: children));

/// Secousse amortie après chaque choc.
Offset shake(double t, List<double> hits) {
  var o = Offset.zero;
  for (final h in hits) {
    if (t < h || t > h + 1) continue;
    final x = t - h, a = 7 * math.exp(-x * 6);
    o += Offset(math.sin(x * 46) * a, math.cos(x * 39) * a);
  }
  return o;
}

// --- Personnages -------------------------------------------------------------------

Widget victor(double t, double size, {HostMood mood = HostMood.moqueur, bool talking = false, double? jolt}) {
  final s = t * beat;
  return CustomPaint(
    size: Size.square(size),
    painter: _Neck(),
    child: CustomPaint(size: Size.square(size), painter: HostPainter('victor', mood,
        idle: AlwaysStoppedAnimation(((s + 0.4) / 5.2) % 1), talk: AlwaysStoppedAnimation(talking ? (s / 0.9) % 1 : 0),
        jolt: AlwaysStoppedAnimation(jolt == null || t < jolt ? 1 : ((t - jolt) * beat / 0.46).clamp(0, 1)), talking: talking)),
  );
}

/// En très gros plan, la tête qui sursaute laisserait voir le décor entre menton et col.
class _Neck extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 200);
    canvas.drawRect(const Rect.fromLTRB(76, 130, 124, 166), Paint()..color = Mire.edge(Mire.red));
  }

  @override
  bool shouldRepaint(_Neck old) => false;
}

final cast = [for (final p in fixtures(8)['podium']!['players'] as List) (name: (p as Json)['name'] as String, avatar: Avatar.fromJson(p['avatar'] as Json))];
const lea = 0, karim = 1, zoe = 2, bastien = 3, ines = 4, marc = 5, ousmane = 6, jo = 7;

Widget player(int i, double t, double size, [AvatarMood mood = AvatarMood.idle]) =>
    CustomPaint(size: Size.square(size), painter: AvatarPainter(cast[i].avatar, mood, AlwaysStoppedAnimation((t * beat / 3.4 + i * 0.137) % 1)));

// --- Décors ------------------------------------------------------------------------

class Rays extends CustomPainter {
  Rays(this.color, this.t, {this.origin = const Offset(180, 400), this.strength = 0.16});
  final Color color;
  final double t, strength;
  final Offset origin;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = color);
    final p = Paint()..color = Color.lerp(color, Colors.white, strength)!;
    for (var i = 0; i < 16; i += 2) {
      final a = i * math.pi / 8 + 0.2 + t * 0.045;
      canvas.drawPath(Path()..moveTo(origin.dx, origin.dy)..lineTo(origin.dx + 900 * math.cos(a), origin.dy + 900 * math.sin(a))..lineTo(origin.dx + 900 * math.cos(a + math.pi / 8), origin.dy + 900 * math.sin(a + math.pi / 8))..close(), p);
    }
  }

  @override
  bool shouldRepaint(Rays old) => old.t != t || old.color != color;
}

/// Fond noir, un seul projecteur : la place des vannes.
class Spotlight extends CustomPainter {
  Spotlight(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Mire.ink);
    final sway = math.sin(t * 0.7) * 10;
    canvas.drawPath(Path()..moveTo(150 + sway * 2, -40)..lineTo(210 + sway * 2, -40)..lineTo(350 + sway, 640)..lineTo(10 + sway, 640)..close(), Paint()..color = const Color(0xFF2B2150));
    canvas.drawOval(Rect.fromCenter(center: Offset(180 + sway, 640), width: 420, height: 150), Paint()..color = const Color(0xFF43357C));
  }

  @override
  bool shouldRepaint(Spotlight old) => old.t != t;
}

/// Les barres de la mire tombent du haut, comme sur l'accueil.
class Drapes extends CustomPainter {
  Drapes(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = HColors.day.stage);
    final w = size.width / 6;
    const ends = [0.37, 0.26, 0.33, 0.22, 0.36, 0.28];
    for (var i = 0; i < 6; i++) {
      final k = ease(t, 0.15 + i * 0.09, 1.3, Curves.easeOutBack);
      final r = RRect.fromRectAndCorners(Rect.fromLTRB(i * w, -80, (i + 1) * w, size.height * ends[i] * k + math.sin(t * 1.5 + i) * 3), bottomLeft: const Radius.circular(18), bottomRight: const Radius.circular(18));
      canvas.drawRRect(r.shift(const Offset(0, 6)), Paint()..color = Mire.edge(Mire.bars[i]));
      canvas.drawRRect(r, Paint()..color = Mire.bars[i]);
    }
  }

  @override
  bool shouldRepaint(Drapes old) => old.t != t;
}

/// Transition du jeu : les six barres montent, couvrent tout, puis filent. `v` = 0,5 au moment de la coupe.
class Wipe extends CustomPainter {
  Wipe(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    if (v <= 0 || v >= 1) return;
    final w = size.width / 6;
    for (var i = 0; i < 6; i++) {
      final rise = Curves.easeInOutCubic.transform(((v - i * 0.03) / 0.32).clamp(0, 1)), leave = Curves.easeInOutCubic.transform(((v - 0.53 - i * 0.03) / 0.32).clamp(0, 1));
      final r = Rect.fromLTRB(i * w - 0.5, size.height * (1 - rise), (i + 1) * w + 0.5, size.height * (1 - leave));
      if (r.height > 0) canvas.drawRect(r, Paint()..color = Mire.bars[i]);
    }
  }

  @override
  bool shouldRepaint(Wipe old) => old.v != v;
}

Widget pattern(Color c, Mode m) => ColoredBox(color: c, child: StagePattern(color: Color.lerp(c, Colors.white, Mire.on(c) == Mire.ink ? 0.2 : 0.1)!, mode: m));

/// Gros plan sur Victor, qui lâche sa phrase.
List<Widget> closeUp(double t, List<(double, List<(double, Widget)>)> lines, {HostMood mood = HostMood.moqueur, List<(double, double)> speech = const []}) => [
  Positioned.fill(child: CustomPaint(painter: Spotlight(t))),
  Positioned(
    left: -40, top: 206,
    child: Transform.scale(
      scale: 1 + t * 0.018, alignment: const Alignment(0, 0.4),
      child: Transform.translate(offset: Offset(0, 120 * (1 - ease(t, -0.1, 0.8, Curves.easeOutBack))), child: victor(t, 440, mood: mood, jolt: lines.last.$2.first.$1, talking: speech.any((s) => t >= s.$1 && t < s.$2))),
    ),
  ),
  for (final (i, (y, words)) in lines.indexed)
    if (i == lines.length - 1 || t < lines[i + 1].$2.first.$1) top(y, [for (final (at, w) in words) slam(t, at, w)]),
];

// --- Plans -------------------------------------------------------------------------

typedef Scene = List<Widget> Function(double t);

class Plan {
  const Plan(this.name, this.start, this.length, this.scene, {this.hits = const [], this.cues = const [], this.wipeIn = false, this.wipeOut = false});
  final String name;
  final double start, length;
  final Scene scene;

  /// Chocs qui secouent l'image.
  final List<double> hits;

  /// Bruitages : (temps, son, volume).
  final List<(double, String, double)> cues;
  final bool wipeIn, wipeOut;
}

List<Widget> hook(double t) => t < 4
    ? [
        Positioned.fill(child: CustomPaint(painter: Rays(Mire.blue, t, strength: 0.12))),
        Positioned(left: 8, top: 300, child: Transform.scale(scale: 1 + t * 0.012, alignment: Alignment.bottomCenter, child: victor(t, 344, mood: t < 3 ? HostMood.neutre : HostMood.choque, jolt: 3))),
        top(80, [
          slam(t, -0.4, line('Tes amis', 50, Mire.chalk)),
          slam(t, 1, line('te trouvent', 41, Mire.chalk)),
          const SizedBox(height: 8),
          slam(t, 2, plate('drôle ?', 60), turn: 0.3),
        ]),
      ]
    : closeUp(t - 4, [(74, [(1, line('On va', 50, Mire.chalk)), (1.5, line('vérifier.', 56, Mire.yellow))])], speech: [(1, 2.6)]);

List<Widget> title(double t) => [
  Positioned.fill(child: CustomPaint(painter: Drapes(t))),
  top(258, [
    CustomPaint(size: LogoPainter.sizeFor(58), painter: LogoPainter(color: Mire.ink, edge: const Color(0xFFB7A6E6), entrance: AlwaysStoppedAnimation(((t - 0.35) * beat / 0.8).clamp(0, 1)), life: AlwaysStoppedAnimation((t * beat / 5.2) % 1))),
    const SizedBox(height: 26),
    spring(t, 1.5, line('Le jeu de soirée', 29, Mire.ink), from: const Offset(0, 30), scale: 0.8),
    spring(t, 2, line('animé par une IA', 29, Mire.ink), from: const Offset(0, 30), scale: 0.8),
    const SizedBox(height: 14),
    slam(t, 3.5, plate('désagréable', 30, color: Mire.red, lean: -0.07), turn: 0.4, from: 2.4),
  ]),
  for (final (n, i) in [lea, zoe, ousmane, ines, karim].indexed)
    Positioned(left: n * 68 - 5, top: 548 - (n.isEven ? 0 : 12), child: spring(t, 1 + n * 0.16, player(i, t, 98, t > 3.5 ? AvatarMood.happy : AvatarMood.idle), from: const Offset(0, 140), scale: 1)),
];

Widget? _lobby;

List<Widget> code(double t) => [
  Positioned.fill(child: CustomPaint(painter: Rays(Mire.yellow, t))),
  Positioned(
    left: 58, top: 246,
    child: Transform.translate(
      offset: Offset(0, 420 * (1 - ease(t, -0.2, 1.3, Curves.easeOutBack))),
      child: Transform.rotate(
        angle: -0.05 + math.sin(t * 0.8) * 0.008,
        child: Container(
          width: 244,
          padding: const EdgeInsets.all(7),
          decoration: BoxDecoration(color: Mire.ink, borderRadius: BorderRadius.circular(34), boxShadow: [BoxShadow(color: Mire.ink.withValues(alpha: 0.25), offset: const Offset(0, 9))]),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(27),
            child: AspectRatio(aspectRatio: 412 / 860, child: FittedBox(child: SizedBox(width: 412, height: 860, child: _lobby ?? const SizedBox()))),
          ),
        ),
      ),
    ),
  ),
  top(76, [
    slam(t, 0.1, line('Quatre lettres,', 34, Mire.ink)),
    slam(t, 1, line('et ils sont', 40, Mire.ink)),
    const SizedBox(height: 4),
    slam(t, 2, plate('coincés.', 48, color: Mire.pink, lean: -0.04), turn: 0.3),
  ]),
  Positioned(left: 168, top: 424, child: spring(t, 2.7, victor(t, 224, talking: t > 3 && t < 5), from: const Offset(200, 90), scale: 1)),
  Positioned(
    left: 14, top: 426,
    child: spring(t, 3, SizedBox(width: 178, child: Bubble(tail: const Offset(1, 0.6), color: Mire.chalk, child: Text('Huit joueurs, zéro talent.', textAlign: TextAlign.center, style: HType.show(20.5, color: Mire.ink, height: 1.16)))), from: const Offset(60, 40), scale: 0.3),
  ),
];

Widget badge(Mode m, String name) => Block(
  color: Mire.ink, edge: const Color(0xFF4A3F77), padding: const EdgeInsets.fromLTRB(10, 5, 16, 5),
  child: Row(mainAxisSize: MainAxisSize.min, children: [Art.mode(m, size: 34), const SizedBox(width: 8), line(name, 18, Mire.chalk)]),
);

Widget stamp(double t, double at, int points) => slam(
  t, at,
  Block(
    color: Mire.ink, edge: const Color(0xFF4A3F77), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
    child: SizedBox(width: 112, child: line('+${(points * ease(t, at, 1)).round()}', 36, Mire.yellow)),
  ),
  from: 2.6, turn: 0.5, lean: 0.07,
);

List<Widget> punchline(double t) => t < 6
    ? [
        Positioned.fill(child: pattern(Mire.pink, Mode.punchline)),
        if (t >= 4.5) const Positioned.fill(child: Confetti(burst: 1, count: 170, origin: Alignment(0.3, 0.3), child: SizedBox.expand())),
        top(76, [
          spring(t, 0.3, badge(Mode.punchline, 'Punchline'), from: const Offset(0, -60)),
          const SizedBox(height: 12),
          SizedBox(width: 318, child: spring(t, 0.6, Text('L’avis une étoile\nqu’un pigeon laisserait\nsur ta ville', textAlign: TextAlign.center, style: HType.text(25, weight: 800, color: Mire.ink, height: 1.16)), from: const Offset(0, 40), scale: 0.85)),
        ]),
        Positioned(
          left: 20, right: 20, top: 234,
          child: slam(t, 3, Bubble(tail: const Offset(0.22, 1), color: Mire.chalk, padding: const EdgeInsets.fromLTRB(12, 18, 12, 22), child: Text('Trop de statues,\npas assez\nde frites', textAlign: TextAlign.center, style: HType.show(30, color: Mire.ink, height: 1.16))), from: 0.2, turn: -0.2),
        ),
        Positioned(left: 18, top: 356, child: spring(t, 3.4, player(zoe, t, 136, t > 4.5 ? AvatarMood.happy : AvatarMood.idle), from: const Offset(-150, 0), scale: 1)),
        Positioned(left: 60, top: 494, child: spring(t, 3.6, line('Zoé', 24, Mire.ink), from: const Offset(-150, 0), scale: 1)),
        Positioned(left: 170, top: 396, child: stamp(t, 4.5, 900)),
      ]
    : closeUp(t - 6, [(104, [(0.15, line('J’ai ri.', 62, Mire.chalk))]), (92, [(1.25, line('Ça ne se', 44, Mire.yellow)), (1.6, line('reproduira pas.', 32, Mire.yellow))])], speech: [(0.2, 0.9), (1.25, 3)]);

/// Où se trouve le doigt quand `k` du dessin est tracé.
Offset fingertip(List<Stroke> strokes, double k) {
  var n = (strokes.fold(0, (n, s) => n + s.points.length ~/ 2) * k).ceil();
  for (final s in strokes) {
    final count = s.points.length ~/ 2;
    if (n <= count) return Offset(s.points[math.max(0, n * 2 - 2)].toDouble(), s.points[math.max(1, n * 2 - 1)].toDouble());
    n -= count;
  }
  return Offset(strokes.last.points[strokes.last.points.length - 2].toDouble(), strokes.last.points.last.toDouble());
}

final _toaster = [for (final s in toaster) Stroke(s['c'] as int, s['w'] as int, s['p'] as List<int>)];

List<Widget> drawing(double t) {
  if (t >= 4.5) return closeUp(t - 4.5, [(92, [(0.1, line('J’y vois', 44, Mire.chalk)), (0.5, line('mon banquier.', 33.5, Mire.chalk))]), (106, [(2, line('Un lundi.', 53, Mire.yellow))])], speech: [(0.1, 1.5), (2, 2.9)]);
  final k = ((t - 0.6) / 2.8).clamp(0.0, 1.0);
  const side = 292.0;
  final tip = fingertip(_toaster, k) * (side / 1000);
  return [
    Positioned.fill(child: pattern(Mire.green, Mode.draw)),
    top(74, [
      slam(t, 0.1, line('Un grille-pain', 34, Mire.ink)),
      slam(t, 0.6, line('qui a peur du noir', 28, Mire.ink)),
    ]),
    Positioned(
      left: 34, top: 162,
      child: Transform.rotate(
        angle: -0.025 + 0.015 * math.sin(t),
        child: spring(
          t, 0,
          SizedBox.square(
            dimension: side,
            child: Stack(clipBehavior: Clip.none, children: [
              Easel(child: CustomPaint(size: Size.infinite, painter: StrokesPainter(_toaster, progress: k), child: const SizedBox.expand())),
              if (k > 0 && k < 1)
                Positioned(left: tip.dx - 17, top: tip.dy - 17, child: Container(width: 34, height: 34, decoration: BoxDecoration(shape: BoxShape.circle, color: Mire.pink.withValues(alpha: 0.45), border: Border.all(color: Mire.pink, width: 4)))),
            ]),
          ),
          turn: -0.2,
        ),
      ),
    ),
    Positioned(left: 20, top: 440, child: spring(t, 0.8, player(bastien, t, 112, t > 3.5 ? AvatarMood.happy : AvatarMood.idle), from: const Offset(-140, 0), scale: 1)),
    Positioned(left: 168, top: 436, child: stamp(t, 3.5, 850)),
  ];
}

/// Une grille de prison qui tombe.
class Jail extends CustomPainter {
  Jail(this.k);
  final double k;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(0, -(size.height + 260) * (1 - k));
    final bar = Paint()..color = Mire.ink, shine = Paint()..color = const Color(0xFF6A5AA8);
    for (var i = 0; i < 6; i++) {
      final x = i * size.width / 5;
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 7, 0, 14, size.height), const Radius.circular(7)), bar);
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 3.5, 12, 3, size.height - 24), const Radius.circular(2)), shine);
    }
    for (final y in [6.0, size.height - 22]) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-18, y, size.width + 36, 16), const Radius.circular(8)), bar);
    }
  }

  @override
  bool shouldRepaint(Jail old) => old.k != k;
}

const _hops = [ines, jo, karim, ousmane, lea, marc, zoe, bastien];

List<Widget> who(double t) {
  final locked = t >= 4, hop = _hops[((t - 2) * 4).floor().clamp(0, 7)];
  final out = ease(t, 4, 0.6, Curves.easeInCubic), grow = ease(t, 4, 0.9, Curves.easeOutBack);
  Offset cell(int i) => Offset(16 + (i % 4) * 83.0, 236 + (i ~/ 4) * 116.0);
  return [
    Positioned.fill(child: pattern(Mire.cyan, Mode.who)),
    top(76, [
      slam(t, 0.1, line('Qui de nous', 38, Mire.ink)),
      slam(t, 0.7, line('finirait en prison', 28, Mire.ink)),
      slam(t, 1.1, line('pour un fromage ?', 28, Mire.ink)),
    ]),
    for (var i = 0; i < 8; i++)
      if (i != bastien && out < 1)
        Positioned(
          left: cell(i).dx, top: cell(i).dy,
          child: spring(t, 0.9 + i * 0.1, Transform.scale(
            scale: 1 - out,
            child: Column(children: [
              Container(width: 79, height: 82, alignment: Alignment.center, decoration: BoxDecoration(color: t >= 2 && !locked && hop == i ? Mire.ink : Mire.chalk, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Mire.ink.withValues(alpha: 0.35), offset: const Offset(0, 5))]), child: player(i, t, 70)),
              const SizedBox(height: 8),
              SizedBox(width: 79, child: FittedBox(fit: BoxFit.scaleDown, child: Text(cast[i].name, style: HType.text(13.5, weight: 800, color: Mire.ink)))),
            ]),
          )),
        ),
    // Le coupable grandit au centre, puis la grille tombe.
    Positioned(
      left: mix(cell(bastien).dx, 80, grow), top: mix(cell(bastien).dy, 226, grow),
      child: spring(t, 0.9 + bastien * 0.1, SizedBox.square(
        dimension: mix(79, 200, grow),
        child: DecoratedBox(
          decoration: BoxDecoration(color: locked ? Mire.yellow : t >= 2 && hop == bastien ? Mire.ink : Mire.chalk, borderRadius: BorderRadius.circular(mix(20, 36, grow)), boxShadow: [BoxShadow(color: Mire.ink.withValues(alpha: 0.35), offset: const Offset(0, 6))]),
          child: Center(child: player(bastien, t, mix(70, 178, grow), t > 5 ? AvatarMood.sad : AvatarMood.idle)),
        ),
      )),
    ),
    if (out < 1) Positioned(left: cell(bastien).dx, top: cell(bastien).dy + 90, width: 79, child: Opacity(opacity: 1 - out, child: spring(t, 1.2, Text(cast[bastien].name, textAlign: TextAlign.center, style: HType.text(13.5, weight: 800, color: Mire.ink))))),
    if (t > 4.4) Positioned(left: 66, top: 204, child: CustomPaint(size: const Size(228, 244), painter: Jail(ease(t, 4.4, 0.6, Curves.easeInCubic)))),
    top(462, [slam(t, 6, plate('Évidemment.', 32, color: Mire.pink, lean: -0.04), turn: 0.3)]),
  ];
}

List<Widget> montage(double t) {
  const cuts = [(Mode.quiz, Mire.yellow, 'Quiz'), (Mode.bluff, Mire.blue, 'Bluff'), (Mode.debate, Mire.red, 'Débat')];
  if (t < 3) {
    final (mode, color, name) = cuts[t.floor()];
    final x = t - t.floor();
    return [
      Positioned.fill(key: ValueKey(mode), child: pattern(color, mode)),
      top(150, [
        Transform.rotate(angle: (t.floor().isEven ? -0.06 : 0.06) + 0.3 * (1 - ease(x, 0, 0.5)), child: Transform.scale(scale: mix(0.5, 1, ease(x, -0.1, 0.5, Curves.easeOutBack)) + x * 0.05, child: Art.mode(mode, size: 220))),
        const SizedBox(height: 10),
        Transform.scale(scale: mix(1.5, 1, ease(x, -0.05, 0.4)), child: line(name, 66, Mire.on(color))),
      ]),
    ];
  }
  final x = t - 3;
  return [
    Positioned.fill(child: CustomPaint(painter: Rays(Mire.ink, t, strength: 0.07, origin: const Offset(180, 290)))),
    top(196, [
      slam(x, 0, line('Jamais', 60, Mire.chalk)),
      slam(x, 0.5, line('deux soirées', 40, Mire.chalk)),
      const SizedBox(height: 10),
      slam(x, 1, plate('pareilles.', 46, color: Mire.cyan), turn: 0.3),
    ]),
  ];
}

List<Widget> podium(double t) => [
  Positioned.fill(child: CustomPaint(painter: Rays(const Color(0xFF231A42), t, strength: 0.09, origin: const Offset(180, 330)))),
  if (t >= 1) const Positioned.fill(child: Confetti(burst: 1, count: 200, origin: Alignment(0, 0), child: SizedBox.expand())),
  for (final (who, x, h, at, color, rank) in [(jo, 238.0, 170.0, -0.1, Mire.pink, 3), (ines, 14.0, 216.0, 0.2, Mire.cyan, 2), (karim, 126.0, 290.0, 0.5, Mire.yellow, 1)]) ...[
    Positioned(
      left: x, bottom: 0, width: 108, height: h * ease(t, at, 0.8, Curves.easeOutBack) + 20,
      child: Block(color: color, radius: 18, depth: 0, padding: const EdgeInsets.only(top: 10), child: OverflowBox(alignment: Alignment.topCenter, maxHeight: double.infinity, child: line('$rank', rank == 1 ? 74 : 52, Mire.ink))),
    ),
    Positioned(left: x - (rank == 1 ? 10 : 0), bottom: h * ease(t, at, 0.8, Curves.easeOutBack) + 14, child: spring(t, at + 0.25, player(who, t, rank == 1 ? 128 : 108, rank == 1 ? AvatarMood.happy : AvatarMood.sad), from: const Offset(0, -140), scale: 0.7)),
  ],
  top(76, [
    slam(t, 1, line('Un gagnant.', 40, Mire.yellow)),
    slam(t, 2, line('Sept rancunes.', 34, Mire.chalk)),
  ]),
  for (final (n, i) in [lea, marc, ousmane, zoe, bastien].indexed) Positioned(left: n * 72.0 - 6, top: 566, child: spring(t, 1.9 + n * 0.07, player(i, t, 84, AvatarMood.sad), from: const Offset(0, 100), scale: 1)),
];

List<Widget> finale(double t) => [
  Positioned.fill(child: CustomPaint(painter: Rays(Mire.yellow, t, origin: const Offset(180, 500)))),
  top(78, [
    slam(t, 0.1, const Logo(height: 47, plate: true, entrance: true), from: 1.4),
    const SizedBox(height: 18),
    spring(t, 0.8, line('Une partie gratuite', 24, Mire.ink), from: const Offset(0, 30)),
    spring(t, 1, line('chaque jour', 24, Mire.ink), from: const Offset(0, 30)),
    const SizedBox(height: 14),
    slam(t, 1.6, Transform.scale(scale: 1 + 0.025 * math.exp(-((t % 1) * 4)), child: Block(color: Mire.red, depth: 7, padding: const EdgeInsets.fromLTRB(17, 14, 17, 15), child: line(released ? 'Sur Google Play' : 'Bientôt sur Google Play', released ? 26 : 19, Mire.ink)))),
    const SizedBox(height: 11),
    spring(t, 2, Text('De 3 à 8 joueurs, dès 16 ans', style: HType.text(16, weight: 750, color: Mire.ink)), from: const Offset(0, 20)),
  ]),
  Positioned(left: 128, top: 396, child: spring(t, 0.4, victor(t, 246, talking: t > 3 && t < 5.4, jolt: 3, mood: t < 5.6 ? HostMood.moqueur : HostMood.fier), from: const Offset(0, 260), scale: 1, curve: Curves.easeOutCubic)),
  Positioned(
    left: 14, top: 388,
    child: spring(t, 3, SizedBox(width: 164, child: Bubble(tail: const Offset(1, 0.72), color: Mire.chalk, padding: const EdgeInsets.fromLTRB(12, 12, 12, 14), child: Text('Venez. On m’a viré de partout ailleurs.', textAlign: TextAlign.center, style: HType.show(18.5, color: Mire.ink, height: 1.18)))), from: const Offset(70, 40), scale: 0.3),
  ),
];

const plans = [
  Plan('accroche', 0, 8, hook, hits: [2, 5.5], wipeOut: true, cues: [(1, 'vote', 0.7), (2, 'reveal', 0.75), (4, 'timeup', 0.35)]),
  Plan('titre', 8, 6, title, hits: [3.5], wipeIn: true, cues: [(0.35, 'pop', 0.7), (0.5, 'pop', 0.6), (0.7, 'pop', 0.7), (3.5, 'reveal', 0.9), (3.6, 'error', 0.4)]),
  Plan('code', 14, 6, code, hits: [2], wipeOut: true, cues: [(0, 'whoosh', 0.9), (0.7, 'pop', 0.6), (0.95, 'pop', 0.6), (1.2, 'pop', 0.6), (1.45, 'pop', 0.6), (2, 'reveal', 0.6), (3, 'submit', 0.6)]),
  Plan('punchline', 20, 10, punchline, hits: [3, 4.5], wipeIn: true, wipeOut: true, cues: [(0.3, 'pop', 0.6), (3, 'reveal', 0.8), (4.5, 'points', 1), (4.5, 'unlock', 0.6), (6, 'whoosh', 0.6)]),
  Plan('dessin', 30, 8, drawing, hits: [3.5], wipeIn: true, wipeOut: true, cues: [(0.2, 'pop', 0.6), (3.5, 'points', 1), (4.5, 'whoosh', 0.6)]),
  Plan('qui', 38, 8, who, hits: [5, 6], wipeIn: true, cues: [(4, 'vote', 0.9), (5, 'grille', 1), (6, 'sad', 0.7)]),
  Plan('manches', 46, 6, montage, hits: [3, 4], wipeOut: true, cues: [(0, 'whoosh', 0.6), (1, 'whoosh', 0.6), (2, 'whoosh', 0.6), (3, 'reveal', 0.7)]),
  Plan('podium', 52, 4, podium, hits: [1], wipeIn: true, wipeOut: true, cues: [(0.1, 'whoosh', 0.7), (0.5, 'pop', 0.7), (0.8, 'pop', 0.7), (1.05, 'pop', 0.8), (1, 'reveal', 0.8)]),
  Plan('fin', 56, 8, finale, hits: [1.6], wipeIn: true, cues: [(1.6, 'reveal', 0.5), (3, 'submit', 0.5)]),
];

class Film extends StatelessWidget {
  const Film(this.plan, this.time, {super.key});
  final Plan plan;
  final ValueNotifier<double> time;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: time,
    builder: (context, t, _) {
      final v = plan.wipeIn && t < 0.6 ? 0.5 + t / 1.2 : plan.wipeOut && t > plan.length - 0.6 ? 0.5 - (plan.length - t) / 1.2 : 0.0;
      // L'image respire à chaque temps.
      var zoom = 1.02 + 0.007 * math.exp(-((t % 1) * 5));
      // Un cran de zoom pendant les secousses, sinon le bord du décor se verrait.
      for (final h in plan.hits) {
        if (t >= h) zoom += 0.03 * math.exp(-(t - h) * 5);
      }
      return ClipRect(
        child: Stack(fit: StackFit.expand, children: [
          Transform.translate(offset: shake(t, plan.hits), child: Transform.scale(scale: zoom, child: Stack(fit: StackFit.expand, clipBehavior: Clip.none, children: plan.scene(t)))),
          CustomPaint(painter: Wipe(v)),
        ]),
      );
    },
  );
}

void main() {
  final only = Platform.environment['PLAN'];
  final views = Platform.environment['VUES']?.split(',').map(double.parse).toList();
  final out = Directory('build/pub')..createSync(recursive: true);

  File('${out.path}/reperes.json').writeAsStringSync(jsonEncode({
    'bpm': bpm,
    'cues': [for (final p in plans) for (final (at, name, v) in p.cues) [p.start + at, name, v]],
  }));

  for (final plan in plans) {
    if (only != null && only != plan.name) continue;
    testWidgets(plan.name, (t) async {
      await loadFonts();
      t.view.physicalSize = canvas * 3;
      t.view.devicePixelRatio = 3;
      addTearDown(t.view.reset);
      if (plan.name == 'code') {
        // Le vrai salon, dans un vrai téléphone.
        final session = await testSession();
        final room = FakeRoom(fresh({...fixtures(8)['lobby']!, 'say': null, 'aiLive': true}));
        _lobby = MediaQuery(data: const MediaQueryData(size: Size(412, 860), padding: EdgeInsets.only(top: 30, bottom: 14)), child: HostilApp(session: session, home: GameScreen(room: room)));
      }
      final key = GlobalKey(), time = ValueNotifier(0.0);
      await t.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(Brightness.light), home: Material(child: RepaintBoundary(key: key, child: Film(plan, time)))));
      Future<ByteData> grab(ui.ImageByteFormat format) async {
        final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 3);
        final data = (await image.toByteData(format: format))!;
        image.dispose();
        return data;
      }

      if (views != null) {
        for (final v in views) {
          while (time.value < v - 1e-6) {
            time.value = math.min(v, time.value + 0.1);
            await t.pump(const Duration(milliseconds: 47));
          }
          await t.runAsync(() async => File('${out.path}/vue-${plan.name}-$v.png').writeAsBytesSync((await grab(ui.ImageByteFormat.png)).buffer.asUint8List()));
        }
      } else {
        final first = (plan.start * beat * fps).round(), last = ((plan.start + plan.length) * beat * fps).round();
        final name = '${out.path}/${plan.name}${plan.name == 'fin' && released ? '-disponible' : ''}.mkv';
        final ff = (await t.runAsync(() => Process.start('ffmpeg', ['-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '1080x1920', '-r', '$fps', '-i', '-', '-c:v', 'libx264rgb', '-qp', '0', '-preset', 'ultrafast', '-threads', '1', name])))!;
        for (var f = first; f < last; f++) {
          time.value = (f / fps) / beat - plan.start;
          await t.pump(f == first ? Duration.zero : const Duration(microseconds: 1000000 ~/ fps));
          await t.runAsync(() async {
            ff.stdin.add((await grab(ui.ImageByteFormat.rawRgba)).buffer.asUint8List());
            await ff.stdin.flush();
          });
        }
        final status = await t.runAsync(() async {
          await ff.stdin.close();
          return ff.exitCode;
        });
        expect(status, 0);
      }
      await clear(t);
    }, timeout: const Timeout(Duration(minutes: 20)));
  }
}
