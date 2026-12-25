import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/fx.dart';
import '../core/models.dart';
import '../core/room_client.dart';
import '../design/avatar.dart';
import '../design/host_figure.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'draw_pad.dart';
import 'hud.dart';
import 'play.dart';

class RevealScene extends StatelessWidget {
  const RevealScene(this.s, this.room, {super.key});
  final Snapshot s;
  final RoomClient room;

  @override
  Widget build(BuildContext context) {
    final r = s.round!, color = modeInfos[r.mode]!.color, item = r.items.last;
    return Stage(
      color: color,
      mode: r.mode,
      footer: ReactionBar(room),
      child: Column(children: [
        Hud(s, room, color: color, skippable: true),
        Expanded(
          child: switch (item) {
            TextReveal() => _TextItem(s, item, color),
            DrawingReveal() => _DrawingItem(s, item, color),
            SideReveal() => _SideItem(s, item, color),
            WhoReveal() => _WhoItem(s, item, color),
            BluffReveal() => _BluffItem(s, item, color),
            QuizReveal() => _QuizItem(s, item, color),
          },
        ),
      ]),
    );
  }
}

/// Rappel discret de la consigne, au-dessus de ce qu'on révèle.
class _Reminder extends StatelessWidget {
  const _Reminder(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(text, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: HType.text(16.5, weight: 700, color: Mire.on(color), height: 1.22)),
      );
}

/// Les points tombent comme un coup de tampon.
class PointsStamp extends StatelessWidget {
  const PointsStamp(this.points, {super.key, required this.delay});
  final int points, delay;

  @override
  Widget build(BuildContext context) {
    final good = points >= 550;
    return Appear(
      delay: delay, scale: 2.1, turn: 0.35, from: Offset.zero,
      sound: points >= 300 ? Sfx.points : Sfx.sad,
      child: Transform.rotate(
        angle: 0.07,
        child: Block(
          color: Mire.ink, edge: const Color(0xFF4A3F77),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          child: _Later(
            delay: delay,
            child: points == 0 ? Text('Zéro', style: HType.show(24, color: Mire.chalk)) : CountUp(points, prefix: '+', style: HType.show(26, color: good ? Mire.yellow : Mire.chalk)),
          ),
        ),
      ),
    );
  }
}

/// Ne construit son contenu qu'après un délai, pour que son animation parte au bon moment.
class _Later extends StatefulWidget {
  const _Later({required this.delay, required this.child, this.placeholder = const SizedBox()});
  final int delay;
  final Widget child, placeholder;

  @override
  State<_Later> createState() => _LaterState();
}

class _LaterState extends State<_Later> {
  Timer? _timer;
  bool _on = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_timer != null || _on) return;
    if (context.calm) {
      _on = true;
      return;
    }
    _timer = Timer(Duration(milliseconds: widget.delay), () => setState(() => _on = true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _on ? widget.child : widget.placeholder;
}

/// Confettis différés, réservés aux vrais triomphes.
class _Party extends StatelessWidget {
  const _Party({required this.when, required this.delay, required this.child});
  final bool when;
  final int delay;
  final Widget child;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        child,
        if (when) IgnorePointer(child: _Later(delay: delay, child: const Confetti(burst: 1, child: SizedBox.expand()))),
      ]);
}

class _Author extends StatelessWidget {
  const _Author(this.p, this.points, this.color, {this.size = 84});
  final Player? p;
  final int points;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        if (p != null) PlayerAvatar(p!.avatar, size: size, mood: points >= 550 ? AvatarMood.happy : points < 300 ? AvatarMood.sad : AvatarMood.idle),
        const SizedBox(width: 10),
        Flexible(child: Text(p?.name ?? 'Un fantôme', maxLines: 1, overflow: TextOverflow.ellipsis, style: HType.show(20, color: Mire.on(color)))),
      ]);
}

class _TextItem extends StatelessWidget {
  const _TextItem(this.s, this.item, this.color);
  final Snapshot s;
  final TextReveal item;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final r = s.round!;
    final short = item.text.length <= 48;
    return _Party(
      when: item.points >= 850,
      delay: 2300,
      child: FillScroll(
        child: Column(children: [
          _Reminder(r.prompt, color),
          const Spacer(),
          const SizedBox(height: 12),
          if (item.side != null) Padding(padding: const EdgeInsets.only(bottom: 10), child: SideTag(item.side!, item.side == 'A' ? r.sideA! : r.sideB!)),
          Appear(
            delay: 220, scale: 0.4, turn: -0.12, from: const Offset(0, 60), sound: Sfx.reveal,
            child: Bubble(
              color: Mire.chalk,
              tail: const Offset(0.3, 1),
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 24),
              child: SizedBox(width: double.infinity, child: Text(item.text, textAlign: TextAlign.center, style: short ? HType.show(28 * context.k, color: Mire.ink, height: 1.18) : HType.text(24 * context.k, weight: 800, color: Mire.ink, height: 1.2))),
            ),
          ),
          const SizedBox(height: 20),
          Appear(
            delay: 1000, from: const Offset(-60, 0),
            child: Row(children: [
              Expanded(child: Align(alignment: Alignment.centerLeft, child: _Author(s.player(item.playerId), item.points, color))),
              const SizedBox(width: 8),
              PointsStamp(item.points, delay: 2200),
            ]),
          ),
          if (item.votes != null && item.votes! > 0) Appear(delay: 1300, child: Text(item.votes == 1 ? 'Un vote du public' : '${item.votes} votes du public', style: HType.text(15.5, weight: 750, color: Mire.on(color)))),
          const Spacer(),
          const SizedBox(height: 14),
          Appear(delay: 1500, child: _Later(delay: 1500, placeholder: const SizedBox(height: 104), child: HostTalk(hostId: s.settings.hostId, text: item.comment, mood: s.say?.mood ?? HostMood.moqueur, size: 104, fontSize: 17))),
        ]),
      ),
    );
  }
}

class _DrawingItem extends StatefulWidget {
  const _DrawingItem(this.s, this.item, this.color);
  final Snapshot s;
  final DrawingReveal item;
  final Color color;

  @override
  State<_DrawingItem> createState() => _DrawingItemState();
}

class _DrawingItemState extends State<_DrawingItem> with SingleTickerProviderStateMixin {
  /// Le dessin se refait sous les yeux du public.
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.value == 0 && !_c.isAnimating) context.calm ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, item = widget.item, on = Mire.on(widget.color);
    return _Party(
      when: item.points >= 850,
      delay: 3100,
      child: LayoutBuilder(
        builder: (context, box) => FillScroll(
          child: Column(children: [
            _Reminder(s.round!.prompt, widget.color),
            const Spacer(),
            const SizedBox(height: 10),
            Appear(
              scale: 0.7, turn: -0.1, sound: Sfx.reveal,
              child: Transform.rotate(
                angle: -0.02,
                child: SizedBox.square(
                  dimension: math.min(box.maxWidth - HSpace.gutter * 2 - 16, box.maxHeight * 0.44),
                  child: Easel(
                    child: item.strokes.isEmpty
                        ? Center(child: Text('Dessin coupé par la régie', textAlign: TextAlign.center, style: HType.show(20, color: Mire.ink)))
                        : CustomPaint(size: Size.infinite, painter: StrokesPainter(item.strokes, live: _c, repaint: _c), child: const SizedBox.expand()),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Appear(
              delay: 1500,
              child: Row(children: [
                Expanded(child: Align(alignment: Alignment.centerLeft, child: _Author(s.player(item.playerId), item.points, widget.color, size: 66))),
                const SizedBox(width: 8),
                PointsStamp(item.points, delay: 3000),
              ]),
            ),
            if (item.saw.isNotEmpty)
              Appear(
                delay: 2100,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text.rich(TextSpan(children: [const TextSpan(text: 'L’animateur y voit : '), TextSpan(text: item.saw, style: HType.text(16.5, weight: 850, color: on))]), textAlign: TextAlign.center, style: HType.text(16.5, weight: 600, color: on)),
                ),
              ),
            const Spacer(),
            const SizedBox(height: 10),
            Appear(delay: 2300, child: _Later(delay: 2300, placeholder: const SizedBox(height: 92), child: HostTalk(hostId: s.settings.hostId, text: item.comment, mood: s.say?.mood ?? HostMood.moqueur, size: 92))),
          ]),
        ),
      ),
    );
  }
}

class _SideItem extends StatelessWidget {
  const _SideItem(this.s, this.item, this.color);
  final Snapshot s;
  final SideReveal item;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final r = s.round!, team = item.winner == 'A' ? r.teamA : r.teamB;
    return _Party(
      when: team.contains(s.me),
      delay: 900,
      child: FillScroll(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('Le débat est tranché', style: HType.text(18, weight: 750, color: Mire.on(color))),
          const SizedBox(height: 16),
          Appear(delay: 500, scale: 0.3, turn: 0.3, from: Offset.zero, sound: Sfx.reveal, child: Transform.rotate(angle: -0.03, child: SideTag(item.winner, item.label, big: true))),
          const SizedBox(height: 26),
          Appear(
            delay: 900,
            child: Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
              for (final id in team)
                if (s.player(id) case final p?)
                  SizedBox(width: 88, child: Column(children: [PlayerAvatar(p.avatar, size: 80, mood: AvatarMood.happy), Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: HType.text(15, weight: 750, color: Mire.on(color)))])),
            ]),
          ),
          const SizedBox(height: 16),
          Appear(delay: 1300, child: Text('200 points pour tout le camp', style: HType.show(19, color: Mire.on(color)))),
        ]),
      ),
    );
  }
}

class _WhoItem extends StatelessWidget {
  const _WhoItem(this.s, this.item, this.color);
  final Snapshot s;
  final WhoReveal item;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final r = s.round!, on = Mire.on(color);
    final others = item.tally.where((t) => !item.electedIds.contains(t.id)).toList().reversed.toList();
    final stage = 500 + others.length * 380;
    final voters = {for (final t in item.tally) if (item.electedIds.contains(t.id)) ...t.voters}.toList();
    return _Party(
      when: item.electedIds.isNotEmpty,
      delay: stage + 300,
      child: LayoutBuilder(
        builder: (context, box) => FillScroll(
          child: Column(children: [
            _Reminder(r.prompt, color),
            const Spacer(),
            const SizedBox(height: 10),
            if (item.electedIds.isEmpty)
              Text('Personne n’a voté.\nQuel courage.', textAlign: TextAlign.center, style: HType.show(26, color: on))
            else ...[
              Appear(
                delay: stage, scale: 0.2, turn: 0.4, from: Offset.zero, sound: Sfx.reveal,
                child: Wrap(alignment: WrapAlignment.center, spacing: 6, children: [
                  for (final id in item.electedIds.take(4))
                    if (s.player(id) case final p?)
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        PlayerAvatar(p.avatar, size: math.min(box.maxHeight * 0.26, item.electedIds.length > 2 ? 84.0 : item.electedIds.length > 1 ? 124.0 : 170.0), mood: AvatarMood.happy),
                        Text(p.name, style: HType.show(item.electedIds.length > 1 ? 18 : 27, color: on)),
                      ]),
                ]),
              ),
              const SizedBox(height: 10),
              Appear(delay: stage + 450, child: _Voters(s, voters, 'Balancé par', on)),
            ],
            const SizedBox(height: 14),
            for (final (i, t) in others.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Appear(
                  delay: 350 + i * 380, from: const Offset(-50, 0), sound: Sfx.pop,
                  child: Block(
                    color: Mire.chalk, edge: Mire.ink.withValues(alpha: 0.4), depth: 4,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    child: Row(children: [
                      if (s.player(t.id) case final p?) ...[PlayerAvatar(p.avatar, size: 38), const SizedBox(width: 9), Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: HType.text(16.5, weight: 800, color: Mire.ink)))],
                      for (final v in t.voters.take(4))
                        if (s.player(v) case final p?) PlayerAvatar(p.avatar, size: 28),
                      const SizedBox(width: 8),
                      Text('${t.voters.length}', style: HType.show(18, color: Mire.ink)),
                    ]),
                  ),
                ),
              ),
            const Spacer(),
            const SizedBox(height: 8),
            Appear(delay: stage + 800, child: _Later(delay: stage + 800, placeholder: const SizedBox(height: 100), child: HostTalk(hostId: s.settings.hostId, text: item.comment, mood: HostMood.moqueur, size: 100))),
          ]),
        ),
      ),
    );
  }
}

class _Voters extends StatelessWidget {
  const _Voters(this.s, this.ids, this.label, this.ink);
  final Snapshot s;
  final List<String> ids;
  final String label;
  final Color ink;

  @override
  Widget build(BuildContext context) => Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, runSpacing: 4, children: [
        Text(label, style: HType.text(16, weight: 750, color: ink)),
        const SizedBox(width: 4),
        for (final id in ids)
          if (s.player(id) case final p?) Semantics(label: p.name, child: PlayerAvatar(p.avatar, size: 40)),
      ]);
}

class _BluffItem extends StatelessWidget {
  const _BluffItem(this.s, this.item, this.color);
  final Snapshot s;
  final BluffReveal item;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final on = Mire.on(color);
    final authors = [for (final id in item.authorIds) ?s.player(id)];
    final hits = item.voterIds.length;
    final verdictAt = 1000 + hits * 240;
    return _Party(
      when: item.truth && item.voterIds.contains(s.me),
      delay: verdictAt + 200,
      child: FillScroll(
        child: Column(children: [
          _Reminder(s.round!.prompt, color),
          const Spacer(),
          const SizedBox(height: 12),
          Appear(
            scale: 0.5, turn: -0.1,
            child: Block(
              color: Mire.chalk, edge: Mire.ink.withValues(alpha: 0.45), radius: HRadius.l,
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 26),
              child: SizedBox(width: double.infinity, child: Text(item.text, textAlign: TextAlign.center, style: HType.show((item.text.length > 40 ? 22 : 28) * context.k, color: Mire.ink, height: 1.18))),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
            for (final (i, id) in item.voterIds.indexed)
              if (s.player(id) case final p?)
                Appear(
                  delay: 600 + i * 240, from: Offset(i.isEven ? -90 : 90, 60), scale: 0.4, sound: Sfx.pop,
                  child: SizedBox(width: 66, child: Column(children: [PlayerAvatar(p.avatar, size: 60, mood: AvatarMood.idle), Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: HType.text(13.5, weight: 750, color: on))])),
                ),
          ]),
          if (hits == 0) Appear(delay: 500, child: Text('Personne n’y a cru.', style: HType.text(17, weight: 750, color: on))),
          const SizedBox(height: 20),
          Appear(
            delay: verdictAt, scale: 2.4, turn: -0.4, from: Offset.zero, sound: item.truth ? Sfx.reveal : Sfx.sad,
            child: Transform.rotate(
              angle: item.truth ? -0.04 : 0.05,
              child: Block(
                color: item.truth ? Mire.green : Mire.red,
                padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 11),
                child: Text(item.truth ? 'VÉRITÉ' : 'MENSONGE', style: HType.show(31, color: Mire.ink)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (!item.truth)
            Appear(
              delay: verdictAt + 450,
              child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                Text(authors.isEmpty ? 'Signé ${hostOf(s.settings.hostId).name}' : 'Signé', style: HType.text(18, weight: 700, color: on)),
                for (final a in authors) Row(mainAxisSize: MainAxisSize.min, children: [PlayerAvatar(a.avatar, size: 48, mood: AvatarMood.happy), const SizedBox(width: 5), Text(a.name, style: HType.show(18, color: on))]),
              ]),
            )
          else if (item.explanation.isNotEmpty)
            Appear(delay: verdictAt + 500, child: Text(item.explanation, textAlign: TextAlign.center, style: HType.text(17, weight: 650, color: on))),
          const Spacer(flex: 2),
          const SizedBox(height: 10),
        ]),
      ),
    );
  }
}

class _QuizItem extends StatelessWidget {
  const _QuizItem(this.s, this.item, this.color);
  final Snapshot s;
  final QuizReveal item;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final mine = item.picks.where((p) => p.id == s.me).firstOrNull;
    final won = mine != null && mine.points > 0;
    return _Party(
      when: won,
      delay: 700,
      child: FillScroll(
        child: Column(children: [
          PromptCard(item.question, small: true),
          const Spacer(),
          const SizedBox(height: 12),
          for (final (i, c) in item.choices.indexed) Padding(padding: const EdgeInsets.only(bottom: 9), child: _choice(i, c)),
          const SizedBox(height: 8),
          if (mine != null)
            PointsStamp(mine.points, delay: 900)
          else
            Text(s.round!.spectating ? 'Tu regardes cette manche' : 'Pas de réponse, pas de points', style: HType.text(16.5, weight: 750, color: Mire.ink)),
          const Spacer(),
          const SizedBox(height: 12),
          Appear(
            delay: 1100,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              HostFigure(s.settings.hostId, size: 84, mood: won ? HostMood.fier : HostMood.moqueur, talking: false),
              const SizedBox(width: 12),
              Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 14), child: Bubble(tail: const Offset(0, 0.6), child: Text(item.anecdote, style: HType.text(16, weight: 600, color: context.c.text))))),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _choice(int i, String text) {
    final right = i == item.answer;
    final fans = item.picks.where((p) => p.choice == i).toList();
    return _Later(
      delay: 450,
      placeholder: _bar(i, text, quizColors[i], fans, 1),
      child: _bar(i, text, right ? Mire.green : const Color(0xFFE9E2F7), fans, right ? 1 : 0.62, right: right),
    );
  }

  Widget _bar(int i, String text, Color face, List<({String id, int choice, int points})> fans, double opacity, {bool right = false}) => AnimatedOpacity(
        duration: HMotion.base,
        opacity: opacity,
        child: Block(
          color: face,
          edge: right ? null : Mire.ink.withValues(alpha: 0.35),
          border: right ? Mire.ink : null,
          depth: 4,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 34),
            child: Row(children: [
              if (right) const Padding(padding: EdgeInsets.only(right: 9), child: GlyphIcon(Glyph.check, size: 21, color: Mire.ink)),
              Expanded(child: Text(text, style: HType.text(16.5, weight: 800, color: Mire.ink, height: 1.16))),
              for (final p in fans.take(5))
                if (s.player(p.id) case final player?) PlayerAvatar(player.avatar, size: 32, mood: right ? AvatarMood.happy : AvatarMood.sad),
            ]),
          ),
        ),
      );
}
