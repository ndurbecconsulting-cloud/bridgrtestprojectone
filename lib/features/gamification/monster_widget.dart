import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'xp_provider.dart';

/// Paliers d'évolution du monstre (utilisés partout)
const List<_Stage> _stages = [
  _Stage('Œuf', '🥚', 0),
  _Stage('Bébé', '🐣', 20),
  _Stage('Jeune', '👾', 60),
  _Stage('Adulte', '🐉', 120),
  _Stage('Élite', '🛡️', 200),
];

int _stageIndexForXp(int xp) {
  var idx = 0;
  for (var i = 0; i < _stages.length; i++) {
    if (xp >= _stages[i].minXp) idx = i;
  }
  return idx;
}

class MonsterWidget extends ConsumerStatefulWidget {
  const MonsterWidget({super.key});

  @override
  ConsumerState<MonsterWidget> createState() => _MonsterWidgetState();
}

class _MonsterWidgetState extends ConsumerState<MonsterWidget>
    with TickerProviderStateMixin {
  late int _lastStageIdx;

  late AnimationController _pulseCtrl;
  late Animation<double> _pulse;

  late AnimationController _confettiCtrl;
  final List<_Particle> _particles = [];

  @override
  void initState() {
    super.initState();

    // Stage actuel au démarrage
    final xpNow = ref.read(xpProvider);
    _lastStageIdx = _stageIndexForXp(xpNow);

    // Animation de "pulse" (zoom doux) pour la célébration
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _pulse = CurvedAnimation(
      parent: _pulseCtrl,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeInOut,
    ).drive(Tween<double>(begin: 1.0, end: 1.10));

    // Animation confetti (pilotage du CustomPainter)
    _confettiCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          _particles.clear();
          _confettiCtrl.reset();
          setState(() {});
        }
      });
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _confettiCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final xp = ref.watch(xpProvider);

    // ✅ Écoute des changements d’XP (PLACÉ ICI, dans build)
    ref.listen<int>(xpProvider, (prev, next) async {
      final newIdx = _stageIndexForXp(next);
      if (newIdx > _lastStageIdx) {
        // Célébration : vibration + snackbar + pulse + confetti
        try {
          await HapticFeedback.mediumImpact();
        } catch (_) {}
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Niveau atteint : ${_stages[newIdx].name} 🎉')),
        );
        await _pulseCtrl.forward(from: 0);
        if (!mounted) return;
        await _pulseCtrl.reverse();

        _spawnConfetti();
        _confettiCtrl.forward(from: 0);

        _lastStageIdx = newIdx;
      } else if (newIdx < _lastStageIdx) {
        // ex: reset
        _lastStageIdx = newIdx;
      }
    });

    // Stage courant et suivant
    final idx = _stageIndexForXp(xp);
    final current = _stages[idx];
    final next = (idx < _stages.length - 1) ? _stages[idx + 1] : null;

    // Progression vers le prochain palier
    double progress = 1.0;
    String progressText = 'Niveau max atteint';
    if (next != null) {
      final span = (next.minXp - current.minXp).toDouble();
      final done = (xp - current.minXp).toDouble().clamp(0, span);
      progress = span == 0 ? 1 : (done / span);
      progressText =
          '${(progress * 100).toStringAsFixed(0)}% vers ${next.name}';
    }

    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            // Avatar + confetti superposés
            Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                ScaleTransition(
                  scale: _pulse,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 350),
                    switchInCurve: Curves.easeOutBack,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: ScaleTransition(scale: anim, child: child),
                    ),
                    child: _monsterAvatar(
                      context,
                      assetFor(current.name),
                      current.emoji,
                      key: ValueKey<String>(current.name),
                    ),
                  ),
                ),
                // Couche confetti dessinée au-dessus de l’avatar
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _confettiCtrl,
                      builder: (context, _) => CustomPaint(
                        painter: _ConfettiPainter(
                          particles: _particles,
                          t: _confettiCtrl.value,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(width: 16),

            // Infos d'XP
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Monstre — ${current.name}',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  // Barre de progression animée
                  TweenAnimationBuilder<double>(
                    key: ValueKey<String>('progress-${current.name}'),
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.easeOut,
                    tween: Tween<double>(begin: 0, end: progress),
                    builder: (context, value, _) =>
                        LinearProgressIndicator(value: value),
                  ),
                  const SizedBox(height: 8),
                  Text('$progressText · $xp XP'),
                ],
              ),
            ),
            const SizedBox(width: 12),

            // Bouton reset (optionnel)
            IconButton(
              tooltip: 'Réinitialiser l’XP',
              onPressed: () => ref.read(xpProvider.notifier).reset(),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- Confetti ----------------

  void _spawnConfetti() {
    _particles.clear();
    final rand = math.Random();

    // Palette simple
    final palette = <Color>[
      Colors.redAccent,
      Colors.blueAccent,
      Colors.green,
      Colors.amber,
      Colors.purpleAccent,
      Colors.teal,
      Colors.pinkAccent,
      Colors.deepOrangeAccent,
    ];

    // Génère 18–24 particules
    final count = 18 + rand.nextInt(7);
    for (var i = 0; i < count; i++) {
      final angle = rand.nextDouble() * 2 * math.pi;
      final speed = 120 + rand.nextDouble() * 140; // px/s
      final vx = math.cos(angle) * speed;
      final vy = -math.sin(angle) * speed; // vers le haut si sin positif
      final size = 2.0 + rand.nextDouble() * 3.0;
      final color = palette[rand.nextInt(palette.length)];
      final spin = (rand.nextDouble() - 0.5) * 8; // rotation légère

      _particles.add(_Particle(
        vx: vx,
        vy: vy,
        size: size,
        color: color,
        spin: spin,
        x0: 0,
        y0: 0,
      ));
    }
    setState(() {});
  }

  /// Widget avatar avec fallback emoji si l'asset n'est pas disponible.
  Widget _monsterAvatar(
    BuildContext context,
    String asset,
    String fallbackEmoji, {
    Key? key,
  }) {
    return ClipRRect(
      key: key,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 72,
        height: 72,
        color: Theme.of(context).colorScheme.primaryContainer,
        child: Image.asset(
          asset,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Center(
            child: Text(fallbackEmoji, style: const TextStyle(fontSize: 40)),
          ),
        ),
      ),
    );
  }

  /// Choisit l'asset en fonction du nom de palier.
  String assetFor(String name) {
    switch (name) {
      case 'Œuf':
        return 'assets/monster/egg.png';
      case 'Bébé':
        return 'assets/monster/baby.png';
      case 'Jeune':
        return 'assets/monster/young.png';
      case 'Adulte':
        return 'assets/monster/adult.png';
      case 'Élite':
        return 'assets/monster/elite.png';
      default:
        return 'assets/monster/egg.png';
    }
  }
}

class _Stage {
  final String name;
  final String emoji; // fallback si l'image n'est pas disponible
  final int minXp;
  const _Stage(this.name, this.emoji, this.minXp);
}

/// ----------------- Confetti core -----------------

class _Particle {
  _Particle({
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.spin,
    required this.x0,
    required this.y0,
  });

  final double vx; // vitesse initiale x (px/s)
  final double vy; // vitesse initiale y (px/s)
  final double size; // taille (px)
  final Color color;
  final double spin; // rotation (rad/s)
  final double x0; // origine x (centre)
  final double y0; // origine y (centre)
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.particles, required this.t});

  final List<_Particle> particles;
  final double t; // 0..1 (progression de l'anim)

  @override
  void paint(Canvas canvas, Size size) {
    if (particles.isEmpty || t <= 0) return;

    final paint = Paint()..isAntiAlias = true;

    // t → secondes (durée 0.9s)
    final time = t * 0.9;

    // Gravité (px/s²)
    const g = 800.0;

    // Centre du painter (au centre de l’avatar)
    final cx = size.width / 2;
    final cy = size.height / 2;

    for (final p in particles) {
      // s = v0*t + 1/2*g*t²
      final x = cx + p.x0 + p.vx * time;
      final y = cy + p.y0 + p.vy * time + 0.5 * g * time * time;

      // petite rotation
      final rot = p.spin * time;

      paint.color = p.color.withOpacity(1.0 - t * 0.35);

      // petits rectangles tournants
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(rot);
      final w = p.size * 1.6;
      final h = p.size;
      final rect = Rect.fromCenter(center: Offset.zero, width: w, height: h);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(1.2)),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) {
    return oldDelegate.t != t || oldDelegate.particles != particles;
  }
}
