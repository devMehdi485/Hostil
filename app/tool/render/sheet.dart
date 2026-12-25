// Planche de contrôle : `flutter test tool/render/sheet.dart` écrit build/render/*.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostil/design/avatar.dart';
import 'package:hostil/design/host_figure.dart';
import 'package:hostil/design/tokens.dart';
import 'package:material_ui/material_ui.dart';

Future<void> loadFonts() async {
  for (final (family, file) in [('Rammetto', 'RammettoOne-Regular'), ('Bricolage', 'BricolageGrotesque')]) {
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(File('assets/fonts/$file.ttf').readAsBytesSync())))).load();
  }
}

Future<void> render(WidgetTester t, String name, Size size, Widget child, {double ratio = 1}) async {
  t.view.physicalSize = size * ratio;
  t.view.devicePixelRatio = ratio;
  final key = GlobalKey();
  await t.pumpWidget(RepaintBoundary(key: key, child: child));
  await t.pump(const Duration(milliseconds: 50));
  await t.runAsync(() async {
    final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: ratio);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/render/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('planche', (t) async {
    await loadFonts();
    await render(
      t,
      'characters',
      const Size(1240, 1180),
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(spacing: 14, runSpacing: 14, children: [
              for (final h in ['victor', 'josette', 'kevin', 'baronne'])
                for (final m in HostMood.values)
                  ColoredBox(color: Mire.bars[m.index].withValues(alpha: .35), child: Padding(padding: const EdgeInsets.only(top: 36), child: HostFigure(h, size: 104, mood: m, still: true, talking: false))),
              for (var i = 0; i < 12; i++) PlayerAvatar(Avatar(shape: i, color: i % 10, face: i % 8, extra: i % 10), size: 110, still: true),
              for (var i = 0; i < 12; i++) PlayerAvatar(Avatar(shape: (i * 5) % 12, color: (i + 4) % 10, face: (i + 3) % 8, extra: (i * 7 + 1) % 10), size: 110, still: true, mood: AvatarMood.values[i % 4]),
            ]),
          ),
        ),
      ),
    );
  });
}
