import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/catalog.dart';
import '../core/fx.dart';
import '../core/models.dart';
import '../core/room_client.dart';
import '../core/session.dart';
import '../design/art.dart';
import '../design/avatar.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';

/// Bandeau haut pendant l'émission : quitter, avancement, signaler ou passer.
class Hud extends StatelessWidget {
  const Hud(this.s, this.room, {super.key, this.color, this.skippable = false});
  final Snapshot s;
  final RoomClient room;

  /// Fond sur lequel le bandeau est posé.
  final Color? color;
  final bool skippable;

  @override
  Widget build(BuildContext context) {
    final r = s.round;
    final ink = color == null ? context.c.text : Mire.on(color!);
    return Padding(
      padding: const EdgeInsets.fromLTRB(HSpace.gutter, 10, HSpace.gutter, 8),
      child: Row(children: [
        IconBlock(Glyph.close, label: 'Quitter la partie', size: 42, onTap: () => askLeave(context, room)),
        const SizedBox(width: 12),
        Expanded(
          child: r == null
              ? const SizedBox()
              : Semantics(
                  label: 'Manche ${r.index + 1} sur ${r.total}',
                  excludeSemantics: true,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i < r.total; i++)
                      Flexible(
                        child: AnimatedContainer(
                          duration: HMotion.base,
                          curve: HMotion.pop,
                          width: i == r.index ? 30 : 13, height: 13,
                          margin: const EdgeInsets.symmetric(horizontal: 2.5),
                          decoration: BoxDecoration(color: ink.withValues(alpha: i <= r.index ? 1 : 0.24), borderRadius: BorderRadius.circular(7)),
                        ),
                      ),
                  ]),
                ),
        ),
        const SizedBox(width: 12),
        IconBlock(Glyph.flag, label: 'Signaler un contenu', size: 42, onTap: () => showReport(context, s)),
        if (skippable && s.isCreator) ...[const SizedBox(width: 8), IconBlock(Glyph.skip, label: 'Passer', size: 42, color: color == null && context.c.dark ? Mire.chalk : Mire.ink, onTap: room.skip)],
      ]),
    );
  }
}

Future<void> askLeave(BuildContext context, RoomClient room) async {
  final creator = room.state?.isCreator ?? false;
  final yes = await confirm(
    context,
    title: 'Quitter le plateau ?',
    body: creator ? 'La partie continue sans toi : quelqu’un d’autre prend les commandes.' : 'La partie continue sans toi. L’animateur aura forcément un mot à dire.',
    yes: 'Quitter',
    no: 'Je reste',
  );
  if (yes) room.leave();
}

// --- Chronomètre ------------------------------------------------------------------

/// Barre de temps. Bat des secondes sur la fin et prévient juste avant zéro.
class TimerBar extends StatefulWidget {
  const TimerBar(this.s, this.room, {super.key, required this.color, this.quiet = false, this.onAlmostOver});
  final Snapshot s;
  final RoomClient room;

  /// Couleur du plateau, pour choisir l'encre.
  final Color color;

  /// Vrai une fois la réponse envoyée : plus besoin de stresser personne.
  final bool quiet;
  final VoidCallback? onAlmostOver;

  @override
  State<TimerBar> createState() => _TimerBarState();
}

class _TimerBarState extends State<TimerBar> {
  Timer? _timer;
  int _left = 0;
  double _part = 1;
  bool _warned = false;

  @override
  void initState() {
    super.initState();
    _read();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  @override
  void didUpdateWidget(TimerBar old) {
    super.didUpdateWidget(old);
    if (old.s.key != widget.s.key) _warned = false;
  }

  void _read() {
    final left = widget.room.remaining, d = widget.s.deadline;
    if (left == null || d == null) return;
    _left = (left.inMilliseconds / 1000).ceil();
    _part = (left.inMilliseconds / math.max(1, d - widget.s.startedAt)).clamp(0, 1);
  }

  void _tick() {
    if (!mounted) return;
    final before = _left;
    setState(_read);
    final left = widget.room.remaining;
    if (left == null || widget.quiet) return;
    if (_left != before && _left <= 5 && _left > 0) {
      Fx.play(Sfx.tick, volume: 0.7);
      Fx.buzz(_left <= 3 ? Buzz.medium : Buzz.light);
    }
    if (_left != before && _left == 0) Fx.play(Sfx.timeup, volume: 0.7);
    if (!_warned && left.inMilliseconds < 500) {
      _warned = true;
      widget.onAlmostOver?.call();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = Mire.on(widget.color);
    final hot = _left <= 5 && !widget.quiet;
    return Padding(
      padding: const EdgeInsets.fromLTRB(HSpace.gutter, 2, HSpace.gutter, 10),
      child: Semantics(
        label: '$_left secondes',
        excludeSemantics: true,
        child: Row(children: [
          Expanded(
            child: Container(
              height: 18,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(color: ink.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(9)),
              alignment: Alignment.centerLeft,
              child: AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 120),
                widthFactor: _part, heightFactor: 1,
                child: DecoratedBox(decoration: BoxDecoration(color: hot ? (widget.color == Mire.red ? Mire.yellow : Mire.red) : widget.color, borderRadius: BorderRadius.circular(5))),
              ),
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 40,
            child: AnimatedScale(
              scale: hot && _left.isOdd ? 1.22 : 1,
              duration: HMotion.quick,
              child: FitText('$_left', align: Alignment.centerRight, style: HType.show(20, color: ink)),
            ),
          ),
        ]),
      ),
    );
  }
}

// --- Public ------------------------------------------------------------------------

/// Rangée de joueurs, avec une coche pour ceux qui ont fini.
class Audience extends StatelessWidget {
  const Audience(this.s, {super.key, this.ids, this.size = 52, this.checks = true, this.names = true, this.ink});
  final Snapshot s;
  final List<String>? ids;
  final double size;
  final bool checks, names;
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final list = ids == null ? s.players : [for (final id in ids!) ?s.player(id)];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8, runSpacing: 6,
      children: [
        for (final p in list)
          SizedBox(
            width: size + 14,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Stack(clipBehavior: Clip.none, children: [
                AnimatedSlide(
                  offset: Offset(0, checks && p.done ? -0.06 : 0),
                  duration: HMotion.base,
                  curve: HMotion.pop,
                  child: PlayerAvatar(p.avatar, size: size, mood: !p.connected ? AvatarMood.asleep : checks && p.done ? AvatarMood.happy : AvatarMood.idle),
                ),
                if (checks)
                  Positioned(
                    right: -5, bottom: -2,
                    child: AnimatedScale(
                      scale: p.done ? 1 : 0,
                      duration: HMotion.base,
                      curve: HMotion.pop,
                      child: Container(
                        width: size * 0.42, height: size * 0.42,
                        decoration: const BoxDecoration(color: Mire.ink, shape: BoxShape.circle),
                        child: Center(child: GlyphIcon(Glyph.check, size: size * 0.25, color: Mire.green)),
                      ),
                    ),
                  ),
              ]),
              if (names) ...[
                const SizedBox(height: 3),
                Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: HType.text(13, weight: 700, color: ink ?? context.c.text)),
              ],
            ]),
          ),
      ],
    );
  }
}

/// Réactions rapides : huit dessins à envoyer au salon.
class ReactionBar extends StatelessWidget {
  const ReactionBar(this.room, {super.key, this.onColor = true});
  final RoomClient room;
  final bool onColor;

  static const names = ['Mort de rire', 'Cœur', 'Tomate', 'Feu', 'Crâne', 'Choc', 'Étoile', 'Zzz'];

  @override
  Widget build(BuildContext context) => Block(
        color: onColor ? Mire.ink : null,
        edge: onColor ? Mire.ink.withValues(alpha: 0.4) : null,
        depth: 4,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Row(children: [
          for (var i = 0; i < 8; i++)
            Expanded(
              child: Pressable(
                label: names[i],
                sound: Sfx.pop,
                onTap: () => room.react(i),
                builder: (context, p) => SizedBox(
                  height: 44,
                  child: Center(child: Transform.scale(scale: 1 + p * 0.35, child: Art.reaction(i, size: 28))),
                ),
              ),
            ),
        ]),
      );
}

/// Les réactions reçues montent en flottant, avec le nom de l'expéditeur.
class ReactionLayer extends StatefulWidget {
  const ReactionLayer(this.room, {super.key});
  final RoomClient room;

  @override
  State<ReactionLayer> createState() => _ReactionLayerState();
}

class _ReactionLayerState extends State<ReactionLayer> {
  final _live = <({int id, int emoji, String name, double x})>[];
  StreamSubscription<Object?>? _sub;
  final _random = math.Random();
  int _next = 0;

  @override
  void initState() {
    super.initState();
    _sub = widget.room.reactions.listen((r) {
      if (!mounted || _live.length > 24) return;
      final name = widget.room.state?.player(r.from)?.name ?? '';
      setState(() => _live.add((id: _next++, emoji: r.emoji, name: name, x: 0.08 + _random.nextDouble() * 0.74)));
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(
          builder: (context, box) => Stack(children: [
            for (final r in _live)
              _Floating(
                key: ValueKey(r.id), box: box.biggest, x: r.x, name: r.name, emoji: r.emoji, calm: context.calm,
                onGone: () {
                  if (mounted) setState(() => _live.removeWhere((x) => x.id == r.id));
                },
              ),
          ]),
        ),
      );
}

class _Floating extends StatefulWidget {
  const _Floating({super.key, required this.box, required this.x, required this.name, required this.emoji, required this.calm, required this.onGone});
  final Size box;
  final double x;
  final String name;
  final int emoji;
  final bool calm;
  final VoidCallback onGone;

  @override
  State<_Floating> createState() => _FloatingState();
}

class _FloatingState extends State<_Floating> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2300))..forward().whenComplete(widget.onGone);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Art.reaction(widget.emoji, size: 54),
          Container(
            margin: const EdgeInsets.only(top: 3),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: Mire.ink, borderRadius: BorderRadius.circular(8)),
            child: Text(widget.name, style: HType.text(12, weight: 750, color: Mire.chalk)),
          ),
        ]),
        builder: (context, child) {
          final t = _c.value, rise = widget.calm ? 0.35 : Curves.easeOutCubic.transform(t) * 0.55;
          return Positioned(
            left: widget.box.width * widget.x + (widget.calm ? 0 : math.sin(t * 7) * 12),
            bottom: widget.box.height * (0.1 + rise),
            child: Opacity(
              opacity: (1 - t) < 0.3 ? (1 - t) / 0.3 : 1,
              child: Transform.scale(scale: HMotion.pop.transform((t * 6).clamp(0, 1)), child: child),
            ),
          );
        },
      );
}

// --- Signalement ----------------------------------------------------------------------

/// Tout ce qui est à l'écran peut être signalé : l'IA comme les joueurs.
Future<void> showReport(BuildContext context, Snapshot s) {
  final r = s.round;
  final items = <({String label, String content, bool ai})>[
    if (s.say != null) (label: hostOf(s.settings.hostId).name, content: s.say!.text, ai: true),
    if (r != null && r.prompt.isNotEmpty) (label: 'La question', content: r.prompt, ai: true),
    for (final i in r?.items ?? const <RevealItem>[])
      if (i is TextReveal)
        (label: s.player(i.playerId)?.name ?? 'Un joueur', content: i.text, ai: false)
      else if (i is DrawingReveal)
        (label: 'Dessin de ${s.player(i.playerId)?.name ?? 'quelqu’un'}', content: '[dessin] ${r!.prompt}', ai: false),
    for (final o in r?.options ?? const <VoteOption>[])
      if (!o.mine) (label: 'Une réponse', content: o.text, ai: false),
    for (final p in s.players)
      if (p.id != s.me) (label: 'Le pseudo', content: p.name, ai: false),
  ];
  return showSheet<void>(context, (context) => _ReportSheet(s.code, items));
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet(this.code, this.items);
  final String code;
  final List<({String label, String content, bool ai})> items;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  int? _picked;
  int _reason = 0;
  bool _busy = false;
  static const _reasons = ['Haineux', 'Sexuel', 'Harcèlement', 'Dangereux', 'Autre'];

  Future<void> _send() async {
    setState(() => _busy = true);
    final i = widget.items[_picked!];
    try {
      await context.readSession.api.report(room: widget.code, ai: i.ai, content: i.content, reason: _reasons[_reason]);
      if (!mounted) return;
      Navigator.pop(context);
      toast(context, 'Signalement envoyé. Merci.');
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      toast(context, e.message, bad: true);
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Signaler un contenu', style: HType.show(22, color: context.c.text)),
        const SizedBox(height: 6),
        Text('Qu’est-ce qui pose problème ? On relit chaque signalement.', style: HType.text(15.5, color: context.c.soft)),
        const SizedBox(height: 14),
        for (final (i, item) in widget.items.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: TapBlock(
              label: '${item.label} : ${item.content}',
              selected: _picked == i,
              onTap: () => setState(() => _picked = i),
              color: _picked == i ? Mire.yellow : context.c.field,
              edge: _picked == i ? null : context.c.cardEdge,
              depth: 3,
              radius: HRadius.s,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(item.label, style: HType.text(13.5, weight: 750, color: _picked == i ? Mire.ink : context.c.soft)),
                Text(item.content, maxLines: 2, overflow: TextOverflow.ellipsis, style: HType.text(15.5, weight: 600, color: _picked == i ? Mire.ink : context.c.text)),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (i, r) in _reasons.indexed)
            TapBlock(
              label: r, selected: _reason == i, depth: 3, radius: 11,
              color: _reason == i ? Mire.cyan : context.c.field, edge: _reason == i ? null : context.c.cardEdge,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              onTap: () => setState(() => _reason = i),
              child: Text(r, style: HType.text(15, weight: 700, color: _reason == i ? Mire.ink : context.c.text)),
            ),
        ]),
        const SizedBox(height: 18),
        ShowButton('Envoyer', busy: _busy, onTap: _picked == null ? null : _send),
      ]);
}
