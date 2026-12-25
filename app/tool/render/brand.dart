// Icônes, écran de lancement et visuels du Play Store : `flutter test tool/render/brand.dart`.
// Écrit dans android/app/src/main/res, web/ et ../store/images.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostil/design/art.dart';
import 'package:hostil/design/avatar.dart';
import 'package:hostil/design/host_figure.dart';
import 'package:hostil/design/logo.dart';
import 'package:hostil/design/tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/support.dart' show loadFonts;

const res = 'android/app/src/main/res';
const densities = {'mdpi': 1.0, 'hdpi': 1.5, 'xhdpi': 2.0, 'xxhdpi': 3.0, 'xxxhdpi': 4.0};

Future<ui.Image> draw(WidgetTester t, Size size, Widget child) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  final key = GlobalKey();
  await t.pumpWidget(RepaintBoundary(
    key: key,
    child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(Brightness.light), home: MediaQuery(data: const MediaQueryData(disableAnimations: true), child: Material(type: MaterialType.transparency, child: child))),
  ));
  await t.pump(const Duration(milliseconds: 50));
  return (await t.runAsync(() => (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage()))!;
}

Future<void> save(WidgetTester t, ui.Image image, String path) => t.runAsync(() async {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(path)
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });

/// Silhouette à une seule couleur pour les icônes à thème : le visage plein, les traits en creux.
Future<ui.Image> monochrome(WidgetTester t, ui.Image image) async => (await t.runAsync(() async {
      final data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!.buffer.asUint8List();
      for (var i = 0; i < data.length; i += 4) {
        final high = math.max(data[i], math.max(data[i + 1], data[i + 2])), low = math.min(data[i], math.min(data[i + 1], data[i + 2]));
        // Ne reste que ce qui est coloré : l'encre, le blanc et leurs mélanges deviennent transparents.
        final keep = high == 0 ? 0.0 : (math.min((high / 255 - 0.2) / 0.12, ((high - low) / high - 0.42) / 0.1)).clamp(0.0, 1.0);
        data[i + 3] = (data[i + 3] * keep).round();
        data[i] = data[i + 1] = data[i + 2] = 255;
      }
      final buffer = await ui.ImmutableBuffer.fromUint8List(data);
      final codec = await ui.ImageDescriptor.raw(buffer, width: image.width, height: image.height, pixelFormat: ui.PixelFormat.rgba8888).instantiateCodec();
      return (await codec.getNextFrame()).image;
    }))!;

/// Dessins d'icône, dans un carré de 108 (dont 72 visibles au centre).
class IconPainter extends CustomPainter {
  const IconPainter({this.back = false, this.face = false, this.head = 60, this.round = 0});
  final bool back, face;
  final double head, round;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 108);
    if (round > 0) canvas.clipRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 108, 108), Radius.circular(round)));
    if (back) {
      canvas.drawRect(const Rect.fromLTWH(0, 0, 108, 108), Paint()..color = Mire.yellow);
      final ray = Paint()..color = Color.lerp(Mire.yellow, Colors.white, 0.3)!;
      for (var i = 0; i < 12; i += 2) {
        final a = i * math.pi / 6 - 0.13;
        canvas.drawPath(Path()..moveTo(54, 54)..lineTo(54 + 120 * math.cos(a), 54 + 120 * math.sin(a))..lineTo(54 + 120 * math.cos(a + math.pi / 6), 54 + 120 * math.sin(a + math.pi / 6))..close(), ray);
      }
    }
    if (face) {
      canvas.translate(54, 54);
      canvas.scale(head / HostPainter.headBounds.height);
      canvas.translate(-HostPainter.headBounds.center.dx, -HostPainter.headBounds.center.dy);
      HostPainter('victor', HostMood.moqueur).paintHead(canvas);
    }
  }

  @override
  bool shouldRepaint(IconPainter old) => false;
}

/// Bandeau 1024 × 500 de la fiche.
class Feature extends StatelessWidget {
  const Feature({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _Bars(),
        child: Stack(clipBehavior: Clip.none, children: [
          const Positioned(left: 34, bottom: -6, child: HostFigure('victor', size: 408, mood: HostMood.moqueur, still: true)),
          const Positioned(left: 528, top: 74, child: Logo(height: 70, plate: true)),
          Positioned(left: 532, top: 252, child: Text('Il anime.\nVous subissez.', style: HType.show(48, color: Mire.chalk, height: 1.12))),
          for (final (i, (x, y, s)) in const [(0, (876.0, 376.0, 112.0)), (1, (760.0, 378.0, 108.0)), (2, (640.0, 388.0, 100.0))])
            Positioned(left: x, top: y, child: PlayerAvatar([const Avatar(shape: 0, color: 6, face: 0, extra: 1), const Avatar(shape: 9, color: 3, face: 5, extra: 9), const Avatar(shape: 6, color: 5, face: 2, extra: 6)][i], size: s, still: true, mood: i == 0 ? AvatarMood.happy : AvatarMood.idle)),
          Positioned(left: 24, top: 40, child: Transform.rotate(angle: -0.25, child: Art.reaction(2, size: 84))),
          Positioned(left: 360, top: 26, child: Transform.rotate(angle: 0.25, child: Art.reaction(3, size: 74))),
        ]),
      );
}

class _Bars extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF231A42));
    final w = size.width / 6;
    const ends = [0.86, 0.72, 0.90, 0.42, 0.46, 0.40];
    for (var i = 0; i < 6; i++) {
      final r = RRect.fromRectAndCorners(Rect.fromLTRB(i * w, 0, (i + 1) * w, size.height * ends[i]), bottomLeft: const Radius.circular(34), bottomRight: const Radius.circular(34));
      canvas.drawRRect(r.shift(const Offset(0, 13)), Paint()..color = Mire.edge(Mire.bars[i]));
      canvas.drawRRect(r, Paint()..color = Mire.bars[i]);
    }
  }

  @override
  bool shouldRepaint(_Bars old) => false;
}

void main() {
  Widget icon(IconPainter p) => CustomPaint(painter: p, size: Size.infinite);

  testWidgets('icônes', (t) async {
    for (final MapEntry(key: name, value: k) in densities.entries) {
      final layer = Size.square(108 * k), legacy = Size.square(48 * k);
      await save(t, await draw(t, layer, icon(const IconPainter(back: true))), '$res/mipmap-$name/ic_launcher_background.png');
      final face = await draw(t, layer, icon(const IconPainter(face: true)));
      await save(t, face, '$res/mipmap-$name/ic_launcher_foreground.png');
      await save(t, await monochrome(t, face), '$res/mipmap-$name/ic_launcher_monochrome.png');
      await save(t, await draw(t, legacy, icon(const IconPainter(back: true, face: true, head: 86, round: 24))), '$res/mipmap-$name/ic_launcher.png');
      // Écran de lancement : 288 dp, dont un disque de 192 visible.
      await save(t, await draw(t, Size.square(288 * k / 1.5), icon(const IconPainter(face: true, head: 62))), '$res/drawable-$name/splash_icon.png');
    }
    // Play Store : carré plein, le magasin arrondit lui-même.
    await save(t, await draw(t, const Size.square(512), icon(const IconPainter(back: true, face: true, head: 80))), '../store/images/icone-512.png');
    for (final (path, size, head) in [('web/favicon.png', 32.0, 88.0), ('web/icons/Icon-192.png', 192.0, 84.0), ('web/icons/Icon-512.png', 512.0, 84.0), ('web/icons/Icon-maskable-192.png', 192.0, 62.0), ('web/icons/Icon-maskable-512.png', 512.0, 62.0)]) {
      await save(t, await draw(t, Size.square(size), icon(IconPainter(back: true, face: true, head: head, round: path.contains('maskable') ? 0 : 24))), path);
    }
  });

  testWidgets('bandeau', (t) async {
    await loadFonts();
    await save(t, await draw(t, const Size(1024, 500), const Feature()), '../store/images/bandeau-1024x500.png');
  });
}
