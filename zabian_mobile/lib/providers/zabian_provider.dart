import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/models.dart';
import '../services/ws_service.dart';
import '../services/voice_service.dart';
import '../services/zebra_service.dart';
import '../core/constants.dart';
import 'dart:developer' as dev;

// ─── State class ──────────────────────────────────────────────────────────────

class ZabianState {
  final List<ZabianMessage> messages;
  final OrbState orb;
  final BackendStatus backend;
  final bool isListening;
  final bool isSpeaking;
  final String currentTranscript;
  final String? currentAgentAction;
  final Map<String, dynamic> config;
  final GuardianRequest? guardianRequest;

  const ZabianState({
    this.messages = const [],
    this.orb = const OrbState(),
    this.backend = const BackendStatus(),
    this.isListening = false,
    this.isSpeaking = false,
    this.currentTranscript = '',
    this.currentAgentAction,
    this.config = const {},
    this.guardianRequest,
  });

  ZabianState copyWith({
    List<ZabianMessage>? messages,
    OrbState? orb,
    BackendStatus? backend,
    bool? isListening,
    bool? isSpeaking,
    String? currentTranscript,
    String? currentAgentAction,
    Map<String, dynamic>? config,
    GuardianRequest? guardianRequest,
    bool clearGuardian = false,
  }) =>
      ZabianState(
        messages: messages ?? this.messages,
        orb: orb ?? this.orb,
        backend: backend ?? this.backend,
        isListening: isListening ?? this.isListening,
        isSpeaking: isSpeaking ?? this.isSpeaking,
        currentTranscript: currentTranscript ?? this.currentTranscript,
        currentAgentAction: currentAgentAction ?? this.currentAgentAction,
        config: config ?? this.config,
        guardianRequest: clearGuardian ? null : guardianRequest ?? this.guardianRequest,
      );
}

// ─── Provider ────────────────────────────────────────────────────────────────

final zabianProvider =
    StateNotifierProvider<ZabianNotifier, ZabianState>((ref) {
  return ZabianNotifier(ref);
});

class ZabianNotifier extends StateNotifier<ZabianState> {
  final Ref ref;
  final _uuid = const Uuid();
  StreamSubscription? _wsSub;
  StreamSubscription? _wakeSub;
  final _ws = WSService();
  final _voice = VoiceService();
  final _zebra = ZebraService();
  Timer? _healthTimer;
  static const _wakeWordChannel = EventChannel('com.zabian/wakeword');
  static const _systemChannel = MethodChannel('com.zabian/system');

  ZabianNotifier(this.ref) : super(const ZabianState());

  // ─── Init ─────────────────────────────────────────────────────────────

  Future<void> initialize(BuildContext context) async {
    await _loadConfig();
    await _connectBackend();
    await _initVoice(context);
    await _initZebra();
    await _initWakeWord();
    _startHealthPoll();
  }

  Future<void> _loadConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final cfg = <String, dynamic>{
      'backend_host': prefs.getString(ZabianConstants.keyBackendHost) ??
          ZabianConstants.defaultBackendHost,
      'backend_port': prefs.getInt(ZabianConstants.keyBackendPort) ??
          ZabianConstants.defaultBackendPort,
      'wake_word_enabled':
          prefs.getBool(ZabianConstants.keyWakeWordEnabled) ?? false,
      'ai_provider':
          prefs.getString(ZabianConstants.keyAiProvider) ?? 'ollama',
      'ai_model':
          prefs.getString(ZabianConstants.keyAiModel) ?? 'llama3.1:8b',
    };
    state = state.copyWith(config: cfg);
  }

  Future<void> _connectBackend() async {
    final host = state.config['backend_host'] as String;
    final port = state.config['backend_port'] as int;

    try {
      final status = await _ws.fetchHealth(host, port);
      state = state.copyWith(backend: status);
    } catch (_) {}

    _wsSub = _ws
        .connect('ws://$host:$port/ws/zabian')
        .listen(_handleWSMessage, onError: (_) {
      state = state.copyWith(
          backend: const BackendStatus(connected: false));
    });
  }

  void _handleWSMessage(Map<String, dynamic> msg) {
    final type = msg['type'] as String?;
    final data = msg['data'] as Map<String, dynamic>? ?? {};

    switch (type) {
      case 'orb_state':
        final mode = _parseOrbMode(data['mode'] as String?);
        state = state.copyWith(orb: state.orb.copyWith(mode: mode));
        break;

      case 'permission_request':
        try {
          final req = GuardianRequest.fromJson(data);
          state = state.copyWith(guardianRequest: req);
        } catch (_) {}
        break;

      case 'transcription':
        final text = data['text'] as String? ?? '';
        state = state.copyWith(currentTranscript: text);
        break;

      case 'response_start':
        final agent = data['agent'] as String?;
        _addMessage(ZabianMessage(
          id: _uuid.v4(),
          role: MessageRole.assistant,
          content: '',
          timestamp: DateTime.now(),
          agentUsed: agent,
          isStreaming: true,
        ));
        state = state.copyWith(
          orb: state.orb.copyWith(mode: OrbMode.speaking),
          isSpeaking: true,
        );
        break;

      case 'response_chunk':
        final chunk = data['chunk'] as String? ?? '';
        _appendToLastMessage(chunk);
        break;

      case 'response_end':
        _finalizeLastMessage();
        state = state.copyWith(
          orb: state.orb.copyWith(mode: OrbMode.idle),
          isSpeaking: false,
          currentTranscript: '',
          currentAgentAction: null,
        );
        break;

      case 'agent_action':
        state = state.copyWith(
          currentAgentAction:
              '[${data['agent']}] ${data['action']}',
        );
        break;

      case 'audio_chunk':
        _voice.playBase64Audio(data['audio'] as String? ?? '');
        break;

      case 'error':
        state = state.copyWith(
          orb: state.orb.copyWith(mode: OrbMode.error),
        );
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) {
            state = state.copyWith(
                orb: state.orb.copyWith(mode: OrbMode.idle));
          }
        });
        break;
    }
  }

  // ─── Voice ────────────────────────────────────────────────────────────

  Future<void> _initVoice(BuildContext context) async {
    await _voice.initialize();
    _voice.onTranscript = (text) {
      state = state.copyWith(currentTranscript: text);
    };
    _voice.onSpeechEnd = (text) {
      if (text.isNotEmpty) sendMessage(text);
    };
    _voice.onLevelChange = (level) {
      state = state.copyWith(
        orb: state.orb.copyWith(audioLevel: level),
      );
    };
  }

  Future<void> toggleListening() async {
    if (state.isListening) {
      await _voice.stopListening();
      state = state.copyWith(
        isListening: false,
        orb: state.orb.copyWith(mode: OrbMode.idle, audioLevel: 0),
      );
    } else {
      final ok = await _voice.startListening();
      if (ok) {
        state = state.copyWith(
          isListening: true,
          orb: state.orb.copyWith(mode: OrbMode.listening),
        );
      }
    }
  }

  // ─── Wake Word ────────────────────────────────────────────────────────

  Future<void> _initWakeWord() async {
    final enabled = state.config['wake_word_enabled'] as bool? ?? false;
    if (!enabled) return;
    try {
      await _systemChannel.invokeMethod('startWakeWord');
      _wakeSub = _wakeWordChannel
          .receiveBroadcastStream()
          .listen((event) {
        if (event == 'wake' && !state.isListening) {
          toggleListening();
        }
      }, onError: (_) {});
    } catch (_) {}
  }

  // ─── Zebra ────────────────────────────────────────────────────────────

  Future<void> _initZebra() async {
    final isZebra = await _zebra.isZebraDevice();
    if (!isZebra) return;
    await _zebra.configure();
    _zebra.onBarcodeScan = (barcode, type) {
      final prompt = 'I just scanned a barcode: "$barcode" (type: $type). '
          'What is this, and what should I do with it?';
      sendMessage(prompt);
    };
    await _zebra.startScanning();
  }

  // ─── Chat ─────────────────────────────────────────────────────────────

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    _addMessage(ZabianMessage(
      id: _uuid.v4(),
      role: MessageRole.user,
      content: text,
      timestamp: DateTime.now(),
    ));

    state = state.copyWith(
      orb: state.orb.copyWith(mode: OrbMode.thinking),
    );

    final history = state.messages
        .where((m) => !m.isStreaming)
        .take(ZabianConstants.maxContextMessages)
        .map((m) => {'role': m.role.name, 'content': m.content})
        .toList();

    _ws.send({
      'type': 'chat',
      'data': {
        'message': text,
        'config': {
          'provider': state.config['ai_provider'],
          'model': state.config['ai_model'],
          'use_agents': true,
        },
      },
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
  }

  // ─── Message helpers ──────────────────────────────────────────────────

  void _addMessage(ZabianMessage msg) {
    state = state.copyWith(messages: [...state.messages, msg]);
  }

  void _appendToLastMessage(String chunk) {
    if (state.messages.isEmpty) return;
    final msgs = List<ZabianMessage>.from(state.messages);
    final last = msgs.last;
    msgs[msgs.length - 1] = last.copyWith(content: last.content + chunk);
    state = state.copyWith(messages: msgs);
  }

  void _finalizeLastMessage() {
    if (state.messages.isEmpty) return;
    final msgs = List<ZabianMessage>.from(state.messages);
    msgs[msgs.length - 1] =
        msgs.last.copyWith(isStreaming: false);
    state = state.copyWith(messages: msgs);
  }

  void clearMessages() => state = state.copyWith(messages: []);

  // ─── Guardian ─────────────────────────────────────────────────────────

  void resolvePermission(String id, bool approved) {
    _ws.send({
      'type': 'permission_response',
      'data': {'id': id, 'approved': approved},
    });
    state = state.copyWith(clearGuardian: true);
  }

  // ─── Config ───────────────────────────────────────────────────────────

  Future<void> updateConfig(Map<String, dynamic> updates) async {
    final prefs = await SharedPreferences.getInstance();
    final newConfig = {...state.config, ...updates};
    state = state.copyWith(config: newConfig);
    updates.forEach((k, v) {
      if (v is String) prefs.setString(k, v);
      if (v is bool) prefs.setBool(k, v);
      if (v is int) prefs.setInt(k, v);
    });
  }

  // ─── Health Poll ──────────────────────────────────────────────────────

  void _startHealthPoll() {
    _healthTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      try {
        final host = state.config['backend_host'] as String;
        final port = state.config['backend_port'] as int;
        final status = await _ws.fetchHealth(host, port);
        state = state.copyWith(backend: status);
      } catch (_) {}
    });
  }

  // ─── Utils ────────────────────────────────────────────────────────────

  OrbMode _parseOrbMode(String? raw) => switch (raw) {
        'listening' => OrbMode.listening,
        'thinking' => OrbMode.thinking,
        'speaking' => OrbMode.speaking,
        'error' => OrbMode.error,
        _ => OrbMode.idle,
      };

  @override
  void dispose() {
    _wsSub?.cancel();
    _wakeSub?.cancel();
    _healthTimer?.cancel();
    _voice.dispose();
    super.dispose();
  }
}
