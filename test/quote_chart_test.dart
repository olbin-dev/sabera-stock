import 'package:flutter_test/flutter_test.dart';
import 'package:sabera_app_sdk_flutter_sample/src/quote_chart.dart';
import 'package:sabera_app_sdk_flutter_sample/src/stock_catalog.dart';

void main() {
  test('チャート画像は指定寸法のグレースケールで、折れ線が描かれる', () {
    final pixels = renderQuoteChart(
      prices: const [7850, 7854, 7848, 7860],
      basePriceYen: kSumitomoBakeliteBaseYen,
    );
    expect(pixels, hasLength(kChartWidth * kChartHeight));
    expect(pixels.where((value) => value == 255).length, greaterThan(100));
    expect(pixels.any((value) => value == 128), isTrue);
  });
}
