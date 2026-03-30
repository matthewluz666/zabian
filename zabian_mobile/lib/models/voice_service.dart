import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';

typedef TranscriptCallback = void Function(String text);
typedef SpeechEndCallback = void Function(String finalText);
typedef LevelCallback = void Function(double level);

class VoiceService {
  final _stt = stt.SpeechToText();
  final _tts = FlutterTts();
  bool _sttReady = false;
  bool _isListening = false;

  TranscriptCallback? onTranscript;
  SpeechEndCallback? onSpeechEnd;
  LevelCallback? onLevelChange;

  Future<void> initialize() async {
    // STT
    final perm = await Permission.microphone.request();
    if (perm.isGranted) {
      _sttReady = await _stt.initialize(
        onStatus: _onSttStatus,
        onError: (_) {},
      );
    }

    // TTS config
    await _tts.setLanguage('en-GB');
    await _tts.setSpeechRate(0.52);
    await _tts.setPitch(0.95);
    await _tts.setVolume(1.0);

    // Prefer slightly deeper, British-ish voice on Android
    final voices = await _tts.getVoices as List?;
    if (voices != null) {
      for (final v in voices) {
        final name = (v['name'] as String?)?.toLowerCase() ?? '';
        if (name.contains('en-gb') || name.contains('en_gb')) {
          await _tts.setVoice({'name': v['name'], 'locale': 'en-GB'});
          break;
        }
      }
    }
  }

  void _onSttStatus(String s) {
    if ((s == 'done' || s == 'notListening') && _isListening) {
      _isListening = false;
      onLevelChange?.call(0);
    }
  }

  Future<bool> startListening() async {
    if (!_sttReady) return false;
    _isListening = await _stt.listen(
      onResult: (r) {
        onTranscript?.call(r.recognizedWords);
        if (r.finalResult) {
          onSpeechEnd?.call(r.recognizedWords);
          _isListening = false;
          onLevelChange?.call(0);
        }
      },
      listenFor: const Duration(seconds: 30),
      pauseFor: const Duration(seconds: 3),
      onSoundLevelChange: (level) {
        final normalized = ((level + 160) / 160).clamp(0.0, 1.0);
        onLevelChange?.call(normalized);
      },
      cancelOnError: false,
      partialResults: true,
      localeId: 'en_US',
    );
    return _isListening;
  }

  Future<void> stopListening() async {
    if (_isListening) {
      await _stt.stop();
      _isListening = false;
      onLevelChange?.call(0);
    }
  }

  Future<void> speak(String text) async {
    await _tts.stop();
    await _tts.speak(text);
  }

  Future<void> stopSpeaking() async {
    await _tts.stop();
  }

  Future<void> playBase64Audio(String b64) async {
    // Decode base64 PCM/MP3 → write to temp file → play via TTS native
    // Fallback: use just the text if audio decode fails
    try {
      final bytes = base64Decode(b64);
      await _playBytes(bytes);
    } catch (_) {}
  }

  Future<void> _playBytes(Uint8List bytes) async {
    // On Android we use a MethodChannel to hand off raw audio bytes to
    // MediaPlayer in Kotlin (handled via platform channel in MainActivity)
    try {
      const ch = MethodChannel('com.zabian/audio');
      await ch.invokeMethod('playBytes', {'data': bytes});
    } catch (_) {}
  }

  bool get isListening => _isListening;

  void dispose() {
    _stt.stop();
    _tts.stop();
  }
}
