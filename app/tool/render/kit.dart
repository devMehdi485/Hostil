// `flutter test tool/render/kit.dart` : logo, illustrations et composants.
import 'package:flutter_test/flutter_test.dart';
import 'package:hostil/core/catalog.dart';
import 'package:hostil/core/fx.dart';
import 'package:hostil/core/models.dart';
import 'package:hostil/design/art.dart';
import 'package:hostil/design/host_figure.dart';
import 'package:hostil/design/logo.dart';
import 'package:hostil/design/stage.dart';
import 'package:hostil/design/tokens.dart';
import 'package:hostil/design/widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'sheet.dart';

void main() {
  Fx.available = false;
  for (final b in Brightness.values) {
    testWidgets('kit $b', (t) async {
      await loadFonts();
      await render(
        t,
        'kit_${b.name}',
        const Size(1300, 1000),
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(b),
          home: MediaQuery(
            data: const MediaQueryData(disableAnimations: true, size: Size(1300, 1000)),
            child: Stage(
              maxWidth: 1300,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(spacing: 18, runSpacing: 18, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  const Logo(height: 80),
                  const Logo(height: 60, plate: true),
                  for (final m in Mode.values)
                    SizedBox(width: 190, height: 170, child: ClipRRect(borderRadius: BorderRadius.circular(20), child: ColoredBox(color: modeInfos[m]!.color, child: Stack(fit: StackFit.expand, children: [StagePattern(color: Color.lerp(modeInfos[m]!.color, Colors.white, .16)!, mode: m), Center(child: Art.mode(m, size: 110))])))),
                  for (final p in packs) ColoredBox(color: p.color, child: Padding(padding: const EdgeInsets.all(12), child: Art.pack(p.icon, size: 96))),
                  Art.trophy(), Art.plug(), Art.pass(), Art.endless(),
                  for (var i = 0; i < 8; i++) Art.reaction(i, size: 56),
                  for (final g in Glyph.values) GlyphIcon(g, size: 28),
                  const SizedBox(width: 300, child: ShowButton('Créer une partie')),
                  SizedBox(width: 300, child: ShowButton('Rejoindre', kind: ShowButtonKind.plain, onTap: () {}, icon: Glyph.people)),
                  SizedBox(width: 300, child: ShowButton('Lancer l’émission', onTap: () {}, icon: Glyph.play)),
                  SizedBox(width: 200, child: ShowButton('Charge', busy: true, onTap: () {})),
                  ShowButton('Partager', kind: ShowButtonKind.small, onTap: () {}, icon: Glyph.share, color: Mire.cyan),
                  IconBlock(Glyph.settings, label: 'Réglages', onTap: () {}),
                  const SizedBox(width: 380, child: HostTalk(hostId: 'victor', text: 'J’ai connu des plantes vertes plus charismatiques que vous.', mood: HostMood.moqueur)),
                  const SizedBox(width: 200, child: MireBars()),
                ]),
              ),
            ),
          ),
        ),
      );
    });
  }
}
