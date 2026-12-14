import 'package:flutter_tts/flutter_tts.dart';

abstract class QuoteSpeaker {
  Future<void> speak(String text);
  Future<void> stop();
}

class FlutterQuoteSpeaker implements QuoteSpeaker {
  FlutterTts? _tts;

  Future<FlutterTts> _engine() async {
    final tts = _tts ??= FlutterTts();
    await tts.setLanguage('ja-JP');
    await tts.setSpeechRate(0.48);
    return tts;
  }

  @override
  Future<void> speak(String text) async {
    if (text.isEmpty) return;
    final tts = await _engine();
    await tts.stop();
    await tts.speak(text);
  }

  @override
  Future<void> stop() async {
    await _tts?.stop();
  }
}
