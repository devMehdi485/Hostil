import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/models.dart';
import 'shapes.dart';
import 'tokens.dart';

/// Illustrations des modes, des packs et des réactions, dessinées dans un carré de 100.
class Art extends StatelessWidget {
  const Art._(this._draw, this.size, this._id);

  static Art mode(Mode m, {double size = 96}) => Art._((k) => k.mode(m), size, m);
  static Art pack(PackIcon p, {double size = 96}) => Art._((k) => k.pack(p), size, p);
  static Art reaction(int i, {double size = 40}) => Art._((k) => k.reaction(i), size, i);
  static Art trophy({double size = 96}) => Art._((k) => k.trophy(), size, 'trophy');
  static Art plug({double size = 96}) => Art._((k) => k.plug(), size, 'plug');
  static Art pass({double size = 96}) => Art._((k) => k.pass(), size, 'pass');
  static Art endless({double size = 96}) => Art._((k) => k.endless(), size, 'endless');

  final void Function(Kit) _draw;
  final double size;
  final Object _id;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _ArtPainter(_draw, _id));
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.draw, this.id);
  final void Function(Kit) draw;
  final Object id;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100);
    draw(Kit(canvas));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.id != id;
}

/// Boîte à outils de dessin : aplats, ombre portée interne, trait d'encre.
class Kit {
  Kit(this.c);
  final Canvas c;

  /// Traits posés directement sur le plateau : lisibles en clair comme en sombre.
  static const wire = Color(0xFF8876C4);

  static Paint f(Color x) => Paint()..color = x;
  static Paint l(double w, [Color x = Mire.ink]) => Paint()
    ..color = x
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  void solid(Path p, Color x, {double dx = -4, double dy = -5}) {
    c.drawPath(p, f(x));
    c.save();
    c.clipPath(p);
    c.drawPath(Path.combine(PathOperation.difference, p, p.shift(Offset(dx, dy))), f(Mire.edge(x).withValues(alpha: 0.55)));
    c.restore();
  }

  Path rr(double x, double y, double w, double h, double r) => Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)));
  Path oval(double cx, double cy, double w, double h) => Path()..addOval(Rect.fromCenter(center: Offset(cx, cy), width: w, height: h));

  void at(double x, double y, double turn, void Function() draw) {
    c.save();
    c.translate(x, y);
    c.rotate(turn);
    draw();
    c.restore();
  }

  void eyes(double x, double y, double gap, double r, {Offset look = Offset.zero}) {
    for (final s in [-1, 1]) {
      c.drawCircle(Offset(x + s * gap, y), r, f(Colors.white));
      c.drawCircle(Offset(x + s * gap, y) + look, r * 0.55, f(Mire.ink));
    }
  }

  void mode(Mode m) {
    switch (m) {
      case Mode.quiz:
        // Un buzzer prêt à être écrasé.
        solid(rr(10, 58, 80, 32, 12), const Color(0xFF3D3363));
        c.drawPath(rr(20, 70, 60, 8, 4), f(Mire.yellow));
        solid(rr(22, 48, 56, 16, 8), Mire.chalk);
        solid(Path()..moveTo(26, 52)..cubicTo(26, 14, 74, 14, 74, 52)..close(), Mire.red);
        c.drawPath(Path()..moveTo(35, 40)..quadraticBezierTo(37, 29, 47, 26), l(5, Mire.light(Mire.red, .55)));
        for (final a in [-0.75, 0.0, 0.75]) {
          c.drawLine(Offset(50 + 41 * math.sin(a), 54 - 41 * math.cos(a)), Offset(50 + 50 * math.sin(a), 54 - 50 * math.cos(a)), l(5));
        }
      case Mode.punchline:
        at(50, 50, 0.5, () {
          solid(Path()..moveTo(-11, 2)..lineTo(11, 2)..lineTo(7, 46)..lineTo(-7, 46)..close(), const Color(0xFF3D3363));
          c.drawLine(const Offset(0, 14), const Offset(0, 24), l(5, Mire.yellow));
          solid(oval(0, -18, 46, 48), Mire.chalk);
          for (final y in [-28.0, -17.0, -6.0]) {
            c.drawArc(Rect.fromCenter(center: Offset(0, y - 6), width: 48, height: 18), 0.25, math.pi - 0.5, false, l(2.6, const Color(0xFFA99ACF)));
          }
          solid(rr(-19, -1, 38, 10, 5), Mire.yellow);
        });
        for (final (a, b) in [(const Offset(20, 14), const Offset(13, 6)), (const Offset(14, 28), const Offset(4, 25)), (const Offset(33, 7), const Offset(31, -2))]) {
          c.drawLine(a, b, l(5));
        }
      case Mode.who:
        // Une loupe qui trouve un coupable.
        at(66, 66, math.pi / 4, () => solid(rr(8, -8, 36, 16, 8), const Color(0xFF3D3363), dx: 0));
        c.drawCircle(const Offset(42, 42), 36, f(Mire.ink));
        solid(oval(42, 42, 58, 58), Mire.yellow);
        eyes(42, 36, 10, 8, look: const Offset(3, -1));
        c.drawPath(Path()..moveTo(31, 53)..quadraticBezierTo(42, 62, 53, 51), l(4.5));
        c.drawArc(const Rect.fromLTWH(15, 15, 54, 54), math.pi + 0.3, 0.7, false, l(4, Colors.white.withValues(alpha: 0.9)));
      case Mode.draw:
        c.drawPath(Path()..moveTo(8, 80)..cubicTo(22, 58, 30, 98, 44, 80)..cubicTo(52, 70, 58, 82, 52, 90), l(7));
        at(60, 42, math.pi / 4, () {
          solid(rr(-13, -48, 26, 17, 7), Mire.pink, dx: -5, dy: 0);
          solid(Path()..addRect(const Rect.fromLTWH(-13, -34, 26, 8)), const Color(0xFFD9D2EC), dx: -5, dy: 0);
          solid(Path()..addRect(const Rect.fromLTWH(-13, -26, 26, 44)), Mire.yellow, dx: -8, dy: 0);
          solid(Path()..moveTo(-13, 18)..lineTo(13, 18)..lineTo(0, 42)..close(), const Color(0xFFFFE3BF), dx: -6, dy: 0);
          c.drawPath(Path()..moveTo(-5, 33)..lineTo(5, 33)..lineTo(0, 42)..close(), f(Mire.ink));
        });
      case Mode.debate:
        solid(Path.combine(PathOperation.union, rr(36, 34, 58, 44, 16), Path()..moveTo(70, 70)..lineTo(84, 94)..lineTo(87, 68)..close()), Mire.cyan);
        solid(Path.combine(PathOperation.union, rr(5, 10, 60, 46, 16), Path()..moveTo(13, 46)..lineTo(13, 74)..lineTo(34, 50)..close()), Mire.yellow);
        c.drawLine(const Offset(24, 22), const Offset(34, 27), l(5));
        c.drawLine(const Offset(47, 22), const Offset(37, 27), l(5));
        c.drawPath(Path()..moveTo(24, 43)..quadraticBezierTo(35, 33, 47, 43), l(5));
        c.drawLine(const Offset(72, 48), const Offset(84, 48), l(4.5));
        c.drawLine(const Offset(72, 60), const Offset(80, 60), l(4.5));
      case Mode.bluff:
        // Le masque et son nez qui s'allonge.
        solid(Path()
          ..moveTo(12, 22)
          ..quadraticBezierTo(42, 34, 72, 22)
          ..cubicTo(80, 54, 66, 92, 42, 92)
          ..cubicTo(18, 92, 4, 54, 12, 22)
          ..close(), Mire.chalk);
        solid(rr(38, 50, 58, 13, 6.5), Mire.red, dx: 0);
        c.drawPath(Path()..moveTo(21, 45)..quadraticBezierTo(27, 36, 34, 45), l(5));
        c.drawPath(Path()..moveTo(50, 43)..quadraticBezierTo(57, 34, 63, 43), l(5));
        c.drawPath(Path()..moveTo(27, 70)..quadraticBezierTo(42, 86, 58, 69), l(5));
        c.drawCircle(const Offset(20, 58), 5, f(Mire.pink));
    }
  }

  void pack(PackIcon p) {
    switch (p) {
      case PackIcon.mix:
        at(36, 60, -0.2, () {
          solid(rr(-27, -27, 54, 54, 13), Mire.chalk);
          for (final o in const [Offset(-12, -12), Offset(12, 12), Offset(-12, 12), Offset(12, -12), Offset.zero]) {
            c.drawCircle(o, 5, f(Mire.ink));
          }
        });
        at(70, 32, 0.3, () {
          solid(rr(-20, -20, 40, 40, 10), Mire.red);
          for (final o in const [Offset(-8, -8), Offset(8, 8)]) {
            c.drawCircle(o, 4.4, f(Mire.chalk));
          }
        });
      case PackIcon.party:
        c.drawLine(const Offset(62, 40), const Offset(80, 6), l(5, Mire.red));
        final glass = Path()..moveTo(12, 24)..lineTo(88, 24)..lineTo(54, 62)..lineTo(46, 62)..close();
        solid(glass, Mire.chalk);
        c.drawPath(Path()..moveTo(24, 33)..lineTo(76, 33)..lineTo(52, 59)..lineTo(48, 59)..close(), f(Mire.yellow));
        c.drawLine(const Offset(50, 60), const Offset(50, 88), l(7, Mire.chalk));
        c.drawLine(const Offset(32, 90), const Offset(68, 90), l(7, Mire.chalk));
        solid(oval(28, 22, 22, 22), Mire.green);
        c.drawCircle(const Offset(30, 21), 4, f(Mire.red));
      case PackIcon.culture:
        // Buste antique à lunettes de soleil.
        solid(Path()..moveTo(22, 92)..quadraticBezierTo(24, 74, 42, 72)..lineTo(60, 72)..quadraticBezierTo(76, 74, 78, 92)..close(), Mire.chalk);
        solid(Path()..moveTo(28, 34)..cubicTo(28, 8, 74, 8, 74, 34)..lineTo(72, 56)..cubicTo(70, 78, 34, 78, 30, 56)..close(), Mire.chalk);
        for (var i = 0; i < 5; i++) {
          c.drawCircle(Offset(30 + i * 10.4, 18 + (i - 2).abs() * 3.4), 8, f(const Color(0xFFD9D2EC)));
        }
        c.drawPath(rr(29, 36, 20, 13, 5), f(Mire.ink));
        c.drawPath(rr(54, 36, 20, 13, 5), f(Mire.ink));
        c.drawLine(const Offset(48, 40), const Offset(55, 40), l(4));
        c.drawLine(const Offset(34, 46), const Offset(40, 39), l(2.6, Colors.white));
        c.drawPath(Path()..moveTo(44, 63)..quadraticBezierTo(52, 67, 59, 61), l(4));
      case PackIcon.foot:
        final ball = oval(50, 50, 84, 84);
        solid(ball, Mire.chalk, dx: -6, dy: -7);
        c.save();
        c.clipPath(ball);
        c.drawPath(Shapes.star(const Offset(50, 50), 17, inner: 0.81), f(Mire.ink));
        for (var i = 0; i < 5; i++) {
          final a = -math.pi / 2 + i * 2 * math.pi / 5;
          final o = Offset(50 + 41 * math.cos(a), 50 + 41 * math.sin(a));
          c.drawLine(Offset(50 + 14 * math.cos(a), 50 + 14 * math.sin(a)), o, l(4));
          c.drawCircle(o, 12.5, f(Mire.ink));
        }
        c.restore();
      case PackIcon.office:
        c.drawPath(Path()..moveTo(68, 42)..cubicTo(98, 38, 98, 76, 66, 74), l(10, Mire.edge(Mire.chalk)));
        solid(Path()..moveTo(16, 32)..lineTo(72, 32)..lineTo(70, 78)..quadraticBezierTo(69, 92, 56, 92)..lineTo(32, 92)..quadraticBezierTo(19, 92, 18, 78)..close(), Mire.chalk);
        c.drawOval(const Rect.fromLTWH(16, 25, 56, 14), f(const Color(0xFF7A4A2E)));
        eyes(43, 56, 10, 7, look: const Offset(0, 2));
        c.drawLine(const Offset(36, 74), const Offset(51, 74), l(4.5));
        for (final x in [32.0, 46.0]) {
          c.drawPath(Path()..moveTo(x, 18)..cubicTo(x - 6, 13, x + 7, 9, x, 3), l(4, Mire.chalk.withValues(alpha: 0.85)));
        }
      case PackIcon.retro:
        at(50, 52, -0.16, () {
          solid(rr(-22, -46, 44, 44, 10), Mire.chalk);
          c.drawPath(rr(-15, -39, 30, 28, 4), f(Mire.ink));
          c.drawPath(Path()..moveTo(-8, -22)..lineTo(-8, -30)..lineTo(-3, -30)..moveTo(4, -22)..lineTo(4, -30)..lineTo(9, -30), l(2.8, Mire.green));
          solid(rr(-22, 2, 44, 44, 10), Mire.pink);
          c.drawLine(const Offset(-15, 0), const Offset(15, 0), l(7));
          for (var y = 0; y < 3; y++) {
            for (var x = -1; x < 2; x++) {
              c.drawPath(rr(x * 12.0 - 4, 12.0 + y * 10, 8, 5.5, 2.4), f(Mire.chalk));
            }
          }
          c.drawLine(const Offset(17, -46), const Offset(17, -54), l(6, Mire.chalk));
        });
      case PackIcon.cinema:
        solid(rr(10, 42, 80, 48, 9), const Color(0xFF3D3363));
        c.drawPath(Path()..moveTo(43, 55)..lineTo(61, 66)..lineTo(43, 77)..close(), f(Mire.yellow));
        for (final (y, turn) in [(41.0, 0.0), (38.0, -0.28)]) {
          at(12, y, turn, () {
            final bar = rr(0, -13, 78, 14, 4);
            c.drawPath(bar, f(Mire.chalk));
            c.save();
            c.clipPath(bar);
            for (var i = 0; i < 5; i++) {
              c.drawPath(Path()..moveTo(i * 20.0, -14)..lineTo(i * 20.0 + 10, -14)..lineTo(i * 20.0, 2)..lineTo(i * 20.0 - 10, 2)..close(), f(Mire.ink));
            }
            c.restore();
          });
        }
    }
  }

  void reaction(int i) {
    switch (i) {
      case 0: // Mort de rire
        solid(oval(50, 50, 84, 84), Mire.yellow);
        for (final x in [31.0, 69.0]) {
          c.drawPath(Path()..moveTo(x - 9, 44)..quadraticBezierTo(x, 31, x + 9, 44), l(6));
          c.drawPath(Path()..moveTo(x + (x < 50 ? -12 : 12), 47)..cubicTo(x + (x < 50 ? -24 : 24), 58, x + (x < 50 ? -18 : 18), 70, x + (x < 50 ? -11 : 11), 62)..close(), f(Mire.cyan));
        }
        c.drawPath(Path()..moveTo(30, 56)..lineTo(70, 56)..cubicTo(70, 88, 30, 88, 30, 56)..close(), f(Mire.ink));
        c.drawOval(const Rect.fromLTWH(38, 68, 24, 12), f(Mire.pink));
      case 1:
        solid(Shapes.bodies[9], Mire.pink);
        c.drawPath(Path()..moveTo(19, 38)..quadraticBezierTo(20, 25, 31, 23), l(6, Mire.light(Mire.pink, .6)));
      case 2: // Tomate
        solid(Shapes.polar((a) => 42 + 2.4 * math.cos(5 * a), center: const Offset(50, 56)), Mire.red);
        c.drawPath(Shapes.star(const Offset(50, 21), 23, inner: 0.36, turn: 0.2), f(Mire.green));
        c.drawLine(const Offset(50, 20), const Offset(54, 6), l(6, Mire.edge(Mire.green)));
        c.drawPath(Path()..moveTo(20, 56)..quadraticBezierTo(20, 46, 26, 40), l(6, Mire.light(Mire.red, .55)));
      case 3: // Feu
        solid(Path()..moveTo(52, 4)..cubicTo(56, 26, 86, 36, 86, 64)..cubicTo(86, 84, 70, 96, 50, 96)..cubicTo(30, 96, 14, 84, 14, 62)..cubicTo(14, 46, 24, 40, 28, 28)..cubicTo(34, 34, 37, 38, 38, 44)..cubicTo(48, 34, 52, 22, 52, 4)..close(), Mire.red);
        c.drawPath(Path()..moveTo(52, 44)..cubicTo(56, 58, 70, 62, 70, 76)..cubicTo(70, 88, 60, 92, 50, 92)..cubicTo(40, 92, 31, 86, 31, 76)..cubicTo(31, 62, 48, 58, 52, 44)..close(), f(Mire.yellow));
      case 4: // Crâne
        solid(Path()..moveTo(10, 44)..cubicTo(10, -6, 90, -6, 90, 44)..cubicTo(90, 60, 82, 66, 72, 70)..lineTo(72, 86)..quadraticBezierTo(72, 92, 66, 92)..lineTo(34, 92)..quadraticBezierTo(28, 92, 28, 86)..lineTo(28, 70)..cubicTo(18, 66, 10, 60, 10, 44)..close(), Mire.chalk);
        c.drawOval(const Rect.fromLTWH(22, 34, 22, 25), f(Mire.ink));
        c.drawOval(const Rect.fromLTWH(56, 34, 22, 25), f(Mire.ink));
        c.drawPath(Path()..moveTo(50, 58)..lineTo(44, 68)..lineTo(56, 68)..close(), f(Mire.ink));
        c.drawLine(const Offset(43, 80), const Offset(43, 90), l(4));
        c.drawLine(const Offset(57, 80), const Offset(57, 90), l(4));
      case 5: // Choqué
        solid(oval(50, 50, 84, 84), Mire.cyan);
        eyes(50, 40, 17, 13);
        c.drawOval(const Rect.fromLTWH(38, 58, 24, 27), f(Mire.ink));
      case 6:
        solid(Shapes.star(const Offset(50, 54), 48, inner: 0.52), Mire.yellow);
        eyes(50, 50, 9, 6.5);
        c.drawPath(Path()..moveTo(41, 63)..quadraticBezierTo(50, 72, 59, 63), l(4.5));
      default: // Zzz
        solid(oval(46, 56, 76, 76), const Color(0xFFA974FF));
        for (final x in [29.0, 61.0]) {
          c.drawPath(Path()..moveTo(x - 9, 50)..quadraticBezierTo(x, 58, x + 9, 50), l(5.5));
        }
        c.drawOval(const Rect.fromLTWH(37, 66, 17, 15), f(Mire.ink));
        c.drawPath(Path()..moveTo(70, 6)..lineTo(92, 6)..lineTo(72, 28)..lineTo(94, 28), l(7, wire));
    }
  }

  void trophy() {
    c.drawPath(Path()..moveTo(26, 22)..cubicTo(0, 18, 6, 56, 34, 52), l(8, Mire.edge(Mire.yellow)));
    c.drawPath(Path()..moveTo(74, 22)..cubicTo(100, 18, 94, 56, 66, 52), l(8, Mire.edge(Mire.yellow)));
    solid(Path()..moveTo(22, 8)..lineTo(78, 8)..cubicTo(80, 44, 68, 60, 56, 62)..lineTo(56, 74)..lineTo(44, 74)..lineTo(44, 62)..cubicTo(32, 60, 20, 44, 22, 8)..close(), Mire.yellow);
    solid(rr(26, 74, 48, 18, 6), const Color(0xFF3D3363));
    c.drawPath(Shapes.star(const Offset(50, 32), 15, inner: 0.5), f(Mire.chalk));
  }

  void plug() {
    // Prise arrachée : la liaison est coupée.
    c.drawPath(Path()..moveTo(2, 78)..cubicTo(18, 92, 14, 58, 28, 62), l(7, wire));
    at(38, 54, -0.5, () {
      solid(rr(-16, -14, 30, 28, 8), Mire.red);
      c.drawLine(const Offset(16, -7), const Offset(26, -7), l(6, wire));
      c.drawLine(const Offset(16, 7), const Offset(26, 7), l(6, wire));
    });
    c.drawPath(Path()..moveTo(98, 18)..cubicTo(84, 4, 88, 36, 80, 32), l(7, wire));
    at(74, 34, -0.5, () => solid(rr(-9, -16, 22, 32, 8), Mire.yellow));
    for (final (a, b) in [(const Offset(52, 26), const Offset(48, 14)), (const Offset(64, 60), const Offset(72, 70)), (const Offset(60, 22), const Offset(62, 12))]) {
      c.drawLine(a, b, l(5, wire));
    }
  }

  void pass() => at(50, 50, -0.18, () {
        final t = Path()
          ..moveTo(-44, -26)
          ..lineTo(44, -26)
          ..lineTo(44, -9)
          ..arcToPoint(const Offset(44, 9), radius: const Radius.circular(9), clockwise: false)
          ..lineTo(44, 26)
          ..lineTo(-44, 26)
          ..lineTo(-44, 9)
          ..arcToPoint(const Offset(-44, -9), radius: const Radius.circular(9), clockwise: false)
          ..close();
        solid(t, Mire.yellow);
        for (var y = -20.0; y < 24; y += 9) {
          c.drawLine(Offset(18, y), Offset(18, y + 3), l(3.4));
        }
        c.drawPath(Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: const Offset(-10, 0), radius: 15)), Path()..addOval(Rect.fromCircle(center: const Offset(-3, -5), radius: 13))), f(Mire.ink));
      });

  void endless() {
    final p = Path()..moveTo(50, 50)..cubicTo(34, 20, 8, 26, 8, 50)..cubicTo(8, 74, 34, 80, 50, 50)..cubicTo(66, 20, 92, 26, 92, 50)..cubicTo(92, 74, 66, 80, 50, 50);
    c.drawPath(p.shift(const Offset(0, 5)), l(17, Mire.edge(Mire.green)));
    c.drawPath(p, l(17, Mire.green));
    c.drawPath(Path()..moveTo(17, 46)..quadraticBezierTo(20, 37, 28, 38), l(4.5, Mire.light(Mire.green, .6)));
  }
}
