import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../providers/zabian_provider.dart';
import '../../shared/widgets/glass_card.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    ref.read(zabianProvider.notifier).sendMessage(text);
    _ctrl.clear();
    Future.delayed(const Duration(milliseconds: 100), _scrollBottom);
  }

  void _scrollBottom() {
    if (_scroll.hasClients) {
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(zabianProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollBottom());

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: [
                Text('CHAT', style: ZabianTheme.titleStyle),
                const Spacer(),
                GestureDetector(
                  onTap: ref.read(zabianProvider.notifier).clearMessages,
                  child: const Icon(
                    Icons.clear_all,
                    color: Colors.white38,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: state.messages.isEmpty
                ? _EmptyChat()
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    itemCount: state.messages.length,
                    itemBuilder: (_, i) =>
                        _MessageBubble(msg: state.messages[i]),
                  ),
          ),
          _InputBar(
            controller: _ctrl,
            onSend: _send,
            isListening: state.isListening,
            onVoice: () =>
                ref.read(zabianProvider.notifier).toggleListening(),
          ),
        ],
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.chat_bubble_outline,
              color: Colors.white12, size: 64),
          const SizedBox(height: 16),
          Text(
            'Start a conversation',
            style: ZabianTheme.bodyStyle.copyWith(color: Colors.white24),
          ),
          const SizedBox(height: 8),
          Text(
            'Type below or tap mic to speak.',
            style: ZabianTheme.captionStyle,
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ZabianMessage msg;
  const _MessageBubble({required this.msg});

  bool get _isUser => msg.role == MessageRole.user;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: _isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.82),
        child: GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          borderColor: _isUser
              ? ZabianTheme.nebulaPurple.withOpacity(0.5)
              : ZabianTheme.cosmicCyan.withOpacity(0.3),
          backgroundColor: _isUser
              ? ZabianTheme.nebulaPurple.withOpacity(0.15)
              : ZabianTheme.glassSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!_isUser && msg.agentUsed != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '[${msg.agentUsed}]',
                    style: ZabianTheme.captionStyle.copyWith(
                      color: ZabianTheme.cosmicCyan.withOpacity(0.8),
                    ),
                  ),
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: Text(
                      msg.content,
                      style: ZabianTheme.bodyStyle.copyWith(
                        color: _isUser
                            ? Colors.white
                            : Colors.white.withOpacity(0.92),
                      ),
                    ),
                  ),
                  if (msg.isStreaming)
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.5,
                          color: ZabianTheme.cosmicCyan,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onSend;
  final VoidCallback onVoice;
  final bool isListening;

  const _InputBar({
    required this.controller,
    required this.onSend,
    required this.onVoice,
    required this.isListening,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          12, 4, 12, MediaQuery.of(context).viewInsets.bottom + 80),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            IconButton(
              icon: Icon(
                isListening ? Icons.stop_circle : Icons.mic,
                color: isListening
                    ? ZabianTheme.cosmicCyan
                    : Colors.white54,
              ),
              onPressed: onVoice,
            ),
            Expanded(
              child: TextField(
                controller: controller,
                style: ZabianTheme.bodyStyle,
                maxLines: null,
                decoration: InputDecoration(
                  hintText: 'Ask Zabian anything...',
                  hintStyle: ZabianTheme.captionStyle,
                  border: InputBorder.none,
                  isDense: true,
                ),
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => onSend(),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.send, color: ZabianTheme.nebulaPurple),
              onPressed: onSend,
            ),
          ],
        ),
      ),
    );
  }
}
