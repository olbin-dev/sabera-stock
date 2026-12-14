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
  final pct = quote.changeRatio * 100;
  final direction = pct >= 0 ? 'プラス' : 'マイナス';
  final magnitude = pct.abs().toStringAsFixed(1);
  return '${quote.symbol.name}、${quote.priceYen}円、前日比$direction$magnitudeパーセント';
}

/// 基準価格から始まるダミー歩み値。3〜5秒ごとに小さく動き、前日比は ±3% に収まる。
class StockFeed {
  StockFeed({Random? random, List<StockSymbol>? symbols})
    : _random = random ?? Random(),
      _symbols = symbols ?? kHackathonSymbols {
    quotes = [
      for (final symbol in _symbols)
        Quote(symbol: symbol, priceYen: symbol.basePriceYen),
    ];
    _lastSpokenYen = {
      for (final symbol in _symbols) symbol.code: symbol.basePriceYen,
    };
  }

  final Random _random;
  final List<StockSymbol> _symbols;
  late List<Quote> quotes;
  late final Map<String, int> _lastSpokenYen;

  Duration nextDelay() {
    return Duration(milliseconds: 3000 + _random.nextInt(2001));
  }

  void step() {
    quotes = [
      for (final quote in quotes)
        Quote(symbol: quote.symbol, priceYen: _nextPrice(quote)),
    ];
  }

  /// 直前に読んだ価格から一定以上動いた銘柄だけを返す。読んだあとに [markSpoken] する。
  List<Quote> quotesWorthSpeaking() {
    return [
      for (final quote in quotes)
        if (_movedEnough(quote)) quote,
    ];
  }

  void markSpoken(Iterable<Quote> spoken) {
    for (final quote in spoken) {
      _lastSpokenYen[quote.symbol.code] = quote.priceYen;
    }
  }

  int _nextPrice(Quote quote) {
    final base = quote.symbol.basePriceYen;
    final maxStep = max(1, (base * 0.0015).round());
    final delta = _random.nextInt(maxStep * 2 + 1) - maxStep;
    final next = quote.priceYen + delta;
    final low = dayLowYen(base);
    final high = dayHighYen(base);
    return next.clamp(low, high);
  }

  bool _movedEnough(Quote quote) {
    final last = _lastSpokenYen[quote.symbol.code] ?? quote.symbol.basePriceYen;
    return (quote.priceYen - last).abs() >=
        speakThresholdYen(quote.symbol.basePriceYen);
  }
}
