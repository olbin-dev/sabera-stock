import 'dart:math';

import 'stock_catalog.dart';

class Quote {
  final StockSymbol symbol;
  final int priceYen;
  final int? previousCloseYen;

  const Quote({
    required this.symbol,
    required this.priceYen,
    this.previousCloseYen,
  });

  int get baselineYen => previousCloseYen ?? symbol.basePriceYen;

  double get changeRatio => (priceYen - baselineYen) / baselineYen;
}

/// 「銘柄名 現在値円 前日比%」
String formatQuoteLine(Quote quote) {
  return '${quote.symbol.name} ${quote.priceYen}円 ${formatChangePercent(quote.changeRatio)}';
}

String formatChangePercent(double ratio) {
  final pct = ratio * 100;
  if (pct > 0) return '+${pct.toStringAsFixed(2)}%';
  if (pct < 0) return '${pct.toStringAsFixed(2)}%';
  return '+0.00%';
}

String formatQuoteSpeech(Quote quote) {
  return '${quote.symbol.speechName}、${quote.priceYen}円';
}

String formatQuotesSpeech(Iterable<Quote> quotes) {
  return quotes.map(formatQuoteSpeech).join('。');
}

/// 基準価格から始まるダミー歩み値。5秒ごとに小さく動き、前日比は ±3% に収まる。
class StockFeed {
  StockFeed({Random? random, List<StockSymbol>? symbols})
    : _random = random ?? Random(),
      _symbols = symbols ?? kHackathonSymbols {
    quotes = [
      for (final symbol in _symbols)
        Quote(symbol: symbol, priceYen: symbol.basePriceYen),
    ];
    histories = [
      for (final quote in quotes) _seedHistory(quote.symbol.basePriceYen),
    ];
  }

  final Random _random;
  final List<StockSymbol> _symbols;
  late List<Quote> quotes;
  late List<List<int>> histories;

  Duration nextDelay() => kQuoteUpdateInterval;

  void step() {
    quotes = [
      for (final quote in quotes)
        Quote(
          symbol: quote.symbol,
          priceYen: _nextPrice(quote),
          previousCloseYen: quote.previousCloseYen,
        ),
    ];
    for (var i = 0; i < quotes.length; i++) {
      final next = [...histories[i], quotes[i].priceYen];
      histories[i] =
          next.length <= kChartHistoryLength
              ? next
              : next.sublist(next.length - kChartHistoryLength);
    }
  }

  int _nextPrice(Quote quote) {
    final base = quote.symbol.basePriceYen;
    final maxStep = maxStepYen(base);
    final delta = _random.nextInt(maxStep * 2 + 1) - maxStep;
    final next = quote.priceYen + delta;
    final low = dayLowYen(base);
    final high = dayHighYen(base);
    return next.clamp(low, high);
  }

  void applySeries({
    required int index,
    required int priceYen,
    required int previousCloseYen,
    required List<int> closes,
  }) {
    quotes = [
      for (var i = 0; i < quotes.length; i++)
        if (i == index)
          Quote(
            symbol: quotes[i].symbol,
            priceYen: priceYen,
            previousCloseYen: previousCloseYen,
          )
        else
          quotes[i],
    ];
    histories[index] = List<int>.from(closes);
  }

  List<int> _seedHistory(int basePriceYen) {
    final history = <int>[basePriceYen];
    var price = basePriceYen;
    final maxStep = maxStepYen(basePriceYen);
    final low = dayLowYen(basePriceYen);
    final high = dayHighYen(basePriceYen);
    for (var i = 1; i < 24; i++) {
      final delta = _random.nextInt(maxStep * 2 + 1) - maxStep;
      price = (price + delta).clamp(low, high);
      history.add(price);
    }
    history[history.length - 1] = basePriceYen;
    return history;
  }
}
