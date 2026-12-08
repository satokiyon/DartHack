import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/nethack_screen.dart';

void main() {
  group('NetHackScreen MORE lifecycle tests', () {
    const messageWinId = 1;
    const statusWinId = 2;
    const mapWinId = 3;

    test('displayWindow(WIN_MESSAGE, true/false) toggles isMoreActive and notifies', () {
      final screen = NetHackScreen();
      screen.createWindow(messageWinId, NetHackScreen.nhwMessage);

      int notifyCount = 0;
      screen.addListener(() => notifyCount++);

      // ブロッキング表示開始で true になる
      screen.displayWindow(messageWinId, true);
      expect(screen.isMoreActive, isTrue);
      expect(notifyCount, 1);

      // 同じ true を再受信しても冗長な通知は発生しない
      screen.displayWindow(messageWinId, true);
      expect(screen.isMoreActive, isTrue);
      expect(notifyCount, 1);

      // C 側ブロッキング終了同期 (blocking=false) で false に戻る
      screen.displayWindow(messageWinId, false);
      expect(screen.isMoreActive, isFalse);
      expect(notifyCount, 2);

      // 既に false のときに false を受信しても冗長な通知は発生しない
      screen.displayWindow(messageWinId, false);
      expect(screen.isMoreActive, isFalse);
      expect(notifyCount, 2);
    });

    test('clearWindow / createWindow / destroyWindow on WIN_MESSAGE reset isMoreActive', () {
      final screen = NetHackScreen();
      screen.createWindow(messageWinId, NetHackScreen.nhwMessage);

      screen.displayWindow(messageWinId, true);
      expect(screen.isMoreActive, isTrue);

      screen.clearWindow(messageWinId);
      expect(screen.isMoreActive, isFalse);

      screen.displayWindow(messageWinId, true);
      expect(screen.isMoreActive, isTrue);

      screen.createWindow(messageWinId, NetHackScreen.nhwMessage);
      expect(screen.isMoreActive, isFalse);

      screen.displayWindow(messageWinId, true);
      expect(screen.isMoreActive, isTrue);

      screen.destroyWindow(messageWinId);
      expect(screen.isMoreActive, isFalse);
    });

    test('displayWindow on WIN_MAP / WIN_STATUS does not affect isMoreActive', () {
      final screen = NetHackScreen();
      screen.createWindow(messageWinId, NetHackScreen.nhwMessage);
      screen.createWindow(statusWinId, NetHackScreen.nhwStatus);
      screen.createWindow(mapWinId, NetHackScreen.nhwMap);

      screen.displayWindow(messageWinId, true);
      expect(screen.isMoreActive, isTrue);

      screen.displayWindow(mapWinId, false);
      screen.displayWindow(statusWinId, false);
      expect(screen.isMoreActive, isTrue);
    });
  });
}
