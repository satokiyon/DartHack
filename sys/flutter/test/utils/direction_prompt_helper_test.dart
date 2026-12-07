import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/utils/direction_prompt_helper.dart';

void main() {
  group('DirectionPromptHelper.isDirectionPromptText', () {
    test('日英の方向プロンプトおよび cmdassist 無効方向ガイドを正しく判定すること', () {
      expect(DirectionPromptHelper.isDirectionPromptText('どの方向ですか?'), isTrue);
      expect(DirectionPromptHelper.isDirectionPromptText('どちらの方向?'), isTrue);
      expect(DirectionPromptHelper.isDirectionPromptText('無効な方向キーです!'), isTrue);
      expect(DirectionPromptHelper.isDirectionPromptText('有効な方向キーは:'), isTrue);
      expect(DirectionPromptHelper.isDirectionPromptText('In what direction?'), isTrue);
      expect(DirectionPromptHelper.isDirectionPromptText('Which direction?'), isTrue);
      expect(DirectionPromptHelper.isDirectionPromptText('What a strange direction!'), isTrue);
      expect(DirectionPromptHelper.isDirectionPromptText('Valid direction keys are:'), isTrue);

      // 通常メッセージは false
      expect(DirectionPromptHelper.isDirectionPromptText('扉を閉めた.'), isFalse);
      expect(DirectionPromptHelper.isDirectionPromptText('You close the door.'), isFalse);
    });
  });

  group('DirectionPromptHelper.shouldClearDirectionPromptOnKey', () {
    test('Esc・上下・自分・方向キーで true、無関係な文字で false を返すこと', () {
      expect(DirectionPromptHelper.shouldClearDirectionPromptOnKey(27), isTrue); // Esc
      expect(DirectionPromptHelper.shouldClearDirectionPromptOnKey('<'.codeUnitAt(0)), isTrue);
      expect(DirectionPromptHelper.shouldClearDirectionPromptOnKey('>'.codeUnitAt(0)), isTrue);
      expect(DirectionPromptHelper.shouldClearDirectionPromptOnKey('.'.codeUnitAt(0)), isTrue);
      expect(DirectionPromptHelper.shouldClearDirectionPromptOnKey('h'.codeUnitAt(0)), isTrue);
      expect(DirectionPromptHelper.shouldClearDirectionPromptOnKey('5'.codeUnitAt(0)), isTrue);

      // 無関係な文字は false
      expect(DirectionPromptHelper.shouldClearDirectionPromptOnKey('a'.codeUnitAt(0)), isFalse);
      expect(DirectionPromptHelper.shouldClearDirectionPromptOnKey('?'.codeUnitAt(0)), isFalse);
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
