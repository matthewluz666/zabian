import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../providers/zabian_provider.dart';
import '../../shared/widgets/glass_card.dart';

class MemoryScreen extends ConsumerWidget {
  const MemoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(zabianProvider);
    final messages = state.messages
        .where((m) => m.role == MessageRole.assistant && !m.isStreaming)
        .toList()
        .reversed
        .toList();

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('MEMORY', style: ZabianTheme.titleStyle),
                Text(
                  '${messages.length} stored responses',
                  style: ZabianTheme.captionStyle,
                ),
              ],
            ),
          ),
          if (messages.isEmpty)
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.memory_outlined,
                        color: Colors.white12, size: 64),
                    const SizedBox(height: 16),
                    Text(
                      'Memory is empty.',
                      style: ZabianTheme.bodyStyle
                          .copyWith(color: Colors.white24),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Have a conversation to build context.',
                      style: ZabianTheme.captionStyle,
                    ),
                  ],
                ),
              ),
            )
          else
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 8),
                itemCount: messages.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _MemoryCard(msg: messages[i]),
              ),
            ),
        ],
      ),
    );
  }
}

class _MemoryCard extends StatelessWidget {
  final ZabianMessage msg;
  const _MemoryCard({required this.msg});

  @override
  Widget build(BuildContext context) {
    final time = msg.timestamp;
    final label =
        '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome,
                  color: ZabianTheme.cosmicCyan, size: 14),
              const SizedBox(width: 6),
              Text(
                msg.agentUsed ?? 'ZABIAN',
                style: ZabianTheme.captionStyle.copyWith(
                  color: ZabianTheme.cosmicCyan,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(label, style: ZabianTheme.captionStyle),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            msg.content,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: ZabianTheme.bodyStyle
                .copyWith(color: Colors.white.withOpacity(0.85)),
          ),
        ],
      ),
    );
  }
}
