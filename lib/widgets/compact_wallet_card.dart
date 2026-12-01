import 'dart:ui' show FontFeature;
import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../services/server_paper_repository.dart';
import 'formatters.dart';
import 'premium_theme.dart';

/// One-screen account summary. The existing detailed accounting stays intact.
class CompactWalletCard extends StatelessWidget {
  const CompactWalletCard({
    super.key, required this.snapshot, required this.onTrades,
    this.onRefresh, this.loading = false, this.error,
  });

  final ServerPaperSnapshot? snapshot;
  final VoidCallback onTrades;
  final VoidCallback? onRefresh;
  final bool loading;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    final net = s?.equityTry;
    final pnl = s?.pnlTry;
    final positive = (pnl ?? 0) >= 0;
    final healthy = error == null && (s?.isHealthyAt(DateTime.now()) ?? false);
    final open = (s?.holdings.length ?? 0) + (s?.shorts.length ?? 0);
    final update = s?.lastSuccessAt?.toLocal();
    final updated = update == null ? 'Son kontrol bekleniyor'
        : 'Son kontrol ${update.hour.toString().padLeft(2, '0')}:'
          '${update.minute.toString().padLeft(2, '0')}';
    return PremiumSurface(
      padding: const EdgeInsets.all(14),
      gradient: const LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF263038), Color(0xFF0B1013)]),
      borderColor: const Color(0xFF687A83),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.account_balance_wallet_outlined,
              color: PremiumColors.gold, size: 18),
          const SizedBox(width: 6),
          const Expanded(child: Text('TEK SANAL KASA', style: TextStyle(
              fontSize: 11, fontWeight: FontWeight.w800,
              color: PremiumColors.gold, letterSpacing: .5))),
          Icon(healthy ? Icons.check_circle_outline : Icons.schedule,
              size: 14, color: healthy
                  ? PremiumColors.emerald : PremiumColors.gold),
          const SizedBox(width: 4),
          Text(healthy ? 'Güncel' : 'Kontrol',
              style: const TextStyle(fontSize: 12,
                  color: PremiumColors.muted)),
          IconButton(tooltip: 'Kasa verisini yenile',
            visualDensity: VisualDensity.compact,
            onPressed: loading ? null : onRefresh,
            icon: const Icon(Icons.refresh, size: 19)),
        ]),
        const Text('BLACK MACHINE / CAPITAL', style: TextStyle(color: Color(0xFFE3B66D), fontSize: 10, letterSpacing: 1.2)),
        const SizedBox(height: 6),
        Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('NET VARLIK', style: TextStyle(color: PremiumColors.muted, fontSize: 11, letterSpacing: 2)),
        const SizedBox(height: 6),
        FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(net == null ? '—' : formatTry(net),
            style: const TextStyle(fontSize: 36, fontFeatures: [FontFeature.tabularFigures()],
                fontWeight: FontWeight.w900, height: 1.15))),
        const SizedBox(height: 3),
        Row(children: [
          Flexible(child: Text(pnl == null ? 'İlk değer bekleniyor' :
              '${pnl >= 0 ? '+' : ''}${formatTry(pnl)}',
              style: TextStyle(color: positive
                  ? PremiumColors.emerald : PremiumColors.danger,
                  fontSize: 14, fontWeight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 7),
          const Flexible(child: Text('başlangıçtan beri · net tahmini',
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(color: PremiumColors.muted, fontSize: 12))),
        ]),
        ])), const SizedBox(width: 12),
        Semantics(label: healthy ? 'Veri güncel' : 'Veri kontrolü gerekli', child: _AnimatedCore(healthy: healthy)),
        ]),
        const SizedBox(height: 16),
        LayoutBuilder(builder: (context, size) {
          final columns = size.maxWidth >= 300 ? 4 : 2;
          final width = (size.maxWidth - 8 * (columns - 1)) / columns;
          final items = [
            ('Nakit', s == null ? '—' : formatTry(s.cashTry)),
            ('Pozisyon', '$open'),
            ('İşlem', s == null ? '—' : '${s.trades.length}'),
            ('Getiri', s == null || s.startingTry <= 0 ? '—' : '${((pnl ?? 0) / s.startingTry * 100).toStringAsFixed(2)}%'),
          ];
          return Wrap(spacing: 8, runSpacing: 8, children: [
            for (final metric in items)
              SizedBox(width: width, child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 5, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF10171B),
                  borderRadius: BorderRadius.circular(3), border: Border.all(color: PremiumColors.border)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(metric.$1, style: const TextStyle(
                        color: PremiumColors.muted, fontSize: 12)),
                    const SizedBox(height: 2),
                    Text(metric.$2, maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12,
                            fontWeight: FontWeight.w800)),
                  ]))),
          ]);
        }),
        const SizedBox(height: 7),
        Row(children: [
          Expanded(child: Text(error ?? updated, maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: PremiumColors.muted, fontSize: 12))),
          TextButton.icon(
              onPressed: onTrades,
              icon: const Icon(Icons.receipt_long_outlined, size: 15),
              label: const Text('İşlemler',
                  style: TextStyle(fontSize: 11))),
        ]),
      ]),
    );
  }
}

/// Status dial, not a market-price chart or a fabricated trading signal.
class _AnimatedCore extends StatefulWidget {
  const _AnimatedCore({required this.healthy});
  final bool healthy;
  @override
  State<_AnimatedCore> createState() => _AnimatedCoreState();
}
class _AnimatedCoreState extends State<_AnimatedCore> with SingleTickerProviderStateMixin {
  late final AnimationController _orbit = AnimationController(vsync: this, duration: const Duration(seconds: 12));
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }
  @override
  void didUpdateWidget(covariant _AnimatedCore oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }
  void _sync() {
    if (widget.healthy && !MediaQuery.disableAnimationsOf(context) && TickerMode.of(context)) {
      if (!_orbit.isAnimating) _orbit.repeat();
    } else {
      _orbit.stop();
    }
  }
  @override
  void dispose() {
    _orbit.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) => RepaintBoundary(child: SizedBox(
    width: 70, height: 70,
    child: CustomPaint(painter: _SignalDial(widget.healthy, _orbit)),
  ));
}

class _SignalDial extends CustomPainter {
  _SignalDial(this.healthy, this.orbit) : super(repaint: orbit);
  final bool healthy;
  final Animation<double> orbit;
  @override
  void paint(Canvas canvas, Size size) {
    final phase = orbit.value * 2 * math.pi;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 3;
    final paint = Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = PremiumColors.border;
    for (final scale in [1.0, .72, .44]) {
      canvas.drawCircle(center, radius * scale, paint);
    }
    for (var i = 0; i < 24; i++) {
      final a = i * math.pi / 12;
      final v = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(center + v * (radius - 4), center + v * radius, paint);
    }
    paint.color = healthy ? PremiumColors.emerald : PremiumColors.gold;
    paint.strokeWidth = 2.5;
    paint.strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius - 7), -math.pi / 2 + phase, math.pi * 1.45, false, paint);
    paint.strokeWidth = 1.4;
    paint.color = const Color(0xFFE3B66D);
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius * .72), .3 - phase, math.pi * 1.2, false, paint);
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3 - math.pi / 2;
      final v = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(center + v * 9, center + v * (radius * .44), paint);
    }
    paint.style = PaintingStyle.fill;
    paint.color = healthy ? PremiumColors.emerald : PremiumColors.gold;
    if (healthy) {
      final pulse = (1 + math.sin(phase * 4)) / 2;
      paint.color = PremiumColors.emerald.withValues(alpha: .12 + .12 * pulse);
      canvas.drawCircle(center, 8 + 5 * pulse, paint);
      paint.color = PremiumColors.emerald;
    }
    canvas.drawCircle(center, 5, paint);
    paint.color = const Color(0xFF64DFFF);
    final satellite = center + Offset(math.cos(phase), math.sin(phase)) * (radius - 7);
    canvas.drawCircle(satellite, 2.5, paint);
  }
  @override
  bool shouldRepaint(covariant _SignalDial oldDelegate) => oldDelegate.healthy != healthy || oldDelegate.orbit != orbit;
}
