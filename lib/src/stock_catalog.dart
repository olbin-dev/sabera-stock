/// ハッカソン当日の朝に、金曜日の終値へ差し替える基準価格。
const int kSumitomoBakeliteBaseYen = 6811;
const int kKioxiaBaseYen = 8450;

/// 前日比の上限。ランダムウォークはこの幅の外へ出ない。
const double kMaxDayChangeRatio = 0.03;

/// 読み上げる最小変動。直前に読んだ価格から、基準価格のこの割合以上動いたときだけ話す。
const double kSpeakMoveRatio = 0.005;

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
  StockSymbol(
    code: '285A',
    name: 'キオクシア',
    basePriceYen: kKioxiaBaseYen,
  ),
];

int dayLowYen(int basePriceYen) =>
    (basePriceYen * (1 - kMaxDayChangeRatio)).round();

int dayHighYen(int basePriceYen) =>
    (basePriceYen * (1 + kMaxDayChangeRatio)).round();

int speakThresholdYen(int basePriceYen) {
  final yen = (basePriceYen * kSpeakMoveRatio).round();
  return yen < 1 ? 1 : yen;
}
