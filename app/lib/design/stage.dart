import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import 'tokens.dart';

/// Fond et marges de tous les écrans. Neutre, ou aux couleurs d'un mode de manche.
class Stage extends StatelessWidget {
  const Stage({super.key, required this.child, this.color, this.mode, this.footer, this.safeTop = true, this.maxWidth = 560, this.resize = true, this.safeBottom = true});

  final Widget child;

  /// Couleur pleine. Si `mode` est donné, son motif se dessine par-dessus.
  final Color? color;
  final Mode? mode;

  /// Reste collé en bas, au-dessus du clavier.
  final Widget? footer;

  /// Faux pour les listes, qui défilent sous la barre de navigation.
  final bool safeBottom;
  final bool safeTop, resize;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final base = color ?? c.stage;
    final darkBar = color == null ? !c.dark : Mire.on(color!) == Mire.ink;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (darkBar ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: darkBar ? Brightness.dark : Brightness.light,
        systemNavigationBarContrastEnforced: false,
      ),
      child: Scaffold(
        resizeToAvoidBottomInset: resize,
        backgroundColor: base,
        body: Stack(fit: StackFit.expand, children: [
          StagePattern(color: color == null ? c.stageRay : Color.lerp(base, darkBar ? Colors.white : Colors.white, darkBar ? 0.16 : 0.09)!, mode: color == null ? null : mode),
          SafeArea(
            top: safeTop,
            bottom: safeBottom,
            minimum: EdgeInsets.only(bottom: safeBottom ? 14 : 0),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: footer == null
                    ? child
                    : Column(children: [
                        Expanded(child: child),
                        Padding(padding: const EdgeInsets.fromLTRB(HSpace.gutter, 8, HSpace.gutter, 0), child: footer),
                      ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Motif de décor ton sur ton. Il dérive très lentement.
class StagePattern extends StatefulWidget {
  const StagePattern({super.key, required this.color, this.mode});
  final Color color;
  final Mode? mode;

  @override
  State<StagePattern> createState() => _StagePatternState();
}

class _StagePatternState extends State<StagePattern> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 26));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.calm || widget.mode == null) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(size: Size.infinite, painter: _PatternPainter(widget.color, widget.mode, _c)));
}

class _PatternPainter extends CustomPainter {
  _PatternPainter(this.color, this.mode, this.t) : super(repaint: t);
  final Color color;
  final Mode? mode;
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final fill = Paint()..color = color;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;

    if (mode == null) {
      // Projecteurs : larges faisceaux qui partent du haut du plateau.
      final o = Offset(size.width * 0.5, -size.height * 0.12);
      final reach = size.height * 1.5;
      for (var i = -4; i <= 4; i += 2) {
        final a = math.pi / 2 + i * 0.17;
        canvas.drawPath(
          Path()
            ..moveTo(o.dx, o.dy)
            ..lineTo(o.dx + math.cos(a - 0.085) * reach, o.dy + math.sin(a - 0.085) * reach)
            ..lineTo(o.dx + math.cos(a + 0.085) * reach, o.dy + math.sin(a + 0.085) * reach)
            ..close(),
          fill,
        );
      }
      return;
    }
    if (mode == Mode.debate) {
      // Deux camps : des bandes en diagonale qui avancent.
      const w = 74.0;
      final shift = t.value * w * 2 * 4;
      for (var x = -size.height - w * 2 + shift % (w * 2); x < size.width + w; x += w * 2) {
        canvas.drawPath(Path()..moveTo(x, size.height)..lineTo(x + size.height, 0)..lineTo(x + size.height + w, 0)..lineTo(x + w, size.height)..close(), fill);
      }
      return;
    }
    // Les autres modes : un semis en quinconce.
    const cell = 118.0;
    final dy = t.value * cell * 2 * 3;
    for (var row = -2; row * cell < size.height + cell * 2; row++) {
      for (var col = -1; col * cell < size.width + cell; col++) {
        final o = Offset(col * cell + (row.isEven ? 0 : cell / 2) + 20, row * cell + dy % (cell * 2) - cell);
        canvas.save();
        canvas.translate(o.dx, o.dy);
        canvas.rotate(((row * 7 + col * 13) % 5 - 2) * 0.12);
        switch (mode!) {
          case Mode.quiz:
            canvas.drawPath(Path()..moveTo(-13, -12)..cubicTo(-13, -34, 17, -34, 17, -12)..cubicTo(17, 2, 1, 0, 1, 14), line);
            canvas.drawCircle(const Offset(1, 30), 6, fill);
          case Mode.punchline:
            canvas.drawPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-28, -22, 56, 38), const Radius.circular(14)))..addPath(Path()..moveTo(-16, 12)..lineTo(-20, 32)..lineTo(2, 14)..close(), Offset.zero), fill);
          case Mode.who:
            canvas.drawPath(Path()..moveTo(-30, 0)..quadraticBezierTo(0, -32, 30, 0)..quadraticBezierTo(0, 32, -30, 0)..close(), line);
            canvas.drawCircle(Offset.zero, 9, fill);
          case Mode.draw:
            canvas.drawPath(Path()..moveTo(-34, 8)..cubicTo(-22, -24, -14, 26, 0, 0)..cubicTo(10, -22, 20, 22, 34, -6), line);
          case Mode.bluff:
            canvas.drawPath(Path()..moveTo(0, -28)..lineTo(24, 0)..lineTo(0, 28)..lineTo(-24, 0)..close(), fill);
          case Mode.debate:
            break;
        }
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_PatternPainter old) => old.color != color || old.mode != mode;
}

/// Occupe tout l'écran quand il y a la place, défile quand il n'y en a pas.
class FillScroll extends StatelessWidget {
  const FillScroll({super.key, required this.child, this.padding = const EdgeInsets.symmetric(horizontal: HSpace.gutter)});
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [SliverPadding(padding: padding, sliver: SliverFillRemaining(hasScrollBody: false, child: child))],
      );
}
