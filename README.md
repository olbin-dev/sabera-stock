# SABERA 株価チャート

SABERA スマートグラスに、株価とチャートを出す Flutter アプリです。
スマホ画面でも同じ内容を確認でき、グラスの右テンプルにあるイヤーセンサーでチャート期間を切り替えられます。

リポジトリ: [https://github.com/olbin-dev/sabera-stock](https://github.com/olbin-dev/sabera-stock)

## 開発の意図

2026年12月19日（土）の SABERA ハッカソン向けに作りました。
狙いは、手元のスマホを見なくても、グラスをかけたまま株価の動きを追えることです。

当日は土曜日で東京市場が閉まっているため、最初はダミーの歩み値で表示の骨組みを作りました。
その後、実際の株価とチャートをグラスへ出し、右の柄を触るだけで期間を変えられるところまで進めています。

表示する銘柄は次の2つです。

| コード | 銘柄 |
| --- | --- |
| 4203 | 住友ベークライト |
| 285A | キオクシア |

基準価格は `lib/src/stock_catalog.dart` にあり、ハッカソン向けに金曜日の終値へ差し替えてあります。

## できること

- スマホ画面に、2銘柄の現在値・前日比・チャートを出す
- グラス接続中に **開始** を押すと、同じ内容をグラスのキャンバスへ出す
- グラス上部に `【1日】` などの期間を出す
- 右テンプル後方のイヤーセンサー操作で、`1日 → 5日 → 30日 → 1日` と切り替える
- スマホのチップ操作でも期間を切り替えられる
- 開始直後と、その後30秒ごとに現在値を読み上げる
- チャート取得に失敗したときは、仮の歩み値で表示を続ける

土曜や休場日の **1日** チャートは、直前の取引日の値動きになります。

## 使い方

1. 公式の SABERA アプリがグラスを掴んでいると、このアプリから安定して使えません。公式アプリはタスク一覧から消すだけでなく、完全に終了してください。
2. アプリを開き、**グラスを接続** から対象の SABERA を選びます。
3. **開始** を押すと、読み上げが始まり、接続中ならグラスにも表示されます。
4. グラスの表示を変えるときは、右の柄を1回触ります。2回タップや長めの接触でも切り替わります。続けて操作するときは、ひと呼吸おいてください。
5. 止めるときは **停止** を押します。

グラスがなくても、スマホ画面だけで株価とチャートは確認できます。

## 画面に出るもの

グラスのキャンバスは 576 × 360 ピクセルです。上から次の順で並べます。

1. 期間見出し（例: `【5日】 タップで切替`）
2. 住友ベークライトの株価とチャート
3. キオクシアの株価とチャート

チャートはグラスの緑表示でも線が消えないよう、背景・塗り・線のコントラストを強くしています。

## データの取得

チャートと現在値は Yahoo Finance の chart API から取ります。APIキーは不要です。

| 期間 | range | interval |
| --- | --- | --- |
| 1日 | `1d` | `5m` |
| 5日 | `5d` | `15m` |
| 30日 | `1mo` | `1d` |

取得先の例:

```text
https://query1.finance.yahoo.com/v8/finance/chart/4203.T?range=1d&interval=5m
```

値が空の足は捨てます。通信できないときは、基準価格から小さく動く仮の歩み値を使います。

## 必要なもの

- Flutter SDK
- Android 実機、または iPhone 実機
- SABERA グラス
- グラス側ファームウェア 1.2.0 以上（キャンバス表示に必要）
- Bluetooth LE

このリポジトリが使っている SDK は `sabera-app-core` 1.1.5 です。
Android の SDK は [https://sdk.sabera.glass/maven](https://sdk.sabera.glass/maven) から認証なしで取得します。

公式ドキュメント: [https://sdk.sabera.glass/](https://sdk.sabera.glass/)

## Android で動かす

```bash
flutter pub get
flutter run -d <AndroidのデバイスID>
```

デバッグ APK を作る場合:

```bash
flutter build apk --debug
```

生成物は `build/app/outputs/flutter-apk/app-debug.apk` です。

## iOS で動かす

Xcode と iPhone 実機が必要です。シミュレータではビルド確認までで、グラス接続は実機で行います。

```bash
flutter precache --ios
flutter pub get
open ios/Runner.xcworkspace
```

Xcode の Runner ターゲットで Team と Bundle Identifier を設定して実行します。

## 主なファイル

| ファイル | 役割 |
| --- | --- |
| `lib/stock_board_page.dart` | 画面、開始/停止、期間切替、グラス送信 |
| `lib/src/stock_catalog.dart` | 銘柄、基準価格、キャンバス寸法 |
| `lib/src/yahoo_chart_client.dart` | Yahoo Finance からのチャート取得 |
| `lib/src/chart_period.dart` | 1日 / 5日 / 30日 の定義 |
| `lib/src/quote_chart.dart` | グラス向けグレースケールチャート描画 |
| `lib/src/stock_feed.dart` | 表示用の株価と履歴 |
| `lib/src/quote_speaker.dart` | 日本語の読み上げ |
| `lib/src/glasses_sdk.dart` | Flutter から SDK を呼ぶ窓口 |
| `android/.../GlassesSdkPlugin.kt` | Android 側の接続・キャンバス・ジェスチャー |
| `ios/Runner/GlassesSdkPlugin.swift` | iOS 側の接続・キャンバス・ジェスチャー |

このプロジェクトは SABERA App SDK の Flutter サンプルを土台にしています。
`lib/command_page.dart` と `lib/scan_page.dart` はサンプル由来の画面で、現在の起動画面は `StockBoardPage` です。

## テスト

```bash
flutter analyze
flutter test
```

実機では、次を確認します。

- グラス一覧から対象デバイスだけを選べること
- **開始** 後にグラスへ株価とチャートが出ること
- イヤーセンサー操作で期間見出しが切り替わること
- **停止** で表示と読み上げが止まること

## 注意

- 公式 SABERA アプリとこのアプリを同時にグラスへつながないでください。表示やタップが不安定になります。
- キャンバス非対応の古いファームウェアでは、送信できてもグラスに何も出ないことがあります。
- Yahoo Finance の chart API は公開仕様が固定されていないため、取得形式が変わるとチャートが止まることがあります。
