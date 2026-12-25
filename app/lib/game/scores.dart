import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/fx.dart';
import '../core/models.dart';
import '../core/room_client.dart';
import '../design/avatar.dart';
import '../design/host_figure.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'hud.dart';

/// Classement après la manche : les points s'ajoutent, puis les places s'échangent.
class ScoresScene extends StatefulWidget {
  const ScoresScene(this.s, this.room, {super.key});
  final Snapshot s;
  final RoomClient room;

  @override
  State<ScoresScene> createState() => _ScoresSceneState();
}

class _ScoresSceneState extends State<ScoresScene> {
  int _step = 0;
  Timer? _a, _b;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_a != null || _step > 0) return;
    if (context.calm) {
      _step = 2;
      return;
    }
    _a = Timer(const Duration(milliseconds: 650), () {
      setState(() => _step = 1);
      Fx.play(Sfx.points);
    });
    _b = Timer(const Duration(milliseconds: 1750), () {
      setState(() => _step = 2);
      if (widget.s.players.any((p) => p.rank != p.prevRank)) Fx.play(Sfx.whoosh, volume: 0.6);
      final me = widget.s.self;
      Fx.buzz(me.rank < me.prevRank ? Buzz.success : Buzz.medium);
    });
  }

  @override
  void dispose() {
    _a?.cancel();
    _b?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, r = s.round!;
    final now = s.ranking;
    final before = [...s.players]..sort((a, b) => a.prevRank != b.prevRank ? a.prevRank - b.prevRank : (b.score - b.delta) - (a.score - a.delta));
    final order = _step < 2 ? before : now;
    final left = r.total - r.index - 1;
    return Stage(
      footer: ReactionBar(widget.room, onColor: false),
      child: Column(children: [
        Hud(s, widget.room, skippable: true),
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final row = ((box.maxHeight - 230) / s.players.length).clamp(58.0, 78.0);
            return FillScroll(
              child: Column(children: [
                const SizedBox(height: 4),
                FitText('Classement', style: HType.show(30, color: context.c.text)),
                const SizedBox(height: 3),
                Text(left == 0 ? 'C’était la dernière manche' : left == 1 ? 'Plus qu’une manche, et elle compte double' : 'Encore $left manches', textAlign: TextAlign.center, style: HType.text(16, weight: 650, color: context.c.soft)),
                const SizedBox(height: 14),
                SizedBox(
                  height: row * s.players.length,
                  child: Stack(children: [
                    for (final p in s.players)
                      AnimatedPositioned(
                        key: ValueKey(p.id),
                        duration: const Duration(milliseconds: 750),
                        curve: Curves.easeInOutBack,
                        top: order.indexOf(p) * row, left: 0, right: 0, height: row - 8,
                        child: Appear(delay: order.indexOf(p) * 60, child: _ScoreRow(p, me: p.id == s.me, step: _step)),
                      ),
                  ]),
                ),
                const Spacer(),
                const SizedBox(height: 10),
                if (s.say != null) Appear(delay: 1200, child: HostTalk(hostId: s.settings.hostId, text: s.say!.text, mood: s.say!.mood, size: 96)),
              ]),
            );
          }),
        ),
      ]),
    );
  }
}

class _ScoreRow extends StatelessWidget {
  const _ScoreRow(this.p, {required this.me, required this.step});
  final Player p;
  final bool me;
  final int step;

  @override
  Widget build(BuildContext context) {
    final rank = step < 2 ? p.prevRank : p.rank;
    final lead = step == 2 && p.rank == 1 && p.score > 0;
    final face = lead ? Mire.yellow : null;
    final ink = lead ? Mire.ink : context.c.text;
    return Semantics(
      label: '${p.rank}. ${p.name}, ${p.score} points${me ? ', c’est toi' : ''}',
      excludeSemantics: true,
      child: Block(
        color: face, depth: 4, radius: 17,
        border: me ? (lead ? Mire.ink : Mire.red) : null,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: LayoutBuilder(builder: (context, box) {
          // Écran étroit : le gain passe sous le nom, qui reste lisible.
          final narrow = box.maxWidth < 330;
          final gain = step >= 1 && p.delta > 0
              ? Appear(scale: 0.2, from: const Offset(0, 14), child: Text('+${CountUp.format(p.delta)}', style: HType.text(narrow ? 13.5 : 15.5, weight: 800, height: 1.1, color: lead ? Mire.ink : context.c.dark ? Mire.green : const Color(0xFF0C7A47))))
              : null;
          return Row(children: [
            SizedBox(width: 27, child: FitText('$rank', style: HType.show(20, color: ink))),
            const SizedBox(width: 6),
            PlayerAvatar(p.avatar, size: (box.maxHeight * 0.92).clamp(34, 60), mood: !p.connected ? AvatarMood.asleep : step == 2 && p.rank < p.prevRank ? AvatarMood.happy : step == 2 && p.rank > p.prevRank ? AvatarMood.sad : AvatarMood.idle),
            const SizedBox(width: 10),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: HType.text(17, weight: 800, color: ink, height: 1.1)),
                if (narrow && gain != null) gain,
              ]),
            ),
            if (!narrow && gain != null) Padding(padding: const EdgeInsets.only(right: 9), child: gain),
            CountUp(step == 0 ? p.score - p.delta : p.score, from: p.score - p.delta, style: HType.show(19, color: ink)),
          ]);
        }),
      ),
    );
  }
}

/// Remise des prix, un par un, avant le podium.
class FinaleScene extends StatelessWidget {
  const FinaleScene(this.s, this.room, {super.key});
  final Snapshot s;
  final RoomClient room;

  @override
  Widget build(BuildContext context) => Stage(
        color: Mire.pink,
        footer: ReactionBar(room),
        child: Column(children: [
          Hud(s, room, color: Mire.pink, skippable: true),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => FillScroll(
                child: Column(children: [
                  const SizedBox(height: 4),
                  FitText('La remise des prix', style: HType.show(30, color: Mire.ink)),
                  const SizedBox(height: 16),
                  for (final (i, a) in s.awards.indexed)
                    if (s.player(a.playerId) case final p?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 11),
                        child: Appear(
                          delay: 500 + i * (s.awards.length > 5 ? 900 : 1300),
                          from: Offset(i.isEven ? -120 : 120, 0), turn: i.isEven ? -0.1 : 0.1, sound: Sfx.reveal,
                          child: Transform.rotate(
                            angle: i.isEven ? -0.012 : 0.012,
                            child: Block(
                              color: Mire.chalk, edge: Mire.ink.withValues(alpha: 0.4),
                              padding: const EdgeInsets.fromLTRB(10, 9, 16, 9),
                              child: Row(children: [
                                PlayerAvatar(p.avatar, size: 62, mood: AvatarMood.happy),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(a.title, style: HType.show(16.5, color: Mire.ink, height: 1.12)),
                                    const SizedBox(height: 3),
                                    Text('${p.name}. ${a.reason}', style: HType.text(15, weight: 600, color: const Color(0xFF4A4169), height: 1.24)),
                                  ]),
                                ),
                              ]),
                            ),
                          ),
                        ),
                      ),
                  const Spacer(),
                  const SizedBox(height: 10),
                  Appear(delay: 300, child: HostTalk(hostId: s.settings.hostId, text: s.say?.text ?? '', mood: HostMood.fier, size: (box.maxHeight * 0.17).clamp(92, 130))),
                ]),
              ),
            ),
          ),
        ]),
      );
}
