import 'package:flutter/material.dart';
import 'screens/home_screen.dart';
import 'widgets/premium_theme.dart';

/// One autonomous brain, one server-side 650 TRY paper wallet.
/// No local wallet or browser-bound bot is created by the live application.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TradingApp());
}

class TradingApp extends StatelessWidget {
  const TradingApp({super.key});

  @override
  Widget build(BuildContext context) {
    const accent = PremiumColors.gold;
    return MaterialApp(
      title: 'SanalTrader // NEXUS',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
        ).copyWith(
          primary: PremiumColors.gold,
          secondary: PremiumColors.emerald,
          surface: PremiumColors.panel,
          onSurface: Colors.white,
        ),
        scaffoldBackgroundColor: Colors.transparent,
        appBarTheme: const AppBarTheme(
          backgroundColor: PremiumColors.background,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          color: PremiumColors.panel,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: PremiumColors.border, width: .7),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: PremiumColors.panel,
          hintStyle: const TextStyle(color: PremiumColors.muted, fontSize: 12),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: PremiumColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: PremiumColors.gold, width: 1.2),
          ),
        ),
        dividerColor: PremiumColors.border,
        navigationRailTheme: const NavigationRailThemeData(backgroundColor: PremiumColors.panel, indicatorColor: PremiumColors.goldDim, useIndicator: true),
        expansionTileTheme: const ExpansionTileThemeData(iconColor: PremiumColors.gold, collapsedIconColor: PremiumColors.muted),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: PremiumColors.background,
          indicatorColor: PremiumColors.goldDim,
        ),
      ),
      builder: (context, child) => Stack(children: [
        const Positioned.fill(child: ColoredBox(color: PremiumColors.background)),
        const Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _NexusGrid()))),
        if (child != null) child,
      ]),
      home: const HomeScreen(),
    );
  }
}

class _NexusGrid extends CustomPainter {
  const _NexusGrid();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..shader = const RadialGradient(center: Alignment.topRight, radius: 1.3, colors: [Color(0xFF25143D), PremiumColors.background]).createShader(rect));
    final p = Paint()..color = const Color(0x144E75BD)..strokeWidth = .6;
    for (double x = 0; x < size.width; x += 32) { canvas.drawLine(Offset(x, 0), Offset(x, size.height), p); }
    for (double y = 0; y < size.height; y += 32) { canvas.drawLine(Offset(0, y), Offset(size.width, y), p); }
  }
  @override
  bool shouldRepaint(covariant _NexusGrid oldDelegate) => false;
}
