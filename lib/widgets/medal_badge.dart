import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_palette.dart';

enum MedalTier { bronze, silver, gold, platinum, emerald }

enum MedalShape { shield, hexagon, circle }

class _MedalPalette {
  final Color bevelLight;
  final Color bevelMid;
  final Color bevelDark;
  final Color faceTop;
  final Color faceBottom;
  final Color rimStroke;
  final Color glyphColor;

  const _MedalPalette({
    required this.bevelLight,
    required this.bevelMid,
    required this.bevelDark,
    required this.faceTop,
    required this.faceBottom,
    required this.rimStroke,
    required this.glyphColor,
  });
}

_MedalPalette _paletteFor(MedalTier tier, {required bool isDark, required AppPalette palette}) {
  switch (tier) {
    case MedalTier.bronze:
      return _MedalPalette(
        bevelLight: const Color(0xFFF2BC86),
        bevelMid: const Color(0xFFCD7F32),
        bevelDark: const Color(0xFF7A4414),
        faceTop: const Color(0xFFD9904A),
        faceBottom: const Color(0xFF8C4E19),
        rimStroke: isDark ? const Color(0xFF5A300B) : const Color(0xFF6B390D),
        glyphColor: const Color(0xFFFFF4E6),
      );
    case MedalTier.silver:
      return _MedalPalette(
        bevelLight: const Color(0xFFF4F6FA),
        bevelMid: const Color(0xFFC0C4CC),
        bevelDark: const Color(0xFF6D727D),
        faceTop: const Color(0xFFD6DAE2),
        faceBottom: const Color(0xFF858B97),
        rimStroke: isDark ? const Color(0xFF4F545E) : const Color(0xFF5D626D),
        glyphColor: const Color(0xFF1E2128),
      );
    case MedalTier.gold:
      return _MedalPalette(
        bevelLight: const Color(0xFFFFF3A6),
        bevelMid: palette.accent,
        bevelDark: const Color(0xFFA87D00),
        faceTop: const Color(0xFFFFDD45),
        faceBottom: const Color(0xFFC99700),
        rimStroke: isDark ? const Color(0xFF6E5200) : const Color(0xFF7A5B00),
        glyphColor: palette.onAccent,
      );
    case MedalTier.platinum:
      return _MedalPalette(
        bevelLight: const Color(0xFFE7FCFA),
        bevelMid: const Color(0xFF7FE3D8),
        bevelDark: const Color(0xFF288279),
        faceTop: const Color(0xFFA6EFE7),
        faceBottom: const Color(0xFF399E93),
        rimStroke: isDark ? const Color(0xFF1C5F58) : const Color(0xFF1F6961),
        glyphColor: const Color(0xFF0B2F2B),
      );
    case MedalTier.emerald:
      return _MedalPalette(
        bevelLight: const Color(0xFFB5F9E0),
        bevelMid: AppPalette.ofTheme(palette.theme, Brightness.dark).success,
        bevelDark: const Color(0xFF0B6854),
        faceTop: const Color(0xFF56E2C3),
        faceBottom: const Color(0xFF0E7D65),
        rimStroke: isDark ? const Color(0xFF084B3C) : const Color(0xFF095645),
        glyphColor: const Color(0xFF072B23),
      );
  }
}

/// Medalla metálica biselada dibujada con [CustomPainter].
/// Soporta tres siluetas geométricas ([MedalShape]), cinco niveles metálicos ([MedalTier]),
/// brillo especular diagonal sutil y estado bloqueado mate accesible.
class MedalBadge extends StatelessWidget {
  final MedalTier tier;
  final MedalShape shape;
  final bool locked;
  final double size;
  final IconData? icon;
  final String? semanticLabel;

  const MedalBadge({
    super.key,
    this.tier = MedalTier.gold,
    this.shape = MedalShape.shield,
    this.locked = false,
    this.size = 32,
    this.icon,
    this.semanticLabel,
  });

  static MedalTier tierForRank(String? rank) {
    switch (rank) {
      case 'Bronce':
        return MedalTier.bronze;
      case 'Plata':
      case 'Principiante':
        return MedalTier.silver;
      case 'Oro':
        return MedalTier.gold;
      case 'Platino':
        return MedalTier.platinum;
      case 'Diamante':
        return MedalTier.emerald;
      default:
        return MedalTier.silver;
    }
  }

  static MedalShape shapeForTier(MedalTier tier) {
    switch (tier) {
      case MedalTier.bronze:
      case MedalTier.silver:
        return MedalShape.circle;
      case MedalTier.gold:
      case MedalTier.platinum:
        return MedalShape.hexagon;
      case MedalTier.emerald:
        return MedalShape.shield;
    }
  }

  static MedalTier tierForWeight(num weight) {
    if (weight >= 150) return MedalTier.emerald;
    if (weight >= 125) return MedalTier.platinum;
    if (weight >= 100) return MedalTier.gold;
    if (weight >= 75) return MedalTier.silver;
    return MedalTier.bronze;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final appPalette = context.palette;
    final palette = _paletteFor(tier, isDark: isDark, palette: appPalette);
    final glyph = icon ?? (locked ? Icons.lock_outline : Icons.emoji_events_rounded);
    final glyphColor = locked ? appPalette.inkMuted : palette.glyphColor;
    final verticalOffset = shape == MedalShape.shield ? -size * 0.04 : 0.0;

    final badge = SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size.square(size),
            painter: _MedalBadgePainter(
              palette: palette,
              shape: shape,
              locked: locked,
              isDark: isDark,
              appPalette: appPalette,
            ),
          ),
          Transform.translate(
            offset: Offset(0, verticalOffset),
            child: Icon(glyph, size: size * 0.44, color: glyphColor),
          ),
        ],
      ),
    );

    if (semanticLabel != null) {
      return Semantics(
        label: semanticLabel,
        image: true,
        excludeSemantics: true,
        child: badge,
      );
    }
    return badge;
  }
}

class _MedalBadgePainter extends CustomPainter {
  final _MedalPalette palette;
  final MedalShape shape;
  final bool locked;
  final bool isDark;
  final AppPalette appPalette;

  const _MedalBadgePainter({
    required this.palette,
    required this.shape,
    required this.locked,
    required this.isDark,
    required this.appPalette,
  });

  Path _buildPath(Size size, {double inset = 0}) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;
    final rx = math.max(1.0, (w / 2) - inset);
    final ry = math.max(1.0, (h / 2) - inset);

    switch (shape) {
      case MedalShape.circle:
        return Path()..addOval(Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2));
      case MedalShape.hexagon:
        final path = Path();
        for (var i = 0; i < 6; i++) {
          final angle = (-90 + i * 60) * math.pi / 180;
          final x = cx + rx * math.cos(angle);
          final y = cy + ry * math.sin(angle);
          if (i == 0) {
            path.moveTo(x, y);
          } else {
            path.lineTo(x, y);
          }
        }
        path.close();
        return path;
      case MedalShape.shield:
        final left = cx - rx * 0.9;
        final right = cx + rx * 0.9;
        final top = cy - ry * 0.92;
        final midY = cy + ry * 0.08;
        final bottom = cy + ry * 0.96;
        return Path()
          ..moveTo(cx, top)
          ..quadraticBezierTo(right * 0.6 + cx * 0.4, top, right, top + ry * 0.22)
          ..lineTo(right, midY)
          ..quadraticBezierTo(right, cy + ry * 0.64, cx, bottom)
          ..quadraticBezierTo(left, cy + ry * 0.64, left, midY)
          ..lineTo(left, top + ry * 0.22)
          ..quadraticBezierTo(left * 0.6 + cx * 0.4, top, cx, top)
          ..close();
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outerPath = _buildPath(size, inset: size.shortestSide * 0.04);
    final innerPath = _buildPath(size, inset: size.shortestSide * 0.16);

    if (locked) {
      final fill = appPalette.surfaceRaised;
      final innerFill = appPalette.surface;
      final border = appPalette.borderStrong;

      canvas.drawPath(outerPath, Paint()..color = fill);
      canvas.drawPath(
        outerPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, size.shortestSide * 0.045)
          ..color = border,
      );
      canvas.drawPath(innerPath, Paint()..color = innerFill);
      canvas.drawPath(
        innerPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.75, size.shortestSide * 0.025)
          ..color = border.withValues(alpha: 0.45),
      );
      return;
    }

    // Outer metallic bevel
    final bevelPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [palette.bevelLight, palette.bevelMid, palette.bevelDark],
        stops: const [0.0, 0.48, 1.0],
      ).createShader(rect);
    canvas.drawPath(outerPath, bevelPaint);

    canvas.drawPath(
      outerPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, size.shortestSide * 0.035)
        ..color = palette.rimStroke.withValues(alpha: 0.72),
    );

    // Recessed inner face
    final facePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [palette.faceTop, palette.faceBottom],
      ).createShader(rect);
    canvas.drawPath(innerPath, facePaint);

    canvas.drawPath(
      innerPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.75, size.shortestSide * 0.028)
        ..color = palette.rimStroke.withValues(alpha: 0.35),
    );

    // Subtle diagonal specular sheen
    canvas.save();
    canvas.clipPath(outerPath);
    final sheenPath = Path()
      ..moveTo(-size.width * 0.1, size.height * 0.45)
      ..lineTo(size.width * 0.48, -size.height * 0.1)
      ..lineTo(size.width * 0.72, -size.height * 0.1)
      ..lineTo(-size.width * 0.1, size.height * 0.69)
      ..close();
    canvas.drawPath(
      sheenPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.28),
            Colors.white.withValues(alpha: 0.06),
          ],
        ).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MedalBadgePainter oldDelegate) {
    return oldDelegate.palette.bevelMid != palette.bevelMid ||
        oldDelegate.shape != shape ||
        oldDelegate.locked != locked ||
        oldDelegate.isDark != isDark;
  }
}
