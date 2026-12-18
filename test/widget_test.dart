import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sabera_app_sdk_flutter_sample/main.dart';

void main() {
  const methods = MethodChannel('jp.jig.glasses.sdk/glasses');
  const connectionChannel = 'jp.jig.glasses.sdk/connectionState';
  const gestureChannel = 'jp.jig.glasses.sdk/gestureEvents';
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    for (final channel in [connectionChannel, gestureChannel]) {
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(channel),
        (_) async => null,
      );
    }
  });

  tearDown(() {
    for (final channel in [methods.name, connectionChannel, gestureChannel]) {
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(channel),
        null,
      );
    }
  });

  testWidgets('基準価格をスマホ画面に出し、開始で停止に切り替わる', (tester) async {
    await tester.pumpWidget(const GlassesSdkSampleApp());
    expect(find.text('住友ベークライト 7850円 +0.00%'), findsOneWidget);
    expect(find.text('キオクシア 9623円 +0.00%'), findsOneWidget);
    expect(find.text('開始'), findsOneWidget);

    await tester.tap(find.text('開始'));
    await tester.pump();
    expect(find.text('停止'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('停止'), findsOneWidget);
    expect(find.textContaining('住友ベークライト'), findsOneWidget);
  });

  testWidgets('グラス未接続でも接続ボタンから選択ダイアログを開ける', (tester) async {
    var opened = 0;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(methods, (
      call,
    ) async {
      expect(call.method, 'showSelectionDialog');
      opened++;
      return null;
    });
    await tester.pumpWidget(const GlassesSdkSampleApp());
    await tester.tap(find.text('グラスを接続'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(find.text('住友ベークライト 7850円 +0.00%'), findsOneWidget);
  });

  testWidgets('接続エラーを画面に出す', (tester) async {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(methods, (_) async {
      throw PlatformException(code: 'SCAN_ERROR', message: 'Bluetooth is off');
    });
    await tester.pumpWidget(const GlassesSdkSampleApp());
    await tester.tap(find.text('グラスを接続'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Bluetooth is off'), findsOneWidget);
    expect(find.text('グラスを接続'), findsOneWidget);
  });
}
