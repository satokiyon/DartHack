/// 方向入力プロンプト時の `<` / `>` パッドの配置位置
enum VerticalDirPadPlacement {
  /// D-Pad の右側（左配置 D-Pad の画面内側）に縦並び
  sideRight,

  /// D-Pad の左側（右配置 D-Pad の画面内側）に縦並び
  sideLeft,

  /// D-Pad の上側（下配置 D-Pad の画面内側）に横並び（横幅不足時のフォールバック）
  above,

  /// D-Pad の下側（上配置 D-Pad の画面内側）に横並び（横幅不足時のフォールバック）
  below,
}

/// 方向入力プロンプトの判定・解除・`<` / `>` パッド配置計算を担う純関数ユーティリティ。
class DirectionPromptHelper {
  const DirectionPromptHelper._();

  static const Set<int> _directionClearKeyCodes = {
    27, // Esc
    60, // '<'
    62, // '>'
    46, // '.'
    // vi 8方向キー (y, u, h, j, k, l, b, n)
    121, 117, 104, 106, 107, 108, 98, 110,
    // テンキー 8方向 + 中央 (1..9)
    49, 50, 51, 52, 53, 54, 55, 56, 57,
  };

  /// C コアのメッセージ行が「方向入力プロンプト」または
  /// `cmdassist` による無効方向ガイド文言であるかを判定する。
  static bool isDirectionPromptText(String text) {
    final lower = text.toLowerCase();
    return lower.contains('what direction') ||
        lower.contains('which direction') ||
        lower.contains('valid direction keys') ||
        lower.contains('strange direction') ||
        text.contains('どの方向') ||
        text.contains('どちらの方向') ||
        text.contains('無効な方向キー') ||
        text.contains('有効な方向キー');
  }

  /// 方向入力プロンプト中に送信されたキーコードにより、
  /// プロンプト状態（`_isDirectionPromptActive`）を解除すべきかを判定する。
  static bool shouldClearDirectionPromptOnKey(int keyCode) {
    return _directionClearKeyCodes.contains(keyCode);
  }

  /// 画面幅・D-Pad配置・ショートカット配置・拡大率から、
  /// `<` / `>` ボタンの最適な配置（横並び/縦並び・内側方向）を決定する。
  static VerticalDirPadPlacement resolveVerticalDirPadPlacement({
    required double screenWidth,
    required double statusLeftOffset,
    required double statusRightOffset,
    required double sideMargin,
    required double horizontalCmdOffset,
    required String dpadPosition,
    required String shortcutPosition,
    required double dpadScale,
    required double shortcutScale,
  }) {
    final double dpadBoxSize = 150.0 * dpadScale;
    final double gap = 4.0 * dpadScale;
    final double requiredSideWidth = 50.0 * dpadScale + gap;

    final bool dpadOnRight = dpadPosition.endsWith('right');
    final bool dpadOnTop = dpadPosition.startsWith('top');
    final bool isDifferentSide =
        dpadPosition.endsWith('left') != shortcutPosition.endsWith('left');

    final double availableInnerWidth = isDifferentSide
        ? (screenWidth -
            statusLeftOffset -
            statusRightOffset -
            sideMargin * 2 -
            horizontalCmdOffset -
            dpadBoxSize -
            (150.0 * shortcutScale))
        : (screenWidth -
            statusLeftOffset -
            statusRightOffset -
            sideMargin * 2 -
            horizontalCmdOffset -
            dpadBoxSize);

    if (availableInnerWidth >= requiredSideWidth) {
      return dpadOnRight
          ? VerticalDirPadPlacement.sideLeft
          : VerticalDirPadPlacement.sideRight;
    }

    return dpadOnTop
        ? VerticalDirPadPlacement.below
        : VerticalDirPadPlacement.above;
  }
}
