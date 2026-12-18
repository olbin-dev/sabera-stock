import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sabera_app_sdk_flutter_sample/src/stock_catalog.dart';
import 'package:sabera_app_sdk_flutter_sample/src/stock_feed.dart';

void main() {
  test('開始時は基準価格で、表示文は銘柄名 現在値円 前日比%', () {
    final feed = StockFeed(random: Random(1));
    expect(
      formatQuoteLine(feed.quotes[0]),
      '住友ベークライト 7850円 +0.00%',
    );
    expect(formatQuoteLine(feed.quotes[1]), 'キオクシア 9623円 +0.00%');
    expect(feed.quotesWorthSpeaking(), isEmpty);
  });

  test('歩み値は前日比±3%の範囲に収まる', () {
    final feed = StockFeed(random: Random(7));
    for (var i = 0; i < 400; i++) {
      feed.step();
      for (final quote in feed.quotes) {
        expect(
          quote.priceYen,
          inInclusiveRange(
            dayLowYen(quote.symbol.basePriceYen),
            dayHighYen(quote.symbol.basePriceYen),
          ),
        );
      }
    }
  });

  test('更新間隔は3秒以上5秒以下', () {
    final feed = StockFeed(random: Random(3));
    for (var i = 0; i < 20; i++) {
      final delay = feed.nextDelay();
      expect(delay.inMilliseconds, inInclusiveRange(3000, 5000));
    }
  });

  test('小さい変動では読み上げず、0.5%以上動いた銘柄だけ読む', () {
    final symbol = kHackathonSymbols.first;
    final feed = StockFeed(random: Random(1), symbols: [symbol]);
    feed.quotes = [
      Quote(symbol: symbol, priceYen: symbol.basePriceYen + 1),
    ];
    expect(feed.quotesWorthSpeaking(), isEmpty);

    final jumped = symbol.basePriceYen + speakThresholdYen(symbol.basePriceYen);
    feed.quotes = [Quote(symbol: symbol, priceYen: jumped)];
    final spoken = feed.quotesWorthSpeaking();
    expect(spoken, hasLength(1));
    expect(formatQuoteSpeech(spoken.single), contains('住友ベークライト'));

    feed.markSpoken(spoken);
    expect(feed.quotesWorthSpeaking(), isEmpty);
  });
}
