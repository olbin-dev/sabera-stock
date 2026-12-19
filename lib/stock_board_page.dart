import 'dart:async';

import 'package:flutter/material.dart';

import 'src/chart_period.dart';
import 'src/gesture_type.dart';
import 'src/glasses_sdk.dart';
import 'src/quote_chart.dart';
import 'src/quote_speaker.dart';
import 'src/stock_catalog.dart';
import 'src/stock_feed.dart';
import 'src/yahoo_chart_client.dart';

class StockBoardPage extends StatefulWidget {
  final QuoteSpeaker? speaker;
  final StockFeed? feed;
  final YahooChartClient? chartClient;

  const StockBoardPage({super.key, this.speaker, this.feed, this.chartClient});

  @override
  State<StockBoardPage> createState() => _StockBoardPageState();
}

class _StockBoardPageState extends State<StockBoardPage> {
  final _sdk = GlassesSdk.instance;
  late final StockFeed _feed = widget.feed ?? StockFeed();
  late final QuoteSpeaker _speaker = widget.speaker ?? FlutterQuoteSpeaker();
  late final YahooChartClient _chartClient =
      widget.chartClient ?? YahooChartClient();

  StreamSubscription<GlassConnectionState>? _connectionSub;
  StreamSubscription<GestureType>? _gestureSub;
  Timer? _timer;
  int _timerGeneration = 0;
  int _ticksSinceSpeech = 0;
  int _loadGeneration = 0;

  GlassConnectionState _connection = GlassConnectionState.disconnected;
  ChartPeriod _period = ChartPeriod.day1;
  bool _running = false;
  bool _scanning = false;
  bool _pushing = false;
  bool _canvasOpen = false;
  bool _usingLiveHistory = false;
  bool _loadingHistory = false;
  bool _pushAgain = false;
  bool _chartsDirty = true;
  bool _gestureLocked = false;
  Timer? _gestureUnlockTimer;
  String? _error;

  @override
  void initState() {
    super.initState();
    _connectionSub = _sdk.connectionState.listen(
      (state) {
        if (!mounted) return;
        setState(() {
          _connection = state;
          if (!state.connected) _canvasOpen = false;
        });
        if (state.connected && _running) {
          _pushToGlasses();
        }
      },
      onError: (_) {
        if (!mounted) return;
        setState(() {
          _connection = GlassConnectionState.disconnected;
          _canvasOpen = false;
        });
      },
    );
    _gestureSub = _sdk.gestureEvents.listen(_onGesture);
    _loadPeriod(_period);
  }

  @override
  void dispose() {
    _stopTicker();
    _gestureUnlockTimer?.cancel();
    _connectionSub?.cancel();
    _gestureSub?.cancel();
    _speaker.stop();
    super.dispose();
  }

  void _toggleRunning() {
    if (_running) {
      _stopTicker();
      _speaker.stop();
      setState(() => _running = false);
      _closeCanvas();
      return;
    }
    setState(() {
      _running = true;
      _error = null;
    });
    _speakQuotes();
    _pushToGlasses();
    _startTicker();
  }

  void _startTicker() {
    _stopTicker();
    _ticksSinceSpeech = 0;
    final generation = _timerGeneration;
    _timer = Timer.periodic(kQuoteUpdateInterval, (_) {
      if (!mounted || !_running || generation != _timerGeneration) return;
      if (!_usingLiveHistory) {
        _feed.step();
        _chartsDirty = true;
      }
      _ticksSinceSpeech++;
      if (_ticksSinceSpeech >=
          kSpeechInterval.inSeconds ~/ kQuoteUpdateInterval.inSeconds) {
        _ticksSinceSpeech = 0;
        _speakQuotes();
      }
      setState(() {});
      if (_chartsDirty) {
        _pushToGlasses();
      } else {
        _pushTextsToGlasses();
      }
    });
  }

  void _stopTicker() {
    _timerGeneration++;
    _timer?.cancel();
    _timer = null;
    _ticksSinceSpeech = 0;
  }

  void _speakQuotes() {
    _speaker.speak(formatQuotesSpeech(_feed.quotes));
  }

  void _onGesture(GestureType _) {
    if (_gestureLocked) return;
    _gestureLocked = true;
    _gestureUnlockTimer?.cancel();
    _gestureUnlockTimer = Timer(const Duration(milliseconds: 350), () {
      _gestureLocked = false;
    });
    _cyclePeriod();
  }

  Future<void> _cyclePeriod() => _selectPeriod(_period.next);

  Future<void> _selectPeriod(ChartPeriod period) async {
    setState(() => _period = period);
    if (_connection.connected && !_running) {
      setState(() {
        _running = true;
        _error = null;
      });
      _speakQuotes();
      _startTicker();
    }
    if (_running) {
      await _pushHeaderToGlasses();
    }
    await _loadPeriod(period);
  }

  Future<void> _loadPeriod(ChartPeriod period) async {
    final generation = ++_loadGeneration;
    setState(() {
      _period = period;
      _loadingHistory = true;
    });
    try {
      final series = await Future.wait([
        for (final quote in _feed.quotes)
          _chartClient.fetch(quote.symbol, period),
      ]);
      if (!mounted || generation != _loadGeneration) return;
      for (var i = 0; i < series.length; i++) {
        _feed.applySeries(
          index: i,
          priceYen: series[i].lastPriceYen,
          previousCloseYen: series[i].previousCloseYen,
          closes: series[i].closes,
        );
      }
      setState(() {
        _usingLiveHistory = true;
        _loadingHistory = false;
        _chartsDirty = true;
        _error = null;
      });
      if (_running) {
        await _pushToGlasses();
      }
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _loadingHistory = false;
        if (!_usingLiveHistory) {
          _error = 'チャート取得エラー: $e';
        }
      });
    }
  }

  int _chartBasePrice(int index) {
    if (_period == ChartPeriod.day1) {
      return _feed.quotes[index].baselineYen;
    }
    final history = _feed.histories[index];
    return history.isEmpty ? _feed.quotes[index].baselineYen : history.first;
  }

  List<Map<String, Object>> _canvasTexts() {
    return [
      {
        'id': 2,
        'x': 16,
        'y': 0,
        'width': kChartWidth,
        'height': kPeriodHeaderHeight,
        'text': '【${_period.label}】 タップで切替',
      },
      for (var i = 0; i < _feed.quotes.length; i++)
        {
          'id': i,
          'x': 16,
          'y': kQuoteBlockTop + i * kQuoteBlockStride,
          'width': kChartWidth,
          'height': kQuoteTextHeight,
          'text': formatQuoteLine(_feed.quotes[i]),
        },
    ];
  }

  Future<void> _pushHeaderToGlasses() async {
    if (!_connection.connected || !_running) return;
    if (!_canvasOpen) {
      await _pushToGlasses();
      return;
    }
    try {
      await _sdk.sendCanvasElements([_canvasTexts().first]);
      if (mounted && _error != null) setState(() => _error = null);
    } catch (e) {
      _canvasOpen = false;
      if (!mounted) return;
      setState(() => _error = 'グラス送信エラー: $e');
    }
  }

  Future<void> _pushTextsToGlasses() async {
    if (!_connection.connected || !_running) return;
    if (!_canvasOpen) {
      await _pushToGlasses();
      return;
    }
    try {
      await _sdk.sendCanvasElements(_canvasTexts());
      if (mounted && _error != null) setState(() => _error = null);
    } catch (e) {
      _canvasOpen = false;
      if (!mounted) return;
      setState(() => _error = 'グラス送信エラー: $e');
    }
  }

  Future<void> _pushToGlasses() async {
    if (!_connection.connected || !_running) return;
    if (_pushing) {
      _pushAgain = true;
      return;
    }
    _pushing = true;
    try {
      final texts = _canvasTexts();
      if (_canvasOpen) {
        await _sdk.sendCanvasElements(texts);
      } else {
        await _sdk.sendCanvas(texts);
      }
      for (var i = 0; i < _feed.quotes.length; i++) {
        await _sdk.sendCanvasImage(
          id: i,
          x: 16,
          y: kQuoteBlockTop + kQuoteTextHeight + 2 + i * kQuoteBlockStride,
          width: kChartWidth,
          height: kChartHeight,
          grayscale: renderQuoteChart(
            prices: _feed.histories[i],
            basePriceYen: _chartBasePrice(i),
          ),
        );
      }
      _canvasOpen = true;
      _chartsDirty = false;
      if (mounted && _error != null) setState(() => _error = null);
    } catch (e) {
      _canvasOpen = false;
      if (!mounted) return;
      setState(() => _error = 'グラス送信エラー: $e');
    } finally {
      _pushing = false;
      if (_pushAgain) {
        _pushAgain = false;
        await _pushToGlasses();
      }
    }
  }

  Future<void> _closeCanvas() async {
    if (!_connection.connected || !_canvasOpen) return;
    try {
      await _sdk.closeCanvas();
    } catch (e) {
      if (mounted) setState(() => _error = 'グラス送信エラー: $e');
    } finally {
      _canvasOpen = false;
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
    final connectedName = _connection.deviceName ?? _connection.deviceId;

    return Scaffold(
      appBar: AppBar(title: const Text('株価チャート')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            _usingLiveHistory
                ? '表示中: ${_period.label}チャート。右側センサーのタップで 1日→5日→30日 と切り替わります。'
                : 'チャートを読み込み中です。取れないときは仮の歩み値を表示します。',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final period in ChartPeriod.values)
                ChoiceChip(
                  label: Text(period.label),
                  selected: _period == period,
                  onSelected: (_) => _selectPeriod(period),
                ),
            ],
          ),
          if (_loadingHistory) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          const SizedBox(height: 16),
          for (var i = 0; i < _feed.quotes.length; i++) ...[
            Text(
              formatQuoteLine(_feed.quotes[i]),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 96,
              width: double.infinity,
              child: CustomPaint(
                painter: _QuoteSparklinePainter(
                  prices: _feed.histories[i],
                  basePriceYen: _chartBasePrice(i),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          FilledButton(
            onPressed: _toggleRunning,
            child: Text(_running ? '停止' : '開始'),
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

class _QuoteSparklinePainter extends CustomPainter {
  final List<int> prices;
  final int basePriceYen;

  const _QuoteSparklinePainter({
    required this.prices,
    required this.basePriceYen,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width.round().clamp(2, 1000);
    final height = size.height.round().clamp(2, 1000);
    final pixels = renderQuoteChart(
      prices: prices,
      basePriceYen: basePriceYen,
      width: width,
      height: height,
    );
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF102018),
    );
    final paint = Paint();
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final value = pixels[y * width + x];
        if (value == 0) continue;
        paint.color =
            value >= 255 ? const Color(0xFF7CFFB2) : const Color(0xFF2E7D4F);
        canvas.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QuoteSparklinePainter oldDelegate) {
    return oldDelegate.prices != prices ||
        oldDelegate.basePriceYen != basePriceYen;
  }
}
