import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sabera_app_sdk_flutter_sample/src/stock_catalog.dart';
import 'package:sabera_app_sdk_flutter_sample/src/stock_feed.dart';

void main() {
  test('開始時は基準価格で、表示文は銘柄名 現在値円 前日比%', () {
    final feed = StockFeed(random: Random(1));
    expect(formatQuoteLine(feed.quotes[0]), '住友ベークライト 7850円 +0.00%');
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

  test('更新間隔は5秒', () {
    final feed = StockFeed(random: Random(3));
    expect(feed.nextDelay(), kQuoteUpdateInterval);
    expect(kQuoteUpdateInterval, const Duration(seconds: 5));
  });

  test('1回の歩み値は基準価格の0.1%以内', () {
    final feed = StockFeed(random: Random(11));
    for (var i = 0; i < 200; i++) {
      final before = [for (final quote in feed.quotes) quote.priceYen];
      feed.step();
      for (var j = 0; j < feed.quotes.length; j++) {
        final quote = feed.quotes[j];
        expect(
          (quote.priceYen - before[j]).abs(),
          lessThanOrEqualTo(maxStepYen(quote.symbol.basePriceYen)),
        );
        expect(
          (quote.priceYen - before[j]).abs() / quote.symbol.basePriceYen,
          lessThanOrEqualTo(kMaxStepRatio),
        );
      }
    }
  });

  test('小さい変動では読み上げず、前回読んだ価格から1%以上動いた銘柄だけ読む', () {
    final symbol = kHackathonSymbols.first;
    final feed = StockFeed(random: Random(1), symbols: [symbol]);
    feed.quotes = [Quote(symbol: symbol, priceYen: symbol.basePriceYen + 1)];
    expect(feed.quotesWorthSpeaking(), isEmpty);

    final halfPercent =
        symbol.basePriceYen + (symbol.basePriceYen * 0.005).round();
    feed.quotes = [Quote(symbol: symbol, priceYen: halfPercent)];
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
