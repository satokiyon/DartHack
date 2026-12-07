import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/utils/direction_prompt_helper.dart';

void main() {
  group('DirectionPromptHelper.isDirectionInputState', () {
    test('C コア input_state が getdirInp (3) のときのみ true を返すこと', () {
      expect(
        DirectionPromptHelper.isDirectionInputState(
          DirectionPromptHelper.inputStateGetdir,
        ),
        isTrue,
      );
      expect(
        DirectionPromptHelper.isDirectionInputState(
          DirectionPromptHelper.inputStateOther,
        ),
        isFalse,
      );
      expect(
        DirectionPromptHelper.isDirectionInputState(
          DirectionPromptHelper.inputStateCommand,
        ),
        isFalse,
      );
      expect(
        DirectionPromptHelper.isDirectionInputState(
          DirectionPromptHelper.inputStateGetpos,
        ),
        isFalse,
      );
    });
  });

  group('DirectionPromptHelper.resolveVerticalDirPadPlacement', () {
    test('横幅に余裕がある場合は左右配置に応じて画面内側（sideRight / sideLeft）を返すこと', () {
      // 通常スマホ幅 412px, scale 1.0: 空き幅 = 412 - 16 - 300 = 96 >= 54
      expect(
        DirectionPromptHelper.resolveVerticalDirPadPlacement(
          screenWidth: 412,
          statusLeftOffset: 0,
          statusRightOffset: 0,
          sideMargin: 8,
          horizontalCmdOffset: 0,
          dpadPosition: 'bottom_left',
          shortcutPosition: 'bottom_right',
          dpadScale: 1.0,
          shortcutScale: 1.0,
        ),
        VerticalDirPadPlacement.sideRight,
      );

      // D-Pad とショートカットを左右入れ替えた場合は左側（画面内側）
      expect(
        DirectionPromptHelper.resolveVerticalDirPadPlacement(
          screenWidth: 412,
          statusLeftOffset: 0,
          statusRightOffset: 0,
          sideMargin: 8,
          horizontalCmdOffset: 0,
          dpadPosition: 'bottom_right',
          shortcutPosition: 'bottom_left',
          dpadScale: 1.0,
          shortcutScale: 1.0,
        ),
        VerticalDirPadPlacement.sideLeft,
      );
    });

    test('縦長・狭幅・高倍率で横幅に余裕がない場合は上側（bottom配置時）/下側（top配置時）へフォールバックすること', () {
      // 幅 360px, sideMargin 8, scale 1.0: 空き幅 = 360 - 16 - 300 = 44 < 54 -> フォールバック
      expect(
        DirectionPromptHelper.resolveVerticalDirPadPlacement(
          screenWidth: 360,
          statusLeftOffset: 0,
          statusRightOffset: 0,
          sideMargin: 8,
          horizontalCmdOffset: 0,
          dpadPosition: 'bottom_left',
          shortcutPosition: 'bottom_right',
          dpadScale: 1.0,
          shortcutScale: 1.0,
        ),
        VerticalDirPadPlacement.above,
      );

      expect(
        DirectionPromptHelper.resolveVerticalDirPadPlacement(
          screenWidth: 360,
          statusLeftOffset: 0,
          statusRightOffset: 0,
          sideMargin: 8,
          horizontalCmdOffset: 0,
          dpadPosition: 'top_right',
          shortcutPosition: 'top_left',
          dpadScale: 1.0,
          shortcutScale: 1.0,
        ),
        VerticalDirPadPlacement.below,
      );
    });

    test('ちょうど必要幅 (50*scale + 4*scale) の境界値では横配置を採用すること', () {
      // 空き幅 = 370 - 16 - 300 = 54.0 == 50*1.0 + 4*1.0
      expect(
        DirectionPromptHelper.resolveVerticalDirPadPlacement(
          screenWidth: 370,
          statusLeftOffset: 0,
          statusRightOffset: 0,
          sideMargin: 8,
          horizontalCmdOffset: 0,
          dpadPosition: 'bottom_left',
          shortcutPosition: 'bottom_right',
          dpadScale: 1.0,
          shortcutScale: 1.0,
        ),
        VerticalDirPadPlacement.sideRight,
      );
    });
  });
}
