import 'dart:math';
import 'package:flutter/material.dart';

class _Star {
  double x, y, r, opacity, speed;
  _Star(Random rng)
      : x = rng.nextDouble(),
        y = rng.nextDouble(),
        r = rng.nextDouble() * 1.8 + 0.4,
        opacity = rng.nextDouble() * 0.7 + 0.3,
        speed = rng.nextDouble() * 0.00008 + 0.00003;
}

class StarFieldPainter extends CustomPainter {
  final List<_Star> stars;
  final double tick;

  StarFieldPainter({required this.stars, required this.tick});

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in stars) {
      final twinkle = 0.6 + 0.4 * sin(tick * 3 + s.x * 100);
      final paint = Paint()
        ..color = Colors.white.withOpacity(s.opacity * twinkle);
      canvas.drawCircle(
        Offset(s.x * size.width, s.y * size.height),
        s.r,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(StarFieldPainter old) => old.tick != tick;
}

class StarField extends StatefulWidget {
  final int starCount;
  const StarField({super.key, this.starCount = 120});

  @override
  State<StarField> createState() => _StarFieldState();
}

class _StarFieldState extends State<StarField>
    with SingleTickerProviderStateMixin {
  late List<_Star> _stars;
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    final rng = Random();
    _stars = List.generate(widget.starCount, (_) => _Star(rng));
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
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
      builder: (_, __) => CustomPaint(
        painter: StarFieldPainter(stars: _stars, tick: _ctrl.value * 2 * pi),
        child: const SizedBox.expand(),
      ),
    );
  }
}
