import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../core/catalog.dart';
import '../core/models.dart';
import '../design/avatar.dart';
import '../design/host_figure.dart';
import '../design/logo.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';

/// Montre l'image, puis l'envoie vers TikTok, WhatsApp ou ailleurs.
Future<void> showShareCard(BuildContext context, Snapshot s) => showSheet<void>(context, (context) => _ShareSheet(s));

class _ShareSheet extends StatefulWidget {
  const _ShareSheet(this.s);
  final Snapshot s;

  @override
  State<_ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends State<_ShareSheet> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final png = await captureCard(_key);
      final text = 'Hostil a rendu son verdict. ${widget.s.ranking.first.name} gagne, les autres ont des excuses.';
      final XFile file;
      if (kIsWeb) {
        file = XFile.fromData(png, mimeType: 'image/png', name: 'hostil.png');
      } else {
        final path = '${(await getTemporaryDirectory()).path}/hostil-${widget.s.code}.png';
        await File(path).writeAsBytes(png);
        file = XFile(path, mimeType: 'image/png');
      }
      await SharePlus.instance.share(ShareParams(files: [file], fileNameOverrides: ['hostil.png'], text: text));
    } catch (_) {
      if (mounted) toast(context, 'Le partage n’a pas voulu s’ouvrir.', bad: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.6,
          child: FittedBox(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: RepaintBoundary(key: _key, child: ShareCard(widget.s)),
            ),
          ),
        ),
        const SizedBox(height: 18),
        ShowButton('Partager l’image', icon: Glyph.share, busy: _busy, onTap: _share),
        const SizedBox(height: 10),
        ShowButton('Fermer', color: context.c.field, onTap: () => Navigator.pop(context)),
      ]);
}

/// Rend la carte en 1080 × 1920, le format vertical des stories.
Future<Uint8List> captureCard(GlobalKey key) async {
  final box = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final image = await box.toImage(pixelRatio: 1080 / ShareCard.size.width);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return data!.buffer.asUint8List();
}

class ShareCard extends StatelessWidget {
  const ShareCard(this.s, {super.key});
  final Snapshot s;
  static const size = Size(360, 640);

  @override
  Widget build(BuildContext context) {
    final order = s.ranking, winner = order.first;
    final prize = s.awards.where((a) => a.playerId == winner.id).firstOrNull ?? s.awards.firstOrNull;
    final prizeOwner = prize == null ? null : s.player(prize.playerId);
    final many = order.length > 6;
    final tie = order.where((p) => p.rank == 1).length > 1;
    return MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: SizedBox.fromSize(
        size: size,
        child: CustomPaint(
          painter: _CardPainter(),
          child: Padding(
            padding: EdgeInsets.fromLTRB(22, many ? 20 : 26, 22, many ? 14 : 20),
            child: Column(children: [
              SizedBox(height: many ? 62 : 74, child: const FittedBox(child: Logo(height: 44, plate: true))),
              SizedBox(height: many ? 6 : 10),
              PlayerAvatar(winner.avatar, size: many ? 108 : 138, mood: AvatarMood.happy, still: true),
              const SizedBox(height: 4),
              Block(
                color: Mire.ink, edge: const Color(0xFF4A3F77),
                padding: const EdgeInsets.fromLTRB(18, 7, 18, 6),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  FitText(tie ? 'Égalité au sommet !' : '${winner.name} gagne !', style: HType.show(26, color: Mire.yellow)),
                  Text('${CountUp.format(winner.score)} points', style: HType.text(14.5, weight: 800, color: Mire.chalk, height: 1.2)),
                ]),
              ),
              const Spacer(),
              for (final p in tie ? order : order.skip(1))
                Container(
                  margin: EdgeInsets.only(bottom: many ? 4 : 5),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                  height: many ? 29 : 37,
                  decoration: BoxDecoration(color: p.rank == 1 ? Mire.yellow : Mire.chalk, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [
                    SizedBox(width: 22, child: Text('${p.rank}', style: HType.show(15, color: Mire.ink))),
                    PlayerAvatar(p.avatar, size: many ? 24 : 31, still: true),
                    const SizedBox(width: 8),
                    Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: HType.text(15.5, weight: 800, color: Mire.ink))),
                    Text(CountUp.format(p.score), style: HType.show(15, color: Mire.ink)),
                  ]),
                ),
              const Spacer(),
              SizedBox(
                height: many ? 86 : 104,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  HostFigure(s.settings.hostId, size: many ? 80 : 92, mood: HostMood.moqueur, still: true),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: many ? 8 : 16),
                      child: Bubble(
                        color: Mire.chalk, tail: const Offset(0, 0.6), padding: const EdgeInsets.fromLTRB(13, 9, 13, 10),
                        child: Text(
                          prize == null ? (s.say?.text ?? hostOf(s.settings.hostId).quote) : '${prize.title} : ${prizeOwner?.name ?? winner.name}.',
                          maxLines: 3, overflow: TextOverflow.ellipsis, style: HType.text(13.5, weight: 700, color: Mire.ink, height: 1.22),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
              Text('Le jeu de soirée animé par une IA', style: HType.text(13.5, weight: 750, color: Mire.chalk)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _CardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF231A42));
    final w = size.width / 6;
    const ends = [0.44, 0.53, 0.40, 0.50, 0.42, 0.55];
    for (var i = 0; i < 6; i++) {
      final r = RRect.fromRectAndCorners(Rect.fromLTRB(i * w, 0, (i + 1) * w, size.height * ends[i]), bottomLeft: const Radius.circular(16), bottomRight: const Radius.circular(16));
      canvas.drawRRect(r.shift(const Offset(0, 7)), Paint()..color = Mire.edge(Mire.bars[i]));
      canvas.drawRRect(r, Paint()..color = Mire.bars[i]);
    }
  }

  @override
  bool shouldRepaint(_CardPainter old) => false;
}
