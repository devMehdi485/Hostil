import 'package:material_ui/material_ui.dart';

import '../core/fx.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';

/// Glissement horizontal entre écrans de menu, avec le précédent qui recule.
class SlideRoute<T> extends PageRouteBuilder<T> {
  SlideRoute(WidgetBuilder builder)
      : super(
          transitionDuration: const Duration(milliseconds: 420),
          reverseTransitionDuration: const Duration(milliseconds: 300),
          pageBuilder: (context, _, _) => builder(context),
          transitionsBuilder: (context, a, b, child) {
            if (context.calm) return FadeTransition(opacity: a, child: child);
            final into = CurvedAnimation(parent: a, curve: Curves.easeOutQuint, reverseCurve: Curves.easeInCubic);
            final away = CurvedAnimation(parent: b, curve: Curves.easeOutQuint, reverseCurve: Curves.easeInCubic);
            return SlideTransition(
              position: Tween(begin: Offset.zero, end: const Offset(-0.28, 0)).animate(away),
              child: SlideTransition(position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(into), child: child),
            );
          },
        );
}

/// Entrée et sortie de plateau : les six barres de la mire balaient l'écran.
class WipeRoute<T> extends PageRouteBuilder<T> {
  WipeRoute(WidgetBuilder builder)
      : super(
          transitionDuration: const Duration(milliseconds: 820),
          reverseTransitionDuration: const Duration(milliseconds: 420),
          pageBuilder: (context, _, _) => builder(context),
          transitionsBuilder: (context, a, _, child) {
            if (context.calm || a.status == AnimationStatus.reverse) return FadeTransition(opacity: a, child: child);
            return AnimatedBuilder(
              animation: a,
              child: child,
              builder: (context, child) => Stack(fit: StackFit.expand, children: [
                Opacity(opacity: a.value >= 0.5 ? 1 : 0, child: child),
                IgnorePointer(child: CustomPaint(painter: WipePainter(a))),
              ]),
            );
          },
        );
}

Future<T?> go<T>(BuildContext context, Widget screen) => Navigator.of(context).push<T>(SlideRoute((_) => screen));

Future<T?> enterStage<T>(BuildContext context, Widget screen, {bool replace = false}) {
  Fx.play(Sfx.whoosh);
  final route = WipeRoute<T>((_) => screen);
  return replace ? Navigator.of(context).pushReplacement(route) : Navigator.of(context).push(route);
}

/// Barre haute des écrans de menu.
class TopBar extends StatelessWidget {
  const TopBar(this.title, {super.key, this.trailing, this.onBack, this.color});
  final String title;
  final Widget? trailing;
  final VoidCallback? onBack;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(HSpace.gutter, 10, HSpace.gutter, 8),
        child: Row(children: [
          IconBlock(Glyph.back, label: 'Retour', onTap: onBack ?? () => Navigator.maybePop(context)),
          const SizedBox(width: 14),
          Expanded(child: FitText(title, align: Alignment.centerLeft, style: HType.show(24, color: color ?? context.c.text))),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ]),
      );
}
