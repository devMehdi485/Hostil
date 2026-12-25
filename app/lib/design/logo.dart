import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'host_figure.dart';
import 'tokens.dart';

/// HOSTIL : la tête de Victor remplace le O.
class Logo extends StatefulWidget {
  const Logo({super.key, this.height = 64, this.color, this.edge, this.plate = false, this.entrance = false});

  /// Hauteur des lettres.
  final double height;
  final Color? color, edge;

  /// Pose le logo sur une plaque d'encre, pour les fonds colorés.
  final bool plate;

  /// Joue l'arrivée des lettres, une par une.
  final bool entrance;

  @override
  State<Logo> createState() => _LogoState();
}

class _LogoState extends State<Logo> with TickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100), value: widget.entrance ? 0 : 1);
  late final _life = AnimationController(vsync: this, duration: const Duration(milliseconds: 5200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.calm) {
      _in.value = 1;
      _life.stop();
    } else {
      if (_in.value < 1) _in.forward();
      if (!_life.isAnimating) _life.repeat();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? (widget.plate ? Mire.chalk : context.c.text);
    final logo = Semantics(
      label: 'Hostil',
      child: CustomPaint(
        size: LogoPainter.sizeFor(widget.height),
        painter: LogoPainter(color: color, edge: widget.edge ?? (widget.plate ? const Color(0xFF6A5AA8) : context.c.dark ? const Color(0xFF5A4B96) : const Color(0xFFB7A6E6)), entrance: _in, life: _life),
      ),
    );
    if (!widget.plate) return logo;
    final h = widget.height;
    return DecoratedBox(
      decoration: BoxDecoration(color: Mire.ink, borderRadius: BorderRadius.circular(h * 0.36), boxShadow: [BoxShadow(color: Mire.ink.withValues(alpha: 0.35), offset: Offset(0, h * 0.1))]),
      child: Padding(padding: EdgeInsets.fromLTRB(h * 0.36, h * 0.3, h * 0.36, h * 0.3), child: logo),
    );
  }
}

class LogoPainter extends CustomPainter {
  LogoPainter({required this.color, required this.edge, this.entrance, this.life}) : super(repaint: Listenable.merge([entrance, life]));

  final Color color, edge;
  final Animation<double>? entrance, life;

  // Mesures de Rammetto One rapportées à une hauteur de capitale de 1.
  static const _em = 1.36, _head = 1.12;
  static const _letters = ['H', '', 'S', 'T', 'I', 'L'];

  static TextPainter _glyph(String s, double height, Color c) => TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontFamily: 'Rammetto', fontSize: height * _em, height: 1, color: c)),
        textDirection: TextDirection.ltr,
      )..layout();

  static double _gap(double h) => -h * 0.035;

  static Size sizeFor(double h) {
    var w = 0.0;
    for (final l in _letters) {
      w += (l.isEmpty ? h * _head : _glyph(l, h, Mire.ink).width) + _gap(h);
    }
    return Size(w - _gap(h), h * 1.1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height / 1.1;
    var x = 0.0;
    for (var i = 0; i < 6; i++) {
      final t = entrance == null ? 1.0 : ((entrance!.value - i * 0.1) / 0.5).clamp(0.0, 1.0);
      final pop = Curves.easeOutBack.transform(t);
      final l = _letters[i];
      final width = l.isEmpty ? h * _head : _glyph(l, h, color).width;
      if (t > 0) {
        canvas.save();
        final foot = Offset(x + width / 2, h);
        canvas.translate(foot.dx, foot.dy + (1 - pop) * h * 0.9);
        canvas.scale(1, 0.4 + 0.6 * pop);
        canvas.translate(-foot.dx, -foot.dy);
        if (l.isEmpty) {
          _face(canvas, Offset(x + width / 2, h * 0.5), h);
        } else {
          for (final (c, dy) in [(edge, 0.085), (color, 0.0)]) {
            final g = _glyph(l, h, c);
            final base = g.computeDistanceToActualBaseline(TextBaseline.alphabetic);
            g.paint(canvas, Offset(x, h - base + h * dy));
          }
        }
        canvas.restore();
      }
      x += width + _gap(h);
    }
  }

  void _face(Canvas canvas, Offset center, double h) {
    final v = life?.value ?? 0;
    canvas.save();
    // La tête dépasse un peu des lettres : elle prend toute la place, évidemment.
    canvas.translate(center.dx, center.dy + h * 0.02);
    canvas.rotate(math.sin(v * 2 * math.pi) * 0.05 - 0.04);
    canvas.scale(h / 146);
    canvas.translate(-100, -82);
    HostPainter('victor', HostMood.moqueur, idle: life).paintHead(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(LogoPainter old) => old.color != color || old.edge != edge;
}
