import 'dart:async';

import 'package:flutter/material.dart';

import 'src/glasses_sdk.dart';
import 'src/quote_speaker.dart';
import 'src/stock_catalog.dart';
import 'src/stock_feed.dart';

class StockBoardPage extends StatefulWidget {
  final QuoteSpeaker? speaker;
  final StockFeed? feed;

  const StockBoardPage({super.key, this.speaker, this.feed});

  @override
  State<StockBoardPage> createState() => _StockBoardPageState();
}

class _StockBoardPageState extends State<StockBoardPage> {
  final _sdk = GlassesSdk.instance;
  late final StockFeed _feed = widget.feed ?? StockFeed();
  late final QuoteSpeaker _speaker = widget.speaker ?? FlutterQuoteSpeaker();

  StreamSubscription<GlassConnectionState>? _connectionSub;
  Timer? _timer;
  int _timerGeneration = 0;
  bool _holdFirstSpeech = false;

  GlassConnectionState _connection = GlassConnectionState.disconnected;
  bool _running = false;
  bool _speechEnabled = false;
  bool _scanning = false;
  bool _teleprompterReady = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _connectionSub = _sdk.connectionState.listen(
      (state) {
        if (!mounted) return;
        setState(() {
          _connection = state;
          if (!state.connected) _teleprompterReady = false;
        });
        if (state.connected && _running) {
          _pushToGlasses();
        }
      },
      onError: (_) {
        if (!mounted) return;
        setState(() {
          _connection = GlassConnectionState.disconnected;
          _teleprompterReady = false;
        });
      },
    );
  }

  @override
  void dispose() {
    _stopTicker();
    _connectionSub?.cancel();
    _speaker.stop();
    super.dispose();
  }

  void _toggleRunning() {
    if (_running) {
      _stopTicker();
      _speaker.stop();
      setState(() => _running = false);
      return;
    }
    setState(() {
      _running = true;
      _error = null;
    });
    _holdFirstSpeech = true;
    _feed.markSpoken(_feed.quotes);
    _pushToGlasses();
    _startTicker();
  }

  void _startTicker() {
    _stopTicker();
    final generation = _timerGeneration;
    _timer = Timer.periodic(kQuoteUpdateInterval, (_) {
      if (!mounted || !_running || generation != _timerGeneration) return;
      _feed.step();
      final skipSpeech = _holdFirstSpeech;
      _holdFirstSpeech = false;
      final List<Quote> spoken =
          _speechEnabled && !skipSpeech
              ? _feed.quotesWorthSpeaking()
              : <Quote>[];
      if (spoken.isNotEmpty) {
        _feed.markSpoken(spoken);
        _speaker.speak(spoken.map(formatQuoteSpeech).join('。'));
      }
      setState(() {});
      _pushToGlasses();
    });
  }

  void _stopTicker() {
    _timerGeneration++;
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _pushToGlasses() async {
    if (!_connection.connected || !_running) return;
    final content = _feed.quotes.map(formatQuoteLine).join('\n');
    try {
      if (!_teleprompterReady) {
        await _sdk.enterTeleprompterPage();
        _teleprompterReady = true;
      }
      await _sdk.sendTeleprompterContent(content);
      if (mounted && _error != null) setState(() => _error = null);
    } catch (e) {
      _teleprompterReady = false;
      if (!mounted) return;
      setState(() => _error = 'グラス送信エラー: $e');
    }
  }

  Future<void> _pickGlasses() async {
    setState(() {
      _scanning = true;
      _error = null;
    });
    try {
      await _sdk.showSelectionDialog();
    } catch (e) {
      if (mounted) setState(() => _error = '接続エラー: $e');
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _disconnect() async {
    try {
      await _sdk.disconnect();
    } catch (e) {
      if (mounted) setState(() => _error = '切断エラー: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final lines = _feed.quotes.map(formatQuoteLine).toList();
    final connectedName = _connection.deviceName ?? _connection.deviceId;

    return Scaffold(
      appBar: AppBar(title: const Text('株価（ダミー）')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text('土曜は休場のため、基準価格からのダミー歩み値です。'),
          const SizedBox(height: 16),
          for (final line in lines) ...[
            Text(line, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 8),
          FilledButton(
            onPressed: _toggleRunning,
            child: Text(_running ? '停止' : '開始'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('読み上げ'),
            subtitle: const Text('前回読んだ価格から1%以上動いた銘柄だけ読みます'),
            value: _speechEnabled,
            onChanged: (enabled) {
              setState(() => _speechEnabled = enabled);
              if (!enabled) _speaker.stop();
            },
          ),
          const Divider(height: 32),
          Text(
            _connection.connected
                ? 'グラス接続中: ${connectedName ?? '不明'}'
                : 'グラス未接続（スマホ画面だけで確認できます）',
          ),
          const SizedBox(height: 8),
          if (_connection.connected)
            OutlinedButton(onPressed: _disconnect, child: const Text('切断'))
          else
            OutlinedButton(
              onPressed: _scanning ? null : _pickGlasses,
              child: Text(_scanning ? 'スキャン中...' : 'グラスを接続'),
            ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
        ],
      ),
    );
  }
}
