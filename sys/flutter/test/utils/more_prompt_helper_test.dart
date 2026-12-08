import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/utils/more_prompt_helper.dart';

void main() {
  group('MorePromptHelper', () {
    test('isNativeMoreDismissKey recognizes Space, LF, CR, ESC only', () {
      expect(MorePromptHelper.isNativeMoreDismissKey(32), isTrue);
      expect(MorePromptHelper.isNativeMoreDismissKey(10), isTrue);
      expect(MorePromptHelper.isNativeMoreDismissKey(13), isTrue);
      expect(MorePromptHelper.isNativeMoreDismissKey(27), isTrue);

      expect(MorePromptHelper.isNativeMoreDismissKey('l'.codeUnitAt(0)), isFalse);
      expect(MorePromptHelper.isNativeMoreDismissKey('h'.codeUnitAt(0)), isFalse);
      expect(MorePromptHelper.isNativeMoreDismissKey('a'.codeUnitAt(0)), isFalse);
      expect(MorePromptHelper.isNativeMoreDismissKey(0), isFalse);
    });

    test('resolveSingleKeyForMore preserves native dismiss keys when MORE is active', () {
      for (final nativeKey in [32, 10, 13, 27]) {
        expect(
          MorePromptHelper.resolveSingleKeyForMore(
            code: nativeKey,
            isMoreActive: true,
            isMenuWindowVisible: false,
            isTextWindowVisible: false,
          ),
          nativeKey,
        );
      }
    });

    test('resolveSingleKeyForMore converts non-native keys to Space when MORE is active', () {
      for (final key in ['h', 'j', 'k', 'l', 'a', 'i', '.']) {
        expect(
          MorePromptHelper.resolveSingleKeyForMore(
            code: key.codeUnitAt(0),
            isMoreActive: true,
            isMenuWindowVisible: false,
            isTextWindowVisible: false,
          ),
          MorePromptHelper.keySpace,
        );
      }
    });

    test('does not convert or dismiss when MORE is inactive or menu/text overlay is visible', () {
      final moveKey = 'l'.codeUnitAt(0);

      expect(
        MorePromptHelper.shouldDismissMoreOnSingleKey(
          isMoreActive: false,
          isMenuWindowVisible: false,
          isTextWindowVisible: false,
        ),
        isFalse,
      );
      expect(
        MorePromptHelper.resolveSingleKeyForMore(
          code: moveKey,
          isMoreActive: false,
          isMenuWindowVisible: false,
          isTextWindowVisible: false,
        ),
        moveKey,
      );

      expect(
        MorePromptHelper.shouldDismissMoreOnSingleKey(
          isMoreActive: true,
          isMenuWindowVisible: true,
          isTextWindowVisible: false,
        ),
        isFalse,
      );
      expect(
        MorePromptHelper.resolveSingleKeyForMore(
          code: moveKey,
          isMoreActive: true,
          isMenuWindowVisible: true,
          isTextWindowVisible: false,
        ),
        moveKey,
      );

      expect(
        MorePromptHelper.shouldDismissMoreOnSingleKey(
          isMoreActive: true,
          isMenuWindowVisible: false,
          isTextWindowVisible: true,
        ),
        isFalse,
      );
      expect(
        MorePromptHelper.resolveSingleKeyForMore(
          code: moveKey,
          isMoreActive: true,
          isMenuWindowVisible: false,
          isTextWindowVisible: true,
        ),
        moveKey,
      );
    });
  });
}
