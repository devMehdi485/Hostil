import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api.dart';
import '../core/fx.dart';
import '../core/session.dart';
import '../core/voice.dart';
import '../design/profile.dart';
import '../design/stage.dart';
import '../design/tokens.dart';
import '../design/widgets.dart';
import 'nav.dart';
import 'onboarding.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _version = '';
  int _taps = 0;

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((i) {
      if (mounted) setState(() => _version = '${i.version} (${i.buildNumber})');
    }).catchError((_) {});
  }

  Future<void> _delete() async {
    final yes = await confirm(
      context,
      title: 'Tout effacer ?',
      body: 'Ton identifiant, ton pseudo, ton avatar et l’historique de tes manches disparaissent tout de suite. Tes achats restent liés à ton compte Google Play : « Restaurer mes achats » les ramènera.',
      yes: 'Effacer mes données',
      no: 'Non, je garde',
    );
    if (!yes || !mounted) return;
    try {
      await context.readSession.deleteEverything();
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      await enterStage<void>(context, const OnboardingScreen(), replace: true);
    } on ApiError catch (e) {
      if (mounted) toast(context, e.message, bad: true);
    }
  }

  /// Réservé aux tests : changer de serveur de jeu sans recompiler.
  Future<void> _server() async {
    final s = context.readSession;
    final field = TextEditingController(text: s.server);
    await showSheet<void>(
      context,
      (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Serveur de jeu', style: HType.show(22, color: context.c.text)),
        const SizedBox(height: 6),
        Text('Outil de test. Changer de serveur crée une nouvelle identité.', style: HType.text(15, color: context.c.soft)),
        const SizedBox(height: 14),
        HField(controller: field, hint: 'https://…', capital: TextCapitalization.none),
        const SizedBox(height: 14),
        ShowButton('Se connecter', onTap: () async {
          try {
            await s.setServer(field.text.trim());
            if (context.mounted) {
              Navigator.pop(context);
              toast(context, 'Connecté à ${s.server}');
            }
          } catch (_) {
            if (context.mounted) toast(context, 'Serveur injoignable.', bad: true);
          }
        }),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = context.session;
    void open(String page) => launchUrl(s.api.page(page), mode: LaunchMode.externalApplication);
    return Stage(
      safeBottom: false,
      child: Column(children: [
        const TopBar('Réglages'),
        Expanded(
          child: ListView(padding: EdgeInsets.fromLTRB(HSpace.gutter, 6, HSpace.gutter, 24 + MediaQuery.viewPaddingOf(context).bottom), children: [
            _Group([
              _Choice<ThemeMode>('Ambiance', Glyph.moon, s.theme, const {ThemeMode.system: 'Auto', ThemeMode.light: 'Clair', ThemeMode.dark: 'Sombre'}, (v) => s.update(theme: v)),
              _Toggle('Moins d’animations', Glyph.bolt, s.calm, (v) => s.update(calm: v)),
            ]),
            _Group([
              _Toggle('Bruitages', Glyph.sound, Fx.sounds, (v) => s.update(sounds: v)),
              _Toggle('Vibrations', Glyph.vibrate, Fx.haptics, (v) {
                s.update(haptics: v);
                Fx.buzz(Buzz.success);
              }),
              _Toggle('Voix de l’animateur', Glyph.voice, s.voice, (v) {
                s.update(voice: v);
                v ? Voice.say('victor', 'Je vous ai manqué ?') : Voice.stop();
              }),
              _Volume(Fx.musicLevel, (v) => s.update(music: v)),
              _Choice<SpeakerMode>('Musique et voix sur ce téléphone', Glyph.music, s.speaker, const {SpeakerMode.auto: 'Auto', SpeakerMode.on: 'Toujours', SpeakerMode.off: 'Jamais'}, (v) => s.update(speaker: v),
                  note: 'En auto, seul le téléphone qui crée la partie les diffuse. Choisis « Toujours » si vous jouez à distance.'),
            ]),
            _Group([
              _Link('Restaurer mes achats', Glyph.restore, s.purchases.restore),
              _Link('Aide', Glyph.help, () => open('aide')),
              _Link('Confidentialité', Glyph.lock, () => open('confidentialite')),
              _Link('Conditions d’utilisation', Glyph.flag, () => open('conditions')),
              _Link('Licences', Glyph.star, () => showLicensePage(context: context, applicationName: 'Hostil', applicationVersion: _version)),
            ]),
            _Group([_Link('Supprimer mes données', Glyph.trash, _delete, danger: true)]),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (++_taps < 7) return;
                _taps = 0;
                _server();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('Hostil $_version${kDebugMode ? '\n${s.server}' : ''}', textAlign: TextAlign.center, style: HType.text(14, color: context.c.soft)),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Block(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Column(children: [
            for (final (i, w) in children.indexed) ...[if (i > 0) Container(height: 2, color: context.c.line), w],
          ]),
        ),
      );
}

class _RowLabel extends StatelessWidget {
  const _RowLabel(this.text, this.icon, {this.color});
  final String text;
  final Glyph icon;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(children: [
        GlyphIcon(icon, size: 21, color: color ?? context.c.text),
        const SizedBox(width: 14),
        Expanded(child: Text(text, style: HType.text(16.5, weight: 700, color: color ?? context.c.text))),
      ]);
}

class _Toggle extends StatelessWidget {
  const _Toggle(this.text, this.icon, this.value, this.onChanged);
  final String text;
  final Glyph icon;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          toggled: value,
          child: Pressable(
            label: text,
            onTap: () => onChanged(!value),
            builder: (context, p) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Row(children: [
                Expanded(child: _RowLabel(text, icon)),
                const SizedBox(width: 12),
                AnimatedContainer(
                  duration: HMotion.base,
                  curve: HMotion.out,
                  width: 56, height: 34,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: value ? Mire.green : context.c.line, borderRadius: BorderRadius.circular(12)),
                  child: AnimatedAlign(
                    duration: HMotion.base,
                    curve: HMotion.pop,
                    alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                    child: Container(width: 26, height: 26, decoration: BoxDecoration(color: value ? Mire.chalk : context.c.soft, borderRadius: BorderRadius.circular(8))),
                  ),
                ),
              ]),
            ),
          ),
        ),
      );
}

class _Choice<T> extends StatelessWidget {
  const _Choice(this.text, this.icon, this.value, this.options, this.onChanged, {this.note});
  final String text;
  final Glyph icon;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;
  final String? note;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _RowLabel(text, icon),
          const SizedBox(height: 11),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: context.c.field, borderRadius: BorderRadius.circular(HRadius.s)),
            child: Row(children: [
              for (final MapEntry(:key, value: label) in options.entries)
                Expanded(
                  child: Pressable(
                    label: label,
                    selected: key == value,
                    onTap: () => onChanged(key),
                    builder: (context, p) => AnimatedContainer(
                      duration: HMotion.base,
                      curve: HMotion.out,
                      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                      decoration: BoxDecoration(color: key == value ? Mire.yellow : Mire.yellow.withValues(alpha: 0), borderRadius: BorderRadius.circular(11)),
                      child: FitText(label, style: HType.text(15.5, weight: 750, color: key == value ? Mire.ink : context.c.soft)),
                    ),
                  ),
                ),
            ]),
          ),
          if (note != null) ...[const SizedBox(height: 9), Text(note!, style: HType.text(14, color: context.c.soft))],
        ]),
      );
}

class _Volume extends StatelessWidget {
  const _Volume(this.value, this.onChanged);
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Column(children: [
          const _RowLabel('Volume de la musique', Glyph.music),
          const SizedBox(height: 6),
          LayoutBuilder(builder: (context, box) {
            void set(double x) => onChanged((x / box.maxWidth).clamp(0, 1));
            return Semantics(
              slider: true,
              label: 'Volume de la musique',
              value: '${(value * 100).round()} %',
              increasedValue: '${((value + 0.1).clamp(0, 1) * 100).round()} %',
              decreasedValue: '${((value - 0.1).clamp(0, 1) * 100).round()} %',
              onIncrease: () => onChanged((value + 0.1).clamp(0, 1)),
              onDecrease: () => onChanged((value - 0.1).clamp(0, 1)),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => set(d.localPosition.dx),
                onHorizontalDragUpdate: (d) => set(d.localPosition.dx),
                child: SizedBox(
                  height: 44,
                  child: Row(children: [
                    for (var i = 0; i < 12; i++)
                      Expanded(
                        child: Center(
                          child: AnimatedContainer(
                            duration: HMotion.quick,
                            height: 10.0 + i * 2.2,
                            margin: const EdgeInsets.symmetric(horizontal: 2.5),
                            decoration: BoxDecoration(color: value > i / 12 + 0.02 ? Mire.bars[i ~/ 2] : context.c.line, borderRadius: BorderRadius.circular(5)),
                          ),
                        ),
                      ),
                  ]),
                ),
              ),
            );
          }),
        ]),
      );
}

class _Link extends StatelessWidget {
  const _Link(this.text, this.icon, this.onTap, {this.danger = false});
  final String text;
  final Glyph icon;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final color = danger ? (context.c.dark ? Mire.light(Mire.red, 0.25) : const Color(0xFFC72A1B)) : null;
    return Pressable(
      label: text,
      onTap: onTap,
      builder: (context, p) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 15),
        child: Row(children: [
          Expanded(child: _RowLabel(text, icon, color: color)),
          Transform.translate(offset: Offset(p * 5, 0), child: GlyphIcon(Glyph.chevron, size: 17, color: color ?? context.c.soft)),
        ]),
      ),
    );
  }
}

/// Ajoute les licences des polices à la page de Flutter.
void registerFontLicenses() => LicenseRegistry.addLicense(() async* {
      for (final (name, file) in const [('Rammetto One', 'RammettoOne-OFL.txt'), ('Bricolage Grotesque', 'BricolageGrotesque-OFL.txt')]) {
        yield LicenseEntryWithLineBreaks([name], await rootBundle.loadString('assets/licenses/$file'));
      }
    });
