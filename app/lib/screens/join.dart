import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api.dart';
import '../core/fx.dart';
import '../core/session.dart';
import '../design/host_figure.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import '../game/game_screen.dart';
import 'nav.dart';

/// Lettres possibles dans un code : ni voyelles, ni sosies.
const codeAlphabet = 'BCDFGHJKMNPQRSTVWXZ';

/// Accepte un code tapé, ou un lien d'invitation collé en entier.
String cleanCode(String raw) {
  final link = RegExp(r'/j/([a-zA-Z]{4})').firstMatch(raw);
  final letters = (link?.group(1) ?? raw).toUpperCase().split('').where(codeAlphabet.contains).join();
  return letters.length > 4 ? letters.substring(0, 4) : letters;
}

class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key});

  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> with SingleTickerProviderStateMixin {
  final _text = TextEditingController();
  final _focus = FocusNode();
  late final _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 460), value: 1);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _changed(String v) {
    Fx.play(Sfx.pop, volume: 0.5);
    setState(() => _error = null);
    if (v.length == 4) _join();
  }

  Future<void> _join() async {
    if (_busy || _text.text.length < 4) return;
    setState(() => _busy = true);
    try {
      final room = await context.readSession.joinRoom(_text.text);
      if (!mounted) return;
      _focus.unfocus();
      await enterStage<void>(context, GameScreen(room: room), replace: true);
    } on ApiError catch (e) {
      if (!mounted) return;
      Fx.play(Sfx.error);
      Fx.buzz(Buzz.error);
      _shake.forward(from: 0);
      setState(() {
        _busy = false;
        _error = e.message;
      });
      if (e.code == 'not_found') _text.selection = TextSelection(baseOffset: 0, extentOffset: _text.text.length);
      _focus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) => Stage(
    color: Mire.cyan,
    footer: ShowButton('Entrer sur le plateau', busy: _busy, onTap: _text.text.length == 4 ? _join : null),
    child: Column(
      children: [
        const TopBar('Rejoindre', color: Mire.ink),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) => FillScroll(
              child: Column(
                children: [
                  const Spacer(),
                  Text(
                    'Le code à quatre lettres,\ns’il te plaît.',
                    textAlign: TextAlign.center,
                    style: HType.show(24, color: Mire.ink, height: 1.2),
                  ),
                  const SizedBox(height: 24),
                  AnimatedBuilder(
                    animation: _shake,
                    builder: (context, child) => Transform.translate(offset: Offset(math.sin(_shake.value * math.pi * 5) * 12 * (1 - _shake.value), 0), child: child),
                    child: _field(math.min((box.maxWidth - HSpace.gutter * 2 - 42) / 4, 84.0)),
                  ),
                  const SizedBox(height: 22),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 96),
                    child: AnimatedSwitcher(
                      duration: HMotion.base,
                      child: _error == null
                          ? Text(
                              'Il s’affiche sur le téléphone de la personne qui a créé la partie.',
                              key: const ValueKey(0),
                              textAlign: TextAlign.center,
                              style: HType.text(16, weight: 600, color: Mire.ink),
                            )
                          : HostTalk(key: ValueKey(_error), hostId: 'victor', mood: HostMood.colere, size: 88, text: _error!),
                    ),
                  ),
                  const Spacer(flex: 2),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _field(double w) => GestureDetector(
    excludeFromSemantics: true,
    onTap: () {
      // Rouvre le clavier même si le champ a déjà le focus.
      _focus.unfocus();
      _focus.requestFocus();
      SystemChannels.textInput.invokeMethod<void>('TextInput.show');
    },
    child: Stack(
      alignment: Alignment.center,
      children: [
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < 4; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: _Tile(letter: i < _text.text.length ? _text.text[i] : null, active: i == _text.text.length, width: w),
                ),
            ],
          ),
        ),
        Positioned.fill(
          // Le vrai champ est invisible, mais les lecteurs d'écran le trouvent.
          child: Opacity(
            opacity: 0,
            alwaysIncludeSemantics: true,
            child: TextField(
              decoration: const InputDecoration(labelText: 'Code de la partie, quatre lettres', border: InputBorder.none),
              controller: _text,
              focusNode: _focus,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              showCursor: false,
              keyboardType: TextInputType.visiblePassword,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                TextInputFormatter.withFunction((old, now) {
                  final t = cleanCode(now.text);
                  return TextEditingValue(
                    text: t,
                    selection: TextSelection.collapsed(offset: t.length),
                  );
                }),
              ],
              onChanged: _changed,
              onSubmitted: (_) => _join(),
            ),
          ),
        ),
      ],
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.letter, required this.active, required this.width});
  final String? letter;
  final bool active;
  final double width;

  @override
  Widget build(BuildContext context) => Block(
    color: letter == null ? Color.lerp(Mire.cyan, Colors.white, 0.45) : Mire.ink,
    edge: letter == null ? Mire.edge(Mire.cyan) : const Color(0xFF4A3F77),
    border: active ? Mire.ink : null,
    padding: EdgeInsets.zero,
    child: SizedBox(
      width: width,
      height: width * 1.18,
      child: Center(
        child: AnimatedSwitcher(
          duration: HMotion.base,
          switchInCurve: HMotion.pop,
          transitionBuilder: (child, t) => ScaleTransition(scale: t, child: child),
          child: Text(
            letter ?? '',
            key: ValueKey(letter),
            style: HType.show(width * 0.6, color: Mire.chalk),
          ),
        ),
      ),
    ),
  );
}
