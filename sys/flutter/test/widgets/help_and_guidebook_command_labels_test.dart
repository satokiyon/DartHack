import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/l10n/app_localizations.dart';
import 'package:darthack/widgets/overlays/text_overlay.dart';
import 'package:darthack/widgets/guidebook_dialog.dart';

void main() {
  Widget wrapApp(Widget child, {Locale locale = const Locale('ja')}) {
    return MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Stack(children: [child])),
    );
  }

  group('TextOverlay のヘルプラベルバッジ表示（button_display_mode 連動）', () {
    final jpHelpLines = [
      '移動コマンド:',
      'y k u   7 8 9',
      '一般コマンド:',
      '?     help       ヘルプ文章を表示',
      'ゲームコマンド:',
      '^D    kick       蹴る（扉や箱など）',
      'M-u   untrap     罠を解除する',
    ];

    final enHelpLines = [
      '    Full Current Key Bindings List',
      'General commands:',
      '?       help          display help',
      'Game commands:',
      '^D      kick          kick something',
      '#jump                 jump to another location',
    ];

    testWidgets('showCommandLabels=true のとき日本語ヘルプにラベルバッジが表示される', (tester) async {
      await tester.pumpWidget(
        wrapApp(
          TextOverlay(
            textLines: jpHelpLines,
            textAttrs: List.filled(jpHelpLines.length, 0),
            textTiles: List.filled(jpHelpLines.length, -1),
            isPlainDialog: false,
            tombstoneDisplayMode: 0,
            onDismiss: () {},
            onShowMsgHistory: () {},
            bottomInset: 0,
            useTiles: false,
            tileImage: null,
            tileWidth: 32,
            tileHeight: 32,
            showCommandLabels: true,
          ),
          locale: const Locale('ja'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ヘルプ'), findsOneWidget);
      expect(find.text('蹴る'), findsOneWidget);
      expect(find.text('罠解除'), findsOneWidget);
    });

    testWidgets('showCommandLabels=false（コマンドをそのまま表示）のときラベルバッジは表示されない', (tester) async {
      await tester.pumpWidget(
        wrapApp(
          TextOverlay(
            textLines: jpHelpLines,
            textAttrs: List.filled(jpHelpLines.length, 0),
            textTiles: List.filled(jpHelpLines.length, -1),
            isPlainDialog: false,
            tombstoneDisplayMode: 0,
            onDismiss: () {},
            onShowMsgHistory: () {},
            bottomInset: 0,
            useTiles: false,
            tileImage: null,
            tileWidth: 32,
            tileHeight: 32,
            showCommandLabels: false,
          ),
          locale: const Locale('ja'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('ヘルプ'), findsNothing);
      expect(find.text('蹴る'), findsNothing);
      expect(find.text('罠解除'), findsNothing);
    });

    testWidgets('英語ロケール・showCommandLabels=true で dokeylist に英語ラベルバッジが表示される', (tester) async {
      await tester.pumpWidget(
        wrapApp(
          TextOverlay(
            textLines: enHelpLines,
            textAttrs: List.filled(enHelpLines.length, 0),
            textTiles: List.filled(enHelpLines.length, -1),
            isPlainDialog: false,
            tombstoneDisplayMode: 0,
            onDismiss: () {},
            onShowMsgHistory: () {},
            bottomInset: 0,
            useTiles: false,
            tileImage: null,
            tileWidth: 32,
            tileHeight: 32,
            showCommandLabels: true,
          ),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Help'), findsOneWidget);
      expect(find.text('Kick'), findsOneWidget);
      expect(find.text('Jump'), findsOneWidget);
    });
  });

  group('GuidebookDialog「4 コマンド」の色付きラベルバッジと検索連動', () {
    const sampleJpGuidebook = '''
## 3 記号

- `?` : 巻物。

## 4 コマンド (Commands)

- `^D` : 扉を蹴ります。
- `X` : 二武器戦闘を切り替えます。

## 5 部屋と通路

- `X` : これは別章の説明です。
''';

    const sampleEnGuidebook = '''
## 4 Commands

- `D` : Drop several things.
- `X` : Toggle two-weapon combat.
''';

    setUp(() {
      GuidebookDialog.resetSavedScrollPosition();
    });

    testWidgets('initialShowCommandLabels=true で「4 コマンド」のみバッジ表示しラベル検索にヒットする', (tester) async {
      await tester.pumpWidget(
        wrapApp(
          const GuidebookDialog(
            initialContent: sampleJpGuidebook,
            initialIsJp: true,
            initialShowCommandLabels: true,
          ),
          locale: const Locale('ja'),
        ),
      );
      await tester.pumpAndSettle();

      // 4章のコマンドにはラベルバッジが表示される
      expect(find.text('蹴る'), findsOneWidget);
      expect(find.text('二刀流'), findsOneWidget);
      // 3章（記号）の `?` には「ヘルプ」バッジは付かない
      expect(find.text('ヘルプ'), findsNothing);

      // 検索欄にボタンラベル名「二刀流」を入力するとヒットする（原文には「二武器戦闘」しかない）
      await tester.enterText(find.byType(TextField), '二刀流');
      await tester.pumpAndSettle();
      expect(find.text('1/1'), findsOneWidget);
    });

    testWidgets('initialShowCommandLabels=false でバッジ非表示かつラベル名検索にヒットしない', (tester) async {
      await tester.pumpWidget(
        wrapApp(
          const GuidebookDialog(
            initialContent: sampleJpGuidebook,
            initialIsJp: true,
            initialShowCommandLabels: false,
          ),
          locale: const Locale('ja'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('蹴る'), findsNothing);
      expect(find.text('二刀流'), findsNothing);

      await tester.enterText(find.byType(TextField), '二刀流');
      await tester.pumpAndSettle();
      expect(find.text('1/1'), findsNothing);
    });

    testWidgets('英語ガイドブックで DropT / TwoWep バッジが表示され検索ヒットすること', (tester) async {
      await tester.pumpWidget(
        wrapApp(
          const GuidebookDialog(
            initialContent: sampleEnGuidebook,
            initialIsJp: false,
            initialShowCommandLabels: true,
          ),
          locale: const Locale('en'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('DropT'), findsOneWidget);
      expect(find.text('TwoWep'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'DropT');
      await tester.pumpAndSettle();
      expect(find.text('1/1'), findsOneWidget);
    });
  });
}
