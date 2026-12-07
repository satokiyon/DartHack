import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/utils/text_insert_helper.dart';

void main() {
  group('insertTextAtCursor 単体テスト', () {
    test('空の入力欄に ^ と M- を挿入できること', () {
      final controller = TextEditingController();
      addTearDown(controller.dispose);

      insertTextAtCursor(controller, '^');
      expect(controller.text, '^');
      expect(controller.selection, const TextSelection.collapsed(offset: 1));

      insertTextAtCursor(controller, 'M-');
      expect(controller.text, '^M-');
      expect(controller.selection, const TextSelection.collapsed(offset: 3));
    });

    test('カーソル途中の位置に挿入され、カーソルが挿入直後へ移動すること', () {
      final controller = TextEditingController.fromValue(
        const TextEditingValue(
          text: 'p',
          selection: TextSelection.collapsed(offset: 0),
        ),
      );
      addTearDown(controller.dispose);

      insertTextAtCursor(controller, 'M-');
      expect(controller.text, 'M-p');
      expect(controller.selection, const TextSelection.collapsed(offset: 2));
    });

    test('選択範囲がある場合は選択部分を置換すること', () {
      final controller = TextEditingController.fromValue(
        const TextEditingValue(
          text: 'abc',
          selection: TextSelection(baseOffset: 0, extentOffset: 2),
        ),
      );
      addTearDown(controller.dispose);

      insertTextAtCursor(controller, '^');
      expect(controller.text, '^c');
      expect(controller.selection, const TextSelection.collapsed(offset: 1));
    });

    test('カーソル位置が未確定の場合は末尾に追記されること', () {
      final controller = TextEditingController(text: 'x');
      addTearDown(controller.dispose);
      expect(controller.selection.isValid, isFalse);

      insertTextAtCursor(controller, 'M-');
      expect(controller.text, 'xM-');
      expect(controller.selection, const TextSelection.collapsed(offset: 3));
    });

    test('prependSpaceIfNeeded: true のとき直前が非空白なら半角スペースを1つ補うこと', () {
      final controller = TextEditingController.fromValue(
        const TextEditingValue(
          text: 'i a',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      addTearDown(controller.dispose);

      // 直前が非空白 'a' なので先頭にスペースを補う（後ろには入れない）
      insertTextAtCursor(controller, 'M-', prependSpaceIfNeeded: true);
      expect(controller.text, 'i a M-');
      expect(controller.selection, const TextSelection.collapsed(offset: 6));

      // 直前が空白のとき（単語の先頭にカーソルがあるとき）はスペースを補わない
      controller.value = const TextEditingValue(
        text: 'i p',
        selection: TextSelection.collapsed(offset: 2),
      );
      insertTextAtCursor(controller, '^', prependSpaceIfNeeded: true);
      expect(controller.text, 'i ^p');
      expect(controller.selection, const TextSelection.collapsed(offset: 3));

      // テキスト先頭ではスペースを補わない
      controller.value = const TextEditingValue(
        text: 'p',
        selection: TextSelection.collapsed(offset: 0),
      );
      insertTextAtCursor(controller, 'M-', prependSpaceIfNeeded: true);
      expect(controller.text, 'M-p');
      expect(controller.selection, const TextSelection.collapsed(offset: 2));

      // カーソル未確定・末尾非空白でも先頭にスペースを補う
      final controller2 = TextEditingController(text: 'i d');
      addTearDown(controller2.dispose);
      insertTextAtCursor(controller2, '^', prependSpaceIfNeeded: true);
      expect(controller2.text, 'i d ^');
      expect(controller2.selection, const TextSelection.collapsed(offset: 5));
    });

    test('選択範囲が文字列長を超えていても clamp により RangeError を起こさないこと', () {
      final controller = TextEditingController.fromValue(
        const TextEditingValue(
          text: 'ab',
          selection: TextSelection(baseOffset: 1, extentOffset: 10),
        ),
      );
      addTearDown(controller.dispose);

      insertTextAtCursor(controller, 'M-');
      expect(controller.text, 'aM-');
      expect(controller.selection, const TextSelection.collapsed(offset: 3));
    });
  });
}
