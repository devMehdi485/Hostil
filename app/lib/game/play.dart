import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/fx.dart';
import '../core/models.dart';
import '../core/room_client.dart';
import '../design/avatar.dart';
import '../design/host_figure.dart';
import '../design/profile.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'draw_pad.dart';
import 'hud.dart';

/// Le moment où l'on répond. Une seule scène, six façons de jouer.
class PlayScene extends StatefulWidget {
  const PlayScene(this.s, this.room, {super.key});
  final Snapshot s;
  final RoomClient room;

  @override
  State<PlayScene> createState() => _PlaySceneState();
}

class _PlaySceneState extends State<PlayScene> {
  final _text = TextEditingController();
  final _fieldKey = GlobalKey();
  final _pad = DrawController();
  String? _picked;

  Snapshot get s => widget.s;
  Round get r => s.round!;
  RoomClient get room => widget.room;
  Color get color => modeInfos[r.mode]!.color;
  bool get _writes => const {Mode.punchline, Mode.debate, Mode.bluff}.contains(r.mode);

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
    _pad.addListener(() {
      // Le bouton d'envoi s'active au premier trait.
      if (_pad.strokes.length <= 1) setState(() {});
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _pad.dispose();
    super.dispose();
  }

  bool get _ready => switch (r.mode) { Mode.draw => !_pad.isEmpty, _ when _writes => _text.text.trim().isNotEmpty, _ => false };

  void _send({bool auto = false}) {
    if (!_ready || r.submitted || r.spectating) return;
    r.mode == Mode.draw ? room.submitDrawing(_pad.strokes) : room.submitText(_text.text.trim());
    if (!auto) {
      Fx.play(Sfx.submit);
      Fx.buzz(Buzz.medium);
    }
    FocusManager.instance.primaryFocus?.unfocus();
  }

  void _pick(String choice) {
    if (r.submitted || _picked != null || r.spectating) return;
    setState(() => _picked = choice);
    Fx.play(Sfx.vote);
    Fx.buzz(Buzz.medium);
    room.submitChoice(choice);
    // Si l'envoi s'est perdu dans une coupure, on rend la main.
    Timer(const Duration(seconds: 3), () {
      if (mounted && !r.submitted) setState(() => _picked = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final typing = MediaQuery.viewInsetsOf(context).bottom > 60;
    final done = r.submitted || r.spectating;
    final choosing = r.mode == Mode.quiz || r.mode == Mode.who;
    return Stage(
      color: color,
      mode: r.mode,
      footer: done || !_writes ? null : _answerBar(typing),
      child: Column(children: [
        // Écran court : le dessin prend toute la place, le retour système suffit pour quitter.
        if (!typing && !(r.mode == Mode.draw && !done && context.tight)) Hud(s, room, color: color) else const SizedBox(height: 10),
        TimerBar(s, room, color: color, quiet: done, onAlmostOver: () => _send(auto: true)),
        Expanded(
          child: AnimatedSwitcher(
            duration: HMotion.base,
            switchInCurve: HMotion.out,
            layoutBuilder: (current, previous) => Stack(fit: StackFit.expand, children: [...previous, ?current]),
            child: done && !(choosing && !r.spectating)
                ? _Sent(s, color: color, key: const ValueKey('sent'), drawing: r.mode == Mode.draw ? _pad.strokes : null)
                : KeyedSubtree(
                    key: const ValueKey('play'),
                    child: switch (r.mode) {
                      Mode.quiz => _Quiz(s, picked: r.myChoice ?? _picked, onPick: _pick),
                      Mode.who => _Who(s, picked: r.myChoice ?? _picked, onPick: _pick),
                      Mode.draw => _Draw(s, _pad, onSend: _ready ? _send : null),
                      _ => _Write(s, color: color),
                    },
                  ),
          ),
        ),
      ]),
    );
  }

  Widget _answerBar(bool typing) {
    final max = r.mode == Mode.bluff ? 60 : 140;
    final field = KeyedSubtree(
      key: _fieldKey,
      child: HField(
        controller: _text,
        onColor: true,
        label: 'Ta réponse',
        hint: switch (r.mode) { Mode.bluff => 'Ton mensonge', Mode.debate => 'Ton argument', _ => 'Ta vanne' },
        maxLength: max,
        minLines: 1,
        maxLines: typing ? 2 : 3,
        action: TextInputAction.send,
        onSubmitted: (_) => _send(),
      ),
    );
    final left = max - _text.text.characters.length;
    if (typing) {
      return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: field),
        const SizedBox(width: 10),
        IconBlock(Glyph.check, label: 'Envoyer', size: 60, color: _ready ? Mire.ink : null, onTap: _ready ? _send : null),
      ]);
    }
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
      Padding(padding: const EdgeInsets.only(right: 6, bottom: 5), child: Text('$left', style: HType.text(14, weight: 750, color: Mire.on(color)))),
      field,
      const SizedBox(height: 10),
      ShowButton('Envoyer', color: Mire.ink, onTap: _ready ? _send : null),
    ]);
  }
}

/// Garde « a-t-elle » en un seul morceau au bout d'une ligne.
String glue(String s) => s.replaceAllMapped(RegExp('(\\S)-t-(il|elle|on)'), (m) => '${m[1]}\u2060-\u2060t\u2060-\u2060${m[2]}');

/// La consigne, en grand, sur un carton blanc.
class PromptCard extends StatelessWidget {
  const PromptCard(this.text, {super.key, this.small = false, this.kicker, this.note});
  final String text;
  final bool small;
  final String? kicker, note;

  @override
  Widget build(BuildContext context) => Block(
        color: Mire.chalk,
        edge: Mire.ink.withValues(alpha: 0.4),
        radius: HRadius.l,
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: small ? (context.tight ? 9 : 13) : (context.tight ? 13 : 22)),
        child: SizedBox(
          width: double.infinity,
          child: Column(children: [
            if (kicker != null) ...[Text(kicker!, textAlign: TextAlign.center, style: HType.text(14.5, weight: 750, color: const Color(0xFF5D5480))), const SizedBox(height: 5)],
            Text(glue(text), textAlign: TextAlign.center, style: HType.text(small ? 19 : (text.length > 110 ? 21 : 25) * context.k, weight: 800, color: Mire.ink, height: 1.22)),
            if (note != null) ...[const SizedBox(height: 10), Text(note!, textAlign: TextAlign.center, style: HType.text(15.5, weight: 650, color: const Color(0xFF5D5480)))],
          ]),
        ),
      );
}

class _Write extends StatelessWidget {
  const _Write(this.s, {required this.color});
  final Snapshot s;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final r = s.round!;
    return FillScroll(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Appear(
          scale: 0.86,
          child: PromptCard(
            r.prompt,
            kicker: switch (r.mode) { Mode.debate => 'La question qui divise', Mode.bluff => 'Invente une réponse crédible', _ => null },
            note: r.constraint,
          ),
        ),
        if (r.mode == Mode.debate) ...[const SizedBox(height: 18), Appear(delay: 260, child: _Camps(s))],
        const SizedBox(height: 10),
      ]),
    );
  }
}

/// Les deux camps du débat. Le mien est en avant.
class _Camps extends StatelessWidget {
  const _Camps(this.s);
  final Snapshot s;

  @override
  Widget build(BuildContext context) {
    final r = s.round!;
    return Column(children: [
      if (r.mySide != null) ...[
        Text('Tu défends', style: HType.text(16, weight: 750, color: Mire.ink)),
        const SizedBox(height: 7),
        Transform.rotate(angle: -0.02, child: SideTag(r.mySide!, r.mySide == 'A' ? r.sideA! : r.sideB!, big: true)),
        const SizedBox(height: 14),
      ],
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (side, team) in [('A', r.teamA), ('B', r.teamB)])
          Expanded(
            child: Column(children: [
              Audience(s, ids: team, size: 34, names: false),
              const SizedBox(height: 4),
              Text(side == 'A' ? r.sideA! : r.sideB!, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: HType.text(14, weight: 750, color: Mire.ink)),
            ]),
          ),
      ]),
    ]);
  }
}

class SideTag extends StatelessWidget {
  const SideTag(this.side, this.label, {super.key, this.big = false});
  final String side, label;
  final bool big;

  static Color colorOf(String side) => side == 'A' ? Mire.yellow : Mire.cyan;

  @override
  Widget build(BuildContext context) => Block(
        color: colorOf(side),
        radius: big ? HRadius.m : 11,
        depth: big ? 5 : 3,
        padding: EdgeInsets.symmetric(horizontal: big ? 20 : 11, vertical: big ? 11 : 5),
        child: Text(label, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: big ? HType.show(20, color: Mire.ink) : HType.text(14.5, weight: 750, color: Mire.ink)),
      );
}

const quizColors = [Mire.red, Mire.cyan, Mire.pink, Mire.green];

class _Quiz extends StatelessWidget {
  const _Quiz(this.s, {required this.picked, required this.onPick});
  final Snapshot s;
  final String? picked;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final r = s.round!, tight = context.tight;
    return FillScroll(
      child: Column(children: [
        const Spacer(),
        Appear(scale: 0.86, child: PromptCard(r.prompt, kicker: 'Question ${r.quizIndex + 1} sur 3')),
        const Spacer(),
        SizedBox(height: tight ? 10 : 16),
        for (final (i, c) in r.choices.indexed)
          Padding(
            padding: EdgeInsets.only(bottom: tight ? 7 : 11),
            child: Appear(
              delay: 420 + i * 90,
              from: Offset(i.isEven ? -60 : 60, 0),
              child: AnimatedOpacity(
                duration: HMotion.base,
                opacity: picked == null || picked == '$i' ? 1 : 0.42,
                child: TapBlock(
                  label: 'Réponse ${'ABCD'[i]} : $c',
                  selected: picked == '$i',
                  sound: null,
                  onTap: picked == null ? () => onPick('$i') : null,
                  color: quizColors[i],
                  border: picked == '$i' ? Mire.ink : null,
                  padding: EdgeInsets.symmetric(horizontal: 14, vertical: tight ? 6 : 13),
                  child: Row(children: [
                    Container(width: 34, height: 34, decoration: BoxDecoration(color: Mire.ink, borderRadius: BorderRadius.circular(11)), child: Center(child: Text('ABCD'[i], textScaler: TextScaler.noScaling, style: HType.show(17, color: quizColors[i])))),
                    const SizedBox(width: 13),
                    Expanded(child: Text(c, style: HType.text(18, weight: 800, color: Mire.ink, height: 1.18))),
                  ]),
                ),
              ),
            ),
          ),
        SizedBox(
          height: 26,
          child: AnimatedOpacity(
            duration: HMotion.base,
            opacity: picked == null ? 0 : 1,
            child: Text(_progress(s), style: HType.text(15.5, weight: 750, color: Mire.ink)),
          ),
        ),
      ]),
    );
  }
}

String _progress(Snapshot s) {
  final wait = [for (final id in s.round!.participants) ?s.player(id)].where((p) => !p.done && p.connected).toList();
  return switch (wait.length) { 0 => 'Tout le monde a répondu', 1 => 'On attend ${wait.first.name}', _ => 'On attend encore ${wait.length} joueurs' };
}

class _Who extends StatelessWidget {
  const _Who(this.s, {required this.picked, required this.onPick});
  final Snapshot s;
  final String? picked;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final r = s.round!;
    final people = [for (final id in r.participants) ?s.player(id)];
    return LayoutBuilder(builder: (context, box) {
      final cols = people.length <= 4 ? 2 : people.length <= 6 && box.maxHeight > 520 ? 2 : people.length > 6 && context.tight ? 4 : 3;
      final gap = cols == 4 ? 8.0 : 12.0;
      final w = (math.min(box.maxWidth, 520.0) - HSpace.gutter * 2 - gap * (cols - 1)) / cols - 0.1;
      final face = math.min(w * 0.6, people.length > 4 ? 76.0 : 104.0);
      return FillScroll(
        child: Column(children: [
          const Spacer(),
          Appear(scale: 0.86, child: PromptCard(r.prompt)),
          const Spacer(),
          const SizedBox(height: 16),
          Wrap(alignment: WrapAlignment.center, spacing: gap, runSpacing: 11, children: [
            for (final (i, p) in people.indexed)
              SizedBox(
                width: w,
                child: Appear(
                  delay: 340 + i * 70, scale: 0.6,
                  child: AnimatedOpacity(
                    duration: HMotion.base,
                    opacity: picked == null || picked == p.id ? 1 : 0.42,
                    child: TapBlock(
                      label: 'Voter pour ${p.name}',
                      selected: picked == p.id,
                      sound: null,
                      onTap: picked == null ? () => onPick(p.id) : null,
                      color: Mire.chalk, edge: Mire.ink.withValues(alpha: 0.4),
                      border: picked == p.id ? Mire.ink : null,
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
                      child: Column(children: [
                        PlayerAvatar(p.avatar, size: face, mood: picked == p.id ? AvatarMood.sad : AvatarMood.idle),
                        const SizedBox(height: 4),
                        cols == 4
                            ? Text(p.id == s.me ? 'Moi' : p.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: HType.text(13, weight: 800, color: Mire.ink))
                            : FitText(p.id == s.me ? 'Moi' : p.name, style: HType.text(16.5, weight: 800, color: Mire.ink)),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 12),
          Text(picked == null ? 'Vote secret. Enfin, jusqu’aux résultats.' : _progress(s), textAlign: TextAlign.center, style: HType.text(15.5, weight: 750, color: Mire.ink)),
          const SizedBox(height: 4),
        ]),
      );
    });
  }
}

class _Draw extends StatelessWidget {
  const _Draw(this.s, this.pad, {required this.onSend});
  final Snapshot s;
  final DrawController pad;
  final VoidCallback? onSend;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: HSpace.gutter),
        child: Column(children: [
          Appear(child: PromptCard(s.round!.prompt, small: true)),
          const SizedBox(height: 12),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final size = math.min(box.maxWidth, box.maxHeight - 6);
              return Center(child: Appear(delay: 200, scale: 0.8, child: SizedBox(width: size, child: DrawPad(pad, size: size))));
            }),
          ),
          const SizedBox(height: 8),
          DrawTools(pad),
          const SizedBox(height: 10),
          ShowButton('J’expose', color: Mire.ink, onTap: onSend),
        ]),
      );
}

/// Réponse partie : l'animateur meuble pendant que les autres finissent.
class _Sent extends StatefulWidget {
  const _Sent(this.s, {super.key, required this.color, this.drawing});
  final Snapshot s;
  final Color color;
  final List<Stroke>? drawing;

  @override
  State<_Sent> createState() => _SentState();
}

class _SentState extends State<_Sent> {
  int _line = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _line = math.Random().nextInt(math.max(1, widget.s.round!.waitLines.length));
    _timer = Timer.periodic(const Duration(seconds: 7), (_) => setState(() => _line++));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s, r = s.round!, on = Mire.on(widget.color);
    final lines = r.waitLines;
    final drawing = widget.drawing;
    return LayoutBuilder(
      builder: (context, box) => FillScroll(
        child: Column(children: [
          const Spacer(),
          Appear(
            scale: 1.8, turn: -0.3, from: Offset.zero,
            child: Transform.rotate(angle: -0.05, child: Text(r.spectating ? 'Tu regardes' : 'C’est envoyé', textAlign: TextAlign.center, style: HType.show(32, color: on))),
          ),
          const SizedBox(height: 14),
          if (r.spectating)
            Text('Tu entres en jeu à la prochaine manche.', textAlign: TextAlign.center, style: HType.text(17, weight: 650, color: on))
          else if (drawing != null && drawing.isNotEmpty)
            Transform.rotate(angle: 0.03, child: SizedBox(width: math.min(190, box.maxHeight * 0.32), child: AspectRatio(aspectRatio: 1, child: Easel(child: CustomPaint(painter: StrokesPainter(drawing), child: const SizedBox.expand())))))
          else if (r.myText != null)
            Appear(delay: 120, child: Bubble(color: Mire.chalk, tail: const Offset(0.5, 1), child: Text(r.myText!, textAlign: TextAlign.center, style: HType.text(19, weight: 750, color: Mire.ink)))),
          const Spacer(),
          const SizedBox(height: 18),
          Audience(s, ids: r.participants, ink: on),
          const SizedBox(height: 8),
          Text(_progress(s), textAlign: TextAlign.center, style: HType.text(16, weight: 750, color: on)),
          const Spacer(),
          const SizedBox(height: 14),
          HostTalk(hostId: s.settings.hostId, text: lines.isEmpty ? '' : lines[_line % lines.length], size: 96, mood: HostMood.values[_line % 3]),
          ReactionBar(context.findAncestorWidgetOfExactType<PlayScene>()!.room),
          const SizedBox(height: 6),
        ]),
      ),
    );
  }
}
