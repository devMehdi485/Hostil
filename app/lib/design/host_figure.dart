import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'shapes.dart';
import 'tokens.dart';

enum HostMood { neutre, moqueur, choque, fier, colere }

/// L'animateur en buste. Il cligne, respire, et sa bouche bouge quand `talking` est vrai.
class HostFigure extends StatefulWidget {
  const HostFigure(this.hostId, {super.key, this.size = 160, this.mood = HostMood.neutre, this.talking = false, this.still = false});

  final String hostId;
  final double size;
  final HostMood mood;
  final bool talking, still;

  @override
  State<HostFigure> createState() => _HostFigureState();
}

class _HostFigureState extends State<HostFigure> with TickerProviderStateMixin {
  late final _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200));
  late final _talk = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final _jolt = AnimationController(vsync: this, duration: const Duration(milliseconds: 460), value: 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(HostFigure old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood && !widget.still && !context.calm) _jolt.forward(from: 0);
    _sync();
  }

  void _sync() {
    final move = !widget.still && !context.calm;
    if (move && !_idle.isAnimating) _idle.repeat();
    if (!move) _idle.stop();
    if (widget.talking && move) {
      if (!_talk.isAnimating) _talk.repeat();
    } else {
      _talk.stop();
      _talk.value = 0;
    }
  }

  @override
  void dispose() {
    _idle.dispose();
    _talk.dispose();
    _jolt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: Semantics(
          image: true,
          label: 'L’animateur',
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: HostPainter(widget.hostId, widget.mood, idle: _idle, talk: _talk, jolt: _jolt, talking: widget.talking),
          ),
        ),
      );
}

class HostPainter extends CustomPainter {
  HostPainter(this.hostId, this.mood, {this.idle, this.talk, this.jolt, this.talking = false}) : super(repaint: Listenable.merge([idle, talk, jolt]));

  final String hostId;
  final HostMood mood;
  final Animation<double>? idle, talk, jolt;
  final bool talking;

  static final _ink = Paint()..color = Mire.ink;
  static final _white = Paint()..color = Colors.white;
  static Paint _p(Color c) => Paint()..color = c;
  static Paint _line(double w, [Color c = Mire.ink]) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static Color skinOf(String id) => switch (id) {
        'josette' => const Color(0xFFC6A8FF),
        'kevin' => const Color(0xFF4FD39A),
        'baronne' => const Color(0xFFFF9CCB),
        _ => Mire.red,
      };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 200);
    canvas.clipRect(const Rect.fromLTWH(-30, -60, 260, 260));
    final v = idle?.value ?? 0.2;
    final breath = math.sin(v * 2 * math.pi * 2);
    final t = talk?.value ?? 0;
    // Superposition de sinus : la bouche ne bat jamais la mesure.
    final open = talking ? (0.45 + 0.35 * math.sin(t * 2 * math.pi * 5) + 0.25 * math.sin(t * 2 * math.pi * 3 + 1)).clamp(0.05, 1.0) : 0.0;
    final j = jolt?.value ?? 1;
    final bump = math.sin(j * math.pi) * 9 * (1 - j * 0.4);
    final blink = (v > 0.31 && v < 0.33) || (v > 0.74 && v < 0.758) || (v > 0.775 && v < 0.79);
    final tilt = math.sin(v * 2 * math.pi) * 0.022 + (talking ? math.sin(t * 2 * math.pi) * 0.025 : 0);

    _shoulders(canvas, breath);
    canvas.save();
    canvas.translate(100, 160 + breath * 1.4 - bump);
    canvas.rotate(tilt);
    canvas.translate(-100, -160);
    switch (hostId) {
      case 'josette':
        _josette(canvas, open, blink);
      case 'kevin':
        _kevin(canvas, open, blink);
      case 'baronne':
        _baronne(canvas, open, blink);
      default:
        _victor(canvas, open, blink);
    }
    canvas.restore();
    _front(canvas, breath);
    canvas.restore();
  }

  /// Cadre de la tête dessinée par [paintHead].
  static const headBounds = Rect.fromLTRB(27, 3, 173, 157);

  /// La tête seule, sans costume : logo et icône.
  void paintHead(Canvas c) {
    final v = idle?.value ?? 0.2;
    _victor(c, 0, (v > 0.31 && v < 0.33) || (v > 0.74 && v < 0.758));
  }

  void _shaded(Canvas c, Path p, Color col, {double dx = -5, double dy = -8}) {
    c.drawPath(p, _p(col));
    c.save();
    c.clipPath(p);
    c.drawPath(Path.combine(PathOperation.difference, p, p.shift(Offset(dx, dy))), _p(Mire.edge(col).withValues(alpha: 0.5)));
    c.restore();
  }

  // --- Yeux, sourcils, bouche : communs à tous --------------------------------

  void _eyes(Canvas c, Offset l, Offset r, double w, double h, Color skin, bool blink, {double lid = 0.0}) {
    if (mood == HostMood.fier && !blink) {
      for (final o in [l, r]) {
        c.drawArc(Rect.fromCenter(center: o + Offset(0, h * 0.18), width: w * 1.7, height: h * 1.5), math.pi + 0.2, math.pi - 0.4, false, _line(5.5));
      }
      return;
    }
    final wide = mood == HostMood.choque ? 1.22 : 1.0;
    final look = switch (mood) { HostMood.moqueur => Offset(w * 0.28, h * 0.06), HostMood.colere => Offset(0, h * 0.15), _ => Offset.zero };
    for (final o in [l, r]) {
      final rect = Rect.fromCenter(center: o, width: w * 2 * wide, height: h * 2 * wide);
      if (blink) {
        c.drawArc(Rect.fromCenter(center: o, width: w * 1.8, height: h * 0.9), 0.1, math.pi - 0.2, false, _line(5));
        continue;
      }
      c.drawOval(rect, _white);
      final pupil = mood == HostMood.choque ? w * 0.36 : w * 0.56;
      c.save();
      c.clipPath(Path()..addOval(rect));
      c.drawCircle(o + look, pupil, _ink);
      c.drawCircle(o + look + Offset(-pupil * 0.35, -pupil * 0.4), pupil * 0.3, _white);
      final drop = mood == HostMood.choque ? 0.0 : mood == HostMood.moqueur ? math.max(lid, 0.36) : mood == HostMood.colere ? 0.24 : lid;
      if (drop > 0) c.drawRect(Rect.fromLTWH(rect.left - 2, rect.top - 2, rect.width + 4, rect.height * drop + 2), _p(Mire.edge(skin)));
      c.restore();
      if (drop > 0) {
        final y = rect.top + rect.height * drop, half = rect.width / 2 * math.sqrt(math.max(0, 1 - math.pow(1 - 2 * drop, 2)));
        c.drawLine(Offset(o.dx - half, y), Offset(o.dx + half, y), _line(3.6));
      }
    }
  }

  void _brows(Canvas c, Offset l, Offset r, double w, double stroke, Color col) {
    final (la, ra, ly, ry) = switch (mood) {
      HostMood.moqueur => (0.12, -0.34, 2.0, -9.0),
      HostMood.choque => (-0.18, 0.18, -10.0, -10.0),
      HostMood.fier => (-0.12, 0.12, -4.0, -4.0),
      HostMood.colere => (0.42, -0.42, 5.0, 5.0),
      HostMood.neutre => (0.08, -0.16, 0.0, -3.0),
    };
    for (final (o, a, y) in [(l, la, ly), (r, ra, ry)]) {
      c.save();
      c.translate(o.dx, o.dy + y);
      c.rotate(a);
      c.drawPath(Path()..moveTo(-w, 2)..quadraticBezierTo(0, -5, w, 2), _line(stroke, col));
      c.restore();
    }
  }

  void _mouth(Canvas c, Offset o, double w, double open, {bool teeth = true, Color? lips}) {
    final outline = _line(lips == null ? 4.6 : 6.5, lips ?? Mire.ink);
    if (open < 0.04) {
      switch (mood) {
        case HostMood.choque:
          c.drawOval(Rect.fromCenter(center: o + const Offset(0, 4), width: w * 0.5, height: w * 0.62), _ink);
          if (lips != null) c.drawOval(Rect.fromCenter(center: o + const Offset(0, 4), width: w * 0.5, height: w * 0.62), outline);
          return;
        case HostMood.colere:
          final r = RRect.fromRectAndRadius(Rect.fromCenter(center: o + const Offset(0, 2), width: w * 1.3, height: 16), const Radius.circular(6));
          c.drawRRect(r, _white);
          for (var i = -2; i <= 2; i++) {
            c.drawLine(o + Offset(i * w * 0.22, -5), o + Offset(i * w * 0.22, 9), _line(2.2));
          }
          c.drawLine(o + Offset(-w * 0.62, 2), o + Offset(w * 0.62, 2), _line(2.2));
          c.drawRRect(r, outline);
          return;
        case HostMood.moqueur when !teeth:
          c.drawPath(Path()..moveTo(o.dx - w * 0.6, o.dy + 3)..quadraticBezierTo(o.dx + w * 0.15, o.dy + 11, o.dx + w * 0.62, o.dy - 7), outline);
          return;
        case _ when !teeth:
          c.drawPath(Path()..moveTo(o.dx - w * 0.6, o.dy - 2)..quadraticBezierTo(o.dx, o.dy + 14, o.dx + w * 0.6, o.dy - 2), outline);
          return;
        default:
          break;
      }
    }
    // Grand sourire à dents, qui s'ouvre avec la parole.
    final lift = mood == HostMood.moqueur ? 7.0 : 0.0;
    final h = (teeth ? 15 : 6) + open * 17;
    final p = Path()
      ..moveTo(o.dx - w, o.dy - 3)
      ..quadraticBezierTo(o.dx, o.dy + 4, o.dx + w, o.dy - 3 - lift)
      ..quadraticBezierTo(o.dx + w * 0.8, o.dy + h, o.dx, o.dy + h + 3)
      ..quadraticBezierTo(o.dx - w * 0.84, o.dy + h, o.dx - w, o.dy - 3)
      ..close();
    c.drawPath(p, _ink);
    c.save();
    c.clipPath(p);
    if (open > 0.04) c.drawOval(Rect.fromCenter(center: o + Offset(0, h + 6), width: w * 1.2, height: 18), _p(const Color(0xFFE8357F)));
    if (teeth) {
      c.drawPath(Path()..moveTo(o.dx - w - 4, o.dy - 14)..lineTo(o.dx + w + 4, o.dy - 14)..lineTo(o.dx + w + 4, o.dy + 9 - lift * .7)..quadraticBezierTo(o.dx, o.dy + (open > 0.04 ? 14 : 24), o.dx - w - 4, o.dy + 9)..close(), _white);
      for (final x in [-0.62, -0.3, 0.02, 0.34, 0.66]) {
        c.drawLine(o + Offset(x * w, -12), o + Offset(x * w * 0.94, 20), _line(1.8, Mire.ink.withValues(alpha: 0.55)));
      }
    }
    c.restore();
    c.drawPath(p, outline);
  }

  // --- Costumes -------------------------------------------------------------------

  void _shoulders(Canvas c, double breath) {
    final base = Path()
      ..moveTo(18, 206)
      ..cubicTo(18, 172, 46, 160, 74, 157)
      ..lineTo(126, 157)
      ..cubicTo(154, 160, 182, 172, 182, 206)
      ..close();
    switch (hostId) {
      case 'josette':
        _shaded(c, base, Mire.green);
        for (final y in [176.0, 188.0]) {
          c.drawPath(Path()..moveTo(26, y + 8)..quadraticBezierTo(100, y - 8, 174, y + 8), _line(3, Mire.edge(Mire.green).withValues(alpha: .7)));
        }
        c.drawPath(Path()..moveTo(76, 154)..lineTo(100, 194)..lineTo(124, 154)..close(), _p(Mire.chalk));
      case 'kevin':
        _shaded(c, base, skinOf('kevin'));
        c.drawPath(Path()..moveTo(48, 206)..lineTo(58, 160)..quadraticBezierTo(100, 206, 142, 160)..lineTo(152, 206)..close(), _p(Mire.blue));
        c.drawPath(Path()..moveTo(58, 160)..quadraticBezierTo(100, 206, 142, 160), _line(4, Mire.yellow));
      case 'baronne':
        _shaded(c, base, const Color(0xFF6A3FD6));
      default:
        c.drawPath(base, _p(const Color(0xFF3D3363)));
        c.drawPath(Path()..moveTo(70, 156)..lineTo(100, 206)..lineTo(130, 156)..close(), _white);
        c.drawPath(Path()..moveTo(70, 155)..lineTo(56, 172)..lineTo(70, 178)..lineTo(94, 206)..lineTo(100, 204)..close(), _p(const Color(0xFF2A2148)));
        c.drawPath(Path()..moveTo(130, 155)..lineTo(144, 172)..lineTo(130, 178)..lineTo(106, 206)..lineTo(100, 204)..close(), _p(const Color(0xFF2A2148)));
    }
  }

  void _front(Canvas c, double breath) {
    switch (hostId) {
      case 'josette':
        for (var i = 0; i < 9; i++) {
          final a = math.pi * (0.12 + i * 0.095);
          c.drawCircle(Offset(100 + math.cos(a) * 33, 152 + math.sin(a) * 27), 5.4, _p(Mire.chalk));
          c.drawCircle(Offset(98.6 + math.cos(a) * 33, 150.6 + math.sin(a) * 27), 1.8, _p(Colors.white));
        }
      case 'kevin':
        c.drawPath(Path()..moveTo(74, 157)..quadraticBezierTo(82, 186, 98, 186)..moveTo(126, 157)..quadraticBezierTo(120, 184, 104, 186), _line(3.2));
        c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(98, 180, 22, 10), const Radius.circular(3)), _p(Mire.yellow));
        c.drawCircle(const Offset(98, 189), 9, _p(Mire.yellow));
        c.drawCircle(const Offset(98, 189), 3.6, _ink);
      case 'baronne':
        final ruff = Shapes.polar((a) => 40 + 5 * math.cos(16 * a), center: const Offset(0, 0));
        c.save();
        c.translate(100, 166);
        c.scale(1.18, 0.4);
        c.drawPath(ruff, _p(const Color(0xFFD9CDF6)));
        c.translate(0, -12);
        c.drawPath(ruff, _p(Mire.chalk));
        c.restore();
        c.drawCircle(const Offset(100, 181), 7, _p(Mire.cyan));
        c.drawCircle(const Offset(98, 179), 2.2, _white);
      default:
        c.save();
        c.translate(100, 167 + breath * 0.6);
        for (final s in [-1.0, 1.0]) {
          c.save();
          c.scale(s, 1);
          _shaded(c, Shapes.polygon(const [Offset(2, 0), Offset(31, -17), Offset(31, 17)], 7), Mire.yellow, dx: 0, dy: -6);
          c.drawLine(const Offset(12, 0), const Offset(21, -3), _line(2.4, Mire.edge(Mire.yellow)));
          c.restore();
        }
        c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 15, height: 17), const Radius.circular(5)), _p(const Color(0xFFE09A00)));
        c.restore();
    }
  }

  // --- Têtes ------------------------------------------------------------------------

  /// Tête de Victor, réutilisée dans le logo et l'icône.
  static final victorHead = Shapes.polygon(const [Offset(38, 44), Offset(162, 44), Offset(148, 160), Offset(52, 160)], 40);

  void _victor(Canvas c, double open, bool blink) {
    const skin = Mire.red;
    for (final x in [38.0, 162.0]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 104), width: 22, height: 32), _p(Mire.edge(skin)));
    }
    _shaded(c, victorHead, skin);
    // Banane gominée
    final quiff = Path()
      ..moveTo(36, 70)
      ..cubicTo(24, 40, 44, 16, 78, 20)
      ..cubicTo(92, -4, 142, -6, 162, 18)
      ..cubicTo(176, 34, 170, 58, 164, 70)
      ..cubicTo(158, 52, 140, 46, 118, 48)
      ..cubicTo(90, 52, 60, 46, 36, 70)
      ..close();
    c.drawPath(quiff, _p(const Color(0xFF3F3187)));
    c.save();
    c.clipPath(quiff);
    c.drawPath(Path.combine(PathOperation.difference, quiff, quiff.shift(const Offset(-5, -9))), _p(const Color(0xFF2A2060)));
    c.restore();
    c.drawPath(Path()..moveTo(88, 24)..cubicTo(102, 8, 132, 6, 148, 20), _line(5, const Color(0xFF7C6BD0)));
    c.drawPath(Path()..moveTo(102, 34)..cubicTo(114, 24, 134, 22, 148, 32), _line(4, const Color(0xFF7C6BD0)));
    _eyes(c, const Offset(76, 92), const Offset(124, 92), 14, 15, skin, blink, lid: 0.2);
    _brows(c, const Offset(75, 70), const Offset(125, 70), 17, 10, Mire.ink);
    c.drawPath(Path()..moveTo(98, 98)..quadraticBezierTo(110, 112, 97, 114), _line(4.4, Mire.edge(skin)));
    _mouth(c, const Offset(100, 128), 30, open);
    c.drawCircle(const Offset(142, 118), 3.4, _ink);
  }

  void _josette(Canvas c, double open, bool blink) {
    final skin = skinOf('josette');
    const hair = Color(0xFFF1ECFB), hairDark = Color(0xFFD3C8EC);
    c.drawCircle(const Offset(100, 12), 25, _p(hairDark));
    c.drawCircle(const Offset(98, 9), 24, _p(hair));
    c.drawPath(Path()..moveTo(84, 6)..quadraticBezierTo(98, -8, 112, 8), _line(3.4, hairDark));
    for (final o in const [Offset(46, 74), Offset(154, 74), Offset(56, 48), Offset(144, 48), Offset(80, 34), Offset(120, 34)]) {
      c.drawCircle(o, 25, _p(hair));
    }
    _shaded(c, Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(44, 46, 112, 116), const Radius.circular(54))), skin);
    c.save();
    c.clipPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(44, 46, 112, 116), const Radius.circular(54))));
    for (final o in const [Offset(58, 46), Offset(84, 38), Offset(116, 38), Offset(142, 46)]) {
      c.drawCircle(o, 20, _p(hair));
    }
    c.restore();
    for (final x in [62.0, 138.0]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 124), width: 24, height: 15), _p(Mire.pink.withValues(alpha: 0.75)));
    }
    _eyes(c, const Offset(76, 98), const Offset(124, 98), 11, 12, skin, blink, lid: 0.12);
    _brows(c, const Offset(76, 74), const Offset(124, 74), 10, 5, const Color(0xFF9A86C9));
    for (final x in [76.0, 124.0]) {
      c.drawCircle(Offset(x, 98), 21, _line(5, Mire.yellow));
      c.drawArc(Rect.fromCircle(center: Offset(x, 98), radius: 14), math.pi + .3, .7, false, _line(3, Colors.white.withValues(alpha: .7)));
    }
    c.drawLine(const Offset(97, 97), const Offset(103, 97), _line(5, Mire.yellow));
    c.drawPath(Path()..moveTo(55, 98)..quadraticBezierTo(34, 116, 48, 150), _line(2.6, Mire.yellow));
    c.drawPath(Path()..moveTo(145, 98)..quadraticBezierTo(166, 116, 152, 150), _line(2.6, Mire.yellow));
    _mouth(c, const Offset(100, 134), open > 0.04 ? 14 : 19, open, teeth: false);
  }

  void _kevin(Canvas c, double open, bool blink) {
    final skin = skinOf('kevin');
    // Pics de gel
    c.drawPath(Path()..moveTo(48, 60)..lineTo(42, 24)..lineTo(66, 34)..lineTo(74, 4)..lineTo(94, 26)..lineTo(112, -4)..lineTo(124, 26)..lineTo(148, 8)..lineTo(146, 34)..lineTo(166, 32)..lineTo(152, 62)..close(), Paint()
      ..color = const Color(0xFFFF8E2B)
      ..strokeJoin = StrokeJoin.round);
    final head = Shapes.polygon(const [Offset(46, 28), Offset(154, 28), Offset(160, 128), Offset(132, 164), Offset(68, 164), Offset(40, 128)], 24);
    for (final x in [42.0, 158.0]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 104), width: 20, height: 30), _p(Mire.edge(skin)));
    }
    _shaded(c, head, skin);
    c.save();
    c.clipPath(head);
    c.drawRect(const Rect.fromLTWH(30, 44, 140, 22), _p(Mire.chalk));
    c.drawRect(const Rect.fromLTWH(30, 50, 140, 5), _p(Mire.red));
    c.drawRect(const Rect.fromLTWH(30, 58, 140, 5), _p(Mire.blue));
    c.restore();
    c.drawPath(Path()..moveTo(150, 74)..cubicTo(158, 84, 158, 92, 151, 92)..cubicTo(144, 92, 143, 84, 150, 74)..close(), _p(Mire.cyan));
    _eyes(c, const Offset(78, 94), const Offset(122, 94), 13, 14, skin, blink);
    _brows(c, const Offset(77, 77), const Offset(123, 77), 13, 7.5, const Color(0xFFD96A0B));
    _mouth(c, const Offset(100, 124), 34, math.max(open, mood == HostMood.colere || mood == HostMood.choque ? 0 : 0.3));
    c.drawPath(Path()..moveTo(94, 157)..quadraticBezierTo(100, 152, 106, 157), _line(3.6, Mire.edge(skin)));
  }

  void _baronne(Canvas c, double open, bool blink) {
    final skin = skinOf('baronne');
    const hair = Mire.blue;
    final tower = Path()
      ..moveTo(44, 92)
      ..cubicTo(28, 60, 52, 44, 50, 18)
      ..cubicTo(50, -18, 74, -44, 104, -44)
      ..cubicTo(136, -44, 154, -18, 150, 16)
      ..cubicTo(148, 44, 172, 60, 156, 92)
      ..close();
    _shaded(c, tower, hair, dx: -8);
    for (final (y, s) in [(-20.0, 30.0), (2.0, 38.0), (24.0, 40.0)]) {
      c.drawPath(Path()..moveTo(100 - s, y + 8)..quadraticBezierTo(100, y - 10, 100 + s, y + 8), _line(4, const Color(0xFF6D7DFF)));
    }
    for (final (x, s) in [(42.0, -1.0), (158.0, 1.0)]) {
      c.drawCircle(Offset(x, 100), 13, _p(hair));
      c.drawCircle(Offset(x + s * 2, 120), 10, _p(hair));
    }
    _shaded(c, Path()..addOval(const Rect.fromLTWH(48, 38, 104, 126)), skin);
    c.save();
    c.translate(100, 40);
    c.rotate(0.1);
    c.drawPath(Shapes.polygon(const [Offset(-40, 10), Offset(-36, -8), Offset(-22, 0), Offset(-13, -18), Offset(0, -4), Offset(0, -28), Offset(0, -4), Offset(13, -18), Offset(22, 0), Offset(36, -8), Offset(40, 10)], 2), _p(Mire.yellow));
    c.drawPath(Shapes.polygon(const [Offset(-9, 0), Offset(0, -27), Offset(9, 0)], 2), _p(Mire.yellow));
    c.drawCircle(const Offset(0, -2), 5, _p(Mire.red));
    c.drawCircle(const Offset(-20, 4), 3, _p(Mire.cyan));
    c.drawCircle(const Offset(20, 4), 3, _p(Mire.cyan));
    c.restore();
    for (final x in [66.0, 134.0]) {
      c.drawCircle(Offset(x, 120), 10, _p(Mire.red.withValues(alpha: 0.4)));
    }
    _eyes(c, const Offset(80, 92), const Offset(122, 92), 11, 12, skin, blink, lid: 0.34);
    for (final (x, s) in [(80.0, -1.0), (122.0, 1.0)]) {
      if (mood == HostMood.fier) break;
      c.drawLine(Offset(x + s * 10, 86), Offset(x + s * 17, 81), _line(3.4));
      c.drawLine(Offset(x + s * 11, 91), Offset(x + s * 18, 89), _line(3));
    }
    _brows(c, const Offset(79, 71), const Offset(123, 69), 11, 3.8, Mire.ink);
    c.drawCircle(const Offset(122, 92), 19, _line(4.4, Mire.yellow));
    c.drawPath(Path()..moveTo(140, 98)..quadraticBezierTo(156, 122, 146, 152), _line(2.4, Mire.yellow));
    c.drawPath(Path()..moveTo(100, 98)..quadraticBezierTo(107, 110, 98, 111), _line(3.6, Mire.edge(skin)));
    _mouth(c, const Offset(100, 132), open > 0.04 ? 12 : 13, open, teeth: false, lips: Mire.red);
    c.drawCircle(const Offset(122, 128), 2.8, _ink);
  }

  @override
  bool shouldRepaint(HostPainter old) => old.hostId != hostId || old.mood != mood || old.talking != talking || old.idle != idle;
}
