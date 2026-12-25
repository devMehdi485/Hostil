import 'dart:math' as math;
import 'dart:ui';

/// Formes de base partagées par les avatars, les animateurs et les décors.
/// Toutes tiennent dans un carré de 100 × 100 centré sur (50, 50).
abstract final class Shapes {
  static Path polar(double Function(double angle) radius, {Offset center = const Offset(50, 50), int steps = 120}) {
    final p = Path();
    for (var i = 0; i < steps; i++) {
      final a = -math.pi / 2 + i / steps * 2 * math.pi;
      final r = radius(a + math.pi / 2);
      final o = center + Offset(math.cos(a), math.sin(a)) * r;
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  static Path polygon(List<Offset> pts, double radius) {
    final p = Path();
    for (var i = 0; i < pts.length; i++) {
      final a = pts[(i - 1 + pts.length) % pts.length], b = pts[i], c = pts[(i + 1) % pts.length];
      Offset toward(Offset from, Offset to) {
        final d = to - from;
        return from + d / d.distance * math.min(radius, d.distance / 2);
      }

      final start = toward(b, a), end = toward(b, c);
      i == 0 ? p.moveTo(start.dx, start.dy) : p.lineTo(start.dx, start.dy);
      p.quadraticBezierTo(b.dx, b.dy, end.dx, end.dy);
    }
    return p..close();
  }

  static Path _regular(int n, double r, double radius, {double turn = 0}) => polygon([
        for (var i = 0; i < n; i++)
          Offset(50 + r * math.cos(-math.pi / 2 + turn + i * 2 * math.pi / n), 50 + r * math.sin(-math.pi / 2 + turn + i * 2 * math.pi / n)),
      ], radius);

  static final List<Path> bodies = [
    // Galet
    polar((a) => 42 + 2.2 * math.sin(2 * a + 0.6) + 1.4 * math.cos(3 * a)),
    // Carré doux
    Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(10, 11, 80, 80), const Radius.circular(25))),
    // Fleur
    polar((a) => 39.5 + 4.6 * math.cos(8 * a)),
    // Étoile
    polar((a) => 39 + 8.5 * math.cos(5 * a), center: const Offset(50, 52)),
    // Triangle
    polygon(const [Offset(50, 0), Offset(99, 91), Offset(1, 91)], 30),
    // Goutte
    Path()
      ..moveTo(50, 5)
      ..cubicTo(56, 22, 88, 38, 88, 60)
      ..cubicTo(88, 80, 71, 93, 50, 93)
      ..cubicTo(29, 93, 12, 80, 12, 60)
      ..cubicTo(12, 38, 44, 22, 50, 5)
      ..close(),
    // Nuage
    [
      const Rect.fromLTWH(6, 38, 48, 48), const Rect.fromLTWH(46, 36, 48, 50), const Rect.fromLTWH(24, 12, 54, 54), const Rect.fromLTWH(22, 46, 58, 42),
    ].fold(Path(), (p, r) => Path.combine(PathOperation.union, p, Path()..addOval(r))),
    // Hexagone
    _regular(6, 47, 17),
    // Fantôme
    Path()
      ..moveTo(12, 84)
      ..lineTo(12, 48)
      ..cubicTo(12, 24, 28, 8, 50, 8)
      ..cubicTo(72, 8, 88, 24, 88, 48)
      ..lineTo(88, 84)
      ..quadraticBezierTo(82, 96, 75.3, 86)
      ..quadraticBezierTo(69, 77, 62.7, 86)
      ..quadraticBezierTo(56, 96, 50, 86)
      ..quadraticBezierTo(44, 77, 37.3, 86)
      ..quadraticBezierTo(31, 96, 24.7, 86)
      ..quadraticBezierTo(18, 94, 12, 84)
      ..close(),
    // Cœur
    Path()
      ..moveTo(50, 92)
      ..cubicTo(26, 76, 5, 58, 6, 36)
      ..cubicTo(7, 17, 26, 8, 40, 15)
      ..quadraticBezierTo(47, 18, 50, 25)
      ..quadraticBezierTo(53, 18, 60, 15)
      ..cubicTo(74, 8, 93, 17, 94, 36)
      ..cubicTo(95, 58, 74, 76, 50, 92)
      ..close(),
    // Dé à coudre
    Path()..addRRect(RRect.fromRectAndCorners(const Rect.fromLTWH(13, 8, 74, 84), topLeft: const Radius.circular(37), topRight: const Radius.circular(37), bottomLeft: const Radius.circular(16), bottomRight: const Radius.circular(16))),
    // Losange
    _regular(4, 52, 24),
  ];

  static Path star(Offset c, double r, {int points = 5, double inner = 0.45, double turn = 0}) {
    final p = Path();
    for (var i = 0; i < points * 2; i++) {
      final a = -math.pi / 2 + turn + i * math.pi / points;
      final o = c + Offset(math.cos(a), math.sin(a)) * (i.isEven ? r : r * inner);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }
}
