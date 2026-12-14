import 'package:darthack/main.dart' show shouldSkipExitDialogBeforeMainGame;
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('shouldSkipExitDialogBeforeMainGame', () {
    test('本編開始前の空メッセージは終了ダイアログを省略する', () {
      expect(
        shouldSkipExitDialogBeforeMainGame(
          isMainGameStarted: false,
          exitMessage: '',
        ),
        isTrue,
      );
      expect(
        shouldSkipExitDialogBeforeMainGame(
          isMainGameStarted: false,
          exitMessage: '   ',
        ),
        isTrue,
      );
    });

    test('本編開始前の "bye" メッセージは終了ダイアログを省略する', () {
      expect(
        shouldSkipExitDialogBeforeMainGame(
          isMainGameStarted: false,
          exitMessage: 'bye',
        ),
        isTrue,
      );
      expect(
        shouldSkipExitDialogBeforeMainGame(
          isMainGameStarted: false,
          exitMessage: ' bye \n',
        ),
        isTrue,
      );
    });

    test('本編開始前でも破損セーブ等のエラーメッセージがある場合はダイアログを表示する', () {
      expect(
        shouldSkipExitDialogBeforeMainGame(
          isMainGameStarted: false,
          exitMessage: 'セーブデータの復元に失敗したため破損データを削除しました。',
        ),
        isFalse,
      );
      expect(
        shouldSkipExitDialogBeforeMainGame(
          isMainGameStarted: false,
          exitMessage: 'Failed to restore save file.',
        ),
        isFalse,
      );
    });

    test('本編開始後は空文字・"bye" でも終了ダイアログを表示する', () {
      expect(
        shouldSkipExitDialogBeforeMainGame(
          isMainGameStarted: true,
          exitMessage: '',
        ),
        isFalse,
      );
      expect(
        shouldSkipExitDialogBeforeMainGame(
          isMainGameStarted: true,
          exitMessage: 'bye',
        ),
        isFalse,
      );
    });
  });
}
