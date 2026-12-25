import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'shapes.dart';
import 'tokens.dart';

@immutable
class Avatar {
  const Avatar({this.shape = 0, this.color = 0, this.face = 0, this.extra = 0});

  factory Avatar.random([math.Random? r]) {
    r ??= math.Random();
    return Avatar(shape: r.nextInt(shapeCount), color: r.nextInt(colors.length), face: r.nextInt(faceCount), extra: r.nextInt(extraCount));
  }

  factory Avatar.fromJson(Map<String, dynamic> j) =>
      Avatar(shape: j['shape'] as int, color: j['color'] as int, face: j['face'] as int, extra: j['extra'] as int);

  static const shapeCount = 12, faceCount = 8, extraCount = 10;
  static const colors = [
    Mire.yellow, Mire.cyan, Mire.green, Mire.pink, Mire.red, Color(0xFF6B7BFF), Color(0xFFFF8E2B), Color(0xFFA974FF), Color(0xFFB7E34B), Color(0xFFFFB3A1),
  ];
  static const extraNames = ['Rien', 'Chapeau pointu', 'Couronne', 'Nœud', 'Lunettes', 'Moustache', 'Casque', 'Béret', 'Fleur', 'Antenne'];

  final int shape, color, face, extra;

  Color get fill => colors[color % colors.length];

  Avatar copyWith({int? shape, int? color, int? face, int? extra}) =>
      Avatar(shape: shape ?? this.shape, color: color ?? this.color, face: face ?? this.face, extra: extra ?? this.extra);

  Map<String, dynamic> toJson() => {'shape': shape, 'color': color, 'face': face, 'extra': extra};

  @override
  bool operator ==(Object other) => other is Avatar && other.shape == shape && other.color == color && other.face == face && other.extra == extra;

  @override
  int get hashCode => Object.hash(shape, color, face, extra);
}

enum AvatarMood { idle, happy, sad, asleep }

/// Un joueur : une forme, une couleur, une tête, un accessoire. Il respire et cligne des yeux.
class PlayerAvatar extends StatefulWidget {
  const PlayerAvatar(this.avatar, {super.key, this.size = 64, this.mood = AvatarMood.idle, this.still = false});

  final Avatar avatar;
  final double size;
  final AvatarMood mood;
  final bool still;

  @override
  State<PlayerAvatar> createState() => _PlayerAvatarState();
}

class _PlayerAvatarState extends State<PlayerAvatar> with SingleTickerProviderStateMixin {
  static final _random = math.Random();
  late final _clock = AnimationController(vsync: this, duration: Duration(milliseconds: 3200 + _random.nextInt(1800)), value: _random.nextDouble());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(PlayerAvatar old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final move = !widget.still && !context.calm;
    if (move && !_clock.isAnimating) _clock.repeat();
    if (!move && _clock.isAnimating) _clock.stop();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(size: Size.square(widget.size), painter: AvatarPainter(widget.avatar, widget.mood, widget.still ? null : _clock)),
      );
}

class AvatarPainter extends CustomPainter {
  AvatarPainter(this.avatar, this.mood, this.clock) : super(repaint: clock);

  final Avatar avatar;
  final AvatarMood mood;
  final Animation<double>? clock;

  static final _ink = Paint()..color = Mire.ink;
  static final _white = Paint()..color = Colors.white;
  static Paint _line(double w, [Color c = Mire.ink]) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100);
    final v = clock?.value ?? 0.3;
    final breath = math.sin(v * 2 * math.pi * 2);
    final happy = mood == AvatarMood.happy, asleep = mood == AvatarMood.asleep;
    final hop = happy ? -math.sin(v * 2 * math.pi * 4).abs() * 9 : 0.0;
    // Marge haute pour les chapeaux, et respiration ancrée au sol.
    canvas.translate(50, 97 + hop);
    canvas.scale(0.86 * (1 + breath * 0.012), 0.86 * (1 - breath * 0.018));
    if (happy) canvas.rotate(math.sin(v * 2 * math.pi * 2) * 0.09);
    if (asleep) canvas.rotate(0.12);
    canvas.translate(-50, -95);

    final body = Shapes.bodies[avatar.shape % Shapes.bodies.length];
    final fill = asleep ? Color.lerp(avatar.fill, const Color(0xFF8D86A5), 0.72)! : avatar.fill;
    if (avatar.extra == 6) _headband(canvas);
    canvas.drawPath(body, Paint()..color = fill);
    canvas.save();
    canvas.clipPath(body);
    canvas.drawPath(Path.combine(PathOperation.difference, body, body.shift(const Offset(-4, -7))), Paint()..color = Mire.edge(fill).withValues(alpha: 0.55));
    canvas.drawOval(const Rect.fromLTWH(22, 17, 24, 11), Paint()..color = Colors.white.withValues(alpha: 0.32));
    canvas.restore();

    final blink = asleep || (v > 0.46 && v < 0.49) || (v > 0.52 && v < 0.545);
    final top = const [0, 0, 0, 2, 12, 9, 6, 0, -2, -4, -2, 0][avatar.shape % 12].toDouble();
    canvas.translate(0, top);
    _face(canvas, blink);
    canvas.translate(0, -top);
    _extra(canvas, body, top);
    if (asleep) {
      for (final (o, s) in [(const Offset(84, 22), 9.0), (const Offset(95, 8), 12.0)]) {
        final p = Path()
          ..moveTo(o.dx, o.dy)
          ..relativeLineTo(s, 0)
          ..relativeLineTo(-s, s)
          ..relativeLineTo(s, 0);
        canvas.drawPath(p, _line(3.4, const Color(0xFF8D86A5)));
      }
    }
    canvas.restore();
  }

  void _eye(Canvas c, Offset o, double r, bool shut, {Offset look = Offset.zero}) {
    if (shut) {
      c.drawArc(Rect.fromCenter(center: o, width: r * 1.7, height: r * 1.1), 0.15, math.pi - 0.3, false, _line(3.6));
      return;
    }
    c.drawCircle(o, r, _white);
    c.drawCircle(o + look, r * 0.58, _ink);
    c.drawCircle(o + look + Offset(-r * 0.2, -r * 0.24), r * 0.19, _white);
  }

  void _face(Canvas c, bool blink) {
    const l = Offset(36, 47), r = Offset(64, 47);
    if (mood == AvatarMood.happy) {
      for (final o in [l, r]) {
        c.drawArc(Rect.fromCenter(center: o + const Offset(0, 3), width: 15, height: 14), math.pi + 0.15, math.pi - 0.3, false, _line(4));
      }
      return _mouthOpen(c, 60, 24, 15);
    }
    if (mood == AvatarMood.sad) {
      _eye(c, l, 8.5, blink, look: const Offset(0, 2.4));
      _eye(c, r, 8.5, blink, look: const Offset(0, 2.4));
      c.drawLine(const Offset(27, 38), const Offset(41, 33), _line(3.6));
      c.drawLine(const Offset(73, 38), const Offset(59, 33), _line(3.6));
      c.drawArc(const Rect.fromLTWH(39, 63, 22, 16), math.pi + 0.3, math.pi - 0.6, false, _line(4));
      return;
    }
    switch (avatar.face % Avatar.faceCount) {
      case 0: // Sourire
        _eye(c, l, 9, blink);
        _eye(c, r, 9, blink);
        c.drawArc(const Rect.fromLTWH(38, 50, 24, 20), 0.35, math.pi - 0.7, false, _line(4));
      case 1: // Toutes dents dehors
        _eye(c, l, 8, blink);
        _eye(c, r, 8, blink);
        final m = RRect.fromRectAndCorners(const Rect.fromLTWH(33, 59, 34, 15), topLeft: const Radius.circular(4), topRight: const Radius.circular(4), bottomLeft: const Radius.circular(13), bottomRight: const Radius.circular(13));
        c.drawRRect(m, _white);
        c.drawLine(const Offset(44, 60), const Offset(44, 73), _line(1.8));
        c.drawLine(const Offset(55, 60), const Offset(55, 73), _line(1.8));
        c.drawRRect(m, _line(3.4));
      case 2: // En coin
        _eye(c, l, 8.5, blink, look: const Offset(2.4, 0));
        _eye(c, r, 8.5, blink, look: const Offset(2.4, 0));
        c.drawLine(const Offset(57, 34), const Offset(72, 29), _line(4));
        c.drawLine(const Offset(28, 36), const Offset(43, 37), _line(4));
        c.drawPath(Path()..moveTo(41, 66)..quadraticBezierTo(54, 70, 63, 60), _line(4));
      case 3: // Oh
        _eye(c, l, 10.5, blink);
        _eye(c, r, 10.5, blink);
        c.drawOval(const Rect.fromLTWH(43, 61, 14, 16), _ink);
      case 4: // Blasé
        for (final o in [l, r]) {
          _eye(c, o, 9, blink, look: const Offset(0, 2));
          if (!blink) {
            c.drawArc(Rect.fromCircle(center: o, radius: 9.6), math.pi, math.pi, true, Paint()..color = Mire.edge(mood == AvatarMood.asleep ? const Color(0xFF8D86A5) : avatar.fill));
            c.drawLine(o + const Offset(-9.5, 0), o + const Offset(9.5, 0), _line(3));
          }
        }
        c.drawLine(const Offset(42, 67), const Offset(58, 67), _line(4));
      case 5: // Cyclope
        _eye(c, const Offset(50, 46), 14.5, blink);
        c.drawArc(const Rect.fromLTWH(40, 58, 20, 15), 0.3, math.pi - 0.6, false, _line(4));
      case 6: // Langue tirée
        _eye(c, l, 9, blink);
        c.drawPath(Path()..moveTo(57, 43)..lineTo(68, 48)..lineTo(57, 53), _line(4));
        c.drawPath(Path()..moveTo(47, 66)..lineTo(47, 74)..arcToPoint(const Offset(58, 74), radius: const Radius.circular(5.5), clockwise: false)..lineTo(58, 66)..close(), Paint()..color = const Color(0xFFE8357F));
        c.drawArc(const Rect.fromLTWH(36, 54, 28, 14), 0.1, math.pi - 0.2, false, _line(4));
      default: // Ronchon
        _eye(c, l, 8.5, blink, look: const Offset(1.5, 0));
        _eye(c, r, 8.5, blink, look: const Offset(-1.5, 0));
        c.drawLine(const Offset(26, 35), const Offset(43, 41), _line(4.4));
        c.drawLine(const Offset(74, 35), const Offset(57, 41), _line(4.4));
        c.drawArc(const Rect.fromLTWH(40, 64, 20, 13), math.pi + 0.25, math.pi - 0.5, false, _line(4));
    }
  }

  void _mouthOpen(Canvas c, double y, double w, double h) {
    final m = Path()..moveTo(50 - w / 2, y)..lineTo(50 + w / 2, y)..quadraticBezierTo(50 + w / 2, y + h, 50, y + h)..quadraticBezierTo(50 - w / 2, y + h, 50 - w / 2, y)..close();
    c.drawPath(m, _ink);
    c.save();
    c.clipPath(m);
    c.drawOval(Rect.fromCenter(center: Offset(50, y + h), width: w * 0.7, height: h * 0.9), Paint()..color = const Color(0xFFE8357F));
    c.restore();
    c.drawPath(m, _line(3.4));
  }

  void _headband(Canvas c) => c.drawArc(const Rect.fromLTWH(4, -4, 92, 92), math.pi + 0.12, math.pi - 0.24, false, _line(7));

  void _extra(Canvas c, Path body, double top) {
    // Sommet réel de la forme, pour poser les chapeaux au bon endroit.
    final crown = const [7.0, 11.0, 8.0, 6.0, 13.0, 14.0, 12.0, 6.0, 8.0, 20.0, 8.0, 9.0][avatar.shape % 12];
    switch (avatar.extra % Avatar.extraCount) {
      case 1:
        c.save();
        c.translate(50, crown + 5);
        c.rotate(0.14);
        final cone = Shapes.polygon(const [Offset(0, -34), Offset(17, 2), Offset(-17, 2)], 4);
        c.drawPath(cone, Paint()..color = avatar.color == 3 ? Mire.cyan : Mire.pink);
        c.save();
        c.clipPath(cone);
        for (final y in [-22.0, -10.0]) {
          c.drawLine(Offset(-20, y + 5), Offset(20, y - 5), _line(4.5, Mire.yellow));
        }
        c.restore();
        c.drawCircle(const Offset(0, -33), 5.5, Paint()..color = Mire.yellow);
        c.restore();
      case 2:
        c.save();
        c.translate(50, crown + 6);
        final k = Shapes.polygon(const [Offset(-20, 2), Offset(-23, -20), Offset(-10, -9), Offset(0, -25), Offset(10, -9), Offset(23, -20), Offset(20, 2)], 2.5);
        c.drawPath(k, Paint()..color = avatar.color == 0 ? const Color(0xFFFF8E2B) : Mire.yellow);
        for (final (x, col) in [(-10.0, Mire.red), (0.0, Mire.blue), (10.0, Mire.red)]) {
          c.drawCircle(Offset(x, -3), 2.6, Paint()..color = col);
        }
        c.restore();
      case 3:
        c.save();
        c.translate(71, crown + 12);
        c.rotate(0.35);
        final col = Paint()..color = avatar.color == 4 ? Mire.cyan : Mire.red;
        c.drawPath(Shapes.polygon(const [Offset(1, 0), Offset(-17, -11), Offset(-17, 11)], 4), col);
        c.drawPath(Shapes.polygon(const [Offset(-1, 0), Offset(17, -11), Offset(17, 11)], 4), col);
        c.drawCircle(Offset.zero, 5, Paint()..color = Mire.ink);
        c.restore();
      case 4:
        final glass = Paint()..color = Mire.ink;
        c.save();
        c.translate(0, top);
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(24, 39, 23, 16), const Radius.circular(6)), glass);
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(53, 39, 23, 16), const Radius.circular(6)), glass);
        c.drawLine(const Offset(45, 43), const Offset(55, 43), _line(4));
        final shine = _line(2.6, Colors.white.withValues(alpha: 0.75));
        c.drawLine(const Offset(29, 50), const Offset(35, 43), shine);
        c.drawLine(const Offset(58, 50), const Offset(64, 43), shine);
        c.restore();
      case 5:
        c.save();
        c.translate(50, 60 + top);
        for (final s in [-1.0, 1.0]) {
          c.save();
          c.scale(s, 1);
          c.drawPath(Path()..moveTo(0, -3)..cubicTo(9, -8, 17, 0, 24, -5)..cubicTo(22, 7, 8, 9, 0, 3)..close(), _ink);
          c.restore();
        }
        c.restore();
      case 6:
        for (final x in [1.0, 85.0]) {
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, 34, 14, 26), const Radius.circular(7)), Paint()..color = avatar.color == 1 ? Mire.pink : Mire.cyan);
          c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, 34, 14, 26), const Radius.circular(7)), _line(3));
        }
      case 7:
        c.save();
        c.translate(47, crown + 5);
        c.rotate(-0.16);
        c.drawPath(Path()..moveTo(-28, 2)..cubicTo(-34, -20, 20, -26, 30, -6)..cubicTo(34, 3, 22, 5, -28, 2)..close(), Paint()..color = avatar.color == 5 ? Mire.red : Mire.blue);
        c.drawLine(const Offset(0, -17), const Offset(2, -24), _line(4.5, avatar.color == 5 ? Mire.red : Mire.blue));
        c.restore();
      case 8:
        c.save();
        c.translate(27, crown + 12);
        for (var i = 0; i < 5; i++) {
          final a = i * 2 * math.pi / 5;
          c.drawCircle(Offset(math.cos(a), math.sin(a)) * 7.5, 6, _white);
        }
        c.drawCircle(Offset.zero, 5, Paint()..color = avatar.color == 0 ? Mire.red : Mire.yellow);
        c.restore();
      case 9:
        final tip = Offset(56, crown - 21);
        c.drawPath(Path()..moveTo(50, crown + 5)..quadraticBezierTo(48, crown - 10, tip.dx, tip.dy), _line(4));
        c.drawCircle(tip, 7, Paint()..color = avatar.color == 4 ? Mire.yellow : Mire.red);
        c.drawCircle(tip + const Offset(-2, -2.4), 2, _white);
    }
  }

  @override
  bool shouldRepaint(AvatarPainter old) => old.avatar != avatar || old.mood != mood || old.clock != clock;
}
