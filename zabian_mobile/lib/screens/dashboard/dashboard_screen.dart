import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../providers/zabian_provider.dart';
import '../../features/orb/constellation_painter.dart';
import '../../shared/widgets/glass_card.dart';
import '../../shared/widgets/holo_button.dart';
import '../../shared/widgets/star_field.dart';
import '../../shared/widgets/voice_wave.dart';
import '../../shared/widgets/guardian_dialog.dart';
import '../chat/chat_screen.dart';
import '../memory/memory_screen.dart';
import '../settings/settings_screen.dart';
import '../settings/pair_screen.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  int _navIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(zabianProvider.notifier).initialize(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(zabianProvider);
    final notifier = ref.read(zabianProvider.notifier);

    final screens = [
      _HomeTab(state: state),
      const ChatScreen(),
      const MemoryScreen(),
      const SettingsScreen(),
    ];

    return Scaffold(
      backgroundColor: ZabianTheme.spaceBlack,
      extendBody: true,
      body: Stack(
        children: [
          const StarField(starCount: 130),
          screens[_navIndex],

          // ── Guardian permission overlay ───────────────────────────────
          if (state.guardianRequest != null)
            Positioned.fill(
              child: GuardianPermissionDialog(
                request: state.guardianRequest!,
                onApprove: () => notifier.resolvePermission(
                  state.guardianRequest!.id,
                  true,
                ),
                onDeny: () => notifier.resolvePermission(
                  state.guardianRequest!.id,
                  false,
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: state.guardianRequest != null
          ? null
          : _buildNavBar(state),
    );
  }

  Widget _buildNavBar(ZabianState state) {
    const items = [
      (Icons.hub_outlined, Icons.hub, 'Home'),
      (Icons.chat_bubble_outline, Icons.chat_bubble, 'Chat'),
      (Icons.memory_outlined, Icons.memory, 'Memory'),
      (Icons.settings_outlined, Icons.settings, 'Settings'),
    ];

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      height: 64,
      decoration: BoxDecoration(
        color: ZabianTheme.glassSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: ZabianTheme.glassBorder),
        boxShadow: [
          BoxShadow(
            color: ZabianTheme.nebulaPurple.withOpacity(0.2),
            blurRadius: 24,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(items.length, (i) {
          final active = _navIndex == i;
          final item = items[i];
          return GestureDetector(
            onTap: () => setState(() => _navIndex = i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: active
                    ? ZabianTheme.nebulaPurple.withOpacity(0.25)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    active ? item.$2 : item.$1,
                    color: active
                        ? ZabianTheme.nebulaPurple
                        : Colors.white38,
                    size: 22,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.$3,
                    style: TextStyle(
                      fontSize: 10,
                      color: active ? ZabianTheme.nebulaPurple : Colors.white38,
                      fontWeight: active
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ─── Home Tab ────────────────────────────────────────────────────────────────

class _HomeTab extends ConsumerWidget {
  final ZabianState state;
  const _HomeTab({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SafeArea(
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ZABIAN',
                      style: ZabianTheme.titleStyle.copyWith(
                        fontSize: 22,
                        letterSpacing: 4,
                      ),
                    ),
                    Text(
                      'The constellation that watches over you.',
                      style: ZabianTheme.captionStyle,
                    ),
                  ],
                ),
                _BackendPill(state: state),
              ],
            ),
          ),

          // Orb center
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Guardian active badge
                  if (state.guardianRequest != null)
                    _GuardianActiveBadge(),

                  ConstellationOrb(
                    mode: state.orb.mode,
                    audioLevel: state.orb.audioLevel,
                    size: 240,
                    guardianPending: state.guardianRequest != null,
                  ),
                  const SizedBox(height: 16),
                  _OrbStatusText(state: state),
                  if (state.isListening)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 40, vertical: 8),
                      child: VoiceWaveVisualizer(
                        level: state.orb.audioLevel,
                      ),
                    ),
                  if (state.currentTranscript.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: GlassCard(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        child: Text(
                          '"${state.currentTranscript}"',
                          style: ZabianTheme.bodyStyle
                              .copyWith(color: ZabianTheme.cosmicCyan),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Action row
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 100),
            child: _ActionRow(state: state),
          ),
        ],
      ),
    );
  }
}

class _BackendPill extends StatelessWidget {
  final ZabianState state;
  const _BackendPill({required this.state});

  @override
  Widget build(BuildContext context) {
    final connected = state.backend.connected;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: (connected ? Colors.greenAccent : Colors.redAccent)
            .withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: (connected ? Colors.greenAccent : Colors.redAccent)
              .withOpacity(0.5),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: connected ? Colors.greenAccent : Colors.redAccent,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            connected ? 'ONLINE' : 'OFFLINE',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: connected ? Colors.greenAccent : Colors.redAccent,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _OrbStatusText extends StatelessWidget {
  final ZabianState state;
  const _OrbStatusText({required this.state});

  String get _label => switch (state.orb.mode) {
        OrbMode.listening => 'Listening...',
        OrbMode.thinking => state.currentAgentAction ?? 'Thinking...',
        OrbMode.speaking => 'Speaking...',
        OrbMode.error => 'Something went wrong.',
        _ => state.backend.connected ? 'Tap to speak' : 'Connect backend first',
      };

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Text(
        _label,
        style: ZabianTheme.bodyStyle.copyWith(
          color: state.orb.mode == OrbMode.error
              ? ZabianTheme.errorRed
              : Colors.white60,
        ),
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}

class _ActionRow extends ConsumerWidget {
  final ZabianState state;
  const _ActionRow({required this.state});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(zabianProvider.notifier);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        HoloButton(
          size: 48,
          color: ZabianTheme.cosmicCyan,
          child: const Icon(Icons.clear_all, color: Colors.white, size: 22),
          onPressed: notifier.clearMessages,
        ),
        const SizedBox(width: 24),
        HoloButton(
          size: 72,
          color: state.isListening
              ? ZabianTheme.cosmicCyan
              : ZabianTheme.nebulaPurple,
          isActive: state.isListening,
          child: Icon(
            state.isListening ? Icons.stop : Icons.mic,
            color: Colors.white,
            size: 30,
          ),
          onPressed: () => notifier.toggleListening(),
        ),
        const SizedBox(width: 24),
        HoloButton(
          size: 48,
          color: ZabianTheme.nebulaPurple,
          child: const Icon(Icons.qr_code_scanner, color: Colors.white, size: 22),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const PairScreen(),
            ),
          ),
        ),
      ],
    );
  }
}

// ─── Guardian Active Badge ────────────────────────────────────────────────────

class _GuardianActiveBadge extends StatefulWidget {
  @override
  State<_GuardianActiveBadge> createState() => _GuardianActiveBadgeState();
}

class _GuardianActiveBadgeState extends State<_GuardianActiveBadge>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..repeat(reverse: true);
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
      builder: (_, __) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFFAA00).withOpacity(0.10 + _ctrl.value * 0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFFFFAA00).withOpacity(0.5 + _ctrl.value * 0.3),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFFAA00)
                  .withOpacity(0.2 + _ctrl.value * 0.15),
              blurRadius: 12,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFFAA00)
                    .withOpacity(0.7 + _ctrl.value * 0.3),
              ),
            ),
            const SizedBox(width: 7),
            Text(
              'GUARDIAN ACTIVE — AWAITING YOUR DECISION',
              style: TextStyle(
                fontFamily: 'SpaceGrotesk',
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: const Color(0xFFFFAA00).withOpacity(0.85),
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
