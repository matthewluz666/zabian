class ZabianConstants {
  ZabianConstants._();

  // ─── Backend ─────────────────────────────────────────────────────────
  // Set to your Railway URL after deploying, e.g. zabian.up.railway.app
  // Or keep as local IP for laptop mode: 192.168.1.100
  static const String defaultBackendHost = '192.168.1.100';
  static const int defaultBackendPort = 8000;

  /// Build WS URL from a saved host string.
  /// Supports:
  ///   - Railway:  zabian.up.railway.app     → wss://zabian.up.railway.app/ws/zabian
  ///   - Local IP: 192.168.1.100             → ws://192.168.1.100:8000/ws/zabian
  ///   - Full URL: ws://192.168.1.100:8000   → used as-is
  static String buildWsUrl(String host, int port) {
    if (host.startsWith('ws://') || host.startsWith('wss://')) return host;
    if (host.contains('.railway.app') || host.contains('.render.com') ||
        host.contains('.fly.dev') || host.contains('.onrender.com') ||
        (!host.contains(':') && !_isLocalIp(host))) {
      return 'wss://$host/ws/zabian';
    }
    return 'ws://$host:$port/ws/zabian';
  }

  static String buildApiUrl(String host, int port) {
    if (host.startsWith('http://') || host.startsWith('https://')) return host;
    if (host.contains('.railway.app') || host.contains('.render.com') ||
        host.contains('.fly.dev') || host.contains('.onrender.com') ||
        (!host.contains(':') && !_isLocalIp(host))) {
      return 'https://$host/api';
    }
    return 'http://$host:$port/api';
  }

  static bool _isLocalIp(String host) {
    return host.startsWith('192.168.') || host.startsWith('10.') ||
        host.startsWith('172.') || host == 'localhost' || host == '127.0.0.1';
  }

  static String get wsUrl => buildWsUrl(defaultBackendHost, defaultBackendPort);
  static String get apiUrl => buildApiUrl(defaultBackendHost, defaultBackendPort);

  // ─── Wake Word ───────────────────────────────────────────────────────
  static const String wakeWord = 'zabian';
  static const double silenceThresholdDb = -40.0;
  static const Duration silenceTimeout = Duration(milliseconds: 1500);
  static const Duration maxListenDuration = Duration(seconds: 30);

  // ─── Orb ─────────────────────────────────────────────────────────────
  static const int constellationStarCount = 19;
  static const double orbBaseRadius = 80.0;
  static const double particleCount = 60;
  static const Duration orbPulseDuration = Duration(seconds: 3);
  static const Duration orbRotationPeriod = Duration(seconds: 12);

  // ─── Chat ────────────────────────────────────────────────────────────
  static const int maxContextMessages = 20;
  static const int maxMemoryEntries = 500;

  // ─── Storage keys ────────────────────────────────────────────────────
  static const String keyBackendHost = 'backend_host';
  static const String keyBackendPort = 'backend_port';
  static const String keyWakeWordEnabled = 'wake_word_enabled';
  static const String keyTtsEngine = 'tts_engine';
  static const String keyPersonality = 'personality_config';
  static const String keyAiProvider = 'ai_provider';
  static const String keyAiModel = 'ai_model';
  static const String keyMessages = 'messages_cache';

  // ─── Zebra ───────────────────────────────────────────────────────────
  static const String zebraChannel = 'com.zabian/zebra';
  static const String zebraScanChannel = 'com.zabian/zebra_scan';
  static const String systemChannel = 'com.zabian/system';
  static const String dataWedgeProfileName = 'ZABIAN';

  // ─── Animation durations ─────────────────────────────────────────────
  static const Duration fastAnim = Duration(milliseconds: 200);
  static const Duration medAnim = Duration(milliseconds: 350);
  static const Duration slowAnim = Duration(milliseconds: 600);
}
