import 'dart:typed_data';

import 'stock_catalog.dart';

/// グラス向けの1画素1バイト・左上から行優先の折れ線チャート。
/// 3bit表示でも線が消えないよう、背景0・塗り128・線と枠は255だけを使う。
Uint8List renderQuoteChart({
  required List<int> prices,
  required int basePriceYen,
  int width = kChartWidth,
  int height = kChartHeight,
}) {
  final pixels = Uint8List(width * height);
  if (width <= 2 || height <= 2) return pixels;

  const background = 0;
  const fill = 128;
  const line = 255;
  pixels.fillRange(0, pixels.length, background);

  for (var x = 0; x < width; x++) {
    _plot(pixels, width, height, x, 0, line);
    _plot(pixels, width, height, x, height - 1, line);
  }
  for (var y = 0; y < height; y++) {
    _plot(pixels, width, height, 0, y, line);
    _plot(pixels, width, height, width - 1, y, line);
  }

  final series = prices.isEmpty ? <int>[basePriceYen] : prices;
  var minPrice = series.first;
  var maxPrice = series.first;
  for (final price in series) {
    if (price < minPrice) minPrice = price;
    if (price > maxPrice) maxPrice = price;
  }
  if (basePriceYen < minPrice) minPrice = basePriceYen;
  if (basePriceYen > maxPrice) maxPrice = basePriceYen;
  if (minPrice == maxPrice) {
    minPrice -= 1;
    maxPrice += 1;
  }

  int yFor(int price) {
    final usable = height - 7;
    final ratio = (price - minPrice) / (maxPrice - minPrice);
    return (height - 4 - (ratio * usable)).round().clamp(3, height - 4);
  }

  OffsetPoint pointAt(int index) {
    final x =
        series.length == 1
            ? width ~/ 2
            : 2 + ((width - 5) * index / (series.length - 1)).round();
    return OffsetPoint(x, yFor(series[index]));
  }

  final points = [for (var i = 0; i < series.length; i++) pointAt(i)];
  for (var i = 1; i < points.length; i++) {
    _fillUnderLine(pixels, width, height, points[i - 1], points[i], fill);
  }
  if (points.length == 1) {
    _fillUnderLine(pixels, width, height, points.first, points.first, fill);
  }

  final baseY = yFor(basePriceYen);
  for (var x = 2; x < width - 2; x += 6) {
    _plot(pixels, width, height, x, baseY, line);
    _plot(pixels, width, height, x + 1, baseY, line);
  }

  var previous = points.first;
  _plotThick(pixels, width, height, previous.x, previous.y, line);
  for (var i = 1; i < points.length; i++) {
    _drawThickLine(pixels, width, height, previous, points[i], line);
    previous = points[i];
  }
  return pixels;
}

class OffsetPoint {
  final int x;
  final int y;
  const OffsetPoint(this.x, this.y);
}

void _plot(Uint8List pixels, int width, int height, int x, int y, int value) {
  if (x < 0 || y < 0 || x >= width || y >= height) return;
  pixels[y * width + x] = value;
}

void _plotThick(
  Uint8List pixels,
  int width,
  int height,
  int x,
  int y,
  int value,
) {
  for (var dy = -1; dy <= 1; dy++) {
    for (var dx = -1; dx <= 1; dx++) {
      _plot(pixels, width, height, x + dx, y + dy, value);
    }
  }
}

void _drawThickLine(
  Uint8List pixels,
  int width,
  int height,
  OffsetPoint from,
  OffsetPoint to,
  int value,
) {
  var x0 = from.x;
  var y0 = from.y;
  final x1 = to.x;
  final y1 = to.y;
  final dx = (x1 - x0).abs();
  final dy = -(y1 - y0).abs();
  final sx = x0 < x1 ? 1 : -1;
  final sy = y0 < y1 ? 1 : -1;
  var err = dx + dy;
  while (true) {
    _plotThick(pixels, width, height, x0, y0, value);
    if (x0 == x1 && y0 == y1) break;
    final e2 = 2 * err;
    if (e2 >= dy) {
      err += dy;
      x0 += sx;
    }
    if (e2 <= dx) {
      err += dx;
      y0 += sy;
    }
  }
}

void _fillUnderLine(
  Uint8List pixels,
  int width,
  int height,
  OffsetPoint from,
  OffsetPoint to,
  int value,
) {
  final left = from.x < to.x ? from : to;
  final right = from.x < to.x ? to : from;
  final span = (right.x - left.x).clamp(1, width);
  for (var x = left.x; x <= right.x; x++) {
    final t = (x - left.x) / span;
    final y = (left.y + (right.y - left.y) * t).round();
    for (var fillY = y; fillY < height - 1; fillY++) {
      final index = fillY * width + x;
      if (x <= 0 || x >= width - 1 || fillY <= 0 || fillY >= height) continue;
      if (pixels[index] == 0) pixels[index] = value;
    }
  }
}
