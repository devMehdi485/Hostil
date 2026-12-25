import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/models.dart';
import '../core/room_client.dart';
import '../design/art.dart';
import '../design/host_figure.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'hud.dart';

/// Générique : le titre de la soirée, inventé pour ce groupe, et l'animateur en grand.
class IntroScene extends StatelessWidget {
  const IntroScene(this.s, this.room, {super.key});
  final Snapshot s;
  final RoomClient room;

  @override
  Widget build(BuildContext context) {
    final host = hostOf(s.settings.hostId);
    const color = Mire.yellow;
    return Stage(
      color: color,
      child: Column(children: [
        Hud(s, room, color: color, skippable: true),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => FillScroll(
              child: Column(children: [
                const SizedBox(height: 6),
                Text(s.settings.short ? 'Ce soir, en version courte' : 'Ce soir, en direct', style: HType.text(17, weight: 750, color: Mire.ink)),
                const SizedBox(height: 8),
                Appear(
                  delay: 200, scale: 0.6, turn: -0.08,
                  child: Block(
                    color: Mire.ink, edge: const Color(0xFF4A3F77),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Text(s.showTitle ?? 'Hostil', textAlign: TextAlign.center, style: HType.show(30, color: Mire.chalk, height: 1.14)),
                  ),
                ),
                const Spacer(),
                const SizedBox(height: 14),
                Appear(delay: 700, child: _SpeechBelow(text: s.say?.text ?? '')),
                const SizedBox(height: 16),
                _Speaking(
                  text: s.say?.text ?? '',
                  builder: (talking) => HostFigure(host.id, size: (box.maxHeight * 0.36).clamp(130, 270), mood: s.say?.mood ?? HostMood.fier, talking: talking),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(color: Mire.ink, borderRadius: BorderRadius.circular(HRadius.m)),
                  child: Padding(padding: const EdgeInsets.fromLTRB(8, 10, 8, 10), child: Center(heightFactor: 1, child: Audience(s, checks: false, size: 40, ink: Mire.chalk))),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Anime la bouche de l'animateur pendant la durée probable de sa phrase.
class _Speaking extends StatefulWidget {
  const _Speaking({required this.text, required this.builder});
  final String text;
  final Widget Function(bool talking) builder;

  @override
  State<_Speaking> createState() => _SpeakingState();
}

class _SpeakingState extends State<_Speaking> {
  bool _on = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(Duration(milliseconds: 700 + widget.text.length * 34), () => setState(() => _on = false));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_on);
}

class _SpeechBelow extends StatelessWidget {
  const _SpeechBelow({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Bubble(
        color: Mire.chalk,
        tail: const Offset(0.5, 1),
        child: Typed(text, align: TextAlign.center, perChar: 30, style: HType.text(18, weight: 700, color: Mire.ink)),
      );
}

/// Carton de manche : pleine couleur, une illustration, une règle.
class AnnounceScene extends StatelessWidget {
  const AnnounceScene(this.s, this.room, {super.key});
  final Snapshot s;
  final RoomClient room;

  @override
  Widget build(BuildContext context) {
    final r = s.round!, info = modeInfos[r.mode]!, on = Mire.on(info.color);
    return Stage(
      color: info.color,
      mode: r.mode,
      child: Column(children: [
        Hud(s, room, color: info.color, skippable: true),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => FillScroll(
              child: Column(children: [
                const Spacer(),
                Appear(delay: 380, scale: 0.1, turn: 0.9, from: Offset.zero, duration: const Duration(milliseconds: 640), child: Art.mode(r.mode, size: (box.maxHeight * 0.27).clamp(110, 230))),
                const SizedBox(height: 14),
                Appear(delay: 560, child: FitText(info.name, style: HType.show(42, color: on))),
                const SizedBox(height: 8),
                Appear(delay: 680, child: Text(r.title, textAlign: TextAlign.center, style: HType.text(20, weight: 750, color: on, height: 1.2))),
                const SizedBox(height: 10),
                Appear(delay: 800, child: Text(info.rule, textAlign: TextAlign.center, style: HType.text(17, weight: 600, color: on))),
                if (r.isFinal) ...[
                  const SizedBox(height: 16),
                  Appear(delay: 1050, scale: 0.4, turn: -0.2, child: Transform.rotate(angle: -0.04, child: Block(color: Mire.ink, edge: const Color(0xFF4A3F77), padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11), child: Text('Dernière manche : points doublés', textAlign: TextAlign.center, style: HType.show(16, color: Mire.yellow))))),
                ],
                const Spacer(),
                const SizedBox(height: 16),
                Appear(delay: 900, child: HostTalk(hostId: s.settings.hostId, text: s.say?.text ?? '', mood: s.say?.mood ?? HostMood.moqueur, size: 104)),
                const SizedBox(height: 6),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Délibération. Sert aussi pendant que l'IA écrit le début de l'émission.
class JudgingScene extends StatelessWidget {
  const JudgingScene(this.s, this.room, {super.key});
  final Snapshot s;
  final RoomClient room;

  @override
  Widget build(BuildContext context) {
    final opening = s.round == null;
    return Theme(
      data: buildTheme(Brightness.dark),
      child: Builder(
        builder: (context) => Stage(
          child: Column(children: [
            Hud(s, room),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => FillScroll(
                  child: Column(children: [
                    const Spacer(),
                    if (s.say != null && !opening) _SpeechBelow(text: s.say!.text),
                    const SizedBox(height: 18),
                    HostFigure(s.settings.hostId, size: (box.maxHeight * 0.36).clamp(130, 250), mood: opening ? HostMood.fier : HostMood.neutre),
                    const SizedBox(height: 22),
                    const SizedBox(height: 64, width: 250, child: MireBars(height: 64, live: true, radius: 7)),
                    const SizedBox(height: 18),
                    Text(opening ? 'Silence en plateau' : 'Le jury délibère', textAlign: TextAlign.center, style: HType.show(24, color: context.c.text)),
                    const SizedBox(height: 6),
                    Text(opening ? 'L’animateur écrit une émission rien que pour vous.' : 'Le jury, c’est lui. Il se consulte.', textAlign: TextAlign.center, style: HType.text(16, weight: 600, color: context.c.soft)),
                    const Spacer(),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
