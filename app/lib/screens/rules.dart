import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/models.dart';
import '../design/art.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'nav.dart';

class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) => Stage(
        safeBottom: false,
        child: Column(children: [
          const TopBar('Les manches'),
          Expanded(
            child: ListView(padding: EdgeInsets.fromLTRB(HSpace.gutter, 6, HSpace.gutter, 24 + MediaQuery.viewPaddingOf(context).bottom), children: [
              for (final (i, m) in Mode.values.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Appear(delay: i * 60, child: _Rule(modeInfos[m]!, m)),
                ),
              const SizedBox(height: 6),
              Text('La dernière manche compte double. L’animateur a toujours raison, même quand il a tort.', textAlign: TextAlign.center, style: HType.text(16, weight: 600, color: context.c.soft)),
            ]),
          ),
        ]),
      );
}

class _Rule extends StatelessWidget {
  const _Rule(this.info, this.mode);
  final ModeInfo info;
  final Mode mode;

  @override
  Widget build(BuildContext context) {
    final on = Mire.on(info.color);
    return Block(
      color: info.color,
      child: Row(children: [
        Art.mode(mode, size: 82),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FitText(info.name, align: Alignment.centerLeft, style: HType.show(20, color: on)),
            const SizedBox(height: 4),
            Text(info.rule, style: HType.text(15.5, weight: 600, color: on)),
            const SizedBox(height: 6),
            Text(info.points, style: HType.text(14, weight: 750, color: on)),
          ]),
        ),
      ]),
    );
  }
}
