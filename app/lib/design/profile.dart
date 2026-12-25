import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/fx.dart';
import 'avatar.dart';
import 'tokens.dart';
import 'widgets.dart';

/// Champ de saisie maison.
class HField extends StatelessWidget {
  const HField({super.key, required this.controller, this.hint, this.maxLength, this.maxLines = 1, this.minLines, this.big = false, this.autofocus = false, this.onChanged, this.onSubmitted, this.action = TextInputAction.done, this.capital = TextCapitalization.sentences, this.focus, this.onColor = false, this.label});

  final TextEditingController controller;
  final String? hint, label;
  final int? maxLength, minLines;
  final int maxLines;
  final bool big, autofocus, onColor;
  final ValueChanged<String>? onChanged, onSubmitted;
  final TextInputAction action;
  final TextCapitalization capital;
  final FocusNode? focus;

  @override
  Widget build(BuildContext context) {
    final style = big ? HType.show(22, color: context.c.text, height: 1.2) : HType.text(19, weight: 600, color: context.c.text);
    return Block(
      color: context.c.card,
      edge: onColor ? Mire.ink.withValues(alpha: 0.35) : context.c.cardEdge,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: Semantics(
        label: label,
        child: TextField(
          controller: controller,
          focusNode: focus,
          autofocus: autofocus,
          maxLines: maxLines,
          minLines: minLines,
          maxLength: maxLength,
          textAlign: big ? TextAlign.center : TextAlign.start,
          textCapitalization: capital,
          textInputAction: action,
          style: style,
          inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\n'))],
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          decoration: InputDecoration(
            border: InputBorder.none,
            counterText: '',
            hintText: hint,
            hintMaxLines: 2,
            hintStyle: style.copyWith(color: context.c.soft.withValues(alpha: 0.75)),
          ),
        ),
      ),
    );
  }
}

/// Pseudo et avatar : utilisé à l'arrivée et depuis l'accueil.
class ProfileEditor extends StatefulWidget {
  const ProfileEditor({super.key, required this.name, required this.avatar, required this.onAvatar, this.preview = 124});

  final TextEditingController name;
  final Avatar avatar;
  final ValueChanged<Avatar> onAvatar;
  /// Taille de l'aperçu.
  final double preview;

  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  int _tab = 0;
  int _spin = 0;
  static const _tabs = ['Forme', 'Couleur', 'Tête', 'Style'];

  @override
  Widget build(BuildContext context) {
    final a = widget.avatar;
    final count = [Avatar.shapeCount, Avatar.colors.length, Avatar.faceCount, Avatar.extraCount][_tab];
    final current = [a.shape, a.color, a.face, a.extra][_tab];
    Avatar variant(int i) => switch (_tab) { 0 => a.copyWith(shape: i), 1 => a.copyWith(color: i), 2 => a.copyWith(face: i), _ => a.copyWith(extra: i) };
    final preview = widget.preview;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: preview + 14,
        child: Stack(alignment: Alignment.center, children: [
          Container(width: preview + 6, height: preview + 6, decoration: BoxDecoration(color: a.fill.withValues(alpha: context.c.dark ? 0.2 : 0.28), shape: BoxShape.circle)),
          AnimatedSwitcher(
            duration: HMotion.base,
            switchInCurve: HMotion.pop,
            transitionBuilder: (child, t) => ScaleTransition(scale: Tween(begin: 0.8, end: 1.0).animate(t), child: FadeTransition(opacity: t.drive(Tween(begin: 0.0, end: 1.0).chain(CurveTween(curve: const Interval(0, 0.7)))), child: child)),
            child: PlayerAvatar(a, key: ValueKey(a), size: preview),
          ),
          Positioned(
            right: 0, bottom: 4,
            child: AnimatedRotation(
              turns: _spin.toDouble(),
              duration: HMotion.slow,
              curve: HMotion.pop,
              child: IconBlock(Glyph.dice, label: 'Avatar au hasard', color: Mire.yellow, size: 54, onTap: () {
                setState(() => _spin++);
                widget.onAvatar(Avatar.random());
              }),
            ),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      HField(controller: widget.name, hint: 'Ton pseudo', label: 'Ton pseudo', maxLength: 14, big: true, capital: TextCapitalization.words),
      const SizedBox(height: 16),
      Row(children: [
        for (var i = 0; i < 4; i++)
          Expanded(
            child: Pressable(
              label: _tabs[i],
              selected: _tab == i,
              onTap: () => setState(() => _tab = i),
              builder: (context, p) => Column(children: [
                Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: FitText(_tabs[i], style: HType.text(16, weight: _tab == i ? 800 : 600, color: _tab == i ? context.c.text : context.c.soft))),
                AnimatedContainer(duration: HMotion.base, curve: HMotion.out, height: 5, margin: const EdgeInsets.symmetric(horizontal: 8), decoration: BoxDecoration(color: _tab == i ? Mire.red : context.c.line, borderRadius: BorderRadius.circular(3))),
              ]),
            ),
          ),
      ]),
      const SizedBox(height: 12),
      SizedBox(
        height: 74,
        child: ListView.separated(
          key: ValueKey(_tab),
          scrollDirection: Axis.horizontal,
          itemCount: count,
          clipBehavior: Clip.none,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, i) => TapBlock(
            label: '${_tabs[_tab]} ${_tab == 3 ? Avatar.extraNames[i] : i + 1}',
            selected: i == current,
            sound: Sfx.pop,
            onTap: () => widget.onAvatar(variant(i)),
            padding: const EdgeInsets.all(5),
            depth: 4,
            color: context.c.card,
            edge: context.c.cardEdge,
            border: i == current ? Mire.red : context.c.card,
            child: SizedBox.square(
              dimension: 54,
              child: _tab == 1
                  ? Center(child: Container(width: 38, height: 38, decoration: BoxDecoration(color: Avatar.colors[i], shape: BoxShape.circle)))
                  : PlayerAvatar(variant(i), size: 54, still: true),
            ),
          ),
        ),
      ),
    ]);
  }
}
