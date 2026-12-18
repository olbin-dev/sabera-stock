/// ハッカソン当日の朝に、金曜日の終値へ差し替える基準価格。
const int kSumitomoBakeliteBaseYen = 7850;
const int kKioxiaBaseYen = 9623;

/// 前日比の上限。ランダムウォークはこの幅の外へ出ない。
const double kMaxDayChangeRatio = 0.03;

/// 1回の更新で動かす上限。基準価格のこの割合を超えない。
const double kMaxStepRatio = 0.001;

/// 読み上げる最小変動。直前に読んだ価格から、基準価格のこの割合以上動いたときだけ話す。
const double kSpeakMoveRatio = 0.01;

/// 歩み値の更新間隔。タイマーは1本だけ使う。
const Duration kQuoteUpdateInterval = Duration(seconds: 5);

class StockSymbol {
  final String code;
  final String name;
  final int basePriceYen;

  const StockSymbol({
    required this.code,
    required this.name,
    required this.basePriceYen,
  });
}

const kHackathonSymbols = <StockSymbol>[
  StockSymbol(
    code: '4203',
    name: '住友ベークライト',
    basePriceYen: kSumitomoBakeliteBaseYen,
  ),
  StockSymbol(code: '285A', name: 'キオクシア', basePriceYen: kKioxiaBaseYen),
];

int dayLowYen(int basePriceYen) =>
    (basePriceYen * (1 - kMaxDayChangeRatio)).round();

int dayHighYen(int basePriceYen) =>
    (basePriceYen * (1 + kMaxDayChangeRatio)).round();

int maxStepYen(int basePriceYen) {
  final yen = (basePriceYen * kMaxStepRatio).floor();
  return yen < 1 ? 1 : yen;
}

int speakThresholdYen(int basePriceYen) {
  final yen = (basePriceYen * kSpeakMoveRatio).round();
  return yen < 1 ? 1 : yen;
}
