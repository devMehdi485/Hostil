import 'package:material_ui/material_ui.dart';

/// La palette vient de la mire de télévision : six barres, six modes de manche.
abstract final class Mire {
  static const yellow = Color(0xFFFFC629);
  static const cyan = Color(0xFF2EC4E6);
  static const green = Color(0xFF1FBF75);
  static const pink = Color(0xFFFF5FAE);
  static const red = Color(0xFFFF4B3A);
  static const blue = Color(0xFF2F45F0);

  static const bars = [yellow, cyan, green, pink, red, blue];

  /// L'encre : tout ce qui est écrit ou dessiné en foncé.
  static const ink = Color(0xFF17112B);
  static const chalk = Color(0xFFF8F5FF);

  /// Texte lisible posé sur une couleur de la mire.
  static Color on(Color c) => c.computeLuminance() > 0.17 ? ink : chalk;

  /// Tranche sombre sous les blocs, pour leur donner de l'épaisseur.
  static Color edge(Color c) {
    if (c == chalk) return const Color(0xFFC6B9EA);
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness * 0.68).clamp(0, 1)).withSaturation((h.saturation * 0.92).clamp(0, 1)).toColor();
  }

  static Color light(Color c, [double k = 0.35]) => Color.lerp(c, Colors.white, k)!;
}

/// Couleurs qui changent entre le mode clair et le mode sombre.
class HColors extends ThemeExtension<HColors> {
  const HColors({
    required this.stage,
    required this.stageRay,
    required this.card,
    required this.cardEdge,
    required this.field,
    required this.text,
    required this.soft,
    required this.line,
    required this.dark,
  });

  final Color stage, stageRay, card, cardEdge, field, text, soft, line;
  final bool dark;

  static const day = HColors(
    stage: Color(0xFFEDE7FB),
    stageRay: Color(0xFFE3DAF8),
    card: Color(0xFFFFFFFF),
    cardEdge: Color(0xFFCFC3EC),
    field: Color(0xFFF4F0FD),
    text: Mire.ink,
    soft: Color(0xFF5D5480),
    line: Color(0xFFDDD3F4),
    dark: false,
  );
  static const night = HColors(
    stage: Color(0xFF17112B),
    stageRay: Color(0xFF1E1738),
    card: Color(0xFF2A2148),
    cardEdge: Color(0xFF0D0919),
    field: Color(0xFF1D1636),
    text: Mire.chalk,
    soft: Color(0xFFB8ADDB),
    line: Color(0xFF3B3060),
    dark: true,
  );

  @override
  HColors copyWith() => this;

  @override
  HColors lerp(HColors? other, double t) {
    if (other == null) return this;
    Color m(Color a, Color b) => Color.lerp(a, b, t)!;
    return HColors(
      stage: m(stage, other.stage), stageRay: m(stageRay, other.stageRay), card: m(card, other.card),
      cardEdge: m(cardEdge, other.cardEdge), field: m(field, other.field), text: m(text, other.text),
      soft: m(soft, other.soft), line: m(line, other.line), dark: t < 0.5 ? dark : other.dark,
    );
  }
}

extension HTheme on BuildContext {
  /// Vrai quand l'écran est court pour la taille de texte choisie : on resserre pour tout montrer.
  bool get tight => MediaQuery.sizeOf(this).height / MediaQuery.textScalerOf(this).scale(1) < 660;

  /// Agrandit les textes de scène sur les grands téléphones, les resserre sur les petits.
  double get k => (MediaQuery.sizeOf(this).height / 790).clamp(0.86, 1.2);

  HColors get c => Theme.of(this).extension<HColors>()!;

  /// Vrai si l'utilisateur, ou son téléphone, demande moins d'animations.
  bool get calm => MediaQuery.disableAnimationsOf(this);
}

abstract final class HType {
  /// Titres, boutons, chiffres : la voix de l'émission.
  static TextStyle show(double size, {Color? color, double height = 1.08}) =>
      TextStyle(fontFamily: 'Rammetto', fontSize: size, height: height, color: color, letterSpacing: -size * 0.012);

  /// Tout le reste.
  static TextStyle text(double size, {Color? color, double weight = 500, double height = 1.32}) => TextStyle(
        fontFamily: 'Bricolage',
        fontSize: size,
        height: height,
        color: color,
        fontWeight: FontWeight.lerp(FontWeight.w100, FontWeight.w900, (weight - 100) / 800),
        fontVariations: [FontVariation('wght', weight), FontVariation('opsz', size.clamp(12, 96))],
      );
}

abstract final class HSpace {
  static const xs = 6.0, s = 10.0, m = 16.0, l = 24.0, xl = 36.0;

  /// Marge latérale des écrans.
  static const gutter = 20.0;
}

abstract final class HRadius {
  static const s = 14.0, m = 20.0, l = 28.0;
}

abstract final class HMotion {
  static const quick = Duration(milliseconds: 140);
  static const base = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 620);
  static const pop = Curves.easeOutBack;
  static const out = Curves.easeOutCubic;
}

ThemeData buildTheme(Brightness b) {
  final c = b == Brightness.dark ? HColors.night : HColors.day;
  final base = ThemeData(brightness: b, useMaterial3: true, fontFamily: 'Bricolage');
  return base.copyWith(
    scaffoldBackgroundColor: c.stage,
    colorScheme: ColorScheme.fromSeed(seedColor: Mire.red, brightness: b).copyWith(
      primary: Mire.red, onPrimary: Mire.ink, surface: c.card, onSurface: c.text, error: Mire.red,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    textTheme: base.textTheme.apply(fontFamily: 'Bricolage', bodyColor: c.text, displayColor: c.text),
    textSelectionTheme: TextSelectionThemeData(cursorColor: Mire.red, selectionColor: Mire.red.withValues(alpha: 0.3), selectionHandleColor: Mire.red),
    extensions: [c],
  );
}
