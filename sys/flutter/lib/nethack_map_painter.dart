import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'nethack_screen.dart';
import 'services/font_manager.dart';

class NetHackMapPainter extends CustomPainter {
  final NetHackScreen screen;
  final ui.Image? tileImage;
  final int tileWidth;
  final int tileHeight;
  final bool useTiles;
  final bool isTransparentTileset;
  final String? fontId;

  NetHackMapPainter({
    required this.screen,
    required this.tileImage,
    required this.tileWidth,
    required this.tileHeight,
    required this.useTiles,
    this.isTransparentTileset = false,
    this.fontId,
  }) : super(repaint: screen);

  /// アスキーマップ描画用 TextPainter のインメモリキャッシュ (アスキー文字と色ごとの再生成オーバーヘッド削減)
  static final Map<String, TextPainter> _textPainterCache = {};

  @override
  void paint(Canvas canvas, Size size) {
    final cellSize = FontManager.instance.getMapCellSize(
      useTiles: useTiles,
      tileWidth: tileWidth,
      tileHeight: tileHeight,
    );
    final cellW = cellSize.width;
    final cellH = cellSize.height;

    final mapWidth = NetHackScreen.mapCols * cellW;
    final mapHeight = NetHackScreen.mapRows * cellH;

    final offsetX = (size.width - mapWidth) / 2;
    final offsetY = (size.height - mapHeight) / 2;

    if (!useTiles) {
      final mapRect = Rect.fromLTWH(offsetX, offsetY, mapWidth, mapHeight);
      canvas.drawRect(
        mapRect,
        Paint()
          ..color = const Color(0xFF111111)
          ..style = PaintingStyle.fill,
      );
      canvas.drawRect(
        mapRect,
        Paint()
          ..color = Colors.grey[800]!
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    if (useTiles && tileImage != null) {
      final cols = tileImage!.width ~/ tileWidth;

      for (int y = 0; y < NetHackScreen.mapRows; y++) {
        for (int x = 0; x < NetHackScreen.mapCols; x++) {
          final glyph = screen.mapGrid[y][x];
          final cellLeft = offsetX + x * cellW;
          final cellTop = offsetY + y * cellH;

          if (glyph.tile >= 0) {
            final destRect = Rect.fromLTWH(
              cellLeft,
              cellTop,
              cellW,
              cellH,
            );

            // 1. 背景地形タイルの描画（透過タイルセット選択時、かつ有効な背景タイルが存在する場合）
            if (isTransparentTileset && glyph.bktile >= 0 && glyph.bktile != glyph.tile) {
              final bgRow = glyph.bktile ~/ cols;
              final bgCol = glyph.bktile % cols;
              final bgSrcRect = Rect.fromLTWH(
                (bgCol * tileWidth).toDouble(),
                (bgRow * tileHeight).toDouble(),
                tileWidth.toDouble(),
                tileHeight.toDouble(),
              );
              canvas.drawImageRect(
                tileImage!,
                bgSrcRect,
                destRect,
                Paint()..isAntiAlias = false,
              );
            }

            // 2. 前面タイルの描画（アルファブレンド合成）
            final iRow = glyph.tile ~/ cols;
            final iCol = glyph.tile % cols;

            final srcRect = Rect.fromLTWH(
              (iCol * tileWidth).toDouble(),
              (iRow * tileHeight).toDouble(),
              tileWidth.toDouble(),
              tileHeight.toDouble(),
            );

            canvas.drawImageRect(
              tileImage!,
              srcRect,
              destRect,
              Paint()..isAntiAlias = false,
            );
          } else {
            _drawTextCell(canvas, glyph.char, glyph.color, x, y, cellW, cellH, offsetX, offsetY, special: glyph.special);
          }

          // 特殊マーカーの描画（ペットのハートマーク、アイテム山のプラスマーク）
          final isPet = (glyph.special & (_mgPet | _mgRidden)) != 0;
          final isPile = (glyph.special & _mgObjPile) != 0;

          if (isPet || isPile) {
            final dotSize = (cellW / 32.0 * 1.3).clamp(1.0, 3.0);

            if (isPet) {
              // ペットはタイルの右上に赤色ハートマーク
              final heartStartX = cellLeft + cellW - (heartPattern[0].length * dotSize) - 1.5;
              drawPixelPattern(
                canvas,
                heartPattern,
                heartStartX,
                cellTop + 1.5,
                dotSize,
                const Color(0xFFFF2222),
              );
            }

            if (isPile) {
              // アイテム山はタイルの左上に緑色プラスマーク（ペットと重なっても干渉しない）
              drawPixelPattern(
                canvas,
                pilePattern,
                cellLeft + 1.5,
                cellTop + 1.5,
                dotSize,
                const Color(0xFF00FF44),
              );
            }
          }
        }
      }
    } else {
      for (int y = 0; y < NetHackScreen.mapRows; y++) {
        for (int x = 0; x < NetHackScreen.mapCols; x++) {
          final glyph = screen.mapGrid[y][x];
          _drawTextCell(canvas, glyph.char, glyph.color, x, y, cellW, cellH, offsetX, offsetY, special: glyph.special);
        }
      }
    }

    final cursorRect = Rect.fromLTWH(
      offsetX + screen.cursorX * cellW,
      offsetY + screen.cursorY * cellH,
      cellW,
      cellH,
    );
    canvas.drawRect(
      cursorRect,
      Paint()
        ..color = Colors.yellow.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  // 特殊グリフフラグ定数
  static const int mgPet = 0x00010;
  static const int mgRidden = 0x00020;
  static const int mgObjPile = 0x00080;
  static const int _mgPet = mgPet;
  static const int _mgRidden = mgRidden;
  static const int _mgObjPile = mgObjPile;

  // 本家NetHack Qt準拠のペットマーカー（ハートマーク）ドットパターン（7x7）
  static const List<List<int>> heartPattern = [
    [0, 1, 1, 0, 1, 1, 0],
    [1, 1, 1, 1, 1, 1, 1],
    [1, 1, 1, 1, 1, 1, 1],
    [1, 1, 1, 1, 1, 1, 1],
    [0, 1, 1, 1, 1, 1, 0],
    [0, 0, 1, 1, 1, 0, 0],
    [0, 0, 0, 1, 0, 0, 0],
  ];

  // 本家NetHack Qt準拠のアイテム山マーカー（プラスマーク）ドットパターン（5x5）
  static const List<List<int>> pilePattern = [
    [0, 0, 1, 0, 0],
    [0, 0, 1, 0, 0],
    [1, 1, 1, 1, 1],
    [0, 0, 1, 0, 0],
    [0, 0, 1, 0, 0],
  ];

  // ピクセルアートパターンの描画ヘルパー（黒の輪郭シャドウ付きで高視認性）
  static void drawPixelPattern(
    Canvas canvas,
    List<List<int>> pattern,
    double startX,
    double startY,
    double dotSize,
    Color color,
  ) {
    final shadowPaint = Paint()..color = const Color(0xCC000000);
    final mainPaint = Paint()..color = color;

    // 黒縁取りシャドウ（周囲0.5px拡張）
    for (int r = 0; r < pattern.length; r++) {
      for (int c = 0; c < pattern[r].length; c++) {
        if (pattern[r][c] != 0) {
          final px = startX + c * dotSize;
          final py = startY + r * dotSize;
          canvas.drawRect(
            Rect.fromLTWH(px - 0.5, py - 0.5, dotSize + 1.0, dotSize + 1.0),
            shadowPaint,
          );
        }
      }
    }

    // メイン色
    for (int r = 0; r < pattern.length; r++) {
      for (int c = 0; c < pattern[r].length; c++) {
        if (pattern[r][c] != 0) {
          final px = startX + c * dotSize;
          final py = startY + r * dotSize;
          canvas.drawRect(
            Rect.fromLTWH(px, py, dotSize, dotSize),
            mainPaint,
          );
        }
      }
    }
  }

  void _drawTextCell(
    Canvas canvas,
    String char,
    int colorVal,
    int x,
    int y,
    double cellW,
    double cellH,
    double offsetX,
    double offsetY, {
    int special = 0,
  }) {
    if (char == ' ' || char.isEmpty) return;

    final cellLeft = offsetX + x * cellW;
    final cellTop = offsetY + y * cellH;

    final isPet = (special & (_mgPet | _mgRidden)) != 0;
    final isPile = (special & _mgObjPile) != 0;

    // テキストモードでのハイライト表示
    if (isPet) {
      // ペットは反転表示（明灰色背景）
      canvas.drawRect(
        Rect.fromLTWH(cellLeft, cellTop, cellW, cellH),
        Paint()..color = const Color(0xFFDDDDDD),
      );
    } else if (isPile) {
      // アイテム山は下部に緑色の目印線を描画
      canvas.drawRect(
        Rect.fromLTWH(cellLeft, cellTop + cellH - 2.0, cellW, 2.0),
        Paint()..color = const Color(0xFF00FF44),
      );
    }

    Color textColor;
    if (isPet) {
      textColor = Colors.black; // 反転背景なので文字色は黒
    } else {
      textColor = colorVal != 0 ? Color(colorVal | 0xFF000000) : Colors.white;
    }

    final activeFontId = fontId ?? FontManager.instance.getSelectedFont(FontTarget.map).id;
    final cacheKey = '$char|${textColor.toARGB32()}|$isPet|$cellH|$activeFontId';

    var textPainter = _textPainterCache[cacheKey];
    if (textPainter == null) {
      final textStyle = FontManager.instance.getStyle(
        FontTarget.map,
        fontSize: cellH * 0.95,
        color: textColor,
        fontWeight: FontWeight.normal,
      );
      textPainter = TextPainter(
        text: TextSpan(text: char, style: textStyle),
        strutStyle: StrutStyle(
          fontSize: cellH * 0.95,
          height: 1.0,
          forceStrutHeight: true,
        ),
        textDirection: TextDirection.ltr,
      );
      textPainter.layout();

      if (_textPainterCache.length >= 512) {
        final oldestKey = _textPainterCache.keys.first;
        _textPainterCache.remove(oldestKey)?.dispose();
      }
      _textPainterCache[cacheKey] = textPainter;
    }

    textPainter.paint(
      canvas,
      Offset(
        cellLeft + (cellW - textPainter.width) / 2,
        cellTop + (cellH - textPainter.height) / 2,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant NetHackMapPainter oldDelegate) {
    return oldDelegate.screen != screen ||
           oldDelegate.tileImage != tileImage ||
           oldDelegate.useTiles != useTiles ||
           oldDelegate.isTransparentTileset != isTransparentTileset ||
           oldDelegate.tileWidth != tileWidth ||
           oldDelegate.tileHeight != tileHeight ||
           oldDelegate.fontId != fontId;
  }
}
