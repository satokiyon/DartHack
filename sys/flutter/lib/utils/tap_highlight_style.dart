import 'package:flutter/material.dart';

/// コントローラ・HUD 全体でタップ時の白ハイライト視認性と見た目を統一するヘルパー
class TapHighlightStyle {
  TapHighlightStyle._();

  /// 不透明時（opacity = 1.0）の基準ハイライト不透明度（ThemeData.highlightColor と一致）
  static const double baseHighlightAlpha = 0.25;

  /// 不透明時（opacity = 1.0）の基準スプラッシュ不透明度（ThemeData.splashColor と一致）
  static const double baseSplashAlpha = 0.15;

  /// 半透明設定時でもタップ反応を視認できるよう保証する最低係数
  static const double minOpacityFactor = 0.6;

  /// 前面オーバーレイ型（D-Pad・上下パッド・ステータス領域）のフェードアウト時間
  static const Duration fadeDuration = Duration(milliseconds: 140);

  /// 透明度に応じた実効係数（0.6〜1.0 にクランプ）
  static double effectiveFactor(double opacity) =>
      opacity.clamp(minOpacityFactor, 1.0).toDouble();

  /// タップ時の白ハイライト色（InkWell.highlightColor / 前面オーバーレイ共通）
  static Color highlightColor({double opacity = 1.0}) =>
      Colors.white.withValues(alpha: baseHighlightAlpha * effectiveFactor(opacity));

  /// タップ時の白スプラッシュ色（InkWell.splashColor 用）
  static Color splashColor({double opacity = 1.0}) =>
      Colors.white.withValues(alpha: baseSplashAlpha * effectiveFactor(opacity));
}
