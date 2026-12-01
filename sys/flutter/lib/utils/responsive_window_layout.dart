import 'dart:math' as math;
import 'package:flutter/widgets.dart';

/// 横長画面・大画面向けウィンドウ横幅最適化およびフォントサイズ連動計算の共通ユーティリティ
class ResponsiveWindowLayout {
  ResponsiveWindowLayout._();

  /// 縦長でも大画面（タブレット・幅広ウィンドウ）とみなす横幅ブレークポイント
  static const double wideScreenBreakpoint = 720.0;

  /// 実測ベースウィンドウの右側に確保する標準ゆとり幅（全角約3〜4文字分）
  static const double defaultSafetyMargin = 48.0;

  /// フォント倍率に連動した右側ゆとり幅を算出する。
  static double safetyMarginForFont(double fontScale) {
    return scaleWidthForFont(defaultSafetyMargin, fontScale);
  }

  /// 横幅の最適化および中央配置を適用すべき画面サイズかどうかを判定する。
  /// 縦長スマホ画面（width <= height かつ width < 720）では false を返し、従来の全幅表示を維持する。
  static bool shouldConstrainWidth(Size screenSize) {
    return screenSize.width > screenSize.height ||
        screenSize.width >= wideScreenBreakpoint;
  }

  /// BuildContext の MediaQuery.textScaler から実効 UI フォント倍率を算出する。
  static double effectiveUiFontScale(BuildContext context) {
    final scaled = MediaQuery.textScalerOf(context).scale(14.0);
    if (!scaled.isFinite || scaled <= 0) return 1.0;
    return scaled / 14.0;
  }

  /// フォント倍率に応じて基準幅を線形スケーリングする（極端な設定値での破綻を防ぐためクランプ付き）。
  static double scaleWidthForFont(
    double baseWidth,
    double fontScale, {
    double minScale = 0.75,
    double maxScale = 1.8,
  }) {
    final safeScale = fontScale.isFinite && fontScale > 0
        ? fontScale.clamp(minScale, maxScale)
        : 1.0;
    return baseWidth * safeScale;
  }

  /// コンテンツ実測幅ベースで、横長・大画面時のウィンドウ幅を算出する。
  /// 適用対象外（縦長スマホ等）の場合は利用可能な全幅を返す。
  static double computeConstrainedWidth({
    required Size screenSize,
    required double preferredWidth,
    required double minWidth,
    required double maxWidth,
    double outerHorizontalMargin = 32.0,
  }) {
    final available = math.max(0.0, screenSize.width - outerHorizontalMargin);
    if (!shouldConstrainWidth(screenSize)) {
      return available;
    }
    final effectiveMax = math.min(available, maxWidth);
    final effectiveMin = math.min(minWidth, effectiveMax);
    if (effectiveMax <= 0.0) return 0.0;
    return preferredWidth.clamp(effectiveMin, effectiveMax);
  }

  /// 固定上限ベース（設定画面・スコアボード・Markdown閲覧等）のウィンドウ幅を算出する。
  /// フォント倍率に応じて基準上限幅をスケーリングし、画面幅上限内に収める。
  static double computeFixedMaxWidth({
    required Size screenSize,
    required double maxWidth,
    double fontScale = 1.0,
    double outerHorizontalMargin = 32.0,
    double minFontScale = 0.75,
    double maxFontScale = 1.8,
  }) {
    final available = math.max(0.0, screenSize.width - outerHorizontalMargin);
    if (!shouldConstrainWidth(screenSize)) {
      return available;
    }
    final scaledMax = scaleWidthForFont(
      maxWidth,
      fontScale,
      minScale: minFontScale,
      maxScale: maxFontScale,
    );
    return math.min(available, scaledMax);
  }

  /// ListView 自体を画面全幅に保ったまま、コンテンツを中央配置するための左右パディングを算出する。
  /// PC プレイ時に画面端の余白上でもマウスホイールスクロールが効く利点がある。
  static EdgeInsets computeCenteredListPadding({
    required Size screenSize,
    required double maxContentWidth,
    double fontScale = 1.0,
    double baseHorizontalPadding = 0.0,
    double top = 0.0,
    double bottom = 0.0,
  }) {
    if (!shouldConstrainWidth(screenSize)) {
      return EdgeInsets.fromLTRB(
        baseHorizontalPadding,
        top,
        baseHorizontalPadding,
        bottom,
      );
    }
    final scaledMax = scaleWidthForFont(maxContentWidth, fontScale);
    final available = math.max(0.0, screenSize.width - baseHorizontalPadding * 2);
    final targetContentWidth = math.min(available, scaledMax);
    final horizontal = math.max(
      baseHorizontalPadding,
      (screenSize.width - targetContentWidth) / 2.0,
    );
    return EdgeInsets.fromLTRB(horizontal, top, horizontal, bottom);
  }

  /// 文字列群の最大描画幅を TextPainter で実測する。
  /// 行数が非常に多い場合でも高速かつ正確に最大幅を求めるため、
  /// 簡易表示幅（非 ASCII = 2、ASCII = 1）が上位の候補行を優先して実測する。
  /// [context] を指定すると DefaultTextStyle をマージし、実描画と一致するメトリクスで計測する。
  static double measureMaxLineWidth({
    required Iterable<String> lines,
    required TextStyle style,
    required TextScaler textScaler,
    BuildContext? context,
    int maxLinesToMeasure = 120,
  }) {
    final nonEmpty = <String>[];
    for (final line in lines) {
      if (line.isNotEmpty) {
        nonEmpty.add(line);
      }
    }
    if (nonEmpty.isEmpty) return 0.0;

    List<String> candidates = nonEmpty;
    if (nonEmpty.length > maxLinesToMeasure) {
      final scored = <(int, String)>[
        for (final line in nonEmpty) (_approxDisplayUnits(line), line),
      ];
      scored.sort((a, b) => b.$1.compareTo(a.$1));
      candidates = scored.take(maxLinesToMeasure).map((e) => e.$2).toList();
    }

    final effectiveStyle = context != null
        ? DefaultTextStyle.of(context).style.merge(style)
        : style;

    double maxWidth = 0.0;
    final painter = TextPainter(
      maxLines: 1,
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    );
    try {
      for (final line in candidates) {
        painter.text = TextSpan(text: line, style: effectiveStyle);
        painter.layout();
        final w = painter.width.ceilToDouble();
        if (w > maxWidth) {
          maxWidth = w;
        }
      }
    } finally {
      painter.dispose();
    }
    return maxWidth;
  }

  /// 簡易表示幅の概算（非 ASCII 文字を 2、ASCII 文字を 1 としてカウント）
  static int _approxDisplayUnits(String s) {
    int units = 0;
    for (int i = 0; i < s.length; i++) {
      units += s.codeUnitAt(i) > 0x7F ? 2 : 1;
    }
    return units;
  }
}
