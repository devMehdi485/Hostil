import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/fx.dart';
import '../core/models.dart';
import '../core/session.dart';
import '../design/art.dart';
import '../design/avatar.dart';
import '../design/host_figure.dart';
import '../design/profile.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'home.dart';
import 'nav.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  final _name = TextEditingController();
  late Avatar _avatar = context.readSession.avatar;
  int _page = 0;
  bool _adult = false;

  static const _colors = [Mire.yellow, Mire.cyan, Mire.pink];

  @override
  void initState() {
    super.initState();
    _name.text = context.readSession.name;
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _pages.dispose();
    _name.dispose();
    super.dispose();
  }

  void _next() {
    if (_page < 3) {
      _pages.animateToPage(_page + 1, duration: context.calm ? const Duration(milliseconds: 1) : const Duration(milliseconds: 520), curve: Curves.easeOutQuint);
      return;
    }
    context.readSession
      ..saveProfile(_name.text, _avatar)
      ..finishOnboarding();
    Fx.play(Sfx.jingle);
    Fx.buzz(Buzz.success);
    enterStage<void>(context, const HomeScreen(), replace: true);
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == 3;
    final ready = !last || (_name.text.trim().isNotEmpty && _adult);
    return PopScope(
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pages.previousPage(duration: HMotion.base, curve: HMotion.out);
      },
      child: AnimatedBuilder(
        animation: _pages,
        builder: (context, child) {
          final p = _pages.hasClients ? _pages.page ?? 0 : 0.0;
          final stage = context.c.stage;
          final list = [..._colors, stage];
          final i = p.floor().clamp(0, 2);
          final color = Color.lerp(list[i], list[i + 1], (p - i).clamp(0, 1))!;
          return Stage(
            color: p >= 3 ? null : color,
            footer: Column(mainAxisSize: MainAxisSize.min, children: [
              if (last && MediaQuery.viewInsetsOf(context).bottom < 60) _Consent(value: _adult, onChanged: (v) => setState(() => _adult = v)),
              Row(children: [
                Expanded(
                  child: Row(children: [
                    for (var i = 0; i < 4; i++)
                      AnimatedContainer(
                        duration: HMotion.base,
                        curve: HMotion.pop,
                        width: i == _page ? 26 : 10, height: 10,
                        margin: const EdgeInsets.only(right: 7),
                        decoration: BoxDecoration(color: (last ? context.c.text : Mire.ink).withValues(alpha: i == _page ? 1 : 0.28), borderRadius: BorderRadius.circular(5)),
                      ),
                  ]),
                ),
                SizedBox(width: 190, child: ShowButton(last ? 'C’est moi' : 'Suivant', color: last ? Mire.red : Mire.chalk, onTap: ready ? _next : null)),
              ]),
            ]),
            child: child!,
          );
        },
        child: PageView(controller: _pages, onPageChanged: (i) => setState(() => _page = i), children: [
          const _Pitch(
            title: 'Voici Victor.\nIl anime.\nVous subissez.',
            body: 'Une IA mène l’émission en direct : elle invente les manches, lit vos réponses et les note sans la moindre diplomatie.',
            art: _VictorScene(),
          ),
          const _Pitch(
            title: 'Un code,\nchacun son\ntéléphone.',
            body: 'Une personne ouvre le plateau, les autres tapent quatre lettres. De 3 à 8 joueurs, dans le même salon ou à distance.',
            art: _CodeScene(),
          ),
          const _Pitch(
            title: 'Vingt minutes.\nZéro dignité.',
            body: 'Quiz, vannes, dessins, débats, bluff. Aucune partie ne ressemble à la précédente, et la dernière manche compte double.',
            art: _ModesScene(),
          ),
          LayoutBuilder(
            builder: (context, box) => FillScroll(
            padding: const EdgeInsets.fromLTRB(HSpace.gutter, 18, HSpace.gutter, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              FitText('Et toi, t’es qui ?', align: Alignment.centerLeft, style: HType.show(30, color: context.c.text)),
              const SizedBox(height: 14),
              ProfileEditor(name: _name, avatar: _avatar, onAvatar: (a) => setState(() => _avatar = a), preview: (box.maxHeight * 0.34).clamp(96, 240)),
            ]),
          ),
          ),
        ]),
      ),
    );
  }
}

class _Pitch extends StatelessWidget {
  const _Pitch({required this.title, required this.body, required this.art});
  final String title, body;
  final Widget art;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => FillScroll(
          padding: const EdgeInsets.fromLTRB(26, 16, 26, 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Center(child: SizedBox(height: (box.maxHeight * 0.42).clamp(context.tight ? 120 : 170, 380), child: FittedBox(child: art)))),
            const SizedBox(height: 14),
            FitTextBlock(title, style: HType.show(context.tight ? 28 : 36, color: Mire.ink, height: 1.1)),
            const SizedBox(height: 12),
            Text(body, style: HType.text(context.tight ? 16 : 17.5, weight: 600, color: Mire.ink)),
            const SizedBox(height: 14),
          ]),
        ),
      );
}

/// Bloc de lignes choisies, réduit en entier si l'écran est étroit.
class FitTextBlock extends StatelessWidget {
  const FitTextBlock(this.text, {super.key, required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(text, style: style));
}

class _VictorScene extends StatelessWidget {
  const _VictorScene();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 330, height: 330,
        child: Stack(alignment: Alignment.bottomCenter, children: [
          Container(width: 280, height: 280, decoration: const BoxDecoration(color: Mire.chalk, shape: BoxShape.circle)),
          const Positioned(bottom: 25, child: ClipOval(child: SizedBox(width: 280, height: 330, child: OverflowBox(maxHeight: 330, child: Align(alignment: Alignment.bottomCenter, child: HostFigure('victor', size: 270, mood: HostMood.moqueur)))))),
          for (var i = 0; i < 3; i++)
            Positioned(
              top: [20.0, 6.0, 74.0][i], left: [6.0, 236.0, 266.0][i],
              child: Appear(delay: 300 + i * 160, child: Transform.rotate(angle: [-0.2, 0.15, 0.3][i], child: Art.reaction([2, 0, 3][i], size: [64.0, 56.0, 50.0][i]))),
            ),
        ]),
      );
}

class _CodeScene extends StatelessWidget {
  const _CodeScene();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 340, height: 300,
        child: Stack(alignment: Alignment.center, children: [
          for (final (i, (x, y)) in const [(0, (8.0, 6.0)), (1, (122.0, -4.0)), (2, (238.0, 10.0)), (3, (30.0, 196.0)), (4, (214.0, 200.0))])
            Positioned(left: x, top: y, child: Appear(delay: 200 + i * 110, child: PlayerAvatar(Avatar(shape: [0, 4, 8, 9, 6][i], color: [4, 0, 7, 3, 6][i], face: [0, 3, 1, 5, 2][i], extra: [1, 4, 0, 9, 6][i]), size: 96))),
          Positioned(
            top: 108,
            child: Row(children: [
              for (final (i, l) in 'RFKT'.split('').indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Appear(delay: 100 + i * 90, child: Block(color: Mire.ink, edge: const Color(0xFF4A3F77), padding: EdgeInsets.zero, child: SizedBox(width: 68, height: 78, child: Center(child: Text(l, style: HType.show(42, color: Mire.chalk)))))),
                ),
            ]),
          ),
        ]),
      );
}

class _ModesScene extends StatelessWidget {
  const _ModesScene();

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 348, height: 236,
        child: Wrap(spacing: 12, runSpacing: 12, children: [
          for (final (i, m) in Mode.values.indexed)
            Appear(
              delay: 120 + i * 90,
              child: Block(
                color: const [Mire.yellow, Mire.chalk, Mire.cyan, Mire.green, Mire.red, Mire.blue][i],
                radius: 24,
                padding: const EdgeInsets.all(11),
                child: Art.mode(m, size: 86),
              ),
            ),
        ]),
      );
}

class _Consent extends StatelessWidget {
  const _Consent({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final api = context.readSession.api;
    final style = HType.text(14.5, weight: 600, color: context.c.soft);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Pressable(
        label: 'J’ai 16 ans ou plus et j’accepte les conditions',
        selected: value,
        onTap: () => onChanged(!value),
        builder: (context, p) => Row(children: [
          AnimatedContainer(
            duration: HMotion.quick,
            width: 32, height: 32,
            decoration: BoxDecoration(color: value ? Mire.green : context.c.card, borderRadius: BorderRadius.circular(10), border: Border.all(color: value ? Mire.green : context.c.soft, width: 2.5)),
            child: value ? const Center(child: GlyphIcon(Glyph.check, size: 18, color: Mire.ink)) : null,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text('J’ai 16 ans ou plus et j’accepte les conditions.', style: HType.text(15.5, weight: 700, color: context.c.text))),
        ]),
      ),
      const SizedBox(height: 2),
      Wrap(children: [
        for (final (label, page) in [('Conditions', 'conditions'), ('Confidentialité', 'confidentialite')])
          Pressable(
            label: label,
            onTap: () => launchUrl(api.page(page), mode: LaunchMode.externalApplication),
            builder: (context, _) => Padding(padding: const EdgeInsets.fromLTRB(44, 9, 0, 9).copyWith(left: page == 'conditions' ? 44 : 18), child: Text(label, style: style.copyWith(decoration: TextDecoration.underline))),
          ),
      ]),
    ]);
  }
}
