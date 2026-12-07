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

/// 方向入力プロンプトの状態判定および `<` / `>` パッド配置計算を担う純関数ユーティリティ。
class DirectionPromptHelper {
  const DirectionPromptHelper._();

  /// C コア `enum InputState` (`include/hack.h`) に対応する定数
  static const int inputStateOther = 0;
  static const int inputStateCommand = 1;
  static const int inputStateGetpos = 2;
  static const int inputStateGetdir = 3;

  /// C コアの `program_state.input_state` が方向入力待ち (`getdirInp`) であるかを判定する。
  static bool isDirectionInputState(int inputState) {
    return inputState == inputStateGetdir;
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
