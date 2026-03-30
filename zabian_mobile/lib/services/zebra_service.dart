import 'dart:async';
import 'package:flutter/services.dart';

typedef BarcodeCallback = void Function(String barcode, String type);

class ZebraService {
  static const _methodCh = MethodChannel('com.zabian/zebra');
  static const _eventCh = EventChannel('com.zabian/zebra_scans');

  StreamSubscription? _scanSub;
  BarcodeCallback? onBarcodeScan;

  Future<bool> isZebraDevice() async {
    try {
      final result = await _methodCh.invokeMethod<bool>('isZebraDevice');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> configure() async {
    try {
      await _methodCh.invokeMethod('configureDataWedge', {
        'profileName': 'ZABIAN',
        'packageName': 'com.zabian.app',
      });
    } catch (_) {}
  }

  Future<void> startScanning() async {
    _scanSub?.cancel();
    _scanSub = _eventCh.receiveBroadcastStream().listen((event) {
      if (event is Map) {
        final barcode = event['barcode'] as String? ?? '';
        final type = event['type'] as String? ?? 'UNKNOWN';
        if (barcode.isNotEmpty) {
          onBarcodeScan?.call(barcode, type);
        }
      }
    }, onError: (_) {});
  }

  Future<void> stopScanning() async {
    await _scanSub?.cancel();
    _scanSub = null;
  }

  Future<void> triggerScan(bool press) async {
    try {
      await _methodCh.invokeMethod('triggerScan', {'press': press});
    } catch (_) {}
  }

  void dispose() {
    _scanSub?.cancel();
  }
}
