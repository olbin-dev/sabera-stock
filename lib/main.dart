import 'package:flutter/material.dart';

import 'stock_board_page.dart';

void main() {
  runApp(const GlassesSdkSampleApp());
}

class GlassesSdkSampleApp extends StatelessWidget {
  const GlassesSdkSampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '株価（ダミー）',
      theme: ThemeData(
        colorSchemeSeed: Colors.blue,
        useMaterial3: true,
      ),
      home: const StockBoardPage(),
    );
  }
}
