import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/theme.dart';
import '../../providers/zabian_provider.dart';
import '../../shared/widgets/glass_card.dart';
import '../../shared/widgets/star_field.dart';

class PairScreen extends ConsumerStatefulWidget {
  const PairScreen({super.key});

  @override
  ConsumerState<PairScreen> createState() => _PairScreenState();
}

class _PairScreenState extends ConsumerState<PairScreen>
    with SingleTickerProviderStateMixin {
  String? _wsUrl;
  String? _host;
  int? _port;
  bool _loading = true;
  String? _error;
  bool _copied = false;

  late AnimationController _glowCtrl;

  @override
  void initState() {
    super.initState();
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);
    _fetch();
  }

  @override
  void dispose() {
    _glowCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetch() async {
    final cfg = ref.read(zabianProvider).config;
    final host = cfg['backend_host'] as String? ?? '192.168.1.100';
    final port = cfg['backend_port'] as int? ?? 8000;

    setState(() { _loading = true; _error = null; });

    try {
      final resp = await http
          .get(Uri.parse('http://$host:$port/api/pair/info'))
          .timeout(const Duration(seconds: 6));

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        setState(() {
          _wsUrl  = data['ws_url'] as String?;
          _host   = data['host'] as String?;
          _port   = data['port'] as int?;
          _loading = false;
        });
      } else {
        throw Exception('HTTP ${resp.statusCode}');
      }
    } catch (e) {
      // Fallback: build URL from stored config
      setState(() {
        _wsUrl = 'ws://$host:$port/ws/mobile';
        _host  = host;
        _port  = port;
        _loading = false;
        _error = 'Backend unreachable — showing manual URL';
      });
    }
  }

  Future<void> _applyAndConnect() async {
    if (_host == null) return;
    await ref.read(zabianProvider.notifier).updateConfig({
      'backend_host': _host!,
      'backend_port': _port ?? 8000,
    });
    if (mounted) Navigator.of(context).pop(true);
  }

  void _copyUrl() {
    if (_wsUrl == null) return;
    Clipboard.setData(ClipboardData(text: _wsUrl!));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ZabianTheme.spaceBlack,
      body: Stack(
        children: [
          const StarField(starCount: 90),
          SafeArea(
            child: Column(
              children: [
                _buildHeader(),
                Expanded(child: _buildBody()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: ZabianTheme.glassBorder),
                color: ZabianTheme.glassSurface,
              ),
              child: const Icon(Icons.arrow_back_ios_new,
                  color: Colors.white54, size: 16),
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PAIR LAPTOP', style: ZabianTheme.titleStyle.copyWith(fontSize: 18)),
              Text('Scan QR or copy URL to connect',
                  style: ZabianTheme.captionStyle),
            ],
          ),
          const Spacer(),
          GestureDetector(
            onTap: _fetch,
            child: const Icon(Icons.refresh, color: Colors.white38, size: 22),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 48,
              height: 48,
              child: CircularProgressIndicator(
                color: ZabianTheme.nebulaPurple,
                strokeWidth: 2,
              ),
            ),
            const SizedBox(height: 16),
            Text('Reaching backend...', style: ZabianTheme.captionStyle),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: GlassCard(
                borderColor: Colors.orange.withOpacity(0.4),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_outlined,
                        color: Colors.orange, size: 18),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(_error!,
                          style: ZabianTheme.captionStyle
                              .copyWith(color: Colors.orange)),
                    ),
                  ],
                ),
              ),
            ),

          // ── QR Code ──────────────────────────────────────────────────
          AnimatedBuilder(
            animation: _glowCtrl,
            builder: (_, child) => Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF0A0A1E),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: ZabianTheme.nebulaPurple.withOpacity(0.5),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: ZabianTheme.nebulaPurple.withOpacity(
                        0.25 + _glowCtrl.value * 0.2),
                    blurRadius: 28 + _glowCtrl.value * 12,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: child,
            ),
            child: Column(
              children: [
                // Cyan corner marks
                Stack(
                  alignment: Alignment.center,
                  children: [
                    _CyanCornerMarks(),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: QrImageView(
                        data: _wsUrl ?? '',
                        version: QrVersions.auto,
                        size: 200,
                        backgroundColor: Colors.white,
                        eyeStyle: const QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: Color(0xFF0A0A1E),
                        ),
                        dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: Color(0xFF0A0A1E),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'SCAN WITH YOUR DEVICE',
                  style: ZabianTheme.captionStyle.copyWith(
                    letterSpacing: 2,
                    color: ZabianTheme.cosmicCyan.withOpacity(0.7),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // ── Connection info ───────────────────────────────────────────
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CONNECTION DETAILS',
                    style: ZabianTheme.captionStyle.copyWith(
                      letterSpacing: 1.5,
                      color: ZabianTheme.cosmicCyan.withOpacity(0.6),
                    )),
                const SizedBox(height: 12),
                _InfoRow(label: 'Host', value: _host ?? '—'),
                const SizedBox(height: 6),
                _InfoRow(label: 'Port', value: '${_port ?? 8000}'),
                const SizedBox(height: 6),
                _InfoRow(
                  label: 'WS URL',
                  value: _wsUrl ?? '—',
                  mono: true,
                  small: true,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ── Action buttons ────────────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  label: _copied ? 'COPIED!' : 'COPY URL',
                  icon: _copied ? Icons.check : Icons.copy,
                  color: ZabianTheme.cosmicCyan,
                  onTap: _copyUrl,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _ActionButton(
                  label: 'CONNECT NOW',
                  icon: Icons.wifi,
                  color: ZabianTheme.nebulaPurple,
                  primary: true,
                  onTap: _applyAndConnect,
                ),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // ── Instructions ──────────────────────────────────────────────
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('HOW TO PAIR',
                    style: ZabianTheme.captionStyle.copyWith(
                      letterSpacing: 1.5,
                      color: ZabianTheme.cosmicCyan.withOpacity(0.6),
                    )),
                const SizedBox(height: 10),
                ...[
                  '1. Run the ZABIAN backend on your laptop (scripts/start.ps1)',
                  '2. Connect your TC53 to the same Wi-Fi network',
                  '3. Scan this QR code OR tap CONNECT NOW',
                  '4. The orb will turn green when connected',
                ].map((s) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(s,
                      style: ZabianTheme.bodyStyle.copyWith(
                          fontSize: 13, color: Colors.white60)),
                )),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Helper widgets ───────────────────────────────────────────────────────────

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool mono;
  final bool small;

  const _InfoRow({
    required this.label,
    required this.value,
    this.mono = false,
    this.small = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 58,
          child: Text(label,
              style: ZabianTheme.captionStyle.copyWith(color: Colors.white38)),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontFamily: mono ? 'JetBrainsMono' : 'SpaceGrotesk',
              fontSize: small ? 11 : 13,
              color: Colors.white.withOpacity(0.85),
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool primary;
  final VoidCallback onTap;

  const _ActionButton({
    required this.label,
    required this.icon,
    required this.color,
    this.primary = false,
    required this.onTap,
  });

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) { setState(() => _pressed = false); widget.onTap(); },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        height: 52,
        transform: Matrix4.identity()..scale(_pressed ? 0.95 : 1.0),
        transformAlignment: Alignment.center,
        decoration: BoxDecoration(
          color: widget.primary
              ? widget.color.withOpacity(_pressed ? 1.0 : 0.85)
              : widget.color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: widget.color.withOpacity(_pressed ? 1.0 : 0.5),
            width: 1.5,
          ),
          boxShadow: widget.primary
              ? [
                  BoxShadow(
                    color: widget.color.withOpacity(0.35),
                    blurRadius: 16,
                  )
                ]
              : [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(widget.icon, color: Colors.white, size: 16),
            const SizedBox(width: 8),
            Text(widget.label,
                style: const TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  letterSpacing: 1,
                )),
          ],
        ),
      ),
    );
  }
}

class _CyanCornerMarks extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    const size = 232.0;
    const mark = 16.0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          _CornerMark(top: 0, left: 0, flipH: false, flipV: false, mark: mark),
          _CornerMark(top: 0, right: 0, flipH: true, flipV: false, mark: mark),
          _CornerMark(bottom: 0, left: 0, flipH: false, flipV: true, mark: mark),
          _CornerMark(bottom: 0, right: 0, flipH: true, flipV: true, mark: mark),
        ],
      ),
    );
  }
}

class _CornerMark extends StatelessWidget {
  final double? top, left, right, bottom;
  final bool flipH, flipV;
  final double mark;

  const _CornerMark({
    this.top, this.left, this.right, this.bottom,
    required this.flipH, required this.flipV, required this.mark,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top, left: left, right: right, bottom: bottom,
      child: Transform.scale(
        scaleX: flipH ? -1 : 1,
        scaleY: flipV ? -1 : 1,
        child: SizedBox(
          width: mark, height: mark,
          child: CustomPaint(
            painter: _LPainter(
              color: ZabianTheme.cosmicCyan.withOpacity(0.85),
            ),
          ),
        ),
      ),
    );
  }
}

class _LPainter extends CustomPainter {
  final Color color;
  const _LPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.square
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, size.height * 0.55), const Offset(0, 0), p);
    canvas.drawLine(const Offset(0, 0), Offset(size.width * 0.55, 0), p);
  }

  @override
  bool shouldRepaint(_LPainter o) => false;
}
