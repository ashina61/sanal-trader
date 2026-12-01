import 'package:flutter/material.dart';

/// Single-wallet app styling; does not import local portfolios or bots.
abstract final class PremiumColors {
  static const background = Color(0xFF080910);
  static const panel = Color(0xFF100D20);
  static const panelRaised = Color(0xFF171329);
  static const emerald = Color(0xFF44E5AB);
  static const emeraldDim = Color(0xFF13392E);
  static const gold = Color(0xFFB799FF);
  static const goldDim = Color(0xFF30204F);
  static const danger = Color(0xFFFF796F);
  static const muted = Color(0xFFB0A7C8);
  static const border = Color(0xFF423269);
}

class PremiumSurface extends StatelessWidget {
  const PremiumSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(12),
    this.gradient,
    this.borderColor,
    this.radius = 12,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;
  final Color? borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: PremiumColors.panel,
      gradient: gradient ?? const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [PremiumColors.panelRaised, PremiumColors.panel]),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? PremiumColors.border.withValues(alpha: .85)),
      boxShadow: const [BoxShadow(
        color: Color(0x189B62FF), blurRadius: 18,
        offset: Offset(0, 5))],
    ),
    child: Stack(children: [
      Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _TerminalCorners()))),
      child,
    ]),
  );
}

class PremiumSectionTitle extends StatelessWidget {
  const PremiumSectionTitle({
    super.key, required this.title, this.trailing,
  });
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(children: [
    Container(width: 3, height: 19,
      decoration: BoxDecoration(
        color: PremiumColors.gold,
        borderRadius: BorderRadius.circular(3))),
    const SizedBox(width: 10),
    Expanded(child: Text(title, style: const TextStyle(
      fontSize: 17, fontWeight: FontWeight.w800))),
    if (trailing != null) trailing!,
  ]);
}

class _TerminalCorners extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFF7963B5)..strokeWidth = 1.2..style = PaintingStyle.stroke;
    final w = size.width, h = size.height;
    if (w < 24 || h < 24) return;
    for (final x in [0.0, w]) {
      for (final y in [0.0, h]) {
        final dx = x == 0 ? 1.0 : -1.0, dy = y == 0 ? 1.0 : -1.0;
        final path = Path()..moveTo(x + dx * 12, y + dy * 2)..lineTo(x + dx * 2, y + dy * 2)..lineTo(x + dx * 2, y + dy * 12);
        canvas.drawPath(path, paint);
      }
    }
  }
  @override
  bool shouldRepaint(covariant _TerminalCorners oldDelegate) => false;
}
