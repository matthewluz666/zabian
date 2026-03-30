import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../models/models.dart';

// ─── Constellation data ───────────────────────────────────────────────────────

const _stars = [
  Offset(-0.70, -0.55), Offset(-0.35, -0.55), Offset(0.00, -0.55),
  Offset(0.35, -0.55),  Offset(0.70, -0.55),
  Offset(0.45, -0.18),  Offset(0.10, 0.00),
  Offset(-0.25, 0.22),  Offset(-0.50, 0.45),
  Offset(-0.70, 0.58),  Offset(-0.35, 0.58), Offset(0.00, 0.58),
  Offset(0.35, 0.58),   Offset(0.70, 0.58),
  Offset(0.00, 0.28),   Offset(-0.45, -0.05),
  Offset(0.55, -0.32),  Offset(-0.15, 0.44), Offset(0.25, -0.38),
];

const _lines = [
  [0, 1], [1, 2], [2, 3], [3, 4],
  [4, 7], [7, 10],
  [9, 10], [10, 11], [11, 12], [12, 13],
  [5, 6], [6, 7], [7, 8],
];

// ─── Particle ─────────────────────────────────────────────────────────────────

class _Particle {
  double angle;
  double orbitR;
  double speed;
  double size;
  double alpha;
  final List<Offset> trail = [];
  static const int _trailLen = 10;

  _Particle(Random rng)
      : angle = rng.nextDouble() * 2 * pi,
        orbitR = 0.28 + rng.nextDouble() * 0.52,
        speed = (rng.nextDouble() * 0.012 + 0.004) *
            (rng.nextBool() ? 1 : -1),
        size = rng.nextDouble() * 2.2 + 0.8,
        alpha = rng.nextDouble() * 0.55 + 0.25;

  void step(double multiplier) {
    angle += speed * multiplier;
    final pos = Offset(cos(angle) * orbitR, sin(angle) * orbitR);
    trail.add(pos);
    if (trail.length > _trailLen) trail.removeAt(0);
  }

  Offset get pos => trail.isNotEmpty ? trail.last : Offset(cos(angle) * orbitR, sin(angle) * orbitR);
}

// ─── Painter ──────────────────────────────────────────────────────────────────

class ConstellationOrbPainter extends CustomPainter {
  final double animValue;
  final double breathValue;
  final double audioLevel;
  final OrbMode mode;
  final List<_Particle> particles;
  final bool guardianPending;

  const ConstellationOrbPainter({
    required this.animValue,
    required this.breathValue,
    required this.audioLevel,
    required this.mode,
    required this.particles,
    this.guardianPending = false,
  });

  // When guardian is pending, shift all colors toward amber/warning
  Color _tint(Color base) {
    if (!guardianPending) return base;
    return Color.lerp(base, const Color(0xFFFFAA00), 0.35)!;
  }

  Color get _primary => _tint(switch (mode) {
        OrbMode.listening => ZabianTheme.cosmicCyan,
        OrbMode.thinking  => ZabianTheme.nebulaLight,
        OrbMode.speaking  => ZabianTheme.nebulaPurple,
        OrbMode.error     => ZabianTheme.errorRed,
        _                 => ZabianTheme.nebulaPurple,
      });

  Color get _accent => _tint(switch (mode) {
        OrbMode.listening => ZabianTheme.nebulaPurple,
        OrbMode.thinking  => ZabianTheme.cosmicCyan,
        OrbMode.speaking  => ZabianTheme.cosmicCyan,
        OrbMode.error     => ZabianTheme.nebulaLight,
        _                 => ZabianTheme.cosmicCyan,
      });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = min(cx, cy) * 0.82;

    _drawNebula(canvas, cx, cy, r);
    _drawParticles(canvas, cx, cy, r);

    // Rotating constellation group
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(animValue * 2 * pi * 0.08);
    final cs = r * 0.88;
    for (final line in _lines) _drawLine(canvas, cs, line[0], line[1]);
    for (int i = 0; i < _stars.length; i++) _drawStar(canvas, cs, i);
    canvas.restore();

    _drawOrbitalRing(canvas, cx, cy, r * 0.72);

    if (mode == OrbMode.listening || mode == OrbMode.speaking || audioLevel > 0.05) {
      _drawWaveformCrown(canvas, cx, cy, r * 0.44);
    }

    if (mode == OrbMode.thinking) {
      _drawTendrils(canvas, cx, cy, r * 0.38);
    }

    final coreR = r * 0.30 * (1 + breathValue * 0.06 + audioLevel * 0.14);
    _drawCoreOrb(canvas, cx, cy, coreR);

    if (audioLevel > 0.05 || mode == OrbMode.listening) {
      _drawAudioRings(canvas, cx, cy, r);
    }

    // Guardian pending — slow amber warning ring
    if (guardianPending) {
      _drawGuardianRing(canvas, cx, cy, r);
    }

    _drawScanlines(canvas, size);
  }

  // ─── Nebula background glow ────────────────────────────────────────────────

  void _drawNebula(Canvas canvas, double cx, double cy, double r) {
    final breathScale = 1.0 + breathValue * 0.08 + audioLevel * 0.12;
    for (int i = 3; i >= 1; i--) {
      final opacity = [0.0, 0.04, 0.08, 0.14][i];
      final radius = r * [0.0, 1.6, 1.25, 0.95][i] * breathScale;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [_primary.withOpacity(opacity), Colors.transparent],
          stops: const [0.0, 1.0],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: radius));
      canvas.drawCircle(Offset(cx, cy), radius, paint);
    }
  }

  // ─── Particle trails ──────────────────────────────────────────────────────

  void _drawParticles(Canvas canvas, double cx, double cy, double scale) {
    for (final p in particles) {
      if (p.trail.length < 2) continue;
      for (int i = 1; i < p.trail.length; i++) {
        final t = i / p.trail.length;
        final prev = Offset(cx + p.trail[i - 1].dx * scale, cy + p.trail[i - 1].dy * scale);
        final curr = Offset(cx + p.trail[i].dx * scale, cy + p.trail[i].dy * scale);
        final lp = Paint()
          ..color = _accent.withOpacity(p.alpha * t * 0.65)
          ..strokeWidth = p.size * t * 0.9
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(prev, curr, lp);
      }
      final pos = Offset(cx + p.pos.dx * scale, cy + p.pos.dy * scale);
      final glowP = Paint()
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, p.size * 1.2)
        ..color = _accent.withOpacity(p.alpha * 0.55);
      canvas.drawCircle(pos, p.size * 1.5, glowP);
      canvas.drawCircle(pos, p.size, Paint()..color = _accent.withOpacity(p.alpha));
    }
  }

  // ─── Core orb ─────────────────────────────────────────────────────────────

  void _drawCoreOrb(Canvas canvas, double cx, double cy, double r) {
    for (int i = 3; i >= 1; i--) {
      canvas.drawCircle(
        Offset(cx, cy),
        r * (1 + i * 0.35),
        Paint()
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * i * 0.55)
          ..color = _primary.withOpacity(0.12),
      );
    }
    canvas.drawCircle(
      Offset(cx, cy),
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(_accent, _primary, 0.25)!,
            _primary,
            _primary.withOpacity(0.55),
          ],
          stops: const [0.0, 0.5, 1.0],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)),
    );
    // Specular
    canvas.drawCircle(
      Offset(cx, cy),
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.45),
          colors: [Colors.white.withOpacity(0.38), Colors.transparent],
        ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: r)),
    );
    // Inner energy ring
    final ringPaint = Paint()
      ..color = _accent.withOpacity(0.25 + breathValue * 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(Offset(cx, cy), r * 0.7, ringPaint);
  }

  // ─── Orbital ring ─────────────────────────────────────────────────────────

  void _drawOrbitalRing(Canvas canvas, double cx, double cy, double r) {
    final angle = animValue * 2 * pi * 0.3;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(angle);
    canvas.scale(1, 0.32);
    canvas.drawCircle(
      Offset.zero, r,
      Paint()
        ..color = _primary.withOpacity(0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: r),
      0, pi * 0.45, false,
      Paint()
        ..color = _accent.withOpacity(0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  // ─── Waveform crown ───────────────────────────────────────────────────────

  void _drawWaveformCrown(Canvas canvas, double cx, double cy, double baseR) {
    const segments = 64;
    final level = max(audioLevel, 0.1);
    final path = Path();
    for (int i = 0; i <= segments; i++) {
      final a = i / segments * 2 * pi;
      final wave =
          sin(a * 6 + animValue * 2 * pi * 3) * 0.35 +
          sin(a * 11 + animValue * 2 * pi * 5) * 0.15 +
          cos(a * 4 - animValue * 2 * pi * 2) * 0.25;
      final rr = baseR * (1 + wave * level * 0.55);
      final pt = Offset(cx + cos(a) * rr, cy + sin(a) * rr);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = _primary.withOpacity(0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = _primary.withOpacity(0.06)
        ..style = PaintingStyle.fill,
    );
  }

  // ─── Thinking tendrils ────────────────────────────────────────────────────

  void _drawTendrils(Canvas canvas, double cx, double cy, double r) {
    const count = 8;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5);

    for (int i = 0; i < count; i++) {
      final baseA = i / count * 2 * pi;
      final a = baseA + animValue * pi * 0.2;
      final len = r * (0.8 + 0.4 * sin(animValue * pi * 4 + i * 0.9));
      final cp = Offset(
        cx + cos(a + 0.4) * r * 0.5,
        cy + sin(a + 0.4) * r * 0.5,
      );
      final end = Offset(cx + cos(a) * len, cy + sin(a) * len);
      final path = Path()
        ..moveTo(cx, cy)
        ..quadraticBezierTo(cp.dx, cp.dy, end.dx, end.dy);
      final opacity = 0.15 + 0.25 * sin(animValue * pi * 6 + i);
      paint.color = _accent.withOpacity(opacity.clamp(0.05, 0.45));
      canvas.drawPath(path, paint);
    }
  }

  // ─── Audio pulse rings ────────────────────────────────────────────────────

  void _drawAudioRings(Canvas canvas, double cx, double cy, double r) {
    for (int i = 0; i < 3; i++) {
      final phase = (animValue * 1.5 + i / 3) % 1.0;
      final rr = r * 0.36 * (1 + phase * 1.5);
      final op = (1 - phase) * audioLevel * 0.55;
      canvas.drawCircle(
        Offset(cx, cy), rr,
        Paint()
          ..color = _primary.withOpacity(op)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
  }

  // ─── Constellation lines ──────────────────────────────────────────────────

  void _drawLine(Canvas canvas, double scale, int a, int b) {
    final p1 = Offset(_stars[a].dx * scale, _stars[a].dy * scale);
    final p2 = Offset(_stars[b].dx * scale, _stars[b].dy * scale);
    canvas.drawLine(
      p1, p2,
      Paint()
        ..color = _primary.withOpacity(mode == OrbMode.idle ? 0.28 : 0.5)
        ..strokeWidth = 0.8
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2),
    );
  }

  // ─── Stars ────────────────────────────────────────────────────────────────

  void _drawStar(Canvas canvas, double scale, int i) {
    final x = _stars[i].dx * scale;
    final y = _stars[i].dy * scale;
    final phase = i * 0.618033 * pi * 2;
    final twinkle = 0.65 + 0.35 * sin(animValue * 2 * pi * 1.4 + phase);
    final sr = 2.8 * twinkle;
    canvas.drawCircle(
      Offset(x, y),
      sr * 2,
      Paint()
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
        ..color = _accent.withOpacity(0.45 * twinkle),
    );
    // Sparkle cross at peak twinkle
    if (twinkle > 0.9) {
      final sp = Paint()
        ..color = Colors.white.withOpacity((twinkle - 0.9) * 5)
        ..strokeWidth = 0.7
        ..strokeCap = StrokeCap.round;
      final len = sr * 2.5;
      canvas.drawLine(Offset(x - len, y), Offset(x + len, y), sp);
      canvas.drawLine(Offset(x, y - len), Offset(x, y + len), sp);
    }
    canvas.drawCircle(Offset(x, y), sr, Paint()..color = _accent);
  }

  // ─── Guardian warning ring ────────────────────────────────────────────────

  void _drawGuardianRing(Canvas canvas, double cx, double cy, double r) {
    const amber = Color(0xFFFFAA00);
    // Slow pulsing ring at 1.1× radius
    final pulse = 0.5 + 0.5 * sin(animValue * 2 * pi * 1.2);
    canvas.drawCircle(
      Offset(cx, cy),
      r * 1.1,
      Paint()
        ..color = amber.withOpacity(0.15 + pulse * 0.20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    // Dashed rotating outer ring
    final dashPaint = Paint()
      ..color = amber.withOpacity(0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    const dashes = 12;
    for (int i = 0; i < dashes; i++) {
      final startAngle = i / dashes * 2 * pi + animValue * pi * 0.4;
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx, cy), radius: r * 1.15),
        startAngle,
        pi / dashes * 0.55,
        false,
        dashPaint,
      );
    }
  }

  // ─── Scanlines ────────────────────────────────────────────────────────────

  void _drawScanlines(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black.withOpacity(0.04)
      ..strokeWidth = 1;
    for (double y = 0; y < size.height; y += 4) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(ConstellationOrbPainter old) =>
      old.animValue != animValue ||
      old.breathValue != breathValue ||
      old.audioLevel != audioLevel ||
      old.mode != mode ||
      old.guardianPending != guardianPending;
}

// ─── Animated Orb Widget ──────────────────────────────────────────────────────

class ConstellationOrb extends StatefulWidget {
  final OrbMode mode;
  final double audioLevel;
  final double size;
  final bool guardianPending;

  const ConstellationOrb({
    super.key,
    required this.mode,
    this.audioLevel = 0.0,
    this.size = 220,
    this.guardianPending = false,
  });

  @override
  State<ConstellationOrb> createState() => _ConstellationOrbState();
}

class _ConstellationOrbState extends State<ConstellationOrb>
    with TickerProviderStateMixin {
  late AnimationController _rotCtrl;
  late AnimationController _breathCtrl;
  late List<_Particle> _particles;
  final _rng = Random(42);

  @override
  void initState() {
    super.initState();
    _particles = List.generate(18, (_) => _Particle(_rng));

    _rotCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )
      ..addListener(_tick)
      ..repeat();

    _breathCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  void _tick() {
    final pending = widget.guardianPending;
    final mul = switch (widget.mode) {
      OrbMode.thinking  => 2.8,
      OrbMode.speaking  => 2.0,
      OrbMode.listening => 1.6,
      _                 => pending ? 0.35 : 0.7,  // slow down when guardian waiting
    } * (1 + widget.audioLevel * 1.5);

    for (final p in _particles) {
      p.step(mul * 0.28);
    }
  }

  @override
  void dispose() {
    _rotCtrl.dispose();
    _breathCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_rotCtrl, _breathCtrl]),
      builder: (_, __) => CustomPaint(
        size: Size(widget.size, widget.size),
        painter: ConstellationOrbPainter(
          animValue: _rotCtrl.value,
          breathValue: _breathCtrl.value,
          audioLevel: widget.audioLevel,
          mode: widget.mode,
          particles: _particles,
          guardianPending: widget.guardianPending,
        ),
      ),
    );
  }
}
