import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/fx.dart';
import '../core/session.dart';
import '../design/avatar.dart';
import '../design/host_figure.dart';
import '../design/logo.dart';
import '../design/profile.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../game/game_screen.dart';
import 'create.dart';
import 'join.dart';
import 'nav.dart';
import 'rules.dart';
import 'settings.dart';
import 'shop.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _lines = [
    'Ah, vous voilà. Bon. Installez-vous.',
    'Trois joueurs minimum. Oui, il faut avoir des amis.',
    'Je note tout. Surtout ce que vous regretterez.',
    'On m’a promis un public. J’attends toujours.',
    'Aujourd’hui, j’ai décidé d’être juste. Non, je plaisante.',
    'Vos réponses seront jugées. Votre tenue, c’est déjà fait.',
    'J’ai annulé un dîner pour vous. Ne me le faites pas regretter.',
  ];
  int _line = math.Random().nextInt(_lines.length);
  HostMood _mood = HostMood.moqueur;
  bool _resuming = false;

  void _poke() {
    setState(() {
      _line = (_line + 1) % _lines.length;
      _mood = [HostMood.moqueur, HostMood.choque, HostMood.fier, HostMood.colere][_line % 4];
    });
    Fx.play(Sfx.pop);
  }

  Future<void> _resume(String code) async {
    setState(() => _resuming = true);
    try {
      final room = await context.readSession.joinRoom(code);
      if (mounted) await enterStage<void>(context, GameScreen(room: room));
    } catch (e) {
      if (!mounted) return;
      context.readSession.leaveRoom();
      toast(context, 'Cette partie est terminée.', bad: true);
    } finally {
      if (mounted) setState(() => _resuming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.session;
    return Stage(
      safeTop: false,
      safeBottom: false,
      maxWidth: double.infinity,
      child: Column(children: [
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final top = MediaQuery.paddingOf(context).top;
            // Sans la place pour une bulle, Victor garde la vedette et se tait.
            final talks = box.maxHeight - top > 270;
            final size = math.min((box.maxHeight - top) * (talks ? 0.6 : 0.86), math.min(box.maxWidth * 0.68, 330.0));
            return Stack(clipBehavior: Clip.none, children: [
              const Positioned.fill(child: _TestCard()),
              Positioned(
                left: 0, right: 0, bottom: -2,
                child: Center(
                  child: Pressable(
                    label: 'Victor Hostil : ${_lines[_line]}',
                    sound: null,
                    onTap: _poke,
                    builder: (context, p) => Transform.scale(
                      scaleY: 1 - p * 0.04, scaleX: 1 + p * 0.02, alignment: Alignment.bottomCenter,
                      child: HostFigure('victor', size: size, mood: _mood),
                    ),
                  ),
                ),
              ),
              if (talks)
                Positioned(
                left: 0, right: 0, bottom: size * 0.955,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: math.min(box.maxWidth - 60, 320)),
                    child: Bubble(
                      color: Mire.chalk, tail: const Offset(0.5, 1),
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 11),
                      child: Typed(_lines[_line], align: TextAlign.center, perChar: 18, style: HType.text(16, weight: 700, color: Mire.ink)),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: top + 10, left: HSpace.gutter, right: HSpace.gutter,
                child: Row(children: [
                  Expanded(child: Align(alignment: Alignment.centerLeft, child: _ProfileChip(onTap: () => editProfile(context)))),
                  const SizedBox(width: 10),
                  IconBlock(Glyph.settings, label: 'Réglages', onTap: () => go(context, const SettingsScreen())),
                ]),
              ),
            ]);
          }),
        ),
        _Desk(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Center(child: SizedBox(height: 52, child: FittedBox(child: Logo(height: 48)))),
            const SizedBox(height: 14),
            if (s.lastRoom != null) ...[
              ShowButton('Reprendre ${s.lastRoom}', color: Mire.yellow, icon: Glyph.repeat, busy: _resuming, onTap: () => _resume(s.lastRoom!)),
              const SizedBox(height: 10),
            ],
            ShowButton('Créer une partie', onTap: () => go(context, const CreateScreen())),
            const SizedBox(height: 10),
            ShowButton('Rejoindre', color: Mire.cyan, onTap: () => go(context, const JoinScreen())),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _MiniTile(Glyph.shop, 'Boutique', onTap: () => go(context, const ShopScreen()))),
              const SizedBox(width: 10),
              Expanded(child: _MiniTile(Glyph.help, 'Les manches', onTap: () => go(context, const RulesScreen()))),
            ]),
            const SizedBox(height: 10),
            const _DayStatus(),
          ]),
        ),
      ]),
    );
  }
}

/// La régie : le pupitre sur lequel Victor s'accoude.
class _Desk extends StatelessWidget {
  const _Desk({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: context.c.stage, border: const Border(top: BorderSide(color: Mire.ink, width: 6))),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: Padding(padding: EdgeInsets.fromLTRB(HSpace.gutter, 16, HSpace.gutter, math.max(14, MediaQuery.paddingOf(context).bottom)), child: child)),
        ),
      );
}

class _MiniTile extends StatelessWidget {
  const _MiniTile(this.icon, this.text, {required this.onTap});
  final Glyph icon;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TapBlock(
        onTap: onTap,
        label: text,
        depth: 4,
        radius: HRadius.s,
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            GlyphIcon(icon, size: 19),
            const SizedBox(width: 9),
            Text(text, style: HType.text(16, weight: 750, color: context.c.text)),
          ]),
        ),
      );
}

class _DayStatus extends StatelessWidget {
  const _DayStatus();

  @override
  Widget build(BuildContext context) {
    final s = context.session, a = s.account;
    final text = !s.accountKnown
        ? 'Hors ligne pour l’instant'
        : a.unlimited
            ? 'Parties illimitées'
            : a.passActive
                ? 'Pass du soir actif'
                : a.freeGame
                    ? 'Ta partie gratuite du jour t’attend'
                    : 'Partie gratuite jouée. Rejoindre reste gratuit.';
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Container(width: 9, height: 9, decoration: BoxDecoration(color: !s.accountKnown ? context.c.soft : a.canCreate ? Mire.green : Mire.yellow, shape: BoxShape.circle)),
      const SizedBox(width: 8),
      Flexible(child: Text(text, textAlign: TextAlign.center, style: HType.text(14, weight: 600, color: context.c.soft))),
    ]);
  }
}

class _ProfileChip extends StatelessWidget {
  const _ProfileChip({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.session;
    return TapBlock(
      onTap: onTap,
      label: 'Modifier mon profil, ${s.name}',
      radius: HRadius.s,
      depth: 4,
      padding: const EdgeInsets.fromLTRB(5, 1, 14, 1),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        PlayerAvatar(s.avatar, size: 40),
        const SizedBox(width: 8),
        Flexible(child: Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: HType.text(16.5, weight: 800, color: context.c.text))),
      ]),
    );
  }
}

/// La mire : six barres qui respirent comme un égaliseur.
class _TestCard extends StatefulWidget {
  const _TestCard();

  @override
  State<_TestCard> createState() => _TestCardState();
}

class _TestCardState extends State<_TestCard> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 9));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    context.calm ? _c.stop() : _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(painter: _TestCardPainter(_c, context.c.dark)));
}

class _TestCardPainter extends CustomPainter {
  _TestCardPainter(this.t, this.dark) : super(repaint: t);
  final Animation<double> t;
  final bool dark;
  static const _low = [0.80, 0.62, 0.90, 0.70, 0.94, 0.76];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final w = size.width / 6;
    for (var i = 0; i < 6; i++) {
      final wave = math.sin((t.value * 2 + i * 0.37) * 2 * math.pi) * 0.035 + math.sin((t.value * 3 + i * 0.21) * 2 * math.pi) * 0.02;
      final h = size.height * (_low[i] + wave);
      final r = RRect.fromRectAndCorners(Rect.fromLTRB(i * w, 0, (i + 1) * w, h), bottomLeft: Radius.circular(w * 0.3), bottomRight: Radius.circular(w * 0.3));
      canvas.drawRRect(r.shift(const Offset(0, 9)), Paint()..color = Mire.edge(Mire.bars[i]));
      canvas.drawRRect(r, Paint()..color = Mire.bars[i]);
    }
  }

  @override
  bool shouldRepaint(_TestCardPainter old) => old.dark != dark;
}

Future<void> editProfile(BuildContext context, {void Function(String, Avatar)? onSaved}) async {
  final s = context.readSession;
  final name = TextEditingController(text: s.name);
  var avatar = s.avatar;
  await showSheet<void>(
    context,
    (context) => StatefulBuilder(
      builder: (context, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ProfileEditor(name: name, avatar: avatar, onAvatar: (a) => set(() => avatar = a)),
        const SizedBox(height: 18),
        ListenableBuilder(
          listenable: name,
          builder: (context, _) => ShowButton('Enregistrer', onTap: name.text.trim().isEmpty
              ? null
              : () {
                  s.saveProfile(name.text, avatar);
                  onSaved?.call(s.name, avatar);
                  Navigator.pop(context);
                }),
        ),
      ]),
    ),
  );
  // Laisse la feuille se refermer avant de libérer le champ.
  Timer(const Duration(milliseconds: 600), name.dispose);
}
