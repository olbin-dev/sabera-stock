import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'gesture_type.dart';
import 'glass_connection_state.dart';

export 'gesture_type.dart';
export 'glass_connection_state.dart';

class GlassesSdk {
  GlassesSdk._();
  static final instance = GlassesSdk._();

  static const _method = MethodChannel('jp.jig.glasses.sdk/glasses');
  static const _connectionEvent = EventChannel(
    'jp.jig.glasses.sdk/connectionState',
  );
  static const _gestureEvent = EventChannel('jp.jig.glasses.sdk/gestureEvents');

  Stream<GlassConnectionState>? _connectionStateStream;
  Stream<GestureType>? _gestureEventsStream;

  Stream<GlassConnectionState> get connectionState {
    _connectionStateStream ??= _connectionEvent
        .receiveBroadcastStream()
        .map(
          (event) =>
              GlassConnectionState.fromMap(event as Map<dynamic, dynamic>),
        )
        .handleError((_) => GlassConnectionState.disconnected);
    return _connectionStateStream!;
  }

  Stream<GestureType> get gestureEvents {
    _gestureEventsStream ??= _gestureEvent
        .receiveBroadcastStream()
        .map(
          (event) => GestureType.fromString(
            (event as Map<dynamic, dynamic>)['type'] as String?,
          ),
        )
        .where((e) => e != null)
        .cast<GestureType>();
    return _gestureEventsStream!;
  }

  Future<void> initialize({bool isProd = true}) async {
    await _method.invokeMethod('initialize', {'isProd': isProd});
  }

  Future<Map<String, String?>?> showSelectionDialog() async {
    final result = await _method.invokeMethod<Map<dynamic, dynamic>?>(
      'showSelectionDialog',
    );
    if (result == null) return null;
    return {
      'deviceId': result['deviceId'] as String?,
      'deviceName': result['deviceName'] as String?,
    };
  }

  Future<void> connect(String deviceId) async {
    await _method.invokeMethod('connect', {'deviceId': deviceId});
  }

  Future<void> disconnect() async {
    await _method.invokeMethod('disconnect');
  }

  // Page navigation
  Future<void> enterHomePage() => _method.invokeMethod('enterHomePage');
  Future<void> enterTeleprompterPage() =>
      _method.invokeMethod('enterTeleprompterPage');
  Future<void> enterTranslatePage() =>
      _method.invokeMethod('enterTranslatePage');
  Future<void> enterEmptyScreenPage() =>
      _method.invokeMethod('enterEmptyScreenPage');

  // Content sending
  Future<void> sendTeleprompterContent(String content) =>
      _method.invokeMethod('sendTeleprompterContent', {'content': content});
  Future<void> sendEmptyScreenContent(String content) =>
      _method.invokeMethod('sendEmptyScreenContent', {'content': content});
  Future<void> sendAIContent(String content) =>
      _method.invokeMethod('sendAIContent', {'content': content});
  Future<void> sendTranslateContent(String content) =>
      _method.invokeMethod('sendTranslateContent', {'content': content});
  Future<void> sendTranslateLanguage({
    required String source,
    required String target,
  }) => _method.invokeMethod('sendTranslateLanguage', {
    'source': source,
    'target': target,
  });

  Future<void> sendCanvas(List<Map<String, Object>> elements) =>
      _method.invokeMethod('sendCanvas', {'elements': elements});

  Future<void> sendCanvasElements(List<Map<String, Object>> elements) =>
      _method.invokeMethod('sendCanvasElements', {'elements': elements});

  Future<void> sendCanvasImage({
    required int id,
    required int x,
    required int y,
    required int width,
    required int height,
    required Uint8List grayscale,
  }) => _method.invokeMethod('sendCanvasImage', {
    'id': id,
    'x': x,
    'y': y,
    'width': width,
    'height': height,
    'grayscale': grayscale,
  });

  Future<void> closeCanvas() => _method.invokeMethod('closeCanvas');
}
