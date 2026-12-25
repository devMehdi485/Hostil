import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/fx.dart';
import '../core/models.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';

/// Palette et épaisseurs partagées avec le serveur, qui redessine la toile pour l'IA.
const drawColors = [Mire.ink, Mire.red, Mire.yellow, Mire.green, Mire.cyan, Mire.blue, Mire.pink, Colors.white];
const drawWidths = [10.0, 22.0, 48.0];

const _maxStrokes = 220, _maxNumbers = 14000, _maxPerStroke = 1200;

/// Dessin d'une toile de 1000 × 1000. `progress` rejoue les traits dans l'ordre.
class StrokesPainter extends CustomPainter {
  StrokesPainter(this.strokes, {this.progress = 1, super.repaint, this.live});
  final List<Stroke> strokes;
  final double progress;
  final Animation<double>? live;

  static void paintAll(Canvas canvas, Size size, List<Stroke> strokes, double progress) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(size.width / 1000);
    final total = strokes.fold(0, (n, s) => n + s.points.length ~/ 2);
    var budget = (total * progress).ceil();
    for (final s in strokes) {
      if (budget <= 0) break;
      final n = math.min(budget, s.points.length ~/ 2);
      budget -= n;
      if (n == 0) continue;
      final p = s.points;
      final paint = Paint()
        ..color = drawColors[s.color]
        ..strokeWidth = drawWidths[s.width]
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      if (n == 1) {
        canvas.drawCircle(Offset(p[0].toDouble(), p[1].toDouble()), drawWidths[s.width] / 2, Paint()..color = drawColors[s.color]);
        continue;
      }
      final path = Path()..moveTo(p[0].toDouble(), p[1].toDouble());
      for (var i = 1; i < n - 1; i++) {
        final x = p[i * 2].toDouble(), y = p[i * 2 + 1].toDouble();
        path.quadraticBezierTo(x, y, (x + p[i * 2 + 2]) / 2, (y + p[i * 2 + 3]) / 2);
      }
      path.lineTo(p[n * 2 - 2].toDouble(), p[n * 2 - 1].toDouble());
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) => paintAll(canvas, size, strokes, live?.value ?? progress);

  @override
  bool shouldRepaint(StrokesPainter old) => old.strokes != strokes || old.progress != progress;
}

/// La toile en cours : elle survit aux coupures de réseau, car rien n'est envoyé avant la fin.
class DrawController extends ChangeNotifier {
  final strokes = <Stroke>[];
  int color = 0, width = 1;
  Stroke? _current;

  bool get isEmpty => strokes.isEmpty;
  int get _numbers => strokes.fold(0, (n, s) => n + s.points.length);

  void pick({int? color, int? width}) {
    this.color = color ?? this.color;
    this.width = width ?? this.width;
    notifyListeners();
  }

  void down(Offset p) {
    if (strokes.length >= _maxStrokes || _numbers >= _maxNumbers - 4) return;
    _current = Stroke(color, width, [p.dx.round(), p.dy.round()]);
    strokes.add(_current!);
    notifyListeners();
  }

  void move(Offset p) {
    final s = _current;
    if (s == null) return;
    if (s.points.length >= _maxPerStroke - 2) {
      // Trait trop long : on enchaîne sur un nouveau sans que la main le sente.
      _current = null;
      return down(p);
    }
    final x = p.dx.round().clamp(-60, 1060), y = p.dy.round().clamp(-60, 1060);
    final dx = x - s.points[s.points.length - 2], dy = y - s.points.last;
    if (dx * dx + dy * dy < 40 || _numbers >= _maxNumbers) return;
    s.points.addAll([x, y]);
    notifyListeners();
  }

  void up() => _current = null;

  void undo() {
    if (strokes.isEmpty) return;
    strokes.removeLast();
    notifyListeners();
  }

  void clear() {
    strokes.clear();
    notifyListeners();
  }
}

class Easel extends StatelessWidget {
  const Easel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Block(
        color: Colors.white,
        edge: Mire.ink.withValues(alpha: 0.45),
        depth: 6,
        padding: EdgeInsets.zero,
        child: ClipRRect(borderRadius: BorderRadius.circular(HRadius.m), child: child),
      );
}

class DrawPad extends StatelessWidget {
  const DrawPad(this.controller, {super.key, required this.size});
  final DrawController controller;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Toile de dessin',
        child: Easel(
          child: Listener(
            onPointerDown: (e) => controller.down(e.localPosition * (1000 / size)),
            onPointerMove: (e) => controller.move(e.localPosition * (1000 / size)),
            onPointerUp: (_) => controller.up(),
            onPointerCancel: (_) => controller.up(),
            child: GestureDetector(
              // Garde le geste pour la toile : la page ne doit pas défiler sous le doigt.
              onVerticalDragUpdate: (_) {},
              onHorizontalDragUpdate: (_) {},
              child: RepaintBoundary(child: CustomPaint(size: Size.square(size), painter: StrokesPainter(controller.strokes, repaint: controller))),
            ),
          ),
        ),
      );
}

class DrawTools extends StatelessWidget {
  const DrawTools(this.controller, {super.key});
  final DrawController controller;

  static const _names = ['Noir', 'Rouge', 'Jaune', 'Vert', 'Cyan', 'Bleu', 'Rose', 'Gomme'];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Column(children: [
          Row(children: [
            for (var i = 0; i < 8; i++)
              Expanded(
                child: Pressable(
                  label: _names[i],
                  selected: controller.color == i,
                  sound: Sfx.pop,
                  onTap: () => controller.pick(color: i),
                  builder: (context, p) => SizedBox(
                    height: 44,
                    child: Center(
                      child: AnimatedContainer(
                        duration: HMotion.quick,
                        width: controller.color == i ? 38 : 29, height: controller.color == i ? 38 : 29,
                        decoration: BoxDecoration(color: drawColors[i], borderRadius: BorderRadius.circular(controller.color == i ? 12 : 10), border: Border.all(color: controller.color == i ? Mire.chalk : Mire.ink.withValues(alpha: 0.35), width: controller.color == i ? 4 : 2)),
                        child: i == 7 ? const Center(child: GlyphIcon(Glyph.close, size: 13, color: Mire.ink)) : null,
                      ),
                    ),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TapBlock(
                  label: ['Trait fin', 'Trait moyen', 'Trait épais'][i],
                  selected: controller.width == i,
                  onTap: () => controller.pick(width: i),
                  color: controller.width == i ? Mire.ink : Mire.chalk,
                  edge: Mire.ink.withValues(alpha: 0.5),
                  depth: 4, radius: HRadius.s, padding: EdgeInsets.zero,
                  child: SizedBox(width: 46, height: 40, child: Center(child: Container(width: [6.0, 12.0, 21.0][i], height: [6.0, 12.0, 21.0][i], decoration: BoxDecoration(color: controller.width == i ? Mire.chalk : Mire.ink, shape: BoxShape.circle)))),
                ),
              ),
            const Spacer(),
            IconBlock(Glyph.undo, label: 'Annuler le dernier trait', color: Mire.chalk, onTap: controller.isEmpty ? null : controller.undo),
            const SizedBox(width: 8),
            IconBlock(Glyph.trash, label: 'Tout effacer', color: Mire.chalk, onTap: controller.isEmpty ? null : controller.clear),
          ]),
        ]),
      );
}
