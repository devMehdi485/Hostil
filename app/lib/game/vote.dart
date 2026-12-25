import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/fx.dart';
import '../core/models.dart';
import '../core/room_client.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'hud.dart';
import 'play.dart';

/// Vote : trouver la vérité au milieu des mensonges, ou élire le meilleur argument.
class VoteScene extends StatefulWidget {
  const VoteScene(this.s, this.room, {super.key});
  final Snapshot s;
  final RoomClient room;

  @override
  State<VoteScene> createState() => _VoteSceneState();
}

class _VoteSceneState extends State<VoteScene> {
  String? _picked;

  void _pick(String id) {
    setState(() => _picked = id);
    Fx.play(Sfx.vote);
    Fx.buzz(Buzz.medium);
    widget.room.vote(id);
    Timer(const Duration(seconds: 3), () {
      if (mounted && !widget.s.round!.submitted) setState(() => _picked = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, r = s.round!, color = modeInfos[r.mode]!.color, on = Mire.on(color);
    final picked = r.myChoice ?? _picked;
    final open = picked == null && !r.spectating;
    final bluff = r.mode == Mode.bluff;
    return Stage(
      color: color,
      mode: r.mode,
      child: Column(children: [
        Hud(s, widget.room, color: color),
        TimerBar(s, widget.room, color: color, quiet: !open),
        Expanded(
          child: FillScroll(
            child: Column(children: [
              PromptCard(r.prompt, small: true),
              const SizedBox(height: 14),
              Text(
                r.spectating ? 'Les autres votent' : bluff ? 'Une seule est vraie' : 'Ton vote pour le meilleur argument',
                textAlign: TextAlign.center,
                style: HType.show(21, color: on),
              ),
              const SizedBox(height: 12),
              for (final (i, o) in r.options.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 11),
                  child: Appear(
                    delay: 260 + i * 110,
                    from: Offset(0, 40.0 + i * 8),
                    sound: Sfx.pop,
                    child: AnimatedOpacity(
                      duration: HMotion.base,
                      opacity: o.mine || (picked != null && picked != o.id) ? 0.5 : 1,
                      child: TapBlock(
                        label: o.mine ? 'Ta réponse : ${o.text}' : 'Voter pour : ${o.text}',
                        selected: picked == o.id,
                        sound: null,
                        onTap: open && !o.mine ? () => _pick(o.id) : null,
                        color: Mire.chalk,
                        edge: Mire.ink.withValues(alpha: 0.4),
                        border: picked == o.id ? Mire.yellow : null,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
                        child: Row(children: [
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              if (o.side != null) ...[SideTag(o.side!, o.side == 'A' ? r.sideA! : r.sideB!), const SizedBox(height: 7)],
                              Text(o.text, style: HType.text(18, weight: 750, color: Mire.ink, height: 1.22)),
                              if (o.mine) Text('Ta réponse. Voter pour soi, c’est non.', style: HType.text(14, weight: 650, color: const Color(0xFF5D5480))),
                            ]),
                          ),
                          if (picked == o.id) const Padding(padding: EdgeInsets.only(left: 10), child: GlyphIcon(Glyph.check, size: 24, color: Mire.ink)),
                        ]),
                      ),
                    ),
                  ),
                ),
              const Spacer(),
              const SizedBox(height: 10),
              Audience(s, ids: r.participants, size: 40, ink: on),
              const SizedBox(height: 6),
            ]),
          ),
        ),
      ]),
    );
  }
}
