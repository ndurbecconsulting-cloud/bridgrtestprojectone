import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';

import '../../core/widgets/app_scaffold.dart';
import '../../core/roles.dart'; // isAgentProvider
import '../gamification/monster_widget.dart';
import '../payouts/payouts_state.dart';
import '../gamification/xp_provider.dart';

final currency = NumberFormat.currency(locale: 'fr_FR', symbol: '€');

// --- Etat UI: refresh (relance l’anim sparkline) + loading + error + filtres
final _refreshNonceProvider = StateProvider<int>((_) => 0);
final _isRefreshingProvider = StateProvider<bool>((_) => false);
final _errorBannerProvider = StateProvider<String?>((_) => null);
final _chartMonthsProvider = StateProvider<int>((_) => 6);

enum _RecentFilter { all, direct, referral }

final _recentFilterProvider =
    StateProvider<_RecentFilter>((_) => _RecentFilter.all);

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  bool _showConfetti = false;
  int _confettiSeed = 0;

  void _triggerConfetti() {
    setState(() {
      _confettiSeed = DateTime.now().millisecondsSinceEpoch;
      _showConfetti = true;
    });
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (!mounted) return;
      setState(() => _showConfetti = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    // ✅ ref.listen déplacé dans build() (autorisé par Riverpod)
    ref.listen<List<Payout>>(payoutsProvider, (prev, next) {
      final months = ref.read(_chartMonthsProvider);
      double? prevMom;
      if (prev != null) {
        prevMom = _computeMoM(_buildMonthlySeries(prev, months: months));
      }
      final nextMom = _computeMoM(_buildMonthlySeries(next, months: months));
      if ((prevMom ?? 0) <= 0 && (nextMom ?? 0) > 0) {
        _triggerConfetti();
      }
    });

    final payouts = ref.watch(payoutsProvider);
    final xp = ref.watch(xpProvider);
    final refreshNonce = ref.watch(_refreshNonceProvider);
    final isRefreshing = ref.watch(_isRefreshingProvider);
    final errorMsg = ref.watch(_errorBannerProvider);
    final chartMonths = ref.watch(_chartMonthsProvider);

    // Totaux
    final total = payouts.fold<double>(0, (s, p) => s + p.amount);
    final referralTotal = payouts
        .where((p) => p.type == 'REFERRAL')
        .fold<double>(0, (s, p) => s + p.amount);

    // Derniers paiements
    final last = [...payouts]..sort((a, b) => b.date.compareTo(a.date));
    final recent = last.take(5).toList();

    // Streak (jours consécutifs avec activité)
    final streakDays = _computeStreakDays(payouts);

    // Progression XP (mêmes seuils que MonsterWidget)
    const stages = [
      _Stage('Œuf', 0),
      _Stage('Bébé', 20),
      _Stage('Jeune', 60),
      _Stage('Adulte', 120),
      _Stage('Élite', 200),
    ];
    int idx = 0;
    for (var i = 0; i < stages.length; i++) {
      if (xp >= stages[i].minXp) idx = i;
    }
    final current = stages[idx];
    final next = (idx < stages.length - 1) ? stages[idx + 1] : null;
    double xpProgress = 1.0;
    String xpText = 'Niveau max atteint';
    if (next != null) {
      final span = (next.minXp - current.minXp).toDouble();
      final done = (xp - current.minXp).toDouble().clamp(0, span);
      xpProgress = span == 0 ? 1 : (done / span);
      xpText = '${(xpProgress * 100).toStringAsFixed(0)}% vers ${next.name}';
    }

    // Série mensuelle (3/6/12 derniers mois) + Δ MoM
    final series = _buildMonthlySeries(payouts, months: chartMonths);
    final mom = _computeMoM(series);

    Future<void> _refresh() async {
      ref.read(_isRefreshingProvider.notifier).state = true;
      try {
        ref.read(_refreshNonceProvider.notifier).state++; // restart anim
        ref.invalidate(payoutsProvider);
        await Future.delayed(const Duration(milliseconds: 300));
      } catch (e) {
        ref.read(_errorBannerProvider.notifier).state = '$e';
      } finally {
        ref.read(_isRefreshingProvider.notifier).state = false;
      }
    }

    final content = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero, // header plein écran
      children: [
        // ---------- HEADER ----------
        _GradientHeader(
          totalValue: total,
          subText: '${payouts.length} paiements enregistrés',
          streakDays: streakDays,
        ),

        // ---------- ERROR BANNER ----------
        if (errorMsg != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _ErrorBanner(
              message: errorMsg,
              onRetry: () {
                ref.read(_errorBannerProvider.notifier).state = null;
                _refresh();
              },
            ),
          ),

        // ---------- CONTENU ----------
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: isRefreshing
              ? const _DashboardSkeleton()
              : LayoutBuilder(
                  builder: (context, c) {
                    final isNarrow = c.maxWidth < 680;

                    final kpiGrid = _KpiGrid(
                      referralAnimated: referralTotal,
                      countAnimated: payouts.length.toDouble(),
                      xpAnimated: xp.toDouble(),
                      xpProgressText: xpText,
                      xpProgress: xpProgress,
                    );

                    return Column(
                      children: [
                        if (isNarrow) ...[
                          kpiGrid,
                          const SizedBox(height: 12),
                          const MonsterWidget(),
                        ] else ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 2, child: kpiGrid),
                              const SizedBox(width: 16),
                              const Expanded(flex: 1, child: MonsterWidget()),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),

                        // Sélecteur 3/6/12 mois
                        const _ChartRangeChips(),
                        const SizedBox(height: 8),

                        // Sparkline + Δ MoM
                        _(
                          child: _SparklineSection(
                            series: series,
                            mom: mom,
                            refreshNonce: refreshNonce,
                          ),
                        ),

                        const SizedBox(height: 16),
                        _FxCard(
                          child: _QuickActions(
                            onLead: () => context.go('/lead'),
                            onMyLeads: () => context.go('/leads'),
                            onInvite: () => context.go('/profile'),
                            onInbox: () => context.go('/inbox'),
                            onSponsors: () => context
                                .go('/parrains'), // optionnel si route créée
                            onRankings: () => context
                                .go('/rankings'), // optionnel si route créée
                          ),
                        ),

                        const SizedBox(height: 16),

                        _FxCard(child: _RecentPayouts(recent: recent)),
                      ],
                    );
                  },
                ),
        ),
      ],
    );

    return AppScaffold(
      title: 'Tableau de bord',
      body: Stack(
        children: [
          RefreshIndicator(onRefresh: _refresh, child: content),
          if (_showConfetti)
            IgnorePointer(
              child: Positioned.fill(
                child: _ConfettiOverlay(seed: _confettiSeed),
              ),
            ),
        ],
      ),
      bottomNavigationBar: const BridgrNavBar(),
    );
  }

  int _computeStreakDays(List<Payout> payouts) {
    if (payouts.isEmpty) return 0;
    final days = <DateTime>{
      for (final p in payouts) DateTime(p.date.year, p.date.month, p.date.day),
    };
    int s = 0;
    for (int i = 0;; i++) {
      final d = DateTime.now().subtract(Duration(days: i));
      final day = DateTime(d.year, d.month, d.day);
      if (days.contains(day)) {
        s++;
      } else {
        break;
      }
    }
    return s;
  }
}

// ==================== WIDGETS ====================

class _GradientHeader extends StatelessWidget {
  const _GradientHeader({
    required this.totalValue,
    required this.subText,
    required this.streakDays,
  });

  final double totalValue;
  final String subText;
  final int streakDays;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return ClipRRect(
      borderRadius: const BorderRadius.only(
        bottomLeft: Radius.circular(24),
        bottomRight: Radius.circular(24),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [cs.primary, cs.primaryContainer],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Vos gains',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Compteur animé 0 → total + texte dégradé
                    TweenAnimationBuilder<double>(
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOutCubic,
                      tween: Tween<double>(begin: 0, end: totalValue),
                      builder: (_, v, __) {
                        final shader = const LinearGradient(
                          colors: [Colors.white, Colors.white70],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ).createShader(const Rect.fromLTWH(0, 0, 260, 40));
                        return Text(
                          currency.format(v),
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                            foreground: Paint()..shader = shader,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subText,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (streakDays > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text('🔥',
                                style: TextStyle(fontSize: 14, height: 1)),
                            const SizedBox(width: 6),
                            Text(
                              '$streakDays jour${streakDays > 1 ? 's' : ''} d’affilée',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                height: 48,
                width: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.20),
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.all(6),
                child: Image.asset(
                  'assets/branding/bridgr_mark.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) =>
                      const Icon(Icons.savings_rounded, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---- Cartes KPI -------------------------------------------------------------

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({
    required this.referralAnimated,
    required this.countAnimated,
    required this.xpAnimated,
    required this.xpProgressText,
    required this.xpProgress,
  });

  final double referralAnimated;
  final double countAnimated;
  final double xpAnimated;
  final String xpProgressText;
  final double xpProgress;

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.sizeOf(context).width < 420;

    final items = [
      _FxCard(
        child: _KpiCard(
          icon: Icons.group_outlined,
          title: 'Parrainages',
          animatedNumber: referralAnimated,
          numberFormat: currency,
        ),
      ),
      _FxCard(
        child: _KpiCard(
          icon: Icons.receipt_long_outlined,
          title: 'Paiements',
          animatedNumber: countAnimated,
          fractionDigits: 0,
        ),
      ),
      _FxCard(
          child: _KpiCard(
        icon: Icons.stars_outlined,
        title: 'XP',
        animatedNumber: xpAnimated,
        fractionDigits: 0,
        footer: xpProgressText,
        progress: xpProgress,
      )),
    ];

    if (isNarrow) {
      return Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            items[i],
            if (i != items.length - 1) const SizedBox(height: 12),
          ],
        ],
      );
    }

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          Expanded(child: items[i]),
          if (i != items.length - 1) const SizedBox(width: 12),
        ],
      ],
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.icon,
    required this.title,
    this.value,
    this.footer,
    this.progress,
    this.animatedNumber,
    this.numberFormat,
    this.fractionDigits,
  });

  final IconData icon;
  final String title;

  final String? value;
  final double? animatedNumber;
  final NumberFormat? numberFormat;
  final int? fractionDigits;

  final String? footer;
  final double? progress;

  String _fmt(double v) {
    if (numberFormat != null) return numberFormat!.format(v);
    if (fractionDigits != null) return v.toStringAsFixed(fractionDigits!);
    return v.toString();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: cs.primaryContainer,
            child: Icon(Icons.circle, color: cs.onPrimaryContainer, size: 0),
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              const SizedBox(width: 36, height: 36),
              Icon(icon, color: cs.onPrimaryContainer),
            ],
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style:
                        const TextStyle(fontSize: 12, color: Colors.black54)),
                const SizedBox(height: 4),
                if (animatedNumber != null)
                  TweenAnimationBuilder<double>(
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    tween: Tween<double>(begin: 0, end: animatedNumber ?? 0.0),
                    builder: (_, v, __) => Text(
                      _fmt(v),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  )
                else
                  Text(
                    value ?? '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                if (footer != null) ...[
                  const SizedBox(height: 6),
                  if (progress != null) ...[
                    _GradientLinearProgress(value: progress!.clamp(0, 1)),
                    const SizedBox(height: 6),
                  ],
                  Text(footer!, style: const TextStyle(fontSize: 12)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---- Range chips (3/6/12 mois) ---------------------------------------------

class _ChartRangeChips extends ConsumerWidget {
  const _ChartRangeChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = ref.watch(_chartMonthsProvider);
    Widget chip(String label, int months) => ChoiceChip(
          label: Text(label),
          selected: m == months,
          onSelected: (_) =>
              ref.read(_chartMonthsProvider.notifier).state = months,
        );
    return Align(
      alignment: Alignment.centerRight,
      child: Wrap(
        spacing: 6,
        children: [
          chip('3M', 3),
          chip('6M', 6),
          chip('12M', 12),
        ],
      ),
    );
  }
}

// ---------- Sparkline + Δ MoM (anim + dégradé + tooltip + micro-bounce) ----

class _SparklineSection extends StatefulWidget {
  const _SparklineSection({
    required this.series,
    required this.mom,
    required this.refreshNonce,
  });

  final List<_MonthPoint> series; // ordre chronologique (ancien → récent)
  final double? mom; // ex: 0.12 = +12 %
  final int refreshNonce; // change à chaque pull-to-refresh

  @override
  State<_SparklineSection> createState() => _SparklineSectionState();
}

class _SparklineSectionState extends State<_SparklineSection> {
  int? _hoverIndex; // index du point survolé / tapé

  void _updateHover(double x, double width) {
    if (widget.series.isEmpty) return;
    final n = widget.series.length;
    final dx = width / math.max(1, n - 1);
    int i = (x / dx).round().clamp(0, n - 1);
    setState(() => _hoverIndex = i);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sig =
        '${widget.series.map((e) => e.total.toStringAsFixed(2)).join(',')}:${widget.refreshNonce}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Évolution des gains',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              _DeltaChip(mom: widget.mom),
            ],
          ),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            key: ValueKey(sig),
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeOutCubic,
            tween: Tween<double>(begin: 0, end: 1),
            builder: (context, progress, _) {
              return SizedBox(
                height: 96,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final size = Size(constraints.maxWidth, 96);
                    final points = _computePoints(
                      size,
                      widget.series.map((e) => e.total).toList(),
                    );

                    Offset? tipPoint;
                    if (_hoverIndex != null &&
                        _hoverIndex! >= 0 &&
                        _hoverIndex! < points.length) {
                      tipPoint = points[_hoverIndex!];
                    }

                    return MouseRegion(
                      opaque: false,
                      onHover: (e) =>
                          _updateHover(e.localPosition.dx, size.width),
                      onExit: (_) => setState(() => _hoverIndex = null),
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTapDown: (d) =>
                            _updateHover(d.localPosition.dx, size.width),
                        onTapUp: (_) => setState(() => _hoverIndex = null),
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            CustomPaint(
                              size: size,
                              painter: _SparklinePainter(
                                data:
                                    widget.series.map((e) => e.total).toList(),
                                color: cs.primary,
                                progress: progress,
                                glow: true,
                              ),
                            ),
                            if (tipPoint != null)
                              _SparkTooltip(
                                point: tipPoint,
                                label: widget.series[_hoverIndex!].label,
                                value: widget.series[_hoverIndex!].total,
                                chartSize: size,
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final p in widget.series)
                Expanded(
                  child: Text(
                    p.label,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<Offset> _computePoints(Size size, List<double> data) {
    if (data.isEmpty) return const [];
    final minV = data.reduce(math.min);
    final maxV = data.reduce(math.max);
    final range = (maxV - minV).abs() < 1e-6 ? 1.0 : (maxV - minV);
    final dx = size.width / math.max(1, data.length - 1);
    final pts = <Offset>[];
    for (var i = 0; i < data.length; i++) {
      final x = i * dx;
      final t = (data[i] - minV) / range;
      final y = size.height - (t * size.height);
      pts.add(Offset(x, y));
    }
    return pts;
  }
}

class _SparkTooltip extends StatelessWidget {
  const _SparkTooltip({
    required this.point,
    required this.label,
    required this.value,
    required this.chartSize,
  });

  final Offset point;
  final String label;
  final double value;
  final Size chartSize;

  @override
  Widget build(BuildContext context) {
    const double pad = 6;
    const double tipW = 120;
    const double tipH = 38;

    double left = point.dx - tipW / 2;
    left = left.clamp(0.0, chartSize.width - tipW);
    final double top =
        (point.dy - tipH - 10).clamp(0.0, chartSize.height - tipH);

    return Positioned(
      left: left,
      top: top,
      child: Material(
        elevation: 3,
        borderRadius: BorderRadius.circular(8),
        color: Theme.of(context).colorScheme.surface,
        child: Container(
          width: tipW,
          height: tipH,
          padding: const EdgeInsets.symmetric(horizontal: pad, vertical: pad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(fontSize: 11, color: Colors.black54)),
              const SizedBox(height: 2),
              Text(
                currency.format(value),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DeltaChip extends StatelessWidget {
  const _DeltaChip({required this.mom});
  final double? mom;

  @override
  Widget build(BuildContext context) {
    if (mom == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(999),
        ),
        child: const Text('Δ MoM : N/A', style: TextStyle(fontSize: 12)),
      );
    }

    final pct = (mom! * 100);
    final up = pct >= 0;
    final cs = Theme.of(context).colorScheme;

    final bg = up ? cs.secondaryContainer : cs.errorContainer;
    final fg = up ? cs.onSecondaryContainer : cs.onErrorContainer;
    final icon = up ? Icons.trending_up : Icons.trending_down;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(
            'Δ MoM : ${pct >= 0 ? '+' : ''}${pct.toStringAsFixed(1)}%',
            style:
                TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({
    required this.data,
    required this.color,
    required this.progress,
    this.glow = true,
  });

  final List<double> data;
  final Color color;
  final double progress; // 0..1
  final bool glow;

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;

    final minV = data.reduce(math.min);
    final maxV = data.reduce(math.max);
    final range = (maxV - minV).abs() < 1e-6 ? 1.0 : (maxV - minV);

    final dx = size.width / math.max(1, data.length - 1);
    final points = <Offset>[];
    for (var i = 0; i < data.length; i++) {
      final x = i * dx;
      final t = (data[i] - minV) / range;
      final y = size.height - (t * size.height);
      points.add(Offset(x, y));
    }

    if (points.length == 1) {
      final p = points.first;
      if (glow) {
        final glowPaint = Paint()
          ..color = color.withOpacity(0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16);
        canvas.drawCircle(p, 18, glowPaint);
      }
      final dot = Paint()..color = color;
      canvas.drawCircle(p, 3.5, dot);
      return;
    }

    double totalLen = 0;
    final segLens = <double>[];
    for (var i = 1; i < points.length; i++) {
      final l = (points[i] - points[i - 1]).distance;
      segLens.add(l);
      totalLen += l;
    }

    final target = totalLen * progress.clamp(0, 1);

    final strokePath = Path()..moveTo(points.first.dx, points.first.dy);
    final fillPath = Path()
      ..moveTo(points.first.dx, size.height)
      ..lineTo(points.first.dx, points.first.dy);

    double acc = 0;
    Offset last = points.first;

    for (var i = 1; i < points.length; i++) {
      final seg = segLens[i - 1];
      final next = points[i];

      if (acc + seg <= target) {
        strokePath.lineTo(next.dx, next.dy);
        fillPath.lineTo(next.dx, next.dy);
        acc += seg;
        last = next;
      } else {
        final remain = (target - acc).clamp(0, seg);
        final t = seg == 0 ? 0.0 : remain / seg;
        final cut = Offset(
          last.dx + (next.dx - last.dx) * t,
          last.dy + (next.dy - last.dy) * t,
        );

        strokePath.lineTo(cut.dx, cut.dy);
        fillPath.lineTo(cut.dx, cut.dy);
        fillPath
          ..lineTo(cut.dx, size.height)
          ..lineTo(points.first.dx, size.height)
          ..close();
        last = cut;
        break;
      }
    }

    if (progress >= 0.999) {
      final lastPt = points.last;
      fillPath
        ..lineTo(lastPt.dx, size.height)
        ..lineTo(points.first.dx, size.height)
        ..close();
    }

    final fillPaint = Paint()
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withOpacity(0.28),
          color.withOpacity(0.06),
          Colors.transparent,
        ],
        stops: const [0.0, 0.6, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawPath(fillPath, fillPaint);

    if (glow) {
      final glowPaint = Paint()
        ..color = color.withOpacity(0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16);
      canvas.drawCircle(last, 18, glowPaint);
    }

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;
    canvas.drawPath(strokePath, stroke);

    // Micro-rebond du point final
    final t = ((progress - 0.85) / 0.15).clamp(0.0, 1.0);
    final pop = Curves.elasticOut.transform(t);
    final dot = Paint()..color = color;
    final dotRadius = 3.5 + 2.5 * pop;
    canvas.drawCircle(last, dotRadius, dot);
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter old) {
    return old.data != data ||
        old.color != color ||
        (old.progress - progress).abs() > 1e-6 ||
        old.glow != glow;
  }
}

// ---------- Actions rapides --------------------------------------------------

class _QuickActions extends ConsumerWidget {
  const _QuickActions({
    required this.onLead,
    required this.onInbox,
    required this.onInvite,
    required this.onMyLeads,
    this.onSponsors,
    this.onRankings,
    super.key,
  });

  final VoidCallback onLead;
  final VoidCallback onInbox;
  final VoidCallback onInvite;
  final VoidCallback onMyLeads;
  final VoidCallback? onSponsors; // optionnel
  final VoidCallback? onRankings; // optionnel

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAgent = ref.watch(isAgentProvider);

    final buttons = <Widget>[
      FilledButton.icon(
        onPressed: onLead,
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Déposer un lead'),
      ),
      OutlinedButton.icon(
        onPressed: onMyLeads,
        icon: const Icon(Icons.list_alt_outlined),
        label: const Text('Mes leads'),
      ),
      OutlinedButton.icon(
        onPressed: onInvite,
        icon: const Icon(Icons.group_add_outlined),
        label: const Text('Inviter un filleul'),
      ),
    ];

    if (isAgent) {
      buttons.add(
        OutlinedButton.icon(
          onPressed: onInbox,
          icon: const Icon(Icons.inbox_outlined),
          label: const Text('Inbox Agent'),
        ),
      );
    }

    if (onSponsors != null) {
      buttons.add(
        OutlinedButton.icon(
          onPressed: onSponsors,
          icon: const Icon(Icons.verified_user_outlined),
          label: const Text('Parrains'),
        ),
      );
    }

    if (onRankings != null) {
      buttons.add(
        OutlinedButton.icon(
          onPressed: onRankings,
          icon: const Icon(Icons.emoji_events_outlined),
          label: const Text('Classements'),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Wrap(spacing: 10, runSpacing: 10, children: buttons),
    );
  }
}

// ---- Liste des récents avec filtres (Chips) ---------------------------------

class _RecentPayouts extends ConsumerWidget {
  const _RecentPayouts({required this.recent});
  final List<Payout> recent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final filter = ref.watch(_recentFilterProvider);

    List<Payout> filtered = recent;
    if (filter == _RecentFilter.direct) {
      filtered = recent.where((p) => p.type == 'DIRECT').toList();
    } else if (filter == _RecentFilter.referral) {
      filtered = recent.where((p) => p.type == 'REFERRAL').toList();
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            title: const Text('Derniers paiements'),
            subtitle: const Text('Les plus récents'),
            trailing: Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Tous'),
                  selected: filter == _RecentFilter.all,
                  onSelected: (_) => ref
                      .read(_recentFilterProvider.notifier)
                      .state = _RecentFilter.all,
                ),
                ChoiceChip(
                  label: const Text('Direct'),
                  selected: filter == _RecentFilter.direct,
                  onSelected: (_) => ref
                      .read(_recentFilterProvider.notifier)
                      .state = _RecentFilter.direct,
                ),
                ChoiceChip(
                  label: const Text('Referral'),
                  selected: filter == _RecentFilter.referral,
                  onSelected: (_) => ref
                      .read(_recentFilterProvider.notifier)
                      .state = _RecentFilter.referral,
                ),
              ],
            ),
          ),
          if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.receipt_long_outlined,
                        size: 72, color: cs.surfaceVariant),
                    const SizedBox(height: 12),
                    const Text(
                      'Aucun paiement pour le moment',
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Quand vos missions seront payées, elles apparaîtront ici.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
            )
          else
            ...filtered.map(
              (p) => ListTile(
                leading: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: (p.type == 'REFERRAL')
                        ? cs.tertiaryContainer
                        : cs.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.payments_outlined,
                    color: (p.type == 'REFERRAL')
                        ? cs.onTertiaryContainer
                        : cs.onPrimaryContainer,
                  ),
                ),
                title: Text(
                  p.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(DateFormat.yMMMd('fr_FR').format(p.date)),
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      currency.format(p.amount),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _TypeChip(type: p.type),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => context.go('/payouts'),
              icon: const Icon(Icons.arrow_forward),
              label: const Text('Voir tous les paiements'),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeChip extends StatelessWidget {
  const _TypeChip({required this.type});
  final String type;

  @override
  Widget build(BuildContext context) {
    final isRef = type == 'REFERRAL';
    final cs = Theme.of(context).colorScheme;
    final bg = isRef ? cs.tertiaryContainer : cs.primaryContainer;
    final fg = isRef ? cs.onTertiaryContainer : cs.onPrimaryContainer;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isRef ? 'REFERRAL' : 'DIRECT',
        style: TextStyle(
          color: fg,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

// ---------- Error banner -----------------------------------------------------

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.errorContainer,
      borderRadius: BorderRadius.circular(12),
      child: ListTile(
        dense: true,
        leading: Icon(Icons.error_outline, color: cs.onErrorContainer),
        title: Text(
          'Une erreur est survenue',
          style: TextStyle(
              color: cs.onErrorContainer, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          message,
          style: TextStyle(color: cs.onErrorContainer.withOpacity(0.9)),
        ),
        trailing: TextButton.icon(
          onPressed: onRetry,
          icon: Icon(Icons.refresh, color: cs.onErrorContainer),
          label:
              Text('Réessayer', style: TextStyle(color: cs.onErrorContainer)),
        ),
      ),
    );
  }
}

// ---------- Skeleton (shimmer) pendant refresh -------------------------------

class _DashboardSkeleton extends StatelessWidget {
  const _DashboardSkeleton();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: const [
        _ShimmerCard(height: 84),
        SizedBox(height: 12),
        _ShimmerCard(height: 120),
        SizedBox(height: 12),
        _ShimmerCard(height: 260),
      ],
    );
  }
}

class _ShimmerCard extends StatelessWidget {
  const _ShimmerCard({required this.height});
  final double height;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return _(
      child: SizedBox(
        height: height,
        child: _Shimmer(
          child: Container(
            decoration: BoxDecoration(
              color: cs.surfaceVariant.withOpacity(0.5),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
    );
  }
}

class _Shimmer extends StatefulWidget {
  const _Shimmer({required this.child});
  final Widget child;

  @override
  State<_Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<_Shimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final cs = Theme.of(context).colorScheme;
        final gradient = LinearGradient(
          begin: Alignment(-1 + 2 * _ctrl.value, -0.3),
          end: Alignment(0 + 2 * _ctrl.value, 0.3),
          colors: [
            cs.surfaceVariant.withOpacity(0.45),
            cs.surfaceVariant.withOpacity(0.25),
            cs.surfaceVariant.withOpacity(0.45),
          ],
          stops: const [0.2, 0.5, 0.8],
        );
        return ShaderMask(
          shaderCallback: (rect) => gradient.createShader(rect),
          blendMode: BlendMode.srcATop,
          child: widget.child,
        );
      },
    );
  }
}

// ---------- FX: Card & Progress ---------------------------------------------

class _ extends StatelessWidget {
  const _({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            cs.primary.withOpacity(.14),
            cs.primary.withOpacity(.03),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Container(
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Theme.of(context).cardColor,
        ),
        child: child,
      ),
    );
  }
}

class _GradientLinearProgress extends StatelessWidget {
  const _GradientLinearProgress({required this.value});
  final double value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final v = value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 6,
        child: Stack(
          children: [
            Container(color: cs.surfaceVariant.withOpacity(.4)),
            FractionallySizedBox(
              widthFactor: v,
              alignment: Alignment.centerLeft,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [cs.primary, cs.secondary],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------- Confetti overlay -------------------------------------------------

class _ConfettiOverlay extends StatefulWidget {
  const _ConfettiOverlay({required this.seed});
  final int seed;

  @override
  State<_ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _ConfettiOverlayState extends State<_ConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final List<_Particle> _parts;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..forward();
    _parts = [];
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, c) {
        if (_parts.isEmpty) {
          final rnd = math.Random(widget.seed);
          final n = 38;
          _parts = List.generate(n, (i) {
            final x0 = c.maxWidth * 0.5 + (rnd.nextDouble() - 0.5) * 80;
            final y0 = c.maxHeight * 0.25 + (rnd.nextDouble() - 0.5) * 40;
            final vx = (rnd.nextDouble() - 0.5) * 300; // px/s
            final vy = -200 - rnd.nextDouble() * 200; // shoot up
            final radius = 2.5 + rnd.nextDouble() * 3.5;
            final color = [
              cs.primary,
              cs.secondary,
              cs.tertiary,
              Colors.orange,
              Colors.pink,
            ][rnd.nextInt(5)];
            return _Particle(x0, y0, vx, vy, radius, color);
          });
        }

        return AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) {
            final t = _ctrl.value; // 0..1
            return CustomPaint(
              painter: _ConfettiPainter(
                parts: _parts,
                t: t,
              ),
            );
          },
        );
      },
    );
  }
}

class _Particle {
  final double x0, y0, vx, vy, r;
  final Color color;
  const _Particle(this.x0, this.y0, this.vx, this.vy, this.r, this.color);
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.parts, required this.t});
  final List<_Particle> parts;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final g = 900.0; // gravity px/s² (visuel)
    for (final p in parts) {
      final tt = t; // 0..1 on 1.2s
      final x = p.x0 + p.vx * tt;
      final y = p.y0 + p.vy * tt + 0.5 * g * tt * tt;
      final paint = Paint()..color = p.color.withOpacity(1 - t * 0.2);
      canvas.drawCircle(Offset(x, y), p.r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.parts != parts;
}

// ---------- FX: Card (dégradé fin autour des cartes) ------------------------
class _FxCard extends StatelessWidget {
  const _FxCard({required this.child, this.padding, this.margin, super.key});

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: margin ?? EdgeInsets.zero,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          colors: [
            cs.primary.withOpacity(.14),
            cs.primary.withOpacity(.03),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Container(
        margin: const EdgeInsets.all(1),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Theme.of(context).cardColor,
        ),
        child: Padding(
          padding: padding ?? EdgeInsets.zero,
          child: child,
        ),
      ),
    );
  }
}

// ==================== UTILS ====================

class _Stage {
  final String name;
  final int minXp;
  const _Stage(this.name, this.minXp);
}

class _MonthPoint {
  final String label; // ex: "mars", "avr."
  final double total;
  const _MonthPoint(this.label, this.total);
}

/// Construit une série mensuelle (du plus ancien au plus récent) sur `months` mois.
/// Mois sans données = 0.
List<_MonthPoint> _buildMonthlySeries(List<Payout> payouts, {int months = 6}) {
  final now = DateTime.now();
  final start = DateTime(now.year, now.month - (months - 1));
  final byYM = <String, double>{};

  for (final p in payouts) {
    final ym = '${p.date.year}-${p.date.month.toString().padLeft(2, '0')}';
    byYM[ym] = (byYM[ym] ?? 0) + p.amount;
  }

  final fmt = DateFormat.MMM('fr_FR');
  final out = <_MonthPoint>[];
  for (int i = 0; i < months; i++) {
    final d = DateTime(start.year, start.month + i, 1);
    final ym = '${d.year}-${d.month.toString().padLeft(2, '0')}';
    final label = fmt.format(d);
    out.add(_MonthPoint(label, byYM[ym] ?? 0));
  }
  return out;
}

/// Δ MoM (mois courant vs précédent). Ex: 0.12 = +12 %. Null si insuffisant.
double? _computeMoM(List<_MonthPoint> series) {
  if (series.length < 2) return null;
  final current = series.last.total;
  final prev = series[series.length - 2].total;
  if (prev == 0) {
    if (current == 0) return 0;
    return 1.0; // +100% arbitraire quand pas de base (évite NaN/infini)
  }
  return (current - prev) / prev;
}
