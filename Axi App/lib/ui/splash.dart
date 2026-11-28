import 'package:flutter/material.dart';

import '../core/brand.dart';
import '../widgets/mascot.dart';

/// Pantalla de bienvenida: continúa el splash nativo (mismo morado) con la mascota.
/// Dura menos de 3 s y respeta "reducir movimiento" (AGENTS.md §4.7).
class AxiSplash extends StatefulWidget {
  const AxiSplash({super.key, this.subtitle = 'Aprender a tu ritmo'});
  final String subtitle;
  @override
  State<AxiSplash> createState() => _AxiSplashState();
}

class _AxiSplashState extends State<AxiSplash> with TickerProviderStateMixin {
  late final AnimationController intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final AnimationController float = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      intro.value = 1;
    } else if (!intro.isAnimating && intro.value == 0) {
      intro.forward();
      float.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    intro.dispose();
    float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pop = CurvedAnimation(parent: intro, curve: Curves.elasticOut);
    final fade = CurvedAnimation(
      parent: intro,
      curve: const Interval(0.35, 1, curve: Curves.easeOut),
    );
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AxiColors.primary, AxiColors.dark],
          ),
        ),
        child: Stack(
          children: [
            const Positioned(top: -60, right: -40, child: _Bubble(180, 0.08)),
            const Positioned(bottom: -80, left: -60, child: _Bubble(240, 0.06)),
            const Positioned(top: 140, left: 30, child: _Bubble(34, 0.12)),
            const Positioned(bottom: 190, right: 44, child: _Bubble(22, 0.14)),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: float,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(0, -8 * Curves.easeInOut.transform(float.value)),
                      child: child,
                    ),
                    child: ScaleTransition(
                      scale: pop,
                      child: Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 30,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: const Mascot(size: 110),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  FadeTransition(
                    opacity: fade,
                    child: Column(
                      children: [
                        const Text(
                          appName,
                          style: TextStyle(
                            fontFamily: 'Baloo2',
      fontFamilyFallback: ['Atkinson'],
                            fontSize: 52,
                            height: 1,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.subtitle,
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 48,
              child: SafeArea(
                child: FadeTransition(
                  opacity: fade,
                  child: Center(
                    child: SizedBox(
                      width: 120,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: LinearProgressIndicator(
                          minHeight: 5,
                          color: AxiColors.yellow,
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                        ),
                      ),
                    ),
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

class _Bubble extends StatelessWidget {
  const _Bubble(this.size, this.opacity);
  final double size, opacity;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Colors.white.withValues(alpha: opacity),
    ),
  );
}
