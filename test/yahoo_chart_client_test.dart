import 'package:flutter_test/flutter_test.dart';
import 'package:sabera_app_sdk_flutter_sample/src/chart_period.dart';
import 'package:sabera_app_sdk_flutter_sample/src/stock_catalog.dart';
import 'package:sabera_app_sdk_flutter_sample/src/yahoo_chart_client.dart';

void main() {
  test('YahooのチャートJSONから終値と前日終値を読む', () {
    const body = '''
{
  "chart": {
    "result": [
      {
        "meta": {
          "regularMarketPrice": 7850.0,
          "chartPreviousClose": 7761.0
        },
        "indicators": {
          "quote": [
            {"close": [7761.0, null, 7800.4, 7850.0]}
          ]
        }
      }
    ]
  }
}
''';
    final series = parseYahooChartJson(body);
    expect(series.closes, [7761, 7800, 7850]);
    expect(series.lastPriceYen, 7850);
    expect(series.previousCloseYen, 7761);
  });

  test('期間は1日、5日、30日の順に回る', () {
    expect(ChartPeriod.day1.next, ChartPeriod.day5);
    expect(ChartPeriod.day5.next, ChartPeriod.day30);
    expect(ChartPeriod.day30.next, ChartPeriod.day1);
  });

  test('銘柄コードと期間を付けてYahooへ取りに行く', () async {
    late Uri requested;
    final client = YahooChartClient(
      loader: (uri) async {
        requested = uri;
        return '''
{"chart":{"result":[{"meta":{"regularMarketPrice":9623,"chartPreviousClose":9690},"indicators":{"quote":[{"close":[9690,9623]}]}}]}}
''';
      },
    );
    final series = await client.fetch(kHackathonSymbols[1], ChartPeriod.day5);
    expect(requested.path, '/v8/finance/chart/285A.T');
    expect(requested.queryParameters['range'], '5d');
    expect(requested.queryParameters['interval'], '15m');
    expect(series.lastPriceYen, 9623);
  });
}
