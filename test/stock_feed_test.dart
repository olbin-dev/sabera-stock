import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sabera_app_sdk_flutter_sample/src/stock_catalog.dart';
import 'package:sabera_app_sdk_flutter_sample/src/stock_feed.dart';

void main() {
  test('開始時は基準価格で、表示文は銘柄名 現在値円 前日比%', () {
    final feed = StockFeed(random: Random(1));
    expect(formatQuoteLine(feed.quotes[0]), '住友ベークライト 7850円 +0.00%');
    expect(formatQuoteLine(feed.quotes[1]), 'キオクシア 9623円 +0.00%');
    expect(formatQuotesSpeech(feed.quotes), 'すみともベークライト、7850円。キオクシア、9623円');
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

  test('読み上げ文は銘柄名と現在値だけで、閾値では黙らない', () {
    final feed = StockFeed(random: Random(1));
    feed.quotes = [
      Quote(symbol: kHackathonSymbols[0], priceYen: 7851),
      Quote(symbol: kHackathonSymbols[1], priceYen: 9620),
    ];
    expect(formatQuotesSpeech(feed.quotes), 'すみともベークライト、7851円。キオクシア、9620円');
    expect(kSpeechInterval, const Duration(seconds: 30));
  });

  test('歩み値の履歴はチャート用に最大件数まで残る', () {
    final feed = StockFeed(random: Random(5));
    expect(feed.histories[0], hasLength(24));
    expect(feed.histories[0].last, kSumitomoBakeliteBaseYen);
    for (var i = 0; i < kChartHistoryLength + 5; i++) {
      feed.step();
    }
    expect(feed.histories[0], hasLength(kChartHistoryLength));
    expect(feed.histories[0].last, feed.quotes[0].priceYen);
  });

  test('取得した終値をチャート履歴へ載せ替えられる', () {
    final feed = StockFeed(random: Random(1));
    feed.applySeries(
      index: 0,
      priceYen: 7850,
      previousCloseYen: 7761,
      closes: const [7761, 7800, 7850],
    );
    expect(feed.quotes[0].priceYen, 7850);
    expect(feed.quotes[0].changeRatio, closeTo((7850 - 7761) / 7761, 0.0001));
    expect(feed.histories[0], [7761, 7800, 7850]);
  });
}
