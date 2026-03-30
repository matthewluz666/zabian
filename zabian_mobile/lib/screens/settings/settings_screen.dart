import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../providers/zabian_provider.dart';
import '../../shared/widgets/glass_card.dart';
import 'pair_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late TextEditingController _hostCtrl;
  late TextEditingController _portCtrl;
  late TextEditingController _modelCtrl;

  @override
  void initState() {
    super.initState();
    final cfg = ref.read(zabianProvider).config;
    _hostCtrl = TextEditingController(
        text: cfg['backend_host'] as String? ?? '192.168.1.100');
    _portCtrl = TextEditingController(
        text: (cfg['backend_port'] as int? ?? 8000).toString());
    _modelCtrl = TextEditingController(
        text: cfg['ai_model'] as String? ?? 'llama3.1:8b');
  }

  @override
  void dispose() {
    _hostCtrl.dispose();
    _portCtrl.dispose();
    _modelCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final port = int.tryParse(_portCtrl.text) ?? 8000;
    ref.read(zabianProvider.notifier).updateConfig({
      'backend_host': _hostCtrl.text.trim(),
      'backend_port': port,
      'ai_model': _modelCtrl.text.trim(),
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Settings saved. Reconnecting...'),
        backgroundColor: ZabianTheme.nebulaPurple,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(zabianProvider);
    final cfg = state.config;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          Text('SETTINGS', style: ZabianTheme.titleStyle),
          const SizedBox(height: 20),

          // Pair
          _SectionLabel('Laptop Pairing'),
          GestureDetector(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const PairScreen()),
            ),
            child: GlassCard(
              padding: const EdgeInsets.all(16),
              borderColor: ZabianTheme.cosmicCyan.withOpacity(0.35),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ZabianTheme.cosmicCyan.withOpacity(0.12),
                      border: Border.all(
                        color: ZabianTheme.cosmicCyan.withOpacity(0.45),
                      ),
                    ),
                    child: const Icon(Icons.qr_code,
                        color: ZabianTheme.cosmicCyan, size: 20),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Pair with Laptop',
                            style: ZabianTheme.bodyStyle),
                        Text(
                          'Scan QR code to auto-connect',
                          style: ZabianTheme.captionStyle,
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right,
                      color: Colors.white24, size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Backend
          _SectionLabel('Backend Connection'),
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Field(
                  label: 'Host / Railway URL',
                  controller: _hostCtrl,
                  hint: 'zabian.up.railway.app  or  192.168.1.100',
                  keyboard: TextInputType.url,
                ),
                const SizedBox(height: 4),
                Text(
                  'Railway: paste your .railway.app domain (no https://)\n'
                  'Local: enter your laptop IP on the same WiFi',
                  style: TextStyle(fontSize: 11, color: Colors.white38),
                ),
                const SizedBox(height: 12),
                _Field(
                  label: 'Port (ignored for Railway)',
                  controller: _portCtrl,
                  hint: '8000',
                  keyboard: TextInputType.number,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // AI Model
          _SectionLabel('AI Model'),
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Field(
                  label: 'Ollama Model',
                  controller: _modelCtrl,
                  hint: 'llama3.1:8b',
                ),
                const SizedBox(height: 12),
                _ProviderSelector(
                  current: cfg['ai_provider'] as String? ?? 'ollama',
                  onChange: (v) => ref
                      .read(zabianProvider.notifier)
                      .updateConfig({'ai_provider': v}),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Voice
          _SectionLabel('Voice'),
          GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _Toggle(
                  label: 'Wake Word Detection',
                  subtitle: 'Say "Zabian" to activate',
                  value: cfg['wake_word_enabled'] as bool? ?? false,
                  onChange: (v) => ref
                      .read(zabianProvider.notifier)
                      .updateConfig({'wake_word_enabled': v}),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Save button
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: ZabianTheme.nebulaPurple,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                elevation: 0,
              ),
              child: const Text(
                'SAVE & RECONNECT',
                style: TextStyle(
                    fontWeight: FontWeight.w700, letterSpacing: 1.5),
              ),
            ),
          ),

          const SizedBox(height: 16),
          _VersionInfo(state: state),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        label.toUpperCase(),
        style: ZabianTheme.captionStyle.copyWith(
          color: ZabianTheme.cosmicCyan.withOpacity(0.8),
          letterSpacing: 1.5,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String hint;
  final TextInputType keyboard;

  const _Field({
    required this.label,
    required this.controller,
    this.hint = '',
    this.keyboard = TextInputType.text,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: ZabianTheme.captionStyle),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          keyboardType: keyboard,
          style: ZabianTheme.bodyStyle,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: ZabianTheme.captionStyle,
            filled: true,
            fillColor: Colors.white.withOpacity(0.05),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                  color: ZabianTheme.glassBorder),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                  color: ZabianTheme.glassBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                  color: ZabianTheme.nebulaPurple),
            ),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          ),
        ),
      ],
    );
  }
}

class _Toggle extends StatelessWidget {
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChange;

  const _Toggle({
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: ZabianTheme.bodyStyle),
              Text(subtitle, style: ZabianTheme.captionStyle),
            ],
          ),
        ),
        Switch.adaptive(
          value: value,
          onChanged: onChange,
          activeColor: ZabianTheme.nebulaPurple,
        ),
      ],
    );
  }
}

class _ProviderSelector extends StatelessWidget {
  final String current;
  final ValueChanged<String> onChange;

  const _ProviderSelector({required this.current, required this.onChange});

  static const _providers = ['ollama', 'openai', 'anthropic', 'grok'];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('AI Provider', style: ZabianTheme.captionStyle),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: _providers.map((p) {
            final active = current == p;
            return GestureDetector(
              onTap: () => onChange(p),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: active
                      ? ZabianTheme.nebulaPurple.withOpacity(0.3)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: active
                        ? ZabianTheme.nebulaPurple
                        : Colors.white24,
                  ),
                ),
                child: Text(
                  p.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: active
                        ? ZabianTheme.nebulaPurple
                        : Colors.white38,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _VersionInfo extends StatelessWidget {
  final dynamic state;
  const _VersionInfo({required this.state});

  @override
  Widget build(BuildContext context) {
    final ver = state.backend.version as String?;
    return Center(
      child: Text(
        ver != null && ver.isNotEmpty
            ? 'Backend v$ver  •  ZABIAN Mobile 1.0'
            : 'ZABIAN Mobile 1.0',
        style: ZabianTheme.captionStyle,
      ),
    );
  }
}
