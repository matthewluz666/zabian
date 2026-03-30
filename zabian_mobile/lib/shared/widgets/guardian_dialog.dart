import 'dart:async';
import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../models/models.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  ZABIAN  GUARDIAN  PERMISSION  DIALOG
//  "You shall not pass... without my say-so."
// ─────────────────────────────────────────────────────────────────────────────

class GuardianPermissionDialog extends StatefulWidget {
  final GuardianRequest request;
  final VoidCallback onApprove;
  final VoidCallback onDeny;

  const GuardianPermissionDialog({
    super.key,
    required this.request,
    required this.onApprove,
    required this.onDeny,
  });

  @override
  State<GuardianPermissionDialog> createState() =>
      _GuardianPermissionDialogState();
}

class _GuardianPermissionDialogState extends State<GuardianPermissionDialog>
    with TickerProviderStateMixin {
  // ── Animations ─────────────────────────────────────────────────────────────
  late AnimationController _entryCtrl;
  late AnimationController _pulseCtrl;   // radar rings
  late AnimationController _scanCtrl;    // scan line sweep
  late AnimationController _shieldCtrl;  // shield icon glow pulse
  late AnimationController _yesCtrl;     // YES button glow intensifies near timeout

  late Animation<double> _entryScale;
  late Animation<double> _entryFade;

  // ── Countdown ──────────────────────────────────────────────────────────────
  double _countdown = 15.0;
  late Timer _timer;

  @override
  void initState() {
    super.initState();

    // Entry
    _entryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    )..forward();
    _entryScale = CurvedAnimation(parent: _entryCtrl, curve: Curves.elasticOut);
    _entryFade  = CurvedAnimation(parent: _entryCtrl, curve: Curves.easeIn);

    // Radar pulse rings (2 s loop)
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();

    // Scan line (1.8 s loop)
    _scanCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    // Shield glow (1.3 s ping-pong)
    _shieldCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    )..repeat(reverse: true);

    // YES button glow — speed up as time runs out
    _yesCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    // Countdown
    _timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      if (!mounted) { t.cancel(); return; }
      setState(() {
        _countdown -= 0.1;
        if (_countdown <= 0) { t.cancel(); widget.onDeny(); }
        // Speed up YES glow as deadline approaches
        if (_countdown < 5) {
          _yesCtrl.duration = const Duration(milliseconds: 350);
        } else if (_countdown < 10) {
          _yesCtrl.duration = const Duration(milliseconds: 600);
        }
      });
    });
  }

  @override
  void dispose() {
    _entryCtrl.dispose();
    _pulseCtrl.dispose();
    _scanCtrl.dispose();
    _shieldCtrl.dispose();
    _yesCtrl.dispose();
    _timer.cancel();
    super.dispose();
  }

  // ── Color helpers ──────────────────────────────────────────────────────────

  Color get _timerColor {
    if (_countdown > 9) return ZabianTheme.nebulaPurple;
    if (_countdown > 4) return Colors.orange;
    return ZabianTheme.errorRed;
  }

  double get _urgency => (1 - _countdown / 15.0).clamp(0.0, 1.0);

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _entryFade,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: Container(
          color: Colors.black.withOpacity(0.78),
          child: Center(
            child: ScaleTransition(
              scale: _entryScale,
              child: SizedBox(
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // ── Radar pulse rings (behind dialog) ──────────────
                      _RadarRings(controller: _pulseCtrl, urgency: _urgency),

                      // ── Dialog card ────────────────────────────────────
                      _buildCard(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCard() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF08081A),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: Color.lerp(
            ZabianTheme.nebulaPurple.withOpacity(0.55),
            ZabianTheme.errorRed.withOpacity(0.75),
            _urgency * 0.6,
          )!,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Color.lerp(
              ZabianTheme.nebulaPurple,
              ZabianTheme.errorRed,
              _urgency * 0.5,
            )!.withOpacity(0.35 + _urgency * 0.2),
            blurRadius: 48,
            spreadRadius: 4,
          ),
          BoxShadow(
            color: ZabianTheme.cosmicCyan.withOpacity(0.06),
            blurRadius: 24,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            // Hex grid background
            Positioned.fill(child: _HexGrid()),

            // Scan line sweep
            AnimatedBuilder(
              animation: _scanCtrl,
              builder: (_, __) => _ScanLine(progress: _scanCtrl.value),
            ),

            // HUD corner brackets
            ..._corners(),

            // Content
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildShieldIcon(),
                  const SizedBox(height: 18),
                  _buildTitle(),
                  _buildDivider(),
                  const SizedBox(height: 12),
                  _buildPromptLabel(),
                  const SizedBox(height: 10),
                  _buildActionBox(),
                  const SizedBox(height: 16),
                  _buildCountdownBar(),
                  const SizedBox(height: 4),
                  _buildCountdownLabel(),
                  const SizedBox(height: 24),
                  _buildButtons(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Sub-widgets ────────────────────────────────────────────────────────────

  Widget _buildShieldIcon() {
    return AnimatedBuilder(
      animation: _shieldCtrl,
      builder: (_, __) {
        final glow = 0.4 + _shieldCtrl.value * 0.6;
        return Stack(
          alignment: Alignment.center,
          children: [
            // Outer glow ring
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: ZabianTheme.nebulaPurple.withOpacity(glow * 0.6),
                    blurRadius: 24,
                    spreadRadius: 4,
                  ),
                ],
              ),
            ),
            // Rotating dashed ring
            SizedBox(
              width: 76,
              height: 76,
              child: Transform.rotate(
                angle: _shieldCtrl.value * pi * 0.25,
                child: CustomPaint(
                  painter: _DashedCirclePainter(
                    color: ZabianTheme.nebulaPurple.withOpacity(0.5),
                    dashCount: 12,
                  ),
                ),
              ),
            ),
            // Core circle
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    ZabianTheme.nebulaPurple.withOpacity(0.5 + _shieldCtrl.value * 0.25),
                    ZabianTheme.nebulaPurple.withOpacity(0.12),
                  ],
                ),
                border: Border.all(
                  color: ZabianTheme.nebulaPurple.withOpacity(0.7),
                  width: 1.5,
                ),
              ),
              child: Icon(
                Icons.shield,
                color: Colors.white.withOpacity(0.85 + _shieldCtrl.value * 0.15),
                size: 28,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTitle() {
    return Column(
      children: [
        Text(
          'ZABIAN WANTS PERMISSION',
          style: TextStyle(
            fontFamily: 'SpaceGrotesk',
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: ZabianTheme.nebulaPurple,
            letterSpacing: 2.5,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        height: 1,
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [
            Colors.transparent,
            ZabianTheme.cosmicCyan.withOpacity(0.6),
            Colors.transparent,
          ]),
          boxShadow: [
            BoxShadow(
              color: ZabianTheme.cosmicCyan.withOpacity(0.4),
              blurRadius: 6,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPromptLabel() {
    return Text(
      'Requesting authorization to:',
      style: ZabianTheme.captionStyle.copyWith(
        color: Colors.white.withOpacity(0.45),
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _buildActionBox() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ZabianTheme.cosmicCyan.withOpacity(0.08),
            ZabianTheme.nebulaPurple.withOpacity(0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: ZabianTheme.cosmicCyan.withOpacity(0.35),
        ),
        boxShadow: [
          BoxShadow(
            color: ZabianTheme.cosmicCyan.withOpacity(0.12),
            blurRadius: 12,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.bolt,
            color: ZabianTheme.cosmicCyan.withOpacity(0.9),
            size: 16,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              widget.request.description,
              style: ZabianTheme.bodyStyle.copyWith(
                color: ZabianTheme.cosmicCyan,
                fontWeight: FontWeight.w600,
                fontSize: 15,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountdownBar() {
    return AnimatedBuilder(
      animation: _pulseCtrl,
      builder: (_, __) => Container(
        height: 4,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          color: Colors.white.withOpacity(0.06),
        ),
        child: FractionallySizedBox(
          widthFactor: (_countdown / 15.0).clamp(0.0, 1.0),
          alignment: Alignment.centerLeft,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              gradient: LinearGradient(colors: [
                _timerColor,
                _timerColor.withOpacity(0.6),
              ]),
              boxShadow: [
                BoxShadow(
                  color: _timerColor.withOpacity(0.5),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCountdownLabel() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          'AUTO-DENY IN ${_countdown.ceil()}s',
          style: ZabianTheme.captionStyle.copyWith(
            color: _timerColor.withOpacity(0.75),
            letterSpacing: 1,
            fontSize: 10,
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: _timerColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: _timerColor.withOpacity(0.4), width: 0.8),
          ),
          child: Text(
            widget.request.intent.toUpperCase().replaceAll('_', ' '),
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: 8,
              color: _timerColor.withOpacity(0.9),
              letterSpacing: 1,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildButtons() {
    return Row(
      children: [
        Expanded(child: _NoButton(onTap: widget.onDeny)),
        const SizedBox(width: 14),
        Expanded(
          child: AnimatedBuilder(
            animation: _yesCtrl,
            builder: (_, __) => _YesButton(
              onTap: widget.onApprove,
              glowIntensity: 0.6 + _yesCtrl.value * 0.4 + _urgency * 0.3,
            ),
          ),
        ),
      ],
    );
  }

  // ── HUD corner brackets ────────────────────────────────────────────────────

  List<Widget> _corners() {
    return [
      Positioned(top: 0, left: 0, child: _Corner(flip: false, flipY: false)),
      Positioned(top: 0, right: 0, child: _Corner(flip: true, flipY: false)),
      Positioned(bottom: 0, left: 0, child: _Corner(flip: false, flipY: true)),
      Positioned(bottom: 0, right: 0, child: _Corner(flip: true, flipY: true)),
    ];
  }
}

// ─── Radar pulse rings ────────────────────────────────────────────────────────

class _RadarRings extends StatelessWidget {
  final AnimationController controller;
  final double urgency;

  const _RadarRings({required this.controller, required this.urgency});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, __) => CustomPaint(
        painter: _RadarPainter(
          progress: controller.value,
          urgency: urgency,
        ),
        child: const SizedBox(width: 360, height: 360),
      ),
    );
  }
}

class _RadarPainter extends CustomPainter {
  final double progress;
  final double urgency;

  _RadarPainter({required this.progress, required this.urgency});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    const count = 3;

    for (int i = 0; i < count; i++) {
      final phase = ((progress + i / count) % 1.0);
      final radius = 80 + phase * 160;
      final opacity = (1 - phase) * 0.35;
      final color = Color.lerp(
        ZabianTheme.nebulaPurple,
        ZabianTheme.errorRed,
        urgency * 0.7,
      )!.withOpacity(opacity);

      canvas.drawCircle(
        Offset(cx, cy),
        radius,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) =>
      old.progress != progress || old.urgency != urgency;
}

// ─── Hex grid background ──────────────────────────────────────────────────────

class _HexGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _HexGridPainter(),
      child: const SizedBox.expand(),
    );
  }
}

class _HexGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = ZabianTheme.nebulaPurple.withOpacity(0.04)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;

    const hexSize = 22.0;
    const w = hexSize * 2;
    const h = hexSize * sqrt3;

    for (double row = -1; row < size.height / h + 1; row++) {
      for (double col = -1; col < size.width / w + 1; col++) {
        final offsetX = (row % 2 == 0) ? 0.0 : hexSize;
        final cx = col * w + offsetX;
        final cy = row * h;
        _drawHex(canvas, cx, cy, hexSize * 0.85, paint);
      }
    }
  }

  void _drawHex(Canvas canvas, double cx, double cy, double r, Paint paint) {
    final path = Path();
    for (int i = 0; i < 6; i++) {
      final angle = i * pi / 3 - pi / 6;
      final x = cx + r * cos(angle);
      final y = cy + r * sin(angle);
      if (i == 0) path.moveTo(x, y); else path.lineTo(x, y);
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_HexGridPainter old) => false;
}

const sqrt3 = 1.7320508;

// ─── Scan line ────────────────────────────────────────────────────────────────

class _ScanLine extends StatelessWidget {
  final double progress;
  const _ScanLine({required this.progress});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) {
        final y = constraints.maxHeight * progress;
        return Positioned(
          top: y.clamp(0.0, constraints.maxHeight - 2),
          left: 0,
          right: 0,
          child: Container(
            height: 2,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.transparent,
                  ZabianTheme.cosmicCyan.withOpacity(0.7),
                  ZabianTheme.cosmicCyan.withOpacity(0.9),
                  ZabianTheme.cosmicCyan.withOpacity(0.7),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.2, 0.5, 0.8, 1.0],
              ),
              boxShadow: [
                BoxShadow(
                  color: ZabianTheme.cosmicCyan.withOpacity(0.5),
                  blurRadius: 8,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// ─── HUD Corner bracket ───────────────────────────────────────────────────────

class _Corner extends StatelessWidget {
  final bool flip;
  final bool flipY;
  const _Corner({required this.flip, required this.flipY});

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scaleX: flip ? -1 : 1,
      scaleY: flipY ? -1 : 1,
      child: SizedBox(
        width: 20,
        height: 20,
        child: CustomPaint(painter: _CornerPainter()),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = ZabianTheme.cosmicCyan.withOpacity(0.7)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, size.height * 0.5), const Offset(0, 0), paint);
    canvas.drawLine(const Offset(0, 0), Offset(size.width * 0.5, 0), paint);
  }

  @override
  bool shouldRepaint(_CornerPainter old) => false;
}

// ─── Dashed circle ────────────────────────────────────────────────────────────

class _DashedCirclePainter extends CustomPainter {
  final Color color;
  final int dashCount;

  const _DashedCirclePainter({required this.color, required this.dashCount});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = min(cx, cy) - 2;
    final dashAngle = pi / dashCount;
    final gapAngle = dashAngle * 0.4;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < dashCount; i++) {
      final start = i * dashAngle * 2;
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx, cy), radius: r),
        start,
        dashAngle - gapAngle,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedCirclePainter old) => false;
}

// ─── NO button ───────────────────────────────────────────────────────────────

class _NoButton extends StatefulWidget {
  final VoidCallback onTap;
  const _NoButton({required this.onTap});

  @override
  State<_NoButton> createState() => _NoButtonState();
}

class _NoButtonState extends State<_NoButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) { setState(() => _pressed = false); widget.onTap(); },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        height: 60,
        transform: Matrix4.identity()..scale(_pressed ? 0.94 : 1.0),
        transformAlignment: Alignment.center,
        decoration: BoxDecoration(
          color: ZabianTheme.errorRed.withOpacity(_pressed ? 0.2 : 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: ZabianTheme.errorRed.withOpacity(_pressed ? 0.9 : 0.55),
            width: 1.5,
          ),
        ),
        child: Center(
          child: Text(
            'NO',
            style: TextStyle(
              fontFamily: 'SpaceGrotesk',
              color: ZabianTheme.errorRed.withOpacity(0.9),
              fontWeight: FontWeight.w800,
              fontSize: 16,
              letterSpacing: 3,
            ),
          ),
        ),
      ),
    );
  }
}

// ─── YES button ───────────────────────────────────────────────────────────────

class _YesButton extends StatefulWidget {
  final VoidCallback onTap;
  final double glowIntensity;
  const _YesButton({required this.onTap, required this.glowIntensity});

  @override
  State<_YesButton> createState() => _YesButtonState();
}

class _YesButtonState extends State<_YesButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) { setState(() => _pressed = false); widget.onTap(); },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        height: 60,
        transform: Matrix4.identity()..scale(_pressed ? 0.94 : 1.0),
        transformAlignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              ZabianTheme.nebulaPurple,
              ZabianTheme.nebulaDim,
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: ZabianTheme.nebulaLight.withOpacity(0.6),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: ZabianTheme.nebulaPurple
                  .withOpacity(0.55 * widget.glowIntensity),
              blurRadius: 20 * widget.glowIntensity,
              spreadRadius: 2 * widget.glowIntensity,
            ),
            BoxShadow(
              color: ZabianTheme.cosmicCyan
                  .withOpacity(0.15 * widget.glowIntensity),
              blurRadius: 30,
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Inner shimmer
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withOpacity(0.12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            const Text(
              'YES',
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 17,
                letterSpacing: 3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
