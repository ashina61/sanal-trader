import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/server_paper_repository.dart';
import '../widgets/server_paper_card.dart';
import '../widgets/server_paper_overview.dart';
import '../widgets/server_runtime_status.dart';
import '../widgets/smart_money_card.dart';
import '../widgets/free_dex_radar_card.dart';
import '../widgets/premium_theme.dart';
import '../widgets/compact_wallet_card.dart';
import '../widgets/execution_pipeline_card.dart';
import '../widgets/trade_learning_card.dart';
import '../widgets/formatters.dart';
import 'update_history_screen.dart';

/// Single source of truth: only the autonomous GitHub paper wallet is read.
/// No browser-local wallet, local trading bot, manual exchange order or Firebase.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final ServerPaperRepository _repo = ServerPaperRepository();
  final ValueNotifier<ServerPaperSnapshot?> _live = ValueNotifier(null);
  ServerPaperSnapshot? _snapshot;
  Timer? _poller;
  String? _error;
  bool _loading = false;
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _poller = Timer.periodic(const Duration(seconds: 60),
      (_) => _refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    if (!mounted || _loading) return;
    setState(() => _loading = true);
    try {
      final next = await _repo.load();
      if (!mounted) return;
      setState(() {
        _snapshot = next;
        _live.value = next;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poller?.cancel();
    _repo.dispose();
    _live.dispose();
    super.dispose();
  }

  void _showTrades() => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => ServerPaperTradesScreen(
      snapshots: _live,
      onRefresh: _refresh,
    )));

  void _showUpdates() => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const UpdateHistoryScreen()));

  Widget _panel() {
    final s = _snapshot;
    final plan = s?.decisionPlan ?? const <String, dynamic>{};
    return _NexusLayout(children: [
        CompactWalletCard(
          snapshot: s, error: _error, loading: _loading,
          onRefresh: _refresh, onTrades: _showTrades),
        const SizedBox(height: 9),
        PremiumSurface(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.bolt_outlined,
                    size: 18, color: PremiumColors.gold),
                const SizedBox(width: 7),
                const Text('SON BOT KARARI', style: TextStyle(
                    color: PremiumColors.gold,
                    fontWeight: FontWeight.w800, fontSize: 11)),
                const Spacer(),
                Text(plan['action']?.toString() ?? 'WAIT',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 11)),
              ]),
              const SizedBox(height: 7),
              Text(plan['reason']?.toString() ??
                  'İlk karar bekleniyor.',
                  maxLines: 3, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 7),
              Row(children: [
                Expanded(child: _stat('Piyasa',
                  plan['marketRegime']?.toString() ?? '—')),
                Expanded(child: _stat('Tarama',
                  '${s?.tracked ?? 0} parite')),
                TextButton(onPressed: () => setState(() => _tab = 2),
                  child: const Text('Detay',
                    style: TextStyle(fontSize: 11))),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 9),
        PremiumSurface(child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          initiallyExpanded: false,
          leading: const Icon(Icons.layers_outlined,
              color: PremiumColors.gold, size: 18),
          title: Text('Açık pozisyonlar (${(s?.holdings.length ?? 0) + (s?.shorts.length ?? 0)})',
              style: const TextStyle(fontSize: 13,
                  fontWeight: FontWeight.w800)),
          children: [
            ServerPaperPositionsPanel(snapshot: s, onOpenTrades: _showTrades),
          ],
        )),
        const SizedBox(height: 9),
        PremiumSurface(child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          leading: const Icon(Icons.monitor_heart_outlined,
              size: 18, color: PremiumColors.gold),
          title: const Text('Sistem ve tarama ayrıntıları',
              style: TextStyle(fontSize: 13,
                  fontWeight: FontWeight.w800)),
          children: [
            ServerRuntimeStatusCard(snapshot: s, error: _error),
          ],
        )),
      ],
    );
  }

  Widget _radar() {
    final s = _snapshot;
    final plan = s?.decisionPlan ?? const <String, dynamic>{};
    final candidates = plan['candidates'] is List
      ? (plan['candidates'] as List).whereType<Map>().toList()
      : <Map>[];
    final rejected = plan['rejectReasons'];
    final rejectedMap = rejected is Map ? rejected : const {};
    final chartRadar = plan['chartRadar'] is List
        ? (plan['chartRadar'] as List).whereType<Map>().toList()
        : <Map>[];
    final chartLearn = plan['chartLearning'] is Map
        ? plan['chartLearning'] as Map : const {};
    final chartGroups = chartLearn['byVerdict'] is Map
        ? chartLearn['byVerdict'] as Map : const {};
    final dex = s?.freeDexRadar ?? const <String, dynamic>{};
    final smart = s?.smartMoney ?? const <String, dynamic>{};
    return _NexusLayout(children: [
        _NexusDrawer(title: 'Radar görselleştirmesi', icon: Icons.radar, child: _NexusRadar(symbols: candidates.take(6).map((item) => item['symbol']?.toString() ?? '—').toList(), tracked: s?.tracked ?? 0, active: _error == null && (s?.isHealthyAt(DateTime.now()) ?? false))),
        const SizedBox(height: 8),
        PremiumSurface(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(child: _stat('Likit parite',
                    '${s?.tracked ?? '—'}')),
                Expanded(child: _stat('Teknik aday',
                    '${candidates.length}')),
                Expanded(child: _stat('DEX havuzu',
                    '${dex['poolsScreened'] ?? '—'}')),
              ]),
              const SizedBox(height: 7),
              Text('Son sinyal: ${plan['reason'] ?? 'Tarama bekleniyor'}',
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: PremiumColors.muted, fontSize: 11)),
              const SizedBox(height: 3),
              Text('Akıllı cüzdan doğrulaması: '
                  '${smart['status'] == 'READY' ? 'Veri geldi' : 'Veri kaynağı yok / yetersiz'}',
                  style: const TextStyle(fontSize: 12,
                      color: PremiumColors.muted)),
            ],
          ),
        ),
        const SizedBox(height: 9),
        PremiumSurface(child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          initiallyExpanded: candidates.isNotEmpty,
          leading: const Icon(Icons.candlestick_chart_outlined,
              size: 20, color: PremiumColors.gold),
          title: Text('Teknik fırsatlar (${candidates.length})',
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800)),
          subtitle: const Text('Binance · 1dk / 15dk / saatlik',
              style: TextStyle(fontSize: 12,
                  color: PremiumColors.muted)),
          children: [
            if (candidates.isEmpty)
              const Padding(
                padding: EdgeInsets.only(bottom: 9),
                child: Text('Giriş şartlarını karşılayan aday yok.',
                    style: TextStyle(fontSize: 12,
                        color: PremiumColors.muted))),
            for (final item in candidates.take(6))
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(children: [
                  Expanded(child: Text(
                      item['symbol']?.toString() ?? '—',
                      style: const TextStyle(fontSize: 12,
                          fontWeight: FontWeight.w800))),
                  Text(item['action']?.toString() ?? '—',
                      style: const TextStyle(fontSize: 11,
                          color: PremiumColors.gold)),
                  const SizedBox(width: 8),
                  Text('Puan: ${item['score'] ?? '—'}',
                      style: const TextStyle(fontSize: 11)),
                ]),
              ),
            if (rejectedMap.isNotEmpty)
              Material(color: Colors.transparent,
                child: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text('Elenen fırsatların nedenleri',
                      style: TextStyle(fontSize: 12)),
                  children: [
                    for (final item in rejectedMap.entries.take(8))
                      Padding(padding: const EdgeInsets.only(bottom: 5),
                        child: Row(children: [
                          Expanded(child: Text(item.key.toString(),
                              style: const TextStyle(fontSize: 11))),
                          Text('${item.value} parite',
                              style: const TextStyle(fontSize: 11,
                                  color: PremiumColors.muted)),
                        ])),
                  ],
                )),
          ],
        )),
        const SizedBox(height: 9),
        PremiumSurface(child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          leading: const Icon(Icons.auto_graph_outlined,
              color: PremiumColors.gold, size: 20),
          title: const Text('Gerçek mum ve grafik yorumlama',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          subtitle: Text(
            '1s EMA · 15dk yön · 1dk RSI / ATR / hacim · '
            '${chartRadar.length} doğrulanmış okuma',
            style: const TextStyle(fontSize: 12,
                color: PremiumColors.muted)),
          children: [
            if (chartRadar.isEmpty)
              const Padding(padding: EdgeInsets.only(bottom: 9),
                child: Text('Kapalı OHLCV mumları tarandığında burada '
                    'yorumları görünecek. Eksik veri alım onayı sayılmaz.',
                    style: TextStyle(fontSize: 11,
                        color: PremiumColors.muted))),
            for (final row in chartRadar)
              Padding(padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(child: Text(
                        row['symbol']?.toString() ?? '—',
                        style: const TextStyle(fontSize: 12,
                            fontWeight: FontWeight.w800))),
                      Text(row['spotVerdict']?.toString() ?? '—',
                          style: TextStyle(fontSize: 12,
                              color: row['spotVerdict'] == 'REJECTED'
                                  ? PremiumColors.danger
                                  : PremiumColors.gold)),
                    ]),
                    const SizedBox(height: 3),
                    Text('1s: ${row['trend1h']} · 15dk: ${row['trend15m']} '
                         '· RSI(1dk): ${row['rsi1m']} · '
                         'Hacim: ${row['volumeRatio1m'] ?? '—'}x',
                        maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11)),
                    Text('Mum: ${row['pattern1m']}'
                         '${row['bullTrap'] == true ? ' · Sahte yukarı kırılım' : ''}',
                        style: const TextStyle(fontSize: 12,
                            color: PremiumColors.muted)),
                    Text('15dk destek: ${row['supportTry']} · '
                         'direnç: ${row['resistanceTry']}',
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12,
                            color: PremiumColors.muted)),
                    if ((row['reasons'] is List) &&
                        (row['reasons'] as List).isNotEmpty)
                      Text((row['reasons'] as List).take(2).join(' · '),
                          maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12,
                              color: PremiumColors.muted)),
                  ],
                )),
            if (chartGroups.isNotEmpty) ...[
              const Divider(height: 12),
              const Padding(padding: EdgeInsets.only(bottom: 5),
                child: Text('Grafik yorumlarının sonraki 1 saatlik '
                    'gözlenen net sonuçları',
                    style: TextStyle(fontSize: 11,
                        fontWeight: FontWeight.w800))),
              for (final entry in chartGroups.entries)
                Padding(padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '${entry.key}: ${entry.value['samples']} gözlem · '
                    'ort. net ${entry.value['avgNetPct']}%',
                    style: const TextStyle(fontSize: 11))),
            ],
            const Padding(padding: EdgeInsets.only(bottom: 7),
              child: Text(
                'Bunlar kapanmış mumlardan çıkarılmış kurallı yorumlardır. '
                'Yapay zekânın kârı öğrendiği veya getiri tahmini değildir. '
                'Açık pozisyonların koruyucu satışları önceliklidir.',
                style: TextStyle(fontSize: 12,
                    color: PremiumColors.muted))),
          ],
        )),
        const SizedBox(height: 9),
        PremiumSurface(child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          leading: const Icon(Icons.travel_explore_outlined,
              size: 20, color: PremiumColors.gold),
          title: const Text('Ücretsiz Solana + Base keşfi',
              style: TextStyle(fontSize: 13,
                  fontWeight: FontWeight.w800)),
          subtitle: Text(
              '${dex['observedSenders'] ?? 0} adres · ${dex['tradesChecked'] ?? 0} işlem · '
              '${dex['status'] ?? 'İlk tarama'}',
              style: const TextStyle(fontSize: 12,
                  color: PremiumColors.muted)),
          children: [FreeDexRadarCard(snapshot: s)],
        )),
        const SizedBox(height: 9),
        PremiumSurface(child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          leading: const Icon(Icons.hub_outlined,
              size: 20, color: PremiumColors.gold),
          title: const Text('Doğrulanmış Akıllı Para',
              style: TextStyle(fontSize: 13,
                  fontWeight: FontWeight.w800)),
          subtitle: Text('${smart['status'] ?? 'NOT_CONFIGURED'} · Harici veri gerekir',
              style: const TextStyle(fontSize: 12,
                  color: PremiumColors.muted)),
          children: [SmartMoneyCard(snapshot: s)],
        )),
        const SizedBox(height: 8),
        const Text('DEX adres kümeleri alım sinyali değildir. '
            'Emir açma kararı tek kasa risk motorundadır.',
            style: TextStyle(fontSize: 12,
                color: PremiumColors.muted)),
      ],
    );
  }

  Widget _bot() {
    final s = _snapshot;
    final plan = s?.decisionPlan ?? const <String, dynamic>{};
    final ai = plan['aiBrain'] is Map ? plan['aiBrain'] as Map : const {};
    final circuit = plan['edgeCircuit'] is Map
        ? plan['edgeCircuit'] as Map : const {};
    final buyPaused = circuit['BUY'] is Map &&
        (circuit['BUY'] as Map)['blocked'] == true;
    final edge = plan['netEdgeReadiness'] is Map
        ? plan['netEdgeReadiness'] as Map : const {};
    final noSpotNet = edge['BUY'] is Map &&
        (edge['BUY'] as Map)['blocked'] == true;
    final noShortNet = edge['SHORT'] is Map &&
        (edge['SHORT'] as Map)['blocked'] == true;
    final shortPaused = circuit['SHORT'] is Map &&
        (circuit['SHORT'] as Map)['blocked'] == true;
    final cooldown = plan['lossCooldown'] is Map
        ? plan['lossCooldown'] as Map : const {};
    final stopBurst = cooldown['blocked'] == true;
    final sizing = plan['sizeAudit'] is Map
        ? plan['sizeAudit'] as Map : const {};
    final riskTicket = plan['action'] == 'BUY' &&
        sizing['mode'] == 'QUALIFIED_SPOT_BREAKOUT_RISK_BUDGET';
    return _NexusLayout(children: [
        PremiumSurface(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.smart_toy_outlined, size: 19,
                  color: PremiumColors.gold),
              const SizedBox(width: 7),
              const Expanded(child: Text('Bot Kontrol Merkezi',
                  style: TextStyle(fontSize: 15,
                      fontWeight: FontWeight.w800))),
              Text(s?.enabled == false ? 'DURDU' :
                  s?.error != null ? 'HATA' : 'SANAL',
                  style: const TextStyle(
                      color: PremiumColors.gold,
                      fontSize: 11, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 7),
            Text(s == null ? 'Sunucu kontrolü bekleniyor'
                : s.runtimeLabelAt(DateTime.now()),
                style: const TextStyle(fontSize: 13,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Text(plan['reason']?.toString() ??
                'Henüz işlem kararı kaydedilmedi.',
                maxLines: 3, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11,
                    color: PremiumColors.muted)),
            if (stopBurst) ...[
              const SizedBox(height: 7),
              Row(children: [
                const Icon(Icons.warning_amber_outlined,
                    size: 14, color: PremiumColors.gold),
                const SizedBox(width: 5),
                Expanded(child: Text(
                  'Zarar kes serisi: yeni girişler yaklaşık '
                  '${cooldown['remainingMinutes']} dk beklemede · '
                  'açık pozisyonların satışları devam ediyor',
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11,
                      color: PremiumColors.gold,
                      fontWeight: FontWeight.w700))),
              ]),
            ],
            if (noSpotNet || noShortNet) ...[
              const SizedBox(height: 7),
              Row(children: [
                const Icon(Icons.query_stats_outlined, size: 14,
                    color: PremiumColors.danger),
                const SizedBox(width: 5),
                Expanded(child: Text(
                  'Net kâr avantajı doğrulanmadı: '
                  '${noSpotNet ? 'SPOT ' : ''}'
                  '${noShortNet ? 'SHORT' : ''} · '
                  'yeni risk bekliyor, sanal sinyaller ölçülüyor',
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11,
                      color: PremiumColors.danger,
                      fontWeight: FontWeight.w700))),
              ]),
            ],
            if (buyPaused || shortPaused) ...[
              const SizedBox(height: 7),
              Row(children: [
                const Icon(Icons.shield_outlined, size: 14,
                    color: PremiumColors.gold),
                const SizedBox(width: 5),
                Expanded(child: Text(
                  'Net sonuç freni: ${buyPaused ? 'SPOT ' : ''}'
                  '${shortPaused ? 'SHORT' : ''} yeni giriş bekletiliyor · '
                  'koruyucu çıkışlar aktif',
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11,
                      color: PremiumColors.gold))),
              ]),
            ],
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: _stat('Karar',
                  plan['action']?.toString() ?? 'WAIT')),
              Expanded(child: _stat('AI',
                  ai['status']?.toString() ?? '—')),
              Expanded(child: _stat('Açık işlem',
                  '${(s?.holdings.length ?? 0) + (s?.shorts.length ?? 0)}')),
            ]),
            if (riskTicket) ...[
              const SizedBox(height: 9),
              Text('Seçici SPOT işlem: '
                  '${formatTry((sizing['amountTry'] as num).toDouble())} · '
                  'model stop senaryosu: '
                  '${formatTry((sizing['estimatedLossAtStopTry'] as num).toDouble())}',
                  maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: PremiumColors.gold)),
              const Text('Fiyat boşluğu veya emir kayması bu kaybı aşabilir.',
                  style: TextStyle(fontSize: 12,
                      color: PremiumColors.muted)),
            ],
          ],
        )),
        const SizedBox(height: 9),
        _NexusDrawer(title: 'Karar ağı şeması', icon: Icons.hub_outlined, child: _NexusNetwork(action: plan['action']?.toString() ?? 'WAIT', ai: ai['status']?.toString() ?? '—', tracked: s?.tracked ?? 0, blocked: stopBurst || noSpotNet || noShortNet)),
        const SizedBox(height: 9),
        _NexusDrawer(title: 'İşlem yürütme hattı', icon: Icons.account_tree_outlined, child: ExecutionPipelineCard(snapshot: s)),
        const SizedBox(height: 9),
        _NexusDrawer(title: 'Öğrenme ve işlem istatistikleri', icon: Icons.psychology_outlined, child: TradeLearningCard(snapshot: s)),
        const SizedBox(height: 9),
        PremiumSurface(child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          leading: const Icon(Icons.tune_outlined,
              color: PremiumColors.gold, size: 19),
          title: const Text('Gelişmiş tanılar ve işlem analizi',
              style: TextStyle(fontSize: 13,
                  fontWeight: FontWeight.w800)),
          subtitle: const Text('Tek kasa · haber · sinyal öğrenme · API',
              style: TextStyle(fontSize: 12,
                  color: PremiumColors.muted)),
          children: [
            ServerRuntimeStatusCard(
                snapshot: s, error: _error, detailed: true),
            const SizedBox(height: 8),
            ServerPaperCard(snapshot: s, loading: _loading,
                error: _error, onRefresh: _refresh,
                onOpenTrades: _showTrades),
          ],
        )),
      ],
    );
  }

  Widget _profit() {
    final s = _snapshot;
    final performance = s?.performance ?? const <String, dynamic>{};
    final growth = s?.pnlTry;
    final positive = (growth ?? 0) >= 0;
    return _NexusLayout(children: [
        PremiumSurface(
          gradient: LinearGradient(
              colors: positive
                ? const [Color(0xFF182C28), Color(0xFF101A18)]
                : const [Color(0xFF302120), Color(0xFF161315)]),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('BAŞLANGIÇTAN BERİ NET SANAL SONUÇ',
                style: TextStyle(fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: PremiumColors.gold)),
              const SizedBox(height: 5),
              Text(growth == null ? '—' :
                '${growth >= 0 ? '+' : ''}${formatTry(growth)}',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900,
                    color: positive
                        ? PremiumColors.emerald : PremiumColors.danger)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: _stat('Başlangıç',
                  s == null ? '—' : formatTry(s.startingTry))),
                Expanded(child: _stat('Net kasa',
                  s == null ? '—' : formatTry(s.equityTry))),
                Expanded(child: _stat('Masraflar',
                  s == null ? '—' : formatTry(s.feesTry))),
              ]),
              const SizedBox(height: 11),
              Row(children: [
                Expanded(child: _stat('Kapanan',
                    '${performance['closedTrades'] ?? 0}')),
                Expanded(child: _stat('Kazanan',
                    '${performance['wins'] ?? 0}')),
                Expanded(child: _stat('Başarı',
                    performance['winRatePct'] is num
                      ? '${performance['winRatePct']}%' : '—')),
              ]),
              const SizedBox(height: 11),
              Row(children: [
                Expanded(child: _stat('Gözlenen düşüş',
                    performance['drawdownPct'] is num
                    ? '${performance['drawdownPct']}%' : '—')),
                Expanded(child: _stat('Gerçekleşen net',
                    s == null ? '—' : formatTry(s.realizedTry))),
              ]),
            ],
          ),
        ),
        const SizedBox(height: 9),
        _NexusDrawer(title: 'Öğrenme ve işlem istatistikleri', icon: Icons.psychology_outlined, child: TradeLearningCard(snapshot: s)),
        const SizedBox(height: 9),
        OutlinedButton.icon(
          onPressed: _showTrades,
          icon: const Icon(Icons.receipt_long_outlined, size: 17),
          label: const Text('Tüm sanal işlemleri incele')),
        const SizedBox(height: 9),
        PremiumSurface(child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          leading: const Icon(Icons.show_chart,
              color: PremiumColors.gold, size: 18),
          initiallyExpanded: false,
          title: const Text('Kasa eğrisi ve ayrıntılı hesap',
              style: TextStyle(fontSize: 13,
                  fontWeight: FontWeight.w800)),
          children: [
            ServerPaperOverview(
              snapshot: s, loading: _loading, error: _error,
              onOpenBot: () => setState(() => _tab = 2),
              onOpenTrades: _showTrades, onRefresh: _refresh),
          ],
        )),
        const SizedBox(height: 7),
        const Text('Sanal işlemler gerçek para kazancı değildir. '
            'Açık pozisyonlar için kapanış maliyeti tahminidir.',
            style: TextStyle(fontSize: 12,
                color: PremiumColors.muted)),
      ],
    );
  }

  Widget _stat(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(
        color: PremiumColors.muted, fontSize: 12)),
      const SizedBox(height: 4),
      Text(value, maxLines: 1, overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 12, fontWeight: FontWeight.w800)),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final accent = _sectorColors[_tab];
    final wide = MediaQuery.sizeOf(context).width >= 900 &&
        MediaQuery.sizeOf(context).height >= 480;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 54,
        title: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.smart_toy_outlined, color: PremiumColors.gold),
          SizedBox(width: 8),
          Text('BLACK MACHINE 0.9.51', style: TextStyle(letterSpacing: 2,
            fontWeight: FontWeight.w900, fontSize: 12)),
        ]),
        actions: [
          if (wide) Center(child: Text(_snapshot == null ? 'VERİ BEKLENİYOR' : _snapshot!.runtimeLabelAt(DateTime.now()), style: const TextStyle(fontSize: 11, color: PremiumColors.muted))),
          IconButton(
            tooltip: 'Güncelleme geçmişi', onPressed: _showUpdates,
            icon: const Icon(Icons.history)),
          IconButton(
            tooltip: 'Sunucu verisini yenile', onPressed: _refresh,
            icon: _loading ? const SizedBox(width: 18, height: 18,
              child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.refresh)),
        ],
      ),
      body: Row(children: [
        if (wide) NavigationRail(
          selectedIndex: _tab,
          onDestinationSelected: (next) => setState(() => _tab = next),
          extended: MediaQuery.sizeOf(context).width >= 1200,
          destinations: const [
            NavigationRailDestination(icon: Icon(Icons.account_balance_wallet_outlined), label: Text('Kasa')),
            NavigationRailDestination(icon: Icon(Icons.radar_outlined), label: Text('Radar')),
            NavigationRailDestination(icon: Icon(Icons.smart_toy_outlined), label: Text('Bot')),
            NavigationRailDestination(icon: Icon(Icons.query_stats_outlined), label: Text('Kâr')),
          ],
        ),
        if (wide) const VerticalDivider(width: 1),
        Expanded(child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: Alignment.topCenter, radius: 1.2,
            colors: [accent.withValues(alpha: .18), const Color(0xEE080A0C)])),
        child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: Column(children: [
            _SectorStrip(index: _tab, onSelect: (next) => setState(() => _tab = next)),
            Padding(padding: const EdgeInsets.fromLTRB(12, 6, 12, 0), child: _NexusModule(title: ['01 / CORE', '02 / SENTINEL', '03 / NEURAL', '04 / MATRIX'][_tab], detail: _snapshot?.runtimeLabelAt(DateTime.now()) ?? 'Veri bekleniyor', active: _error == null && (_snapshot?.isHealthyAt(DateTime.now()) ?? false), icon: [Icons.hexagon_outlined, Icons.radar, Icons.hub_outlined, Icons.query_stats][_tab])),
            Expanded(child: RefreshIndicator(
            color: accent,
            onRefresh: _refresh,
            child: KeyedSubtree(key: ValueKey(_tab), child: switch (_tab) {
              0 => _panel(),
              1 => _radar(),
              2 => _bot(),
              _ => _profit(),
            }),
          )),
          ]),
        )),
      )),
      ]),
      bottomNavigationBar: wide ? null : NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (next) => setState(() => _tab = next),
        height: 60,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet,
              color: PremiumColors.gold), label: 'Kasa'),
          NavigationDestination(
            icon: Icon(Icons.radar_outlined),
            selectedIcon: Icon(Icons.radar,
              color: PremiumColors.gold), label: 'Radar'),
          NavigationDestination(
            icon: Icon(Icons.smart_toy_outlined),
            selectedIcon: Icon(Icons.smart_toy,
              color: PremiumColors.gold), label: 'Bot'),
          NavigationDestination(
            icon: Icon(Icons.query_stats_outlined),
            selectedIcon: Icon(Icons.query_stats,
              color: PremiumColors.gold), label: 'Kâr'),
        ],
      ),
    );
  }
}

/// Decorative orbit; active only when server freshness is verified.
class _NexusModule extends StatelessWidget {
  const _NexusModule({required this.title, required this.detail, required this.active, required this.icon});
  final String title, detail;
  final bool active;
  final IconData icon;
  @override
  Widget build(BuildContext context) => PremiumSurface(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    child: Row(children: [
      RepaintBoundary(child: _NexusAndroid(active: active, accent: _sectorColors[title.startsWith('01') ? 0 : title.startsWith('02') ? 1 : title.startsWith('03') ? 2 : 3])),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('BLACK MACHINE / SYSTEM BUS', style: TextStyle(fontSize: 9, letterSpacing: 1.4, color: PremiumColors.muted)),
        const SizedBox(height: 5),
        Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: PremiumColors.gold)),
        const SizedBox(height: 4),
        Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 4),
        Text(active ? 'VERİ GÜNCEL' : 'VERİ KONTROLÜ', style: TextStyle(fontSize: 10, letterSpacing: 1, color: active ? PremiumColors.emerald : PremiumColors.muted)),
        
      ])),
      SizedBox(width: 30, height: 30, child: FittedBox(child: _NexusOrbit(active: active, icon: icon))),
    ]),
  );
}
class _NexusOrbit extends StatefulWidget {
  const _NexusOrbit({required this.active, required this.icon});
  final bool active;
  final IconData icon;
  @override
  State<_NexusOrbit> createState() => _NexusOrbitState();
}
class _NexusOrbitState extends State<_NexusOrbit> with SingleTickerProviderStateMixin {
  late final AnimationController orbit = AnimationController(vsync: this, duration: const Duration(seconds: 14));
  void sync() {
    if (widget.active && !MediaQuery.disableAnimationsOf(context) && TickerMode.of(context)) {
      if (!orbit.isAnimating) orbit.repeat();
    } else { orbit.stop(); }
  }
  @override
  void didChangeDependencies() { super.didChangeDependencies(); sync(); }
  @override
  void didUpdateWidget(covariant _NexusOrbit oldWidget) { super.didUpdateWidget(oldWidget); sync(); }
  @override
  void dispose() { orbit.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => SizedBox(width: 68, height: 68, child: Stack(alignment: Alignment.center, children: [
    Positioned.fill(child: AnimatedBuilder(animation: orbit, builder: (_, child) => Transform.rotate(angle: orbit.value * 2 * math.pi, child: child), child: CustomPaint(painter: _NexusRing()))),
    Icon(widget.icon, color: PremiumColors.gold, size: 25),
  ]));
}
class _NexusRing extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 3;
    final p = Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = PremiumColors.border;
    canvas.drawCircle(center, r, p);
    canvas.drawCircle(center, r - 7, p);
    p.color = PremiumColors.gold; p.strokeWidth = 2;
    canvas.drawArc(Rect.fromCircle(center: center, radius: r), 0, math.pi * .8, false, p);
    p.color = const Color(0xFF64DFFF);
    canvas.drawArc(Rect.fromCircle(center: center, radius: r - 7), math.pi, math.pi * .7, false, p);
  }
  @override
  bool shouldRepaint(covariant _NexusRing oldDelegate) => false;
}

class _NexusLayout extends StatelessWidget {
  const _NexusLayout({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, constraints) {
    if (constraints.maxWidth < 900) {
      return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.fromLTRB(12, 10, 12, 22), children: children);
    }
    final panels = children.where((w) => w is! SizedBox).toList();
    if (panels.isEmpty) return const SizedBox.shrink();
    return ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.all(16), children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var col = 0; col < 2; col++) ...[
          if (col == 1) const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = col; i < panels.length; i += 2) Padding(padding: const EdgeInsets.only(bottom: 12), child: panels[i]),
          ])),
        ],
      ]),
    ]);
  });
}

class _NexusRadar extends StatelessWidget {
  const _NexusRadar({required this.symbols, required this.tracked, required this.active});
  final bool active;
  final List<String> symbols;
  final int tracked;
  @override
  Widget build(BuildContext context) => PremiumSurface(child: Column(children: [
    const PremiumSectionTitle(title: 'Sinyal haritası'),
    const SizedBox(height: 8),
    SizedBox(height: 180, width: double.infinity, child: Stack(alignment: Alignment.center, children: [
      Positioned.fill(child: CustomPaint(painter: _RadarMap(symbols.length))),
      Positioned.fill(child: RepaintBoundary(child: _RadarSweep(active: active))),
      Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text('$tracked', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
      const Text('PARİTE', style: TextStyle(fontSize: 10, letterSpacing: 2, color: PremiumColors.muted)),
    ])),
    ])),
    Wrap(spacing: 8, runSpacing: 6, children: [
      for (var i = 0; i < symbols.length; i++) Text('${i + 1} / ${symbols[i]}', style: const TextStyle(fontSize: 11, color: PremiumColors.gold)),
      if (symbols.isEmpty) const Text('Onaylı teknik aday yok', style: TextStyle(fontSize: 12, color: PremiumColors.muted)),
    ]),
    const SizedBox(height: 5),
    const Text('Şematik aday görünümü · konum ve mesafe fiyat verisi değildir.', style: TextStyle(fontSize: 10, color: PremiumColors.muted)),
  ]));
}
class _RadarMap extends CustomPainter {
  const _RadarMap(this.count);
  final int count;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 5;
    final p = Paint()..color = PremiumColors.border..style = PaintingStyle.stroke..strokeWidth = 1;
    for (final scale in [.45, .72, 1.0]) { canvas.drawCircle(c, r * scale, p); }
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * r * .45, c + Offset(math.cos(a), math.sin(a)) * r, p);
    }
    for (var i = 0; i < count; i++) {
      final a = i * math.pi / 3 - math.pi / 2;
      final dot = c + Offset(math.cos(a), math.sin(a)) * r * .82;
      canvas.drawCircle(dot, 8, Paint()..color = const Color(0x3364DFFF));
      canvas.drawCircle(dot, 3.5, Paint()..color = const Color(0xFF64DFFF));
    }
  }
  @override
  bool shouldRepaint(covariant _RadarMap oldDelegate) => oldDelegate.count != count;
}
class _NexusNetwork extends StatelessWidget {
  const _NexusNetwork({required this.action, required this.ai, required this.tracked, required this.blocked});
  final String action, ai;
  final int tracked;
  final bool blocked;
  @override
  Widget build(BuildContext context) => PremiumSurface(child: Column(children: [
    const PremiumSectionTitle(title: 'Karar mimarisi'),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: _node(Icons.radar, 'PİYASA', '$tracked parite')),
      const Icon(Icons.arrow_forward, size: 16, color: PremiumColors.muted),
      Expanded(child: _node(Icons.hub_outlined, 'AI', ai)),
      const Icon(Icons.arrow_forward, size: 16, color: PremiumColors.muted),
      Expanded(child: _node(Icons.shield_outlined, 'RİSK', blocked ? 'Kısıtlı' : 'Kontrol')),
    ]),
    const SizedBox(height: 8),
    const Icon(Icons.arrow_downward, color: PremiumColors.gold, size: 18),
    _node(Icons.bolt, 'SON KARAR', action),
    const SizedBox(height: 4),
    const Text('Sunucudan gelen karar özeti · şematik akış', style: TextStyle(fontSize: 10, color: PremiumColors.muted)),
  ]));
  Widget _node(IconData icon, String label, String value) => Column(children: [
    Icon(icon, color: PremiumColors.gold, size: 26),
    const SizedBox(height: 4),
    Text(label, style: const TextStyle(fontSize: 10, color: PremiumColors.muted)),
    Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
  ]);
}

class _RadarSweep extends StatefulWidget {
  const _RadarSweep({required this.active});
  final bool active;
  @override
  State<_RadarSweep> createState() => _RadarSweepState();
}
class _RadarSweepState extends State<_RadarSweep> with SingleTickerProviderStateMixin {
  late final AnimationController sweep = AnimationController(vsync: this, duration: const Duration(seconds: 8));
  void sync() {
    if (widget.active && !MediaQuery.disableAnimationsOf(context) && TickerMode.of(context)) {
      if (!sweep.isAnimating) sweep.repeat();
    } else { sweep.stop(); }
  }
  @override
  void didChangeDependencies() { super.didChangeDependencies(); sync(); }
  @override
  void didUpdateWidget(covariant _RadarSweep oldWidget) { super.didUpdateWidget(oldWidget); sync(); }
  @override
  void dispose() { sweep.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => widget.active ? CustomPaint(painter: _SweepPainter(sweep)) : const SizedBox.shrink();
}
class _SweepPainter extends CustomPainter {
  _SweepPainter(this.animation) : super(repaint: animation);
  final Animation<double> animation;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 5;
    if (r <= 0) return;
    final a = animation.value * math.pi * 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(rect, a - .7, .7, true, Paint()..color = const Color(0x1664DFFF));
    canvas.drawLine(c, c + Offset(math.cos(a), math.sin(a)) * r, Paint()..color = const Color(0xAA64DFFF)..strokeWidth = 1.4);
  }
  @override
  bool shouldRepaint(covariant _SweepPainter oldDelegate) => oldDelegate.animation != animation;
}

class _NexusAndroid extends StatefulWidget {
  const _NexusAndroid({required this.active, required this.accent});
  final bool active;
  final Color accent;
  @override
  State<_NexusAndroid> createState() => _NexusAndroidState();
}
class _NexusAndroidState extends State<_NexusAndroid> with SingleTickerProviderStateMixin {
  late final AnimationController pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400));
  void sync() {
    if (widget.active && !MediaQuery.disableAnimationsOf(context) && TickerMode.of(context)) {
      if (!pulse.isAnimating) pulse.repeat(reverse: true);
    } else { pulse.stop(); }
  }
  @override
  void didChangeDependencies() { super.didChangeDependencies(); sync(); }
  @override
  void didUpdateWidget(covariant _NexusAndroid oldWidget) { super.didUpdateWidget(oldWidget); sync(); }
  @override
  void dispose() { pulse.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Semantics(label: widget.active ? 'Robot: sunucu verisi güncel' : 'Robot: veri kontrolü', child: SizedBox(width: 48, height: 56, child: CustomPaint(painter: _AndroidPainter(pulse, widget.active, widget.accent))));
}
class _AndroidPainter extends CustomPainter {
  _AndroidPainter(this.pulse, this.active, this.accent) : super(repaint: pulse);
  final Color accent;
  final Animation<double> pulse;
  final bool active;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 112, size.height / 132);
    final light = active ? accent : const Color(0xFF82758F);
    final metal = Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFB4B9D0), Color(0xFF41455E), Color(0xFF141827)]).createShader(const Rect.fromLTWH(10, 8, 92, 120));
    final edge = Paint()..color = const Color(0xFF787FA8)..style = PaintingStyle.stroke..strokeWidth = 1;
    final dark = Paint()..color = const Color(0xFF101421);
    void plate(List<Offset> points) {
      final path = Path()..addPolygon(points, true);
      canvas.drawPath(path, metal);
      canvas.drawPath(path, edge);
    }
    final halo = Paint()..color = light.withValues(alpha: active ? .12 + pulse.value * .10 : .05);
    canvas.drawCircle(const Offset(56, 57), 50, halo);
    canvas.drawCircle(const Offset(56, 57), 48, Paint()..color = light.withValues(alpha: .35)..style = PaintingStyle.stroke);
    plate(const [Offset(8,120),Offset(16,97),Offset(39,87),Offset(73,87),Offset(96,97),Offset(104,120),Offset(88,130),Offset(24,130)]);
    plate(const [Offset(43,78),Offset(69,78),Offset(72,97),Offset(40,97)]);
    plate(const [Offset(22,31),Offset(36,15),Offset(76,15),Offset(90,31),Offset(93,63),Offset(78,82),Offset(65,89),Offset(47,89),Offset(34,82),Offset(19,63)]);
    plate(const [Offset(17,39),Offset(9,44),Offset(9,65),Offset(20,70)]);
    plate(const [Offset(95,39),Offset(103,44),Offset(103,65),Offset(92,70)]);
    final visor = Path()..addPolygon(const [Offset(27,37),Offset(85,37),Offset(81,57),Offset(65,62),Offset(56,55),Offset(47,62),Offset(31,57)], true);
    canvas.drawPath(visor, dark);
    canvas.drawPath(visor, edge);
    final glow = Paint()..color = light.withValues(alpha: active ? .55 + pulse.value * .45 : .5)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    final solid = Paint()..color = light;
    for (final eye in [const Rect.fromLTWH(33,43,17,5),const Rect.fromLTWH(62,43,17,5)]) {
      canvas.drawRect(eye.inflate(2), glow);
      canvas.drawRect(eye, solid);
    }
    plate(const [Offset(37,66),Offset(48,62),Offset(64,62),Offset(75,66),Offset(68,78),Offset(44,78)]);
    for (var i = 0; i < 5; i++) {
      canvas.drawLine(Offset(46+i*5,68),Offset(46+i*5,74),dark..strokeWidth=2);
    }
    canvas.drawLine(const Offset(56,18),const Offset(56,30),solid..strokeWidth=2);
    canvas.drawCircle(const Offset(56,111), 13, dark);
    canvas.drawCircle(const Offset(56,111), 11, Paint()..color=light..style=PaintingStyle.stroke..strokeWidth=1.5);
    canvas.drawCircle(const Offset(56,111), 7, glow);
    canvas.drawCircle(const Offset(56,111), 4, solid);
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _AndroidPainter oldDelegate) => oldDelegate.active != active || oldDelegate.pulse != pulse || oldDelegate.accent != accent;
}

const _sectorColors = [Color(0xFF8CC9DF), Color(0xFF54F2A9), Color(0xFFB4A6DE), Color(0xFFFFC16D)];
const _sectorNames = ['CORE', 'SENTINEL', 'NEURAL', 'MATRIX'];
class _SectorStrip extends StatelessWidget {
  const _SectorStrip({required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
    child: Row(children: [
      for (var i = 0; i < 4; i++) Expanded(child: Padding(
        padding: EdgeInsets.only(right: i == 3 ? 0 : 4),
        child: Semantics(selected: i == index, button: true, child: InkWell(
          onTap: () => onSelect(i),
          borderRadius: BorderRadius.circular(6),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            decoration: BoxDecoration(
              color: _sectorColors[i].withValues(alpha: i == index ? .16 : .035),
              border: Border.all(color: _sectorColors[i].withValues(alpha: i == index ? .85 : .2)),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('0${i + 1}', style: TextStyle(fontSize: 9, color: _sectorColors[i])),
              const SizedBox(height: 3),
              FittedBox(fit: BoxFit.scaleDown, child: Text(_sectorNames[i], style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, letterSpacing: .6, color: i == index ? _sectorColors[i] : PremiumColors.muted))),
            ]),
          ),
        )),
      )),
    ]),
  );
}

class _NexusDrawer extends StatelessWidget {
  const _NexusDrawer({required this.title, required this.icon, required this.child});
  final String title;
  final IconData icon;
  final Widget child;
  @override
  Widget build(BuildContext context) => PremiumSurface(child: ExpansionTile(
    tilePadding: EdgeInsets.zero,
    leading: Icon(icon, color: PremiumColors.gold, size: 19),
    title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
    children: [child],
  ));
}
