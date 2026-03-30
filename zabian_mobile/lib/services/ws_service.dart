import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as status;
import '../models/models.dart';

class WSService {
  WebSocketChannel? _channel;
  StreamController<Map<String, dynamic>>? _controller;
  String? _lastUri;
  bool _intentionalClose = false;
  int _retryCount = 0;
  static const int _maxRetries = 10;
  Timer? _reconnectTimer;
  Timer? _pingTimer;

  Stream<Map<String, dynamic>> connect(String uri) {
    _lastUri = uri;
    _intentionalClose = false;
    _controller = StreamController<Map<String, dynamic>>.broadcast(
      onListen: () => _open(uri),
      onCancel: _onCancel,
    );
    return _controller!.stream;
  }

  void _open(String uri) {
    try {
      _channel = WebSocketChannel.connect(Uri.parse(uri));
      // Catch connection errors that surface through the ready Future
      _channel!.ready.catchError((_) => _onDisconnect());
      _channel!.stream.listen(
        (raw) {
          _retryCount = 0;
          try {
            final msg = jsonDecode(raw as String) as Map<String, dynamic>;
            _controller?.add(msg);
          } catch (_) {}
        },
        onDone: _onDisconnect,
        onError: (_) => _onDisconnect(),
        cancelOnError: false,
      );
      _startPing();
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _onDisconnect() {
    _pingTimer?.cancel();
    if (!_intentionalClose) {
      _scheduleReconnect();
    }
  }

  void _onCancel() {
    _intentionalClose = true;
    _close();
  }

  void _scheduleReconnect() {
    if (_retryCount >= _maxRetries || _lastUri == null) return;
    final delay = Duration(seconds: (2 << _retryCount.clamp(0, 5)));
    _retryCount++;
    _reconnectTimer = Timer(delay, () {
      if (!_intentionalClose && _lastUri != null) {
        _open(_lastUri!);
      }
    });
  }

  void _startPing() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      send({'type': 'ping'});
    });
  }

  void send(Map<String, dynamic> msg) {
    try {
      _channel?.sink.add(jsonEncode(msg));
    } catch (_) {}
  }

  Future<BackendStatus> fetchHealth(String host, int port) async {
    try {
      final socket = await Socket.connect(
        host,
        port,
        timeout: const Duration(seconds: 5),
      );
      socket.write('GET /health HTTP/1.0\r\nHost: $host\r\n\r\n');
      final bytes = await socket.fold<List<int>>([], (a, b) => [...a, ...b]);
      socket.destroy();
      final raw = utf8.decode(bytes);
      final sep = raw.indexOf('\r\n\r\n');
      if (sep < 0) return const BackendStatus(connected: false);
      final body = raw.substring(sep + 4);
      final data = jsonDecode(body) as Map<String, dynamic>;
      return BackendStatus(
        connected: true,
        agentsReady: data['agents'] as bool? ?? false,
        ollamaReady: data['ollama'] as bool? ?? false,
        version: data['version'] as String? ?? '',
      );
    } catch (_) {
      return const BackendStatus(connected: false);
    }
  }

  void _close() {
    _pingTimer?.cancel();
    _reconnectTimer?.cancel();
    _channel?.sink.close(status.goingAway);
    _channel = null;
  }

  void dispose() {
    _intentionalClose = true;
    _close();
    _controller?.close();
  }
}
