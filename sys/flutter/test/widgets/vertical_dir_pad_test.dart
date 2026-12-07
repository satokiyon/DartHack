import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/nethack_dpad.dart';

void main() {
  group('NetHackVerticalDirPad 仕様検証テスト', () {
    testWidgets('< と > が上下に D-Pad と同じフォント設定で表示され、タップで各コールバックが呼ばれること',
        (tester) async {
      int upCount = 0;
      int downCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NetHackVerticalDirPad(
                onUpPress: () => upCount++,
                onDownPress: () => downCount++,
              ),
            ),
          ),
        ),
      );

      final upTextFinder = find.text('<');
      final downTextFinder = find.text('>');
      expect(upTextFinder, findsOneWidget);
      expect(downTextFinder, findsOneWidget);

      // D-Pad と同一のフォントサイズ (14) ・太字 (bold) であること
      final upText = tester.widget<Text>(upTextFinder);
      final downText = tester.widget<Text>(downTextFinder);
      expect(upText.style?.fontSize, 14);
      expect(upText.style?.fontWeight, FontWeight.bold);
      expect(downText.style?.fontSize, 14);
      expect(downText.style?.fontWeight, FontWeight.bold);

      // '<' は上段、'>' は下段に配置されていること
      final upRect = tester.getRect(find.byKey(const ValueKey<String>('vertical_dir_pad_up')));
      final downRect = tester.getRect(find.byKey(const ValueKey<String>('vertical_dir_pad_down')));
      expect(upRect.bottom, lessThan(downRect.top));

      // '<' タップ
      await tester.tap(find.byKey(const ValueKey<String>('vertical_dir_pad_up')));
      await tester.pump();
      expect(upCount, 1);
      expect(downCount, 0);

      // '>' タップ
      await tester.tap(find.byKey(const ValueKey<String>('vertical_dir_pad_down')));
      await tester.pump();
      expect(upCount, 1);
      expect(downCount, 1);

      // 中段の空白エリアをタップしても誤発火しないこと
      final center = tester.getCenter(find.byType(NetHackVerticalDirPad));
      await tester.tapAt(center);
      await tester.pump();
      expect(upCount, 1);
      expect(downCount, 1);
    });

    testWidgets('Axis.horizontal（狭幅フォールバック横並び）で左に <・右に > が並びタップが正しく動作すること',
        (tester) async {
      int upCount = 0;
      int downCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NetHackVerticalDirPad(
                axis: Axis.horizontal,
                onUpPress: () => upCount++,
                onDownPress: () => downCount++,
              ),
            ),
          ),
        ),
      );

      final padRect = tester.getRect(find.byType(NetHackVerticalDirPad));
      expect(padRect.width, 150.0);
      expect(padRect.height, 50.0);

      final upRect = tester.getRect(find.byKey(const ValueKey<String>('vertical_dir_pad_up')));
      final downRect = tester.getRect(find.byKey(const ValueKey<String>('vertical_dir_pad_down')));
      // 左に '<'、右に '>' が配置され中央が空いていること
      expect(upRect.right, lessThan(downRect.left));

      await tester.tap(find.byKey(const ValueKey<String>('vertical_dir_pad_up')));
      await tester.tap(find.byKey(const ValueKey<String>('vertical_dir_pad_down')));
      await tester.pump();
      expect(upCount, 1);
      expect(downCount, 1);

      // 中央の空白エリアは誤発火しないこと
      await tester.tapAt(tester.getCenter(find.byType(NetHackVerticalDirPad)));
      await tester.pump();
      expect(upCount, 1);
      expect(downCount, 1);
    });
  });
}
