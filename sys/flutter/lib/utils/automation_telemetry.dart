import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';

import '../nethack_screen.dart';
import '../services/font_manager.dart';

/// 自動テスト・動画撮影用テレメトリのコンパイル時有効化フラグ。
/// 通常ビルドでは false（デフォルト）となり、Tree-shaking により処理全体が除外される。
/// 有効化する場合は `--dart-define=DARTHACK_TELEMETRY=true` を指定してビルドする。
const bool kEnableAutomationTelemetry = bool.fromEnvironment(
  'DARTHACK_TELEMETRY',
  defaultValue: false,
);

/// テレメトリ出力先を指定する環境変数名。
const String kAutomationTelemetryEnvKey = 'DARTHACK_STATE_DUMP_PATH';

/// 実ピクセル座標系（devicePixelRatio 反映済み）の矩形データ。
class TelemetryRect {
  final int x;
  final int y;
  final int w;
  final int h;

  const TelemetryRect({
    required this.x,
    required this.y,
    required this.w,
    required this.h,
  });

  /// 論理座標のオフセットとサイズから実ピクセル矩形を生成する。
  factory TelemetryRect.fromLogical({
    required double left,
    required double top,
    required double width,
    required double height,
    required double devicePixelRatio,
  }) {
    final dpr = devicePixelRatio > 0 ? devicePixelRatio : 1.0;
    return TelemetryRect(
      x: (left * dpr).round(),
      y: (top * dpr).round(),
      w: (width * dpr).round(),
      h: (height * dpr).round(),
    );
  }

  Map<String, int> toJson() => {'x': x, 'y': y, 'w': w, 'h': h};
}

/// 実行環境およびコンパイル時フラグに基づいてテレメトリを書き出すヘルパー。
class AutomationTelemetry {
  AutomationTelemetry._();

  static final String? _dumpPath = kEnableAutomationTelemetry
      ? Platform.environment[kAutomationTelemetryEnvKey]
      : null;

  /// テレメトリが実際に有効（コンパイル時フラグ ON かつ環境変数設定済み）かどうか。
  static bool get isActive =>
      kEnableAutomationTelemetry && _dumpPath != null && _dumpPath!.isNotEmpty;

  /// 指定された GlobalKey の RenderBox から実画面ピクセル矩形を取得する。
  static Map<String, int>? captureKeyBounds(
    GlobalKey key,
    double devicePixelRatio,
  ) {
    if (!isActive) return null;
    final ctx = key.currentContext;
    if (ctx == null) return null;
    final renderObj = ctx.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize || !renderObj.attached) {
      return null;
    }
    final topLeft = renderObj.localToGlobal(Offset.zero);
    final size = renderObj.size;
    if (size.width <= 0 || size.height <= 0) return null;
    return TelemetryRect.fromLogical(
      left: topLeft.dx,
      top: topLeft.dy,
      width: size.width,
      height: size.height,
      devicePixelRatio: devicePixelRatio,
    ).toJson();
  }

  /// マップ描画用 CustomPaint の RenderBox から、マップセル (0,0) の実画面原点と
  /// 1 セルあたりの実画面幅・高さを算出する。
  static Map<String, dynamic>? captureMapGridTransform({
    required GlobalKey mapPaintKey,
    required double devicePixelRatio,
    required bool useTiles,
    required int tileWidth,
    required int tileHeight,
  }) {
    if (!isActive) return null;
    final ctx = mapPaintKey.currentContext;
    if (ctx == null) return null;
    final renderObj = ctx.findRenderObject();
    if (renderObj is! RenderBox || !renderObj.hasSize || !renderObj.attached) {
      return null;
    }
    final cellSize = FontManager.instance.getMapCellSize(
      useTiles: useTiles,
      tileWidth: tileWidth,
      tileHeight: tileHeight,
    );
    final mapWidth = NetHackScreen.mapCols * cellSize.width;
    final mapHeight = NetHackScreen.mapRows * cellSize.height;
    final offsetX = (renderObj.size.width - mapWidth) / 2.0;
    final offsetY = (renderObj.size.height - mapHeight) / 2.0;

    final p0 = renderObj.localToGlobal(Offset(offsetX, offsetY));
    final p1 = renderObj.localToGlobal(
      Offset(offsetX + cellSize.width, offsetY + cellSize.height),
    );
    final dpr = devicePixelRatio > 0 ? devicePixelRatio : 1.0;

    return {
      'originX': double.parse((p0.dx * dpr).toStringAsFixed(2)),
      'originY': double.parse((p0.dy * dpr).toStringAsFixed(2)),
      'cellWidthPx': double.parse(((p1.dx - p0.dx) * dpr).toStringAsFixed(2)),
      'cellHeightPx': double.parse(((p1.dy - p0.dy) * dpr).toStringAsFixed(2)),
      'devicePixelRatio': double.parse(dpr.toStringAsFixed(3)),
    };
  }

  /// テレメトリ JSON をアトミックにファイルへ書き出す。
  static void writeState(Map<String, dynamic> payload) {
    if (!isActive) return;
    final path = _dumpPath!;
    try {
      final tmpFile = File('$path.tmp');
      tmpFile.writeAsStringSync(jsonEncode(payload));
      tmpFile.renameSync(path);
    } catch (e, st) {
      debugPrint('AutomationTelemetry write failed: $e\n$st');
    }
  }
}
