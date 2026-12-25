import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/fx.dart';
import '../core/models.dart';
import '../core/room_client.dart';
import '../core/session.dart';
import '../design/avatar.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'hud.dart';
import 'share_card.dart';

/// Podium : le bronze, l'argent, puis l'or et les confettis.
class PodiumScene extends StatefulWidget {
  const PodiumScene(this.s, this.room, {super.key});
  final Snapshot s;
  final RoomClient room;

  @override
  State<PodiumScene> createState() => _PodiumSceneState();
}

class _PodiumSceneState extends State<PodiumScene> {
  int _burst = 0;
  final _timers = <Timer>[];

  @override
  void initState() {
    super.initState();
    for (final ms in [2100, 3700]) {
      _timers.add(Timer(Duration(milliseconds: ms), () => setState(() => _burst++)));
    }
    _timers.add(Timer(const Duration(milliseconds: 2100), () => Fx.buzz(Buzz.success)));
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, room = widget.room;
    final order = s.ranking;
    final top = order.take(3).toList(), rest = order.skip(3).toList();
    final winner = order.first;
    final tie = order.where((p) => p.rank == 1).length > 1;
    return Stage(
      color: Mire.blue,
      maxWidth: 600,
      footer: Column(mainAxisSize: MainAxisSize.min, children: [
        ShowButton('Partager le classement', color: Mire.yellow, icon: Glyph.share, onTap: () => showShareCard(context, s)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: ShowButton('Quitter', color: Mire.chalk, onTap: () => askLeave(context, room))),
          const SizedBox(width: 10),
          Expanded(
            child: s.isCreator
                ? ShowButton('Rejouer', color: Mire.red, icon: Glyph.repeat, onTap: room.replay)
                : SizedBox(height: 62, child: Center(child: Text('${s.player(s.creatorId)?.name ?? 'La production'} peut relancer une partie', textAlign: TextAlign.center, style: HType.text(14.5, weight: 700, color: Mire.chalk)))),
          ),
        ]),
      ]),
      child: Confetti(
        burst: _burst,
        count: 170,
        child: LayoutBuilder(
          builder: (context, box) => FillScroll(
            child: Column(children: [
              const SizedBox(height: 14),
              Appear(
                delay: 2200, scale: 0.4,
                child: FitText(tie ? 'Égalité au sommet !' : winner.id == s.me ? 'Tu gagnes !' : '${winner.name} gagne !', style: HType.show(36, color: Mire.chalk)),
              ),
              if (s.showTitle != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(s.showTitle!, textAlign: TextAlign.center, style: HType.text(16.5, weight: 650, color: const Color(0xFFD8DDFF)))),
              const Spacer(),
              const SizedBox(height: 12),
              SizedBox(height: math.max(290, math.min(box.maxHeight * 0.6, 430)), child: _Steps(top, me: s.me)),
              if (rest.isNotEmpty) ...[const SizedBox(height: 12), for (final p in rest) _Line(p, me: p.id == s.me)],
              if (s.awards.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                  for (final a in s.awards)
                    if (s.player(a.playerId) case final p?)
                      Container(
                        padding: const EdgeInsets.fromLTRB(5, 3, 12, 3),
                        decoration: BoxDecoration(color: Mire.ink, borderRadius: BorderRadius.circular(13)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          PlayerAvatar(p.avatar, size: 30, still: true),
                          const SizedBox(width: 6),
                          Flexible(child: Text(a.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: HType.text(14, weight: 700, color: Mire.chalk))),
                        ]),
                      ),
                ]),
              ],
              const Spacer(),
              const SizedBox(height: 8),
              if (!context.session.account.canCreate && s.isCreator) Text('Ta partie gratuite est jouée. Quelqu’un d’autre peut créer la prochaine.', textAlign: TextAlign.center, style: HType.text(14.5, weight: 650, color: Mire.chalk)),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Steps extends StatelessWidget {
  const _Steps(this.top, {required this.me});
  final List<Player> top;
  final String me;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = math.min((box.maxWidth - 20) / 3, 150.0);
        final face = math.min(w * 0.96, box.maxHeight * 0.28);
        final tallest = box.maxHeight - face - 40;
        // Ordre d'entrée : troisième, deuxième, premier. Ordre à l'écran : 2, 1, 3.
        final slots = [if (top.length > 1) (1, 0.72, 800, Mire.cyan), (0, 1.0, 1500, Mire.yellow), if (top.length > 2) (2, 0.52, 200, Mire.pink)];
        // Le chiffre prend ce que le nom et le score lui laissent.
        final lines = MediaQuery.textScalerOf(context).scale(17) * 2.6;
        double digit(int i, double h) => math.min(i == 0 ? 58 : 40, (tallest * h - 30 - lines) * 0.8);
        return Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (i, h, delay, color) in slots)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: SizedBox(
                width: w,
                child: Semantics(
                  label: '${top[i].rank}. ${top[i].name}, ${top[i].score} points',
                  excludeSemantics: true,
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Appear(delay: delay + 380, from: const Offset(0, -90), scale: 0.5, sound: Sfx.pop, child: PlayerAvatar(top[i].avatar, size: face, mood: i == 0 ? AvatarMood.happy : AvatarMood.idle)),
                    _Rise(
                      delay: delay, height: tallest * h,
                      child: Block(
                        color: color, radius: 18, depth: 7,
                        padding: const EdgeInsets.fromLTRB(7, 9, 7, 6),
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.topCenter, maxHeight: double.infinity,
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              FitText(top[i].name, style: HType.show(17, color: Mire.ink)),
                              const SizedBox(height: 1),
                              FitText(CountUp.format(top[i].score), style: HType.text(17, weight: 800, color: Mire.ink)),
                              if (digit(i, h) case final size when size > 15) ...[const SizedBox(height: 4), Text('${top[i].rank}', textScaler: TextScaler.noScaling, style: HType.show(size, color: Mire.ink.withValues(alpha: 0.9)))],
                            ]),
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
        ]);
      });
}

class _Rise extends StatefulWidget {
  const _Rise({required this.delay, required this.height, required this.child});
  final int delay;
  final double height;
  final Widget child;

  @override
  State<_Rise> createState() => _RiseState();
}

class _RiseState extends State<_Rise> {
  bool _up = false;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_up || _timer != null) return;
    if (context.calm) {
      _up = true;
    } else {
      _timer = Timer(Duration(milliseconds: widget.delay), () {
        setState(() => _up = true);
        Fx.play(Sfx.whoosh, volume: 0.5);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedContainer(duration: const Duration(milliseconds: 620), curve: Curves.easeOutCubic, height: _up ? widget.height : 24, child: widget.child);
}

class _Line extends StatelessWidget {
  const _Line(this.p, {required this.me});
  final Player p;
  final bool me;

  @override
  Widget build(BuildContext context) => Appear(
        delay: 2600,
        child: Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(color: Mire.ink.withValues(alpha: me ? 0.7 : 0.35), borderRadius: BorderRadius.circular(15)),
          child: Row(children: [
            SizedBox(width: 24, child: Text('${p.rank}', style: HType.show(16, color: Mire.chalk))),
            PlayerAvatar(p.avatar, size: 38, mood: AvatarMood.sad),
            const SizedBox(width: 10),
            Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: HType.text(16.5, weight: 750, color: Mire.chalk))),
            Text(CountUp.format(p.score), style: HType.show(16, color: Mire.chalk)),
          ]),
        ),
      );
}
