/// ハッカソン当日の朝に、金曜日の終値へ差し替える基準価格。
const int kSumitomoBakeliteBaseYen = 7850;
const int kKioxiaBaseYen = 9623;

/// 前日比の上限。ランダムウォークはこの幅の外へ出ない。
const double kMaxDayChangeRatio = 0.03;

/// 1回の更新で動かす上限。基準価格のこの割合を超えない。
const double kMaxStepRatio = 0.001;

/// 歩み値の更新間隔。タイマーは1本だけ使う。
const Duration kQuoteUpdateInterval = Duration(seconds: 5);

/// 読み上げ間隔。開始直後に1回読んだあと、この間隔で現在値を読む。
const Duration kSpeechInterval = Duration(seconds: 30);

/// グラスのキャンバス寸法。左上が原点。
const int kCanvasWidth = 576;
const int kCanvasHeight = 360;

/// チャート画像の寸法。2銘柄分を上寄せで縦に並べる。
const int kChartWidth = 544;
const int kChartHeight = 96;
const int kChartHistoryLength = 48;
const int kPeriodHeaderHeight = 32;
const int kQuoteTextHeight = 32;
const int kQuoteBlockTop = 34;
const int kQuoteBlockStride = 132;

class StockSymbol {
  final String code;
  final String name;
  final String speechName;
  final int basePriceYen;

  const StockSymbol({
    required this.code,
    required this.name,
    required this.speechName,
    required this.basePriceYen,
  });
}

const kHackathonSymbols = <StockSymbol>[
  StockSymbol(
    code: '4203',
    name: '住友ベークライト',
    speechName: 'すみともベークライト',
    basePriceYen: kSumitomoBakeliteBaseYen,
  ),
  StockSymbol(
    code: '285A',
    name: 'キオクシア',
    speechName: 'キオクシア',
    basePriceYen: kKioxiaBaseYen,
  ),
];

int dayLowYen(int basePriceYen) =>
    (basePriceYen * (1 - kMaxDayChangeRatio)).round();

int dayHighYen(int basePriceYen) =>
    (basePriceYen * (1 + kMaxDayChangeRatio)).round();

int maxStepYen(int basePriceYen) {
  final yen = (basePriceYen * kMaxStepRatio).floor();
  return yen < 1 ? 1 : yen;
}
