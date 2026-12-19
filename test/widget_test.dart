import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabera_app_sdk_flutter_sample/main.dart';
import 'package:sabera_app_sdk_flutter_sample/src/chart_period.dart';
import 'package:sabera_app_sdk_flutter_sample/src/quote_speaker.dart';
import 'package:sabera_app_sdk_flutter_sample/src/stock_catalog.dart';
import 'package:sabera_app_sdk_flutter_sample/src/stock_feed.dart';
import 'package:sabera_app_sdk_flutter_sample/src/yahoo_chart_client.dart';
import 'package:sabera_app_sdk_flutter_sample/stock_board_page.dart';

YahooChartClient _fakeChartClient() {
  return YahooChartClient(
    loader: (uri) async {
      final isKioxia = uri.path.contains('285A');
      final range = uri.queryParameters['range'];
      final last = isKioxia ? 9623 : 7850;
      final previous = isKioxia ? 9690 : 7761;
      final closes =
          range == '5d'
              ? [previous, last - 10, last]
              : range == '1mo'
              ? [previous - 50, previous, last]
              : [previous, last];
      return '''
{"chart":{"result":[{"meta":{"regularMarketPrice":$last,"chartPreviousClose":$previous},"indicators":{"quote":[{"close":$closes}]}}]}}
''';
    },
  );
}

class _FakeSpeaker implements QuoteSpeaker {
  final spoken = <String>[];
  var stopCount = 0;

  @override
  Future<void> speak(String text) async {
    spoken.add(text);
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }
}

void main() {
  const methods = MethodChannel('jp.jig.glasses.sdk/glasses');
  const connectionChannel = 'jp.jig.glasses.sdk/connectionState';
  const gestureChannel = 'jp.jig.glasses.sdk/gestureEvents';
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    for (final channel in [connectionChannel, gestureChannel]) {
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(channel),
        (_) async => null,
      );
    }
  });

  tearDown(() {
    for (final channel in [methods.name, connectionChannel, gestureChannel]) {
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(channel),
        null,
      );
    }
  });

  testWidgets('基準価格をスマホ画面に出し、開始で停止に切り替わる', (tester) async {
    await tester.pumpWidget(const GlassesSdkSampleApp());
    expect(find.text('住友ベークライト 7850円 +0.00%'), findsOneWidget);
    expect(find.text('キオクシア 9623円 +0.00%'), findsOneWidget);
    expect(find.text('開始'), findsOneWidget);

    await tester.tap(find.text('開始'));
    await tester.pump();
    expect(find.text('停止'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    expect(find.text('住友ベークライト 7850円 +0.00%'), findsOneWidget);
    expect(find.text('キオクシア 9623円 +0.00%'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('停止'), findsOneWidget);
    expect(find.textContaining('住友ベークライト'), findsOneWidget);
  });

  testWidgets('開始直後に2銘柄を読み、その後は30秒ごとに現在値を読む', (tester) async {
    final feed = StockFeed(random: Random(1));
    final speaker = _FakeSpeaker();
    await tester.pumpWidget(
      MaterialApp(
        home: StockBoardPage(
          feed: feed,
          speaker: speaker,
          chartClient: _fakeChartClient(),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.text('開始'));
    await tester.pump();
    expect(speaker.spoken, ['すみともベークライト、7850円。キオクシア、9623円']);
    expect(find.text('住友ベークライト 7850円 +1.15%'), findsOneWidget);

    final started = [for (final quote in feed.quotes) quote.priceYen];
    await tester.pump(kQuoteUpdateInterval);
    expect(speaker.spoken, hasLength(1));
    for (var i = 0; i < feed.quotes.length; i++) {
      final quote = feed.quotes[i];
      expect(
        (quote.priceYen - started[i]).abs(),
        lessThanOrEqualTo(maxStepYen(quote.symbol.basePriceYen)),
      );
    }

    await tester.pump(kSpeechInterval - kQuoteUpdateInterval);
    expect(speaker.spoken, hasLength(2));
    expect(speaker.spoken.last, formatQuotesSpeech(feed.quotes));

    await tester.tap(find.text('停止'));
    await tester.pump();
    expect(speaker.stopCount, 1);
    await tester.pump(kSpeechInterval);
    expect(speaker.spoken, hasLength(2));
  });

  testWidgets('接続中に開始するとキャンバスへ株価とチャートを送る', (tester) async {
    final calls = <MethodCall>[];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(methods, (
      call,
    ) async {
      calls.add(call);
      return null;
    });
    await tester.pumpWidget(const GlassesSdkSampleApp());
    await tester.pump();
    await binding.defaultBinaryMessenger.handlePlatformMessage(
      connectionChannel,
      const StandardMethodCodec().encodeSuccessEnvelope({
        'connected': true,
        'deviceId': '34:6F:3F:E4:E9:1A',
        'deviceName': 'SABERA_H16',
      }),
      (_) {},
    );
    await tester.pump();
    expect(find.text('グラス接続中: SABERA_H16'), findsOneWidget);

    await tester.tap(find.text('開始'));
    await tester.pump();
    expect(
      calls.map((call) => call.method),
      containsAll(['sendCanvas', 'sendCanvasImage']),
    );
    final texts = (calls
                .firstWhere((call) => call.method == 'sendCanvas')
                .arguments['elements']
            as List)
        .map((element) => element['text'] as String)
        .join('\n');
    expect(texts, contains('住友ベークライト'));
    expect(texts, contains('キオクシア'));
    expect(texts, contains('【1日】'));
    final images =
        calls.where((call) => call.method == 'sendCanvasImage').toList();
    expect(images, hasLength(2));
    expect(images.first.arguments['width'], kChartWidth);
    expect(images.first.arguments['height'], kChartHeight);
    expect(
      images.first.arguments['y'],
      kQuoteBlockTop + kQuoteTextHeight + 2,
    );
    expect(
      images.last.arguments['y'],
      kQuoteBlockTop + kQuoteTextHeight + 2 + kQuoteBlockStride,
    );
    expect(
      (images.last.arguments['y'] as int) + kChartHeight,
      lessThan(kCanvasHeight - 40),
    );

    calls.clear();
    await tester.pump(kQuoteUpdateInterval);
    expect(calls.map((call) => call.method), contains('sendCanvasElements'));
    expect(calls.map((call) => call.method), isNot(contains('sendCanvas')));
  });

  testWidgets('タップするとチャート期間が1日から5日へ変わる', (tester) async {
    final feed = StockFeed(random: Random(1));
    await tester.pumpWidget(
      MaterialApp(
        home: StockBoardPage(feed: feed, chartClient: _fakeChartClient()),
      ),
    );
    await tester.pump();
    expect(find.text('1日'), findsWidgets);

    await binding.defaultBinaryMessenger.handlePlatformMessage(
      gestureChannel,
      const StandardMethodCodec().encodeSuccessEnvelope({'type': 'SINGLE_TAP'}),
      (_) {},
    );
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('表示中: 5日チャート'), findsOneWidget);
    expect(ChartPeriod.day1.next, ChartPeriod.day5);

    await tester.pump(const Duration(milliseconds: 400));
    await binding.defaultBinaryMessenger.handlePlatformMessage(
      gestureChannel,
      const StandardMethodCodec().encodeSuccessEnvelope({'type': 'DOUBLE_TAP'}),
      (_) {},
    );
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('表示中: 30日チャート'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('接続中のタップは期間見出しをグラスへ送る', (tester) async {
    final calls = <MethodCall>[];
    binding.defaultBinaryMessenger.setMockMethodCallHandler(methods, (
      call,
    ) async {
      calls.add(call);
      return null;
    });
    await tester.pumpWidget(
      MaterialApp(
        home: StockBoardPage(
          feed: StockFeed(random: Random(1)),
          chartClient: _fakeChartClient(),
        ),
      ),
    );
    await tester.pump();
    await binding.defaultBinaryMessenger.handlePlatformMessage(
      connectionChannel,
      const StandardMethodCodec().encodeSuccessEnvelope({
        'connected': true,
        'deviceId': '34:6F:3F:E4:E9:1A',
        'deviceName': 'SABERA_H16',
      }),
      (_) {},
    );
    await tester.pump();
    await tester.tap(find.text('開始'));
    await tester.pump();
    calls.clear();

    await binding.defaultBinaryMessenger.handlePlatformMessage(
      gestureChannel,
      const StandardMethodCodec().encodeSuccessEnvelope({'type': 'SINGLE_TAP'}),
      (_) {},
    );
    await tester.pump();
    await tester.pump();
    final texts = calls
        .where(
          (call) =>
              call.method == 'sendCanvas' || call.method == 'sendCanvasElements',
        )
        .expand((call) => call.arguments['elements'] as List)
        .map((element) => element['text'] as String)
        .join('\n');
    expect(texts, contains('【5日】'));
    expect(find.textContaining('表示中: 5日チャート'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('グラス未接続でも接続ボタンから選択ダイアログを開ける', (tester) async {
    var opened = 0;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(methods, (
      call,
    ) async {
      expect(call.method, 'showSelectionDialog');
      opened++;
      return null;
    });
    await tester.pumpWidget(const GlassesSdkSampleApp());
    await tester.scrollUntilVisible(find.text('グラスを接続'), 300);
    await tester.tap(find.text('グラスを接続'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(find.text('住友ベークライト 7850円 +0.00%'), findsOneWidget);
  });

  testWidgets('接続エラーを画面に出す', (tester) async {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(methods, (_) async {
      throw PlatformException(code: 'SCAN_ERROR', message: 'Bluetooth is off');
    });
    await tester.pumpWidget(const GlassesSdkSampleApp());
    await tester.scrollUntilVisible(find.text('グラスを接続'), 300);
    await tester.tap(find.text('グラスを接続'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bluetooth is off'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('グラスを接続'), 300);
    expect(find.text('グラスを接続'), findsOneWidget);
  });
}
