import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/fx.dart';
import 'host_figure.dart';
import 'tokens.dart';

// --- Gestes ---------------------------------------------------------------------

/// Tout ce qui se touche s'enfonce, vibre et fait un petit bruit.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.builder, this.onTap, this.onLongPress, this.label, this.selected, this.sound = Sfx.tap});

  final Widget Function(BuildContext context, double pressed) builder;
  final VoidCallback? onTap, onLongPress;
  final String? label;
  final bool? selected;
  final Sfx? sound;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> with SingleTickerProviderStateMixin {
  late final _press = AnimationController(vsync: this, duration: const Duration(milliseconds: 70), reverseDuration: const Duration(milliseconds: 220));

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.label,
      excludeSemantics: widget.label != null,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _press.forward() : null,
        onTapCancel: () => _press.reverse(),
        onTapUp: (_) => _press.reverse(),
        onTap: enabled
            ? () {
                if (widget.sound != null) Fx.play(widget.sound!, volume: 0.6);
                Fx.buzz(Buzz.light);
                widget.onTap!();
              }
            : null,
        onLongPress: widget.onLongPress,
        child: AnimatedBuilder(
          animation: _press,
          builder: (context, _) => widget.builder(context, Curves.easeOut.transform(_press.value)),
        ),
      ),
    );
  }
}

/// Bloc plein avec une tranche visible en bas : la matière de base de toute l'interface.
class Block extends StatelessWidget {
  const Block({super.key, required this.child, this.color, this.edge, this.radius = HRadius.m, this.depth = 5, this.pressed = 0, this.padding = const EdgeInsets.all(HSpace.m), this.border});

  final Widget child;
  final Color? color, edge, border;
  final double radius, depth, pressed;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final face = color ?? context.c.card;
    final under = edge ?? (color == null ? context.c.cardEdge : Mire.edge(face));
    final sink = depth * 0.8 * pressed;
    return Padding(
      padding: EdgeInsets.only(top: sink),
      child: DecoratedBox(
        decoration: BoxDecoration(color: under, borderRadius: BorderRadius.circular(radius)),
        child: Padding(
          padding: EdgeInsets.only(bottom: depth - sink),
          child: DecoratedBox(
            decoration: BoxDecoration(color: face, borderRadius: BorderRadius.circular(radius), border: border == null ? null : Border.all(color: border!, width: 3)),
            child: Padding(padding: padding, child: child),
          ),
        ),
      ),
    );
  }
}

/// Bloc cliquable.
class TapBlock extends StatelessWidget {
  const TapBlock({super.key, required this.child, this.onTap, this.onLongPress, this.color, this.edge, this.border, this.radius = HRadius.m, this.depth = 5, this.padding = const EdgeInsets.all(HSpace.m), this.label, this.selected, this.sound = Sfx.tap});

  final Widget child;
  final VoidCallback? onTap, onLongPress;
  final Color? color, edge, border;
  final double radius, depth;
  final EdgeInsetsGeometry padding;
  final String? label;
  final bool? selected;
  final Sfx? sound;

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        onLongPress: onLongPress,
        label: label,
        selected: selected,
        sound: sound,
        builder: (context, p) => Block(color: color, edge: edge, border: border, radius: radius, depth: depth, pressed: p, padding: padding, child: child),
      );
}

enum ShowButtonKind { primary, plain, small }

class ShowButton extends StatelessWidget {
  const ShowButton(this.text, {super.key, this.onTap, this.color, this.icon, this.busy = false, this.kind = ShowButtonKind.primary, this.sound = Sfx.tap});

  final Sfx sound;

  final String text;
  final VoidCallback? onTap;
  final Color? color;
  final Glyph? icon;
  final bool busy;
  final ShowButtonKind kind;

  @override
  Widget build(BuildContext context) {
    final off = onTap == null && !busy;
    final face = off ? context.c.line : color ?? (kind == ShowButtonKind.primary ? Mire.red : context.c.card);
    final neutral = face == context.c.card || face == context.c.field;
    final ink = off ? context.c.soft : neutral ? context.c.text : Mire.on(face);
    final small = kind == ShowButtonKind.small;
    return Pressable(
      onTap: busy ? null : onTap,
      label: busy ? '$text, en cours' : text,
      sound: sound,
      builder: (context, p) => Block(
        color: face,
        edge: off || neutral ? context.c.cardEdge : null,
        radius: small ? HRadius.s : HRadius.m,
        depth: small ? 4 : 6,
        pressed: p,
        padding: EdgeInsets.symmetric(horizontal: small ? 14 : 20, vertical: small ? 9 : 0),
        child: SizedBox(
          height: small ? 24 : 56,
          child: Center(
            widthFactor: small ? 1 : null,
            child: busy
                ? Dots(color: ink)
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (icon != null) ...[GlyphIcon(icon!, size: small ? 18 : 24, color: ink), SizedBox(width: small ? 7 : 10)],
                      Text(text, maxLines: 1, style: HType.show(small ? 14 : 18.5, color: ink)),
                    ]),
                  ),
          ),
        ),
      ),
    );
  }
}

class IconBlock extends StatelessWidget {
  const IconBlock(this.icon, {super.key, required this.label, this.onTap, this.color, this.size = 46});

  final Glyph icon;
  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => TapBlock(
        onTap: onTap,
        label: label,
        color: color,
        radius: HRadius.s,
        depth: 4,
        padding: EdgeInsets.zero,
        child: SizedBox.square(dimension: size - 4, child: Center(child: GlyphIcon(icon, size: size * 0.48, color: color == null ? context.c.text : Mire.on(color!)))),
      );
}

/// Trois points qui sautent : le chargement façon Hostil.
class Dots extends StatefulWidget {
  const Dots({super.key, this.color, this.size = 9});
  final Color? color;
  final double size;

  @override
  State<Dots> createState() => _DotsState();
}

class _DotsState extends State<Dots> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 3; i++)
            Transform.translate(
              offset: Offset(0, -math.max(0, math.sin((_c.value - i * 0.14) * 2 * math.pi)) * widget.size * 0.9),
              child: Container(
                width: widget.size, height: widget.size,
                margin: EdgeInsets.symmetric(horizontal: widget.size * 0.28),
                decoration: BoxDecoration(color: widget.color ?? context.c.text, shape: BoxShape.circle),
              ),
            ),
        ]),
      );
}

// --- Entrées en scène ---------------------------------------------------------------

/// Fait entrer un élément avec un rebond, après un délai.
class Appear extends StatefulWidget {
  const Appear({super.key, required this.child, this.delay = 0, this.from = const Offset(0, 26), this.scale = 0.94, this.turn = 0, this.sound, this.duration = const Duration(milliseconds: 460)});

  final Widget child;

  /// Délai en millisecondes.
  final int delay;
  final Offset from;
  final double scale, turn;
  final Sfx? sound;
  final Duration duration;

  @override
  State<Appear> createState() => _AppearState();
}

class _AppearState extends State<Appear> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration);
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timer != null || _c.value > 0) return;
    if (context.calm) {
      _c.value = 1;
      return;
    }
    _timer = Timer(Duration(milliseconds: widget.delay), () {
      if (!mounted) return;
      _c.forward();
      if (widget.sound != null) Fx.play(widget.sound!, volume: 0.7);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: widget.child,
        builder: (context, child) {
          final v = HMotion.pop.transform(_c.value);
          return Opacity(
            opacity: (_c.value * 2.4).clamp(0, 1),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.translationValues(widget.from.dx * (1 - v), widget.from.dy * (1 - v), 0)
                ..rotateZ(widget.turn * (1 - v))
                ..scaleByDouble(widget.scale + (1 - widget.scale) * v, widget.scale + (1 - widget.scale) * v, 1, 1),
              child: child,
            ),
          );
        },
      );
}

/// Nombre qui défile jusqu'à sa valeur.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, required this.style, this.from = 0, this.prefix = '', this.suffix = '', this.duration = const Duration(milliseconds: 900)});
  final int value, from;
  final TextStyle style;
  final String prefix, suffix;
  final Duration duration;

  static String format(int n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}\u202f');

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: context.calm ? value.toDouble() : from.toDouble(), end: value.toDouble()),
        duration: duration,
        curve: Curves.easeOutQuart,
        builder: (context, v, _) => Text('$prefix${format(v.round())}$suffix', style: style, maxLines: 1),
      );
}

/// Titre sur une ligne, réduit si l'écran est étroit.
class FitText extends StatelessWidget {
  const FitText(this.text, {super.key, required this.style, this.align = Alignment.center});
  final String text;
  final TextStyle style;
  final Alignment align;

  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, alignment: align, child: Text(text, style: style, maxLines: 1, softWrap: false));
}

// --- Mire --------------------------------------------------------------------------------

/// Les six barres. Statiques en décor, animées pendant un chargement ou une coupure.
class MireBars extends StatefulWidget {
  const MireBars({super.key, this.height = 10, this.live = false, this.radius = 5});
  final double height, radius;
  final bool live;

  @override
  State<MireBars> createState() => _MireBarsState();
}

class _MireBarsState extends State<MireBars> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  @override
  void initState() {
    super.initState();
    if (widget.live) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: widget.height,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 6; i++)
              Expanded(
                child: FractionallySizedBox(
                  heightFactor: widget.live ? 0.35 + 0.65 * (0.5 + 0.5 * math.sin((_c.value - i / 7) * 2 * math.pi)) : 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Mire.bars[i],
                      borderRadius: widget.live
                          ? BorderRadius.circular(widget.radius)
                          : BorderRadius.horizontal(left: Radius.circular(i == 0 ? widget.radius : 0), right: Radius.circular(i == 5 ? widget.radius : 0)),
                    ),
                    child: widget.live ? const SizedBox.expand() : null,
                  ),
                ),
              ),
          ]),
        ),
      );
}

/// Transition signature : les barres de la mire montent, couvrent l'écran, puis s'effacent.
class BarsWipe extends StatefulWidget {
  const BarsWipe({super.key, required this.trigger, required this.child, this.enabled = true});

  /// Chaque nouvelle valeur déclenche le passage, l'ancien contenu restant visible jusqu'à mi-course.
  final Object trigger;
  final bool enabled;
  final Widget child;

  @override
  State<BarsWipe> createState() => _BarsWipeState();
}

class _BarsWipeState extends State<BarsWipe> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 880), value: 1);
  late Widget _shown = widget.child;
  bool _swapped = true;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      if (!_swapped && _c.value >= 0.5) setState(() => _swapped = true);
    });
  }

  @override
  void didUpdateWidget(BarsWipe old) {
    super.didUpdateWidget(old);
    if (old.trigger != widget.trigger && widget.enabled && !context.calm) {
      _shown = old.child;
      _swapped = false;
      _c.forward(from: 0);
      Fx.play(Sfx.whoosh, volume: 0.5);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        _swapped ? widget.child : _shown,
        IgnorePointer(child: CustomPaint(painter: WipePainter(_c))),
      ]);
}

class WipePainter extends CustomPainter {
  WipePainter(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    if (t.value >= 1) return;
    final w = size.width / 6;
    for (var i = 0; i < 6; i++) {
      final v = (t.value * 1.5 - i * 0.1);
      final rise = Curves.easeInOutCubic.transform((v / 0.5).clamp(0, 1));
      final leave = Curves.easeInOutCubic.transform(((v - 0.5) / 0.5).clamp(0, 1));
      final top = size.height * (1 - rise), bottom = size.height * (1 - leave);
      if (bottom > top) canvas.drawRect(Rect.fromLTRB(i * w - 0.5, top, (i + 1) * w + 0.5, bottom), Paint()..color = Mire.bars[i]);
    }
  }

  @override
  bool shouldRepaint(WipePainter old) => false;
}

// --- Parole ---------------------------------------------------------------------------------

/// Texte qui s'écrit au rythme de la parole. `onDone` signale la fin.
class Typed extends StatefulWidget {
  const Typed(this.text, {super.key, required this.style, this.onDone, this.perChar = 22, this.align = TextAlign.start});
  final String text;
  final TextStyle style;
  final VoidCallback? onDone;

  /// Millisecondes par lettre.
  final int perChar;
  final TextAlign align;

  @override
  State<Typed> createState() => _TypedState();
}

class _TypedState extends State<Typed> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: _length);

  Duration get _length => Duration(milliseconds: math.max(1, widget.text.length * widget.perChar));

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      // Après l'image en cours : en mode calme, la fin arrive pendant la construction.
      if (s == AnimationStatus.completed) WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDone?.call());
    });
  }

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    context.calm ? _c.value = 1 : _c.forward();
  }

  @override
  void didUpdateWidget(Typed old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) {
      _c.duration = _length;
      context.calm ? _c.value = 1 : _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: widget.text,
        liveRegion: true,
        excludeSemantics: true,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final n = (widget.text.length * _c.value).round();
            // La fin reste présente mais invisible : la bulle ne change pas de taille en cours de route.
            return Text.rich(
              TextSpan(children: [TextSpan(text: widget.text.substring(0, n)), TextSpan(text: widget.text.substring(n), style: const TextStyle(color: Colors.transparent))]),
              style: widget.style,
              textAlign: widget.align,
            );
          },
        ),
      );
}

class Bubble extends StatelessWidget {
  const Bubble({super.key, required this.child, this.tail = const Offset(0.2, 1), this.color, this.padding = const EdgeInsets.fromLTRB(18, 14, 18, 15)});

  final Widget child;

  /// Position de la pointe : (0..1, 0 = en haut, 1 = en bas) ou (0 ou 1, 0.5) sur les côtés.
  final Offset tail;
  final Color? color;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _BubblePainter(color ?? context.c.card, color == null ? context.c.cardEdge : Mire.edge(color!), tail),
        child: Padding(padding: padding, child: child),
      );
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.color, this.edge, this.tail);
  final Color color, edge;
  final Offset tail;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(HRadius.m)));
    final p = Path();
    if (tail.dy == 0 || tail.dy == 1) {
      final x = (size.width * tail.dx).clamp(26.0, size.width - 26), y = size.height * tail.dy, s = tail.dy == 1 ? 1.0 : -1.0;
      p
        ..moveTo(x - 12, y - 3 * s)
        ..quadraticBezierTo(x - 2, y + 4 * s, x - 6, y + 15 * s)
        ..quadraticBezierTo(x + 8, y + 9 * s, x + 14, y - 3 * s)
        ..close();
    } else {
      final x = size.width * tail.dx, y = size.height * tail.dy, s = tail.dx == 0 ? -1.0 : 1.0;
      p
        ..moveTo(x - 3 * s, y - 10)
        ..quadraticBezierTo(x + 5 * s, y, x + 15 * s, y + 4)
        ..quadraticBezierTo(x + 6 * s, y + 13, x - 3 * s, y + 13)
        ..close();
    }
    final shape = Path.combine(PathOperation.union, box, p);
    canvas.drawPath(shape.shift(const Offset(0, 5)), Paint()..color = edge);
    canvas.drawPath(shape, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.color != color || old.tail != tail || old.edge != edge;
}

/// L'animateur et sa bulle, côte à côte. Il parle tant que le texte s'écrit.
class HostTalk extends StatefulWidget {
  const HostTalk({super.key, required this.hostId, required this.text, this.mood = HostMood.moqueur, this.size = 104, this.fontSize = 16.5, this.perChar = 22});
  final String hostId, text;
  final HostMood mood;
  final double size, fontSize;
  final int perChar;

  @override
  State<HostTalk> createState() => _HostTalkState();
}

class _HostTalkState extends State<HostTalk> {
  late bool _talking = widget.text.isNotEmpty;

  @override
  void didUpdateWidget(HostTalk old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _talking = widget.text.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        HostFigure(widget.hostId, size: widget.size, mood: widget.mood, talking: _talking),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: widget.size * 0.22),
            child: AnimatedSize(
              duration: HMotion.quick,
              alignment: Alignment.bottomLeft,
              child: widget.text.isEmpty
                  ? const SizedBox(width: double.infinity)
                  : Bubble(
                      tail: const Offset(0, 0.62),
                      child: Typed(
                        widget.text,
                        perChar: widget.perChar,
                        style: HType.text(widget.fontSize, weight: 600, color: context.c.text),
                        onDone: () {
                          if (mounted) setState(() => _talking = false);
                        },
                      ),
                    ),
            ),
          ),
        ),
      ]);
}

// --- Confettis ---------------------------------------------------------------------------------

/// Pluie de confettis aux couleurs de la mire. Chaque valeur de `burst` en relance une.
class Confetti extends StatefulWidget {
  const Confetti({super.key, required this.child, this.burst = 0, this.count = 120, this.origin = const Alignment(0, -0.2)});
  final Widget child;
  final int burst, count;
  final Alignment origin;

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600), value: 1);
  List<_Flake> _flakes = const [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.burst > 0 && _flakes.isEmpty) _fire();
  }

  @override
  void didUpdateWidget(Confetti old) {
    super.didUpdateWidget(old);
    if (old.burst != widget.burst && widget.burst > 0) _fire();
  }

  void _fire() {
    if (context.calm) return;
    final r = math.Random();
    _flakes = [for (var i = 0; i < widget.count; i++) _Flake(r)];
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.passthrough, children: [
        widget.child,
        Positioned.fill(child: IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _ConfettiPainter(_c, _flakes, widget.origin))))),
      ]);
}

class _Flake {
  _Flake(math.Random r)
      : angle = -math.pi / 2 + (r.nextDouble() - 0.5) * 2.5,
        speed = 0.5 + r.nextDouble() * 1.1,
        spin = (r.nextDouble() - 0.5) * 22,
        size = 7 + r.nextDouble() * 9,
        sway = r.nextDouble() * 6.28,
        shape = r.nextInt(3),
        color = Mire.bars[r.nextInt(6)];
  final double angle, speed, spin, size, sway;
  final int shape;
  final Color color;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.flakes, this.origin) : super(repaint: t);
  final Animation<double> t;
  final List<_Flake> flakes;
  final Alignment origin;

  @override
  void paint(Canvas canvas, Size size) {
    if (t.value >= 1) return;
    final s = t.value * 3.6, o = origin.alongSize(size);
    for (final f in flakes) {
      // Départ explosif freiné par l'air, puis chute qui ondule.
      final reach = size.height * 0.62 * f.speed * (1 - math.exp(-3.2 * s)) / 1.4;
      final x = o.dx + math.cos(f.angle) * reach * 0.8 + math.sin(s * 3 + f.sway) * 14;
      final y = o.dy + math.sin(f.angle) * reach + size.height * 0.16 * s * s;
      if (y > size.height + 20) continue;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(f.spin * s * 0.35);
      canvas.scale(1, math.cos(f.spin * s * 0.6).abs() * 0.85 + 0.15);
      final paint = Paint()..color = f.color.withValues(alpha: ((3.5 - s) * 2).clamp(0, 1));
      switch (f.shape) {
        case 0:
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: f.size, height: f.size * 0.6), paint);
        case 1:
          canvas.drawCircle(Offset.zero, f.size * 0.42, paint);
        default:
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: f.size * 1.5, height: f.size * 0.36), const Radius.circular(3)), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.flakes != flakes;
}

// --- Feuilles et messages ------------------------------------------------------------------------

Future<T?> showSheet<T>(BuildContext context, Widget Function(BuildContext) builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Mire.ink.withValues(alpha: 0.6),
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 560, maxHeight: MediaQuery.sizeOf(context).height * 0.9),
            child: DecoratedBox(
              decoration: BoxDecoration(color: context.c.card, borderRadius: const BorderRadius.vertical(top: Radius.circular(HRadius.l))),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(HRadius.l)),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const MireBars(height: 8, radius: 0),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(HSpace.gutter, 22, HSpace.gutter, 20 + MediaQuery.paddingOf(context).bottom),
                      child: builder(context),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );

/// Question avec deux issues. Vrai si la personne confirme.
Future<bool> confirm(BuildContext context, {required String title, required String body, required String yes, String no = 'Annuler', Color color = Mire.red}) async =>
    await showSheet<bool>(
      context,
      (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: HType.show(22, color: context.c.text)),
        const SizedBox(height: 10),
        Text(body, style: HType.text(16, color: context.c.soft)),
        const SizedBox(height: 22),
        ShowButton(yes, color: color, onTap: () => Navigator.pop(context, true)),
        const SizedBox(height: 10),
        ShowButton(no, color: context.c.field, onTap: () => Navigator.pop(context, false)),
      ]),
    ) ??
    false;

OverlayEntry? _toast;

/// Message bref en haut de l'écran.
void toast(BuildContext context, String text, {bool bad = false}) {
  _toast?.remove();
  Fx.play(bad ? Sfx.error : Sfx.pop, volume: 0.7);
  Fx.buzz(bad ? Buzz.error : Buzz.medium);
  final overlay = Overlay.of(context, rootOverlay: true);
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => Positioned(
      top: MediaQuery.paddingOf(context).top + 12, left: 16, right: 16,
      child: _Toast(text: text, bad: bad, onGone: () {
        if (_toast == entry) _toast = null;
        entry.remove();
      }),
    ),
  );
  _toast = entry;
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  const _Toast({required this.text, required this.bad, required this.onGone});
  final String text;
  final bool bad;
  final VoidCallback onGone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 380))..forward();
  late final Timer _timer = Timer(Duration(milliseconds: 1900 + widget.text.length * 32), _leave);

  @override
  void initState() {
    super.initState();
    _timer;
  }

  Future<void> _leave() async {
    await _c.reverse();
    if (mounted) widget.onGone();
  }

  @override
  void dispose() {
    _timer.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SlideTransition(
        position: Tween(begin: const Offset(0, -1.6), end: Offset.zero).animate(CurvedAnimation(parent: _c, curve: HMotion.pop, reverseCurve: Curves.easeIn)),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Material(
              type: MaterialType.transparency,
              child: Semantics(
                liveRegion: true,
                child: GestureDetector(
                  onTap: _leave,
                  child: Block(
                    color: widget.bad ? Mire.red : Mire.green,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                    child: Row(children: [
                      GlyphIcon(widget.bad ? Glyph.warning : Glyph.check, size: 22, color: Mire.ink),
                      const SizedBox(width: 12),
                      Expanded(child: Text(widget.text, style: HType.text(15.5, weight: 700, color: Mire.ink))),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

// --- Pictogrammes -----------------------------------------------------------------------------------

/// Jeu d'icônes maison, au trait épais assorti à la typographie.
enum Glyph { back, close, settings, shop, share, check, warning, lock, play, skip, crown, people, sound, music, vibrate, moon, sun, auto, voice, undo, trash, brush, clock, star, flag, door, wifi, ticket, infinity, chevron, dice, edit, restore, help, bolt, repeat }

class GlyphIcon extends StatelessWidget {
  const GlyphIcon(this.glyph, {super.key, this.size = 24, this.color});
  final Glyph glyph;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _GlyphPainter(glyph, color ?? context.c.text));
}

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.g, this.color);
  final Glyph g;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final l = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final f = Paint()..color = color;
    void line(List<double> p) {
      final path = Path()..moveTo(p[0], p[1]);
      for (var i = 2; i < p.length; i += 2) {
        path.lineTo(p[i], p[i + 1]);
      }
      canvas.drawPath(path, l);
    }

    void solid(List<double> p, [double round = 1.6]) {
      final path = Path()..moveTo(p[0], p[1]);
      for (var i = 2; i < p.length; i += 2) {
        path.lineTo(p[i], p[i + 1]);
      }
      canvas
        ..drawPath(path..close(), f)
        ..drawPath(path, Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = round
          ..strokeJoin = StrokeJoin.round);
    }

    void arc(double x, double y, double r, double from, double sweep) => canvas.drawArc(Rect.fromCircle(center: Offset(x, y), radius: r), from, sweep, false, l);
    void box(double x, double y, double w, double h, double r, [Paint? p]) => canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)), p ?? l);

    switch (g) {
      case Glyph.back:
        line([14.5, 5, 7.5, 12, 14.5, 19]);
      case Glyph.chevron:
        line([9.5, 5, 16.5, 12, 9.5, 19]);
      case Glyph.close:
        line([6, 6, 18, 18]);
        line([18, 6, 6, 18]);
      case Glyph.settings:
        for (final (y, x) in [(6.0, 15.5), (12.0, 8.5), (18.0, 14.0)]) {
          line([3, y, 21, y]);
          canvas.drawCircle(Offset(x, y), 3.4, f);
        }
      case Glyph.shop:
        canvas.drawPath(Path()..moveTo(4.5, 8)..lineTo(19.5, 8)..lineTo(20.5, 20.5)..lineTo(3.5, 20.5)..close(), l);
        arc(12, 8, 4.2, math.pi, math.pi);
      case Glyph.share:
        line([12, 15, 12, 3.5]);
        line([7, 8, 12, 3, 17, 8]);
        line([4, 14, 4, 20.5, 20, 20.5, 20, 14]);
      case Glyph.check:
        line([4.5, 12.5, 10, 18, 19.5, 6.5]);
      case Glyph.warning:
        line([12, 4.5, 12, 13.5]);
        canvas.drawCircle(const Offset(12, 19), 2.1, f);
      case Glyph.lock:
        box(4.5, 10.5, 15, 11, 3, f);
        arc(12, 10, 4.5, math.pi, math.pi);
        canvas.drawCircle(const Offset(12, 16), 1.9, Paint()..blendMode = BlendMode.clear);
      case Glyph.play:
        solid([8, 5, 19, 12, 8, 19], 3);
      case Glyph.skip:
        solid([5, 6, 13, 12, 5, 18], 2.4);
        solid([13, 6, 21, 12, 13, 18], 2.4);
      case Glyph.crown:
        solid([4, 18, 2.8, 7, 8.2, 11, 12, 4.5, 15.8, 11, 21.2, 7, 20, 18], 2);
      case Glyph.people:
        canvas.drawCircle(const Offset(8.5, 8), 3.9, f);
        canvas.drawPath(Path()..moveTo(1.5, 20)..cubicTo(1.5, 11.5, 15.5, 11.5, 15.5, 20)..close(), f);
        arc(16, 8, 3, -math.pi / 2, math.pi);
        canvas.drawPath(Path()..moveTo(18, 14)..quadraticBezierTo(22, 15.5, 22, 20), l);
      case Glyph.sound:
        solid([3.5, 9.5, 7, 9.5, 12, 5, 12, 19, 7, 14.5, 3.5, 14.5]);
        arc(12.5, 12, 4.2, -0.9, 1.8);
        arc(12.5, 12, 8.4, -0.9, 1.8);
      case Glyph.music:
        canvas.drawCircle(const Offset(7, 18), 3.3, f);
        canvas.drawCircle(const Offset(17.5, 16), 3.3, f);
        line([9.5, 17.5, 9.5, 6, 20, 3.8, 20, 15.5]);
      case Glyph.vibrate:
        box(7.5, 3.5, 9, 17, 2.4);
        line([3, 9, 3, 15]);
        line([21, 9, 21, 15]);
      case Glyph.moon:
        canvas.drawPath(Path.combine(PathOperation.difference, Path()..addOval(const Rect.fromLTWH(3, 3, 18, 18)), Path()..addOval(const Rect.fromLTWH(9.5, 0.5, 16, 16))), f);
      case Glyph.sun:
        canvas.drawCircle(const Offset(12, 12), 4.4, f);
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          canvas.drawLine(Offset(12 + 8 * math.cos(a), 12 + 8 * math.sin(a)), Offset(12 + 9.6 * math.cos(a), 12 + 9.6 * math.sin(a)), l);
        }
      case Glyph.auto:
        canvas.drawCircle(const Offset(12, 12), 8.6, l);
        canvas.drawArc(const Rect.fromLTWH(3.4, 3.4, 17.2, 17.2), -math.pi / 2, math.pi, true, f);
      case Glyph.voice:
        box(8.4, 2.5, 7.2, 12, 3.6, f);
        arc(12, 11, 6.8, 0.15, math.pi - 0.3);
        line([12, 18, 12, 21.5]);
      case Glyph.undo:
        line([8, 4, 3.5, 8.5, 8, 13]);
        canvas.drawPath(Path()..moveTo(4, 8.5)..lineTo(14, 8.5)..cubicTo(22, 8.5, 22, 19.5, 14, 19.5)..lineTo(9, 19.5), l);
      case Glyph.trash:
        line([3.5, 6.5, 20.5, 6.5]);
        line([9, 3, 15, 3]);
        line([5.8, 6.5, 7, 21, 17, 21, 18.2, 6.5]);
      case Glyph.brush:
        line([20, 4, 11, 13]);
        canvas.drawPath(Path()..moveTo(10.5, 12)..cubicTo(6, 11, 4, 14, 4.5, 16.5)..quadraticBezierTo(4.5, 19, 2.5, 20)..cubicTo(8, 22.5, 13.5, 20, 12.5, 14.5)..close(), f);
      case Glyph.clock:
        canvas.drawCircle(const Offset(12, 12), 8.8, l);
        line([12, 7, 12, 12, 15.5, 14]);
      case Glyph.star:
        solid([12, 3, 14.8, 9, 21, 9.8, 16.4, 14, 17.7, 20.4, 12, 17.2, 6.3, 20.4, 7.6, 14, 3, 9.8, 9.2, 9]);
      case Glyph.flag:
        line([5.5, 21.5, 5.5, 3.5]);
        solid([5.5, 4, 19, 4, 15.5, 8.8, 19, 13.5, 5.5, 13.5]);
      case Glyph.door:
        line([13.5, 3.5, 5, 3.5, 5, 20.5, 13.5, 20.5]);
        line([10.5, 12, 21, 12]);
        line([17, 8, 21, 12, 17, 16]);
      case Glyph.wifi:
        arc(12, 19, 14, -math.pi * 0.75, math.pi / 2);
        arc(12, 19, 8.2, -math.pi * 0.75, math.pi / 2);
        canvas.drawCircle(const Offset(12, 18.8), 2.3, f);
      case Glyph.ticket:
        canvas.drawPath(Path()..moveTo(2.5, 6)..lineTo(21.5, 6)..lineTo(21.5, 9.5)..arcToPoint(const Offset(21.5, 14.5), radius: const Radius.circular(2.5), clockwise: false)..lineTo(21.5, 18)..lineTo(2.5, 18)..lineTo(2.5, 14.5)..arcToPoint(const Offset(2.5, 9.5), radius: const Radius.circular(2.5), clockwise: false)..close(), l);
        line([14.5, 9.5, 14.5, 14.5]);
      case Glyph.infinity:
        canvas.drawPath(Path()..moveTo(12, 12)..cubicTo(7, 4, 2, 7, 2, 12)..cubicTo(2, 17, 7, 20, 12, 12)..cubicTo(17, 4, 22, 7, 22, 12)..cubicTo(22, 17, 17, 20, 12, 12), l);
      case Glyph.dice:
        box(3.5, 3.5, 17, 17, 4);
        for (final o in const [Offset(8.4, 8.4), Offset(15.6, 8.4), Offset(12, 12), Offset(8.4, 15.6), Offset(15.6, 15.6)]) {
          canvas.drawCircle(o, 1.6, f);
        }
      case Glyph.edit:
        solid([4, 20, 5, 15.5, 16, 4.5, 19.5, 8, 8.5, 19]);
      case Glyph.restore:
        arc(12, 12.5, 8, -2.4, 5);
        line([4, 3.8, 5.6, 7.8, 9.8, 6.6]);
      case Glyph.repeat:
        arc(12, 12, 8, -2.6, 2.3);
        arc(12, 12, 8, 0.55, 2.3);
        line([20.5, 4.5, 20, 9, 15.5, 8.5]);
        line([3.5, 19.5, 4, 15, 8.5, 15.5]);
      case Glyph.help:
        canvas.drawPath(Path()..moveTo(7, 8.5)..cubicTo(7, 2, 17.5, 2, 17.5, 8.5)..cubicTo(17.5, 12.5, 12, 12, 12, 15.8), l);
        canvas.drawCircle(const Offset(12, 20.6), 2, f);
      case Glyph.bolt:
        solid([13.5, 2.5, 5, 13.5, 11, 13.5, 9.8, 21.5, 19, 10, 12.8, 10]);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.g != g || old.color != color;
}
