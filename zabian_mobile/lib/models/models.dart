import 'package:equatable/equatable.dart';

enum OrbMode { idle, listening, thinking, speaking, error }

enum MessageRole { user, assistant, system }

class ZabianMessage extends Equatable {
  final String id;
  final MessageRole role;
  final String content;
  final DateTime timestamp;
  final String? agentUsed;
  final bool isStreaming;

  const ZabianMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.timestamp,
    this.agentUsed,
    this.isStreaming = false,
  });

  ZabianMessage copyWith({
    String? content,
    bool? isStreaming,
    String? agentUsed,
  }) =>
      ZabianMessage(
        id: id,
        role: role,
        content: content ?? this.content,
        timestamp: timestamp,
        agentUsed: agentUsed ?? this.agentUsed,
        isStreaming: isStreaming ?? this.isStreaming,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'role': role.name,
        'content': content,
        'timestamp': timestamp.millisecondsSinceEpoch,
        'agentUsed': agentUsed,
      };

  factory ZabianMessage.fromJson(Map<String, dynamic> json) => ZabianMessage(
        id: json['id'] as String,
        role: MessageRole.values.firstWhere(
          (r) => r.name == json['role'],
          orElse: () => MessageRole.user,
        ),
        content: json['content'] as String,
        timestamp: DateTime.fromMillisecondsSinceEpoch(json['timestamp'] as int),
        agentUsed: json['agentUsed'] as String?,
      );

  @override
  List<Object?> get props => [id, role, content, timestamp, isStreaming];
}

class OrbState {
  final OrbMode mode;
  final double audioLevel;
  final String? activeAgent;

  const OrbState({
    this.mode = OrbMode.idle,
    this.audioLevel = 0.0,
    this.activeAgent,
  });

  OrbState copyWith({OrbMode? mode, double? audioLevel, String? activeAgent}) =>
      OrbState(
        mode: mode ?? this.mode,
        audioLevel: audioLevel ?? this.audioLevel,
        activeAgent: activeAgent ?? this.activeAgent,
      );
}

class BackendStatus {
  final bool connected;
  final bool ollamaReady;
  final bool agentsReady;
  final String version;

  const BackendStatus({
    this.connected = false,
    this.ollamaReady = false,
    this.agentsReady = false,
    this.version = '',
  });

  factory BackendStatus.fromJson(Map<String, dynamic> json) => BackendStatus(
        connected: json['status'] == 'ok',
        ollamaReady: json['ollama'] as bool? ?? false,
        agentsReady: json['agents'] as bool? ?? false,
        version: json['version'] as String? ?? '',
      );
}

// ─── Guardian Permission Request ─────────────────────────────────────────────

class GuardianRequest {
  final String id;
  final String description;
  final String intent;

  const GuardianRequest({
    required this.id,
    required this.description,
    required this.intent,
  });

  factory GuardianRequest.fromJson(Map<String, dynamic> json) =>
      GuardianRequest(
        id: json['id'] as String,
        description: json['description'] as String,
        intent: json['intent'] as String? ?? '',
      );
}
