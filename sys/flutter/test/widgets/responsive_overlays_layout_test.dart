import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/l10n/app_localizations.dart';
import 'package:darthack/models/dumplog_document.dart';
import 'package:darthack/models/topten_entry.dart';
import 'package:darthack/nethack_screen.dart';
import 'package:darthack/services/font_manager.dart';
import 'package:darthack/utils/app_prefs.dart';
import 'package:darthack/widgets/dumplog_viewer_dialog.dart';
import 'package:darthack/widgets/overlays/any_key_overlay.dart';
import 'package:darthack/widgets/overlays/menu_overlay.dart';
import 'package:darthack/widgets/overlays/text_overlay.dart';

Widget _wrapWithApp({
  required Size size,
  required Widget child,
  double textScale = 1.0,
}) {
  return MediaQuery(
    data: MediaQueryData(
      size: size,
      textScaler: TextScaler.linear(textScale),
    ),
    child: MaterialApp(
      locale: const Locale('ja'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('ja'), Locale('en')],
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  late Directory tempFontsDir;

  setUp(() async {
    tempFontsDir = Directory.systemTemp.createTempSync('darthack_responsive_test_');
    AppPrefs.setMockInitialValues({});
    FontManager.resetForTesting();
    await FontManager.instance.init(customFontsDir: tempFontsDir);
  });

  tearDown(() {
    FontManager.resetForTesting();
    if (tempFontsDir.existsSync()) {
      tempFontsDir.deleteSync(recursive: true);
    }
  });

  group('MenuOverlay レスポンシブ横幅・中央配置', () {
    final shortRoleItems = [
      MenuItemData(ident: 1, accelerator: 'v'.codeUnitAt(0), groupacc: 0, text: 'ワルキューレ', attr: 0, color: 0, preselected: 0, tile: -1),
      MenuItemData(ident: 2, accelerator: 'w'.codeUnitAt(0), groupacc: 0, text: '魔法使い', attr: 0, color: 0, preselected: 0, tile: -1),
      MenuItemData(ident: 3, accelerator: 'k'.codeUnitAt(0), groupacc: 0, text: '騎士', attr: 0, color: 0, preselected: 0, tile: -1),
    ];

    testWidgets('縦長スマホ画面 (390x844) では従来どおり全幅表示を維持する', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapWithApp(
          size: const Size(390, 844),
          child: Stack(
            children: [
              MenuOverlay(
                menuPrompt: '職業を選んでください',
                menuItems: shortRoleItems,
                menuHow: 1,
                initialSelectedCounts: const {},
                initialSearchQuery: '',
                onSingleSelect: (_) {},
                onMultiSelect: (_) {},
                onItemLongPress: (_) {},
                bottomInset: 16,
                useTiles: false,
                tileImage: null,
                tileWidth: 32,
                tileHeight: 32,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cardRect = tester.getRect(find.byType(Card).first);
      expect(cardRect.width, closeTo(358.0, 1.0));
      expect(cardRect.center.dx, closeTo(195.0, 1.0));
    });

    testWidgets('横長画面 (1280x720) では短いメニューがコンパクト幅で中央配置され、フォント拡大に連動する',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Future<double> pumpAndMeasureWidth() async {
        await tester.pumpWidget(
          _wrapWithApp(
            size: const Size(1280, 720),
            child: Stack(
              children: [
                MenuOverlay(
                  menuPrompt: '職業を選んでください',
                  menuItems: shortRoleItems,
                  menuHow: 1,
                  initialSelectedCounts: const {},
                  initialSearchQuery: '',
                  onSingleSelect: (_) {},
                  onMultiSelect: (_) {},
                  onItemLongPress: (_) {},
                  bottomInset: 16,
                  useTiles: false,
                  tileImage: null,
                  tileWidth: 32,
                  tileHeight: 32,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        final cardRect = tester.getRect(find.byType(Card).first);
        expect(cardRect.center.dx, closeTo(640.0, 1.5));
        return cardRect.width;
      }

      await FontManager.instance.setMenuFontSize(14.0);
      final widthStandard = await pumpAndMeasureWidth();
      expect(widthStandard, lessThan(600.0));
      expect(widthStandard, greaterThanOrEqualTo(360.0));

      await FontManager.instance.setMenuFontSize(24.0);
      final widthLarge = await pumpAndMeasureWidth();
      expect(widthLarge, greaterThan(widthStandard));
      expect(widthLarge, lessThanOrEqualTo(1280.0 - 32.0));
    });

    testWidgets('#attributes の長い通常行がどのフォントサイズでも折り返されず1行で収まる',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const targetLine = '対立する神格: マーキュリー(秩序) ヴィーナス(中立).';
      const shortLine = 'あなたは中立である.';
      final attrItems = [
        MenuItemData(ident: 0, accelerator: 0, groupacc: 0, text: '基礎情報', attr: 1, color: 0, preselected: 0, tile: -1),
        MenuItemData(ident: 0, accelerator: 0, groupacc: 0, text: shortLine, attr: 0, color: 0, preselected: 0, tile: -1),
        MenuItemData(ident: 0, accelerator: 0, groupacc: 0, text: targetLine, attr: 0, color: 0, preselected: 0, tile: -1),
      ];

      for (final fontSize in [14.0, 18.0, 22.0]) {
        await FontManager.instance.setMenuFontSize(fontSize);
        await tester.pumpWidget(
          _wrapWithApp(
            size: const Size(1280, 720),
            child: Stack(
              children: [
                MenuOverlay(
                  menuPrompt: '属性',
                  menuItems: attrItems,
                  menuHow: 0,
                  initialSelectedCounts: const {},
                  initialSearchQuery: '',
                  onSingleSelect: (_) {},
                  onMultiSelect: (_) {},
                  onItemLongPress: (_) {},
                  bottomInset: 16,
                  useTiles: false,
                  tileImage: null,
                  tileWidth: 32,
                  tileHeight: 32,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final shortHeight = tester.getSize(find.text(shortLine)).height;
        final targetHeight = tester.getSize(find.text(targetLine)).height;
        expect(
          targetHeight,
          closeTo(shortHeight, 1.0),
          reason: 'menuFontSize=$fontSize で対象行が折り返されず 1 行で表示されるべき',
        );
      }
    });
  });

  group('TextOverlay レスポンシブ横幅・中央配置', () {
    const questLine1 = '古き神殿の奥深くに眠る魔法の護符を取り戻すため、';
    const questLine2 = 'そなたは過酷な試練へと旅立たねばならぬ。';
    const questLines = [questLine1, questLine2];

    testWidgets('横長画面では原本の改行をそのまま維持してコンパクト幅で中央配置し、フォント拡大で広がる',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Future<double> pumpAndMeasure() async {
        await tester.pumpWidget(
          _wrapWithApp(
            size: const Size(1280, 720),
            child: Stack(
              children: [
                TextOverlay(
                  textLines: questLines,
                  textAttrs: const [0, 0],
                  textTiles: const [-1, -1],
                  isPlainDialog: true,
                  plainType: 2, // PLAIN_TEXT_QUEST
                  tombstoneDisplayMode: 0,
                  onDismiss: () {},
                  onShowMsgHistory: () {},
                  bottomInset: 16,
                  useTiles: false,
                  tileImage: null,
                  tileWidth: 32,
                  tileHeight: 32,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        // 改行結合されず、原本の各行が個別の Text として表示されていること
        expect(find.text(questLine1), findsOneWidget);
        expect(find.text(questLine2), findsOneWidget);
        expect(find.text('$questLine1$questLine2'), findsNothing);

        final cardRect = tester.getRect(find.byType(Card).first);
        expect(cardRect.center.dx, closeTo(640.0, 1.5));
        return cardRect.width;
      }

      await FontManager.instance.setMenuFontSize(14.0);
      final wStd = await pumpAndMeasure();
      expect(wStd, lessThan(700.0));
      expect(wStd, greaterThanOrEqualTo(380.0));

      await FontManager.instance.setMenuFontSize(22.0);
      final wLarge = await pumpAndMeasure();
      expect(wLarge, greaterThan(wStd));
      expect(wLarge, lessThanOrEqualTo(1280.0 - 32.0));
    });

    testWidgets('縦長スマホ画面 (390x844) では従来どおり改行結合 (TextFormatter) が適用される',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapWithApp(
          size: const Size(390, 844),
          child: Stack(
            children: [
              TextOverlay(
                textLines: questLines,
                textAttrs: const [0, 0],
                textTiles: const [-1, -1],
                isPlainDialog: true,
                plainType: 2, // PLAIN_TEXT_QUEST
                tombstoneDisplayMode: 0,
                onDismiss: () {},
                onShowMsgHistory: () {},
                bottomInset: 16,
                useTiles: false,
                tileImage: null,
                tileWidth: 32,
                tileHeight: 32,
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 縦長スマホでは 1 段落に結合されて表示されること
      expect(find.text('$questLine1$questLine2'), findsOneWidget);
      expect(find.text(questLine1), findsNothing);
    });
  });

  group('DumplogViewerDialog ASCIIマップ横幅確保', () {
    final dummyEntry = TopTenEntry(
      rank: 1,
      score: '12345',
      nameAndProfile: 'Taro (Val-Dwa-Fem-Law)',
      details: const ['ジャッカルに殺された'],
      isCurrent: true,
    );

    final mapLine80 = '+${'-' * 78}+';
    final sampleDoc = DumplogDocument(
      rawText: mapLine80,
      sections: [
        DumplogSection(
          type: DumplogSectionType.map,
          title: '最終マップ',
          lines: [
            mapLine80,
            '|${'.' * 38}@${'.' * 39}|',
            mapLine80,
          ],
          isMonospaceScrollable: true,
          defaultExpanded: true,
        ),
      ],
    );

    testWidgets('横長大画面で80カラムASCIIマップに合わせて幅を確保し、フォント拡大にも追従する', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Future<double> pumpAndMeasureDialogWidth() async {
        await tester.pumpWidget(
          _wrapWithApp(
            size: const Size(1440, 900),
            child: DumplogViewerDialog(
              entry: dummyEntry,
              initialDocument: sampleDoc,
              isJp: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        final dialogRect = tester.getRect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(Material),
          ).first,
        );
        expect(dialogRect.center.dx, closeTo(720.0, 2.0));
        return dialogRect.width;
      }

      await FontManager.instance.setMenuFontSize(14.0);
      final wStd = await pumpAndMeasureDialogWidth();
      expect(wStd, greaterThanOrEqualTo(680.0));

      // 80カラムマップが横スクロールなしで収まっていること
      final horizontalScrollables = tester.widgetList<SingleChildScrollView>(
        find.byWidgetPredicate(
          (w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
        ),
      );
      expect(horizontalScrollables, isNotEmpty);
      for (final sv in horizontalScrollables) {
        final ctrl = sv.controller;
        if (ctrl != null && ctrl.hasClients) {
          expect(ctrl.position.maxScrollExtent, closeTo(0.0, 0.5));
        }
      }

      // フォントサイズを拡大すると、ASCIIマップ幅に合わせてダイアログ幅も拡大される
      await FontManager.instance.setMenuFontSize(20.0);
      final wLarge = await pumpAndMeasureDialogWidth();
      expect(wLarge, greaterThan(wStd));
      expect(wLarge, lessThanOrEqualTo(1440.0));
    });

    testWidgets('縦長スマホ画面 (390x844) でもオーバーフローせず画面内に収まる', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        _wrapWithApp(
          size: const Size(390, 844),
          child: DumplogViewerDialog(
            entry: dummyEntry,
            initialDocument: sampleDoc,
            isJp: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final dialogRect = tester.getRect(find.byType(Dialog));
      expect(dialogRect.width, lessThanOrEqualTo(390.0));
    });
  });

  group('AnyKeyOverlay レスポンシブ横幅', () {
    testWidgets('横長画面で最大幅内に中央配置され、UIフォント倍率で広がる', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Future<double> pumpWithScale(double uiScale) async {
        await tester.pumpWidget(
          _wrapWithApp(
            size: const Size(1280, 720),
            textScale: uiScale,
            child: Stack(
              children: [
                AnyKeyOverlay(
                  question: 'どのキーの機能を調べますか？',
                  defaultChoice: 0,
                  onSelect: (_) {},
                  onClose: () {},
                  onShowMsgHistory: () {},
                  bottomInset: 16,
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        final cardRect = tester.getRect(find.byType(Card).first);
        expect(cardRect.center.dx, closeTo(640.0, 2.0));
        return cardRect.width;
      }

      final wNormal = await pumpWithScale(1.0);
      expect(wNormal, lessThanOrEqualTo(520.0));

      final wLarge = await pumpWithScale(1.3);
      expect(wLarge, greaterThan(wNormal));
    });
  });
}
