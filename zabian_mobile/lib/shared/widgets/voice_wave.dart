import 'dart:math';
import 'package:flutter/material.dart';
import '../../core/theme.dart';

class VoiceWavePainter extends CustomPainter {
  final double level;       // 0..1
  final double animValue;   // continuous 0..1
  final Color color;
  final int barCount;

  const VoiceWavePainter({
    required this.level,
    required this.animValue,
    this.color = ZabianTheme.cosmicCyan,
    this.barCount = 32,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (level < 0.005) return;

    final paint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width / barCount * 0.55;

    final barW = size.width / barCount;
    final cx = size.height / 2;

    for (int i = 0; i < barCount; i++) {
      final phase = animValue * 2 * pi + i / barCount * pi * 2;
      final wave = sin(phase) * 0.4 + sin(phase * 2.3) * 0.35 + 0.25;
      final h = wave * size.height * 0.9 * level;
      final x = barW * i + barW / 2;
      final opacity = 0.5 + 0.5 * (i / barCount);
      paint.color = color.withOpacity(opacity);
      canvas.drawLine(
        Offset(x, cx - h / 2),
        Offset(x, cx + h / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(VoiceWavePainter old) =>
      old.level != level || old.animValue != animValue;
}

class VoiceWaveVisualizer extends StatefulWidget {
  final double level;
  final Color? color;
  final double height;

  const VoiceWaveVisualizer({
    super.key,
    required this.level,
    this.color,
    this.height = 48,
  });

  @override
  State<VoiceWaveVisualizer> createState() => _VoiceWaveVisualizerState();
}

class _VoiceWaveVisualizerState extends State<VoiceWaveVisualizer>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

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
      builder: (_, __) => SizedBox(
        height: widget.height,
        child: CustomPaint(
          painter: VoiceWavePainter(
            level: widget.level,
            animValue: _ctrl.value,
            color: widget.color ?? ZabianTheme.cosmicCyan,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}
