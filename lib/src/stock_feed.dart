import 'dart:math';

import 'stock_catalog.dart';

class Quote {
  final StockSymbol symbol;
  final int priceYen;

  const Quote({required this.symbol, required this.priceYen});

  double get changeRatio =>
      (priceYen - symbol.basePriceYen) / symbol.basePriceYen;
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
  }

  final Random _random;
  final List<StockSymbol> _symbols;
  late List<Quote> quotes;

  Duration nextDelay() => kQuoteUpdateInterval;

  void step() {
    quotes = [
      for (final quote in quotes)
        Quote(symbol: quote.symbol, priceYen: _nextPrice(quote)),
    ];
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
}
