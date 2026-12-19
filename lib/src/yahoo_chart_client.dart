import 'dart:convert';
import 'dart:io';

import 'chart_period.dart';
import 'stock_catalog.dart';

class ChartSeries {
  final List<int> closes;
  final int lastPriceYen;
  final int previousCloseYen;

  const ChartSeries({
    required this.closes,
    required this.lastPriceYen,
    required this.previousCloseYen,
  });
}

typedef ChartJsonLoader = Future<String> Function(Uri uri);

class YahooChartClient {
  YahooChartClient({ChartJsonLoader? loader})
    : _loader = loader ?? loadYahooChartJson;

  final ChartJsonLoader _loader;

  Future<ChartSeries> fetch(StockSymbol symbol, ChartPeriod period) async {
    final uri = Uri.https(
      'query1.finance.yahoo.com',
      '/v8/finance/chart/${symbol.code}.T',
      {'range': period.range, 'interval': period.interval},
    );
    return parseYahooChartJson(await _loader(uri));
  }
}

Future<String> loadYahooChartJson(Uri uri) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(uri);
    request.headers.set(HttpHeaders.userAgentHeader, 'Mozilla/5.0');
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('Yahoo chart ${response.statusCode}', uri: uri);
    }
    return body;
  } finally {
    client.close(force: true);
  }
}

ChartSeries parseYahooChartJson(String body) {
  final decoded = jsonDecode(body);
  if (decoded is! Map<String, dynamic>) {
    throw const FormatException('chart json is not an object');
  }
  final chart = decoded['chart'];
  if (chart is! Map<String, dynamic>) {
    throw const FormatException('chart is missing');
  }
  final results = chart['result'];
  if (results is! List || results.isEmpty || results.first is! Map) {
    throw const FormatException('chart result is empty');
  }
  final result = Map<String, dynamic>.from(results.first as Map);
  final meta = Map<String, dynamic>.from(result['meta'] as Map? ?? const {});
  final indicators = Map<String, dynamic>.from(
    result['indicators'] as Map? ?? const {},
  );
  final quotes = indicators['quote'];
  if (quotes is! List || quotes.isEmpty || quotes.first is! Map) {
    throw const FormatException('quote is empty');
  }
  final quote = Map<String, dynamic>.from(quotes.first as Map);
  final rawCloses = quote['close'];
  if (rawCloses is! List) {
    throw const FormatException('close is missing');
  }

  final closes = <int>[
    for (final value in rawCloses)
      if (value is num) value.round(),
  ];
  if (closes.isEmpty) {
    throw const FormatException('close has no prices');
  }

  final lastPriceYen = _asYen(meta['regularMarketPrice']) ?? closes.last;
  final previousCloseYen =
      _asYen(meta['chartPreviousClose']) ??
      _asYen(meta['previousClose']) ??
      closes.first;

  return ChartSeries(
    closes: closes,
    lastPriceYen: lastPriceYen,
    previousCloseYen: previousCloseYen,
  );
}

int? _asYen(Object? value) {
  if (value is num) return value.round();
  return null;
}
