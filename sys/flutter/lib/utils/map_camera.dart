import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// マップ固定モード（Fixed Map Mode）における 1 軸分のカメラ平行移動量および
/// 全体表示フィット倍率を算出する純粋計算クラス。
///
/// 座標系: screen = canvas * scale + t
/// （キャンバス上の座標 canvas に scale を掛け、平行移動量 t を加えたものが画面座標 screen となる）
class MapCamera {
  /// カメラ追従モードのプラットフォーム別デフォルト値。
  /// Windows 版はマップ固定 (`'fixed'`)、それ以外は常時センタリング (`'center'`)。
  static String defaultFollowMode({bool? isWindows}) {
    final win = isWindows ?? (!kIsWeb && Platform.isWindows);
    return win ? 'fixed' : 'center';
  }

  /// スクロールマージンのプラットフォーム別デフォルト値。
  /// Windows 版は 5、それ以外は 3。
  static int defaultScrollMargin({bool? isWindows}) {
    final win = isWindows ?? (!kIsWeb && Platform.isWindows);
    return win ? 5 : 3;
  }

  /// スクロール量のプラットフォーム別デフォルト値。
  /// Windows 版は 5、それ以外は 3。
  static int defaultScrollAmount({bool? isWindows}) {
    final win = isWindows ?? (!kIsWeb && Platform.isWindows);
    return win ? 5 : 3;
  }
  /// 1 軸分の新しい平行移動量 `t` を算出する。
  ///
  /// [viewStart]: 実効ビューポートの開始座標（X軸なら left, Y軸なら top）
  /// [viewSize]: 実効ビューポートの幅または高さ
  /// [mapStart]: 4000x3000 キャンバス内でのマップ開始オフセット (mapOffsetX または mapOffsetY)
  /// [mapCells]: マップ全体のセル数（横なら 80, 縦なら 21）
  /// [cell]: セルの基準寸法（倍率前のセル幅またはセル高さ）
  /// [scale]: 現在のズーム倍率
  /// [focus]: 追従対象（主人公またはカーソル）のセル座標（0 起点）
  /// [currentT]: 現在のカメラ平行移動量 `t` (Matrix4 の translation 成分)
  /// [margin]: 画面端からスクロールを開始するマス数（scroll_margin）
  /// [amount]: 端に達したときに余分にスクロールするマス数（scroll_amount）
  /// [force]: 階層移動や設定変更などによる強制再配置フラグ
  static double computeAxis({
    required double viewStart,
    required double viewSize,
    required double mapStart,
    required int mapCells,
    required double cell,
    required double scale,
    required int focus,
    required double currentT,
    required int margin,
    required int amount,
    required bool force,
  }) {
    final cs = cell * scale;
    if (cs <= 0.0 || viewSize <= 0.0) return currentT;

    final scaledMap = mapCells * cs;

    // 1) 軸方向にマップ全体が実効ビューポート内に収まる場合: マップ全体を実効ビューポート中央に固定
    if (scaledMap <= viewSize) {
      final centerT = viewStart + (viewSize - scaledMap) / 2.0 - mapStart * scale;
      return centerT;
    }

    // 2) 現在の表示枠における開始セル位置（pos: 浮動小数セル座標）と、画面に表示できるセル数（page）
    final page = viewSize / cs;
    // screenX = (mapStart + cellX * cell) * scale + t = viewStart
    // cellX = (viewStart - t) / (cell * scale) - mapStart / cell
    final pos = (viewStart - currentT) / cs - (mapStart / cell);

    // フォーカスが画面枠外にはみ出ているか？
    final outOfView = focus < pos || focus + 1 > pos + page;
    // フォーカスが scroll_margin 以内に触れているか？
    final hitMargin = focus < pos + margin || focus + 1 > pos + page - margin;

    // 強制再配置でなく、かつ画面外でもマージン接触でもない場合は現在のカメラ位置を維持（動かさない）
    if (!force && !outOfView && !hitMargin) {
      return currentT;
    }

    // 3) NetHack 本家 win32 (mhmap.c) と同等の再配置式:
    // mcam = margin + amount - 1
    final mcam = margin + amount - 1;
    double newPos;

    if (page <= 2 * mcam) {
      // 表示できるセル数が 2 * mcam 以下の狭い画面の場合は、主人公/カーソルを画面中央に寄せる
      newPos = focus + 0.5 - (page / 2.0);
    } else if (focus < pos + (page / 2.0)) {
      // 左側（上側）のマージンに達した場合は、端から mcam だけ内側に来るように配置
      newPos = (focus - mcam).toDouble();
    } else {
      // 右側（下側）のマージンに達した場合は、端から mcam だけ内側に来るように配置
      newPos = (focus + 1.0) - page + mcam;
    }

    // 4) マップの有効範囲 (0 .. mapCells - page) の外側を過剰に映さないようにクランプ
    final maxPos = mapCells - page;
    if (maxPos > 0) {
      newPos = newPos.clamp(0.0, maxPos);
    } else {
      newPos = 0.0;
    }

    return viewStart - (mapStart / cell + newPos) * cs;
  }

  /// マップ全体（80x21）が実効ビューポートに完全に収まる最適なフィット倍率を算出する。
  static double fitScale({
    required Size viewportSize,
    required double mapWidth,
    required double mapHeight,
  }) {
    if (mapWidth <= 0 || mapHeight <= 0 || viewportSize.width <= 0 || viewportSize.height <= 0) {
      return 1.0;
    }
    final scaleX = viewportSize.width / mapWidth;
    final scaleY = viewportSize.height / mapHeight;
    return math.min(scaleX, scaleY);
  }

  /// カメラ移動をアニメーション補間すべきか判定する純粋関数。
  ///
  /// 強制再配置（階層移動・設定変更・初回起動）、位置指定/Farlookモード（getposInp）、
  /// またはチェビシェフ距離 3 以上の大移動（テレポート等）の場合は false（即時反映）を返す。
  static bool shouldAnimateFollow({
    required bool force,
    required bool isTargetingMode,
    required int prevX,
    required int prevY,
    required int nextX,
    required int nextY,
  }) {
    if (force || isTargetingMode) return false;
    if (prevX < 0 || prevY < 0 || nextX < 0 || nextY < 0) return false;
    final dx = (nextX - prevX).abs();
    final dy = (nextY - prevY).abs();
    return dx <= 2 && dy <= 2;
  }

  /// 進行中のカメラアニメーションの目標座標と新規目標座標が実質同一かどうか判定する。
  /// cliparound → curs → request_input の連続到着で進行中補間が中断されるのを防ぐ。
  static bool isSameTarget(
    double currentTargetTx,
    double currentTargetTy,
    double nextTargetTx,
    double nextTargetTy, {
    double epsilon = 0.5,
  }) {
    return (currentTargetTx - nextTargetTx).abs() < epsilon &&
        (currentTargetTy - nextTargetTy).abs() < epsilon;
  }

  /// 2D 変換行列から Z 軸成分に左右されない実際の X/Y ズーム倍率を抽出する。
  ///
  /// `Matrix4.getMaxScaleOnAxis()` は Z 軸スケール（storage[10]）も含むため、
  /// Z 軸が 1.0 の行列で縮小（scale < 1.0）していると 1.0 を返してしまう。
  /// 本ヘルパーは X 軸の 2D 基底ベクトル長から安全にズーム倍率を取得する。
  static double extractScale(Matrix4 matrix) {
    final s = matrix.storage;
    return math.sqrt(s[0] * s[0] + s[1] * s[1]);
  }

  /// `InteractiveViewer` と整合する等方スケール＋2D 平行移動の `Matrix4` を構築する。
  ///
  /// Z 軸（storage[10]）にも `scale` を設定することで、`InteractiveViewer` 内部の
  /// `getMaxScaleOnAxis()` による縮小倍率の誤認を防止する。
  static Matrix4 buildTransform({
    required double scale,
    required double tx,
    required double ty,
  }) {
    return Matrix4(
      scale, 0.0, 0.0, 0.0,
      0.0, scale, 0.0, 0.0,
      0.0, 0.0, scale, 0.0,
      tx, ty, 0.0, 1.0,
    );
  }

  /// メイン画面の `InteractiveViewer` 全体（0..viewportSize）に現在表示されている
  /// マップ領域を、浮動小数セル座標系（0..mapCols, 0..mapRows）の矩形として算出する。
  ///
  /// マップ領域と一切重ならない場合や引数が無効な場合は `null` を返す。
  static Rect? computeVisibleMapCellsRect({
    required Size viewportSize,
    required Matrix4 matrix,
    required double mapOffsetX,
    required double mapOffsetY,
    required double cellWidth,
    required double cellHeight,
    int mapCols = 80,
    int mapRows = 21,
  }) {
    if (viewportSize.width <= 0.0 ||
        viewportSize.height <= 0.0 ||
        cellWidth <= 0.0 ||
        cellHeight <= 0.0 ||
        mapCols <= 0 ||
        mapRows <= 0) {
      return null;
    }

    final scale = extractScale(matrix);
    if (scale <= 0.0 || !scale.isFinite) {
      return null;
    }

    final tx = matrix.storage[12];
    final ty = matrix.storage[13];

    // screen = (mapOffset + cell * cellSize) * scale + t
    // => cell = ((screen - t) / scale - mapOffset) / cellSize
    final rawLeft = ((0.0 - tx) / scale - mapOffsetX) / cellWidth;
    final rawTop = ((0.0 - ty) / scale - mapOffsetY) / cellHeight;
    final rawRight = ((viewportSize.width - tx) / scale - mapOffsetX) / cellWidth;
    final rawBottom = ((viewportSize.height - ty) / scale - mapOffsetY) / cellHeight;

    final maxCols = mapCols.toDouble();
    final maxRows = mapRows.toDouble();

    final clampedLeft = rawLeft.clamp(0.0, maxCols);
    final clampedTop = rawTop.clamp(0.0, maxRows);
    final clampedRight = rawRight.clamp(0.0, maxCols);
    final clampedBottom = rawBottom.clamp(0.0, maxRows);

    if (clampedRight <= clampedLeft || clampedBottom <= clampedTop) {
      return null;
    }

    return Rect.fromLTRB(clampedLeft, clampedTop, clampedRight, clampedBottom);
  }

  /// 指定されたマップセル座標（浮動小数）がメイン画面ビューポートの中央に来る
  /// カメラ平行移動量 `(tx, ty)` を算出する。
  static Offset computeJumpTranslation({
    required Size viewportSize,
    required double scale,
    required double mapOffsetX,
    required double mapOffsetY,
    required double cellWidth,
    required double cellHeight,
    required Offset targetCell,
  }) {
    final targetCanvasX = mapOffsetX + targetCell.dx * cellWidth;
    final targetCanvasY = mapOffsetY + targetCell.dy * cellHeight;
    final tx = (viewportSize.width / 2.0) - (targetCanvasX * scale);
    final ty = (viewportSize.height / 2.0) - (targetCanvasY * scale);
    return Offset(tx, ty);
  }
}

