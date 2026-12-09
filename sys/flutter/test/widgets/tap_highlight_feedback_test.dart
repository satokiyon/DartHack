import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/nethack_cmd_panel.dart';
import 'package:darthack/nethack_dpad.dart';
import 'package:darthack/nethack_keyboard.dart';
import 'package:darthack/nethack_screen.dart';
import 'package:darthack/nethack_shortcut_pad.dart';
import 'package:darthack/utils/app_prefs.dart';
import 'package:darthack/utils/tap_highlight_style.dart';
import 'package:darthack/widgets/permanent_inventory_panel.dart';
import 'package:darthack/widgets/status_bar_view.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NetHackDPad / NetHackVerticalDirPad 白ハイライト検証', () {
    const directionLabels = {
      'y': '↖',
      'k': '↑',
      'u': '↗',
      'h': '←',
      'l': '→',
      'b': '↙',
      'j': '↓',
      'n': '↘',
    };

    testWidgets('押下時に白ハイライトが点灯し、離し後 140ms でフェード完了すること', (tester) async {
      final pressed = <String>[];
      int centerCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NetHackDPad(
                opacity: 1.0,
                directionLabels: directionLabels,
                centerLabel: '.',
                onDirectionPress: pressed.add,
                onCenterTap: () => centerCount++,
                onCenterLongPress: () {},
              ),
            ),
          ),
        ),
      );

      final padRect = tester.getRect(find.byType(NetHackDPad));
      // 上方向 ('k') のセル中心 (col=1, row=0)
      final upCellCenter = Offset(padRect.left + 75, padRect.top + 25);

      final gesture = await tester.startGesture(upCellCenter);
      await tester.pump();

      final highlightFinder = find.byKey(const ValueKey<String>('dpad_highlight_k'));
      expect(highlightFinder, findsOneWidget);
      final box = tester.widget<ColoredBox>(highlightFinder);
      expect(box.color.a, closeTo(TapHighlightStyle.highlightColor(opacity: 1.0).a, 1e-6));

      await gesture.up();
      await tester.pump();
      expect(pressed, equals(['k']));

      // フェード途中でもまだ残っており、pumpAndSettle で完全に消えること
      await tester.pump(const Duration(milliseconds: 50));
      expect(highlightFinder, findsOneWidget);
      await tester.pumpAndSettle();
      expect(highlightFinder, findsNothing);

      // 中央ボタン ('c') のタップと白ハイライト
      final centerCell = Offset(padRect.left + 75, padRect.top + 75);
      final centerGesture = await tester.startGesture(centerCell);
      await tester.pump();
      expect(find.byKey(const ValueKey<String>('dpad_highlight_c')), findsOneWidget);
      await centerGesture.up();
      await tester.pumpAndSettle();
      expect(centerCount, equals(1));
      expect(find.byKey(const ValueKey<String>('dpad_highlight_c')), findsNothing);
    });

    testWidgets('長押し確定後も指を離すまで白ハイライトが消えずに継続し、離し後にフェードアウトすること', (tester) async {
      final longPressed = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NetHackDPad(
                opacity: 1.0,
                directionLabels: directionLabels,
                centerLabel: '.',
                onDirectionPress: (_) {},
                onDirectionLongPress: longPressed.add,
                onCenterTap: () {},
                onCenterLongPress: () {},
              ),
            ),
          ),
        ),
      );

      final padRect = tester.getRect(find.byType(NetHackDPad));
      final rightCellCenter = Offset(padRect.left + 125, padRect.top + 75);

      final gesture = await tester.startGesture(rightCellCenter);
      await tester.pump();
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));

      expect(longPressed, equals(['l']));
      // 長押し確定後・指を離す前に白ハイライトが満点灯のまま維持されていること
      final highlightFinder = find.byKey(const ValueKey<String>('dpad_highlight_l'));
      expect(highlightFinder, findsOneWidget);
      expect(
        tester.widget<ColoredBox>(highlightFinder).color.a,
        closeTo(TapHighlightStyle.highlightColor(opacity: 1.0).a, 1e-6),
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(highlightFinder, findsNothing);
    });

    testWidgets('連続タップ時に前キーのフェードを打ち切って新キーへ即座に切り替わること・低opacityでも下限視認性を保つこと',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NetHackDPad(
                opacity: 0.3,
                directionLabels: directionLabels,
                centerLabel: '.',
                onDirectionPress: (_) {},
                onCenterTap: () {},
                onCenterLongPress: () {},
              ),
            ),
          ),
        ),
      );

      final padRect = tester.getRect(find.byType(NetHackDPad));
      final upCenter = Offset(padRect.left + 75, padRect.top + 25);
      final downCenter = Offset(padRect.left + 75, padRect.top + 125);

      await tester.tapAt(upCenter);
      await tester.pump(const Duration(milliseconds: 30));
      expect(find.byKey(const ValueKey<String>('dpad_highlight_k')), findsOneWidget);

      // フェード途中で別キー押下 -> 新キーに切り替わり、opacity=0.3 でも下限 0.6 の alpha (0.15) になること
      final gesture = await tester.startGesture(downCenter);
      await tester.pump();
      expect(find.byKey(const ValueKey<String>('dpad_highlight_k')), findsNothing);
      final downHighlight = find.byKey(const ValueKey<String>('dpad_highlight_j'));
      expect(downHighlight, findsOneWidget);
      expect(
        tester.widget<ColoredBox>(downHighlight).color.a,
        closeTo(TapHighlightStyle.highlightColor(opacity: 0.3).a, 1e-6),
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(downHighlight, findsNothing);
    });

    testWidgets('NetHackVerticalDirPad の < / > が白ハイライト＋フェードアウトすること', (tester) async {
      int upCount = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: NetHackVerticalDirPad(
                opacity: 0.4,
                onUpPress: () => upCount++,
                onDownPress: () {},
              ),
            ),
          ),
        ),
      );

      final upCenter = tester.getCenter(
        find.byKey(const ValueKey<String>('vertical_dir_pad_up')),
      );
      final gesture = await tester.startGesture(upCenter);
      await tester.pump();

      final hl = find.byKey(const ValueKey<String>('vertical_dir_pad_highlight_<'));
      expect(hl, findsOneWidget);
      expect(
        tester.widget<ColoredBox>(hl).color.a,
        closeTo(TapHighlightStyle.highlightColor(opacity: 0.4).a, 1e-6),
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(upCount, equals(1));
      expect(hl, findsNothing);
    });
  });

  group('ステータス領域（水平・縦）および武器・防具表示の独立白ハイライト検証', () {
    testWidgets('水平ステータス領域: 通常タップで前面白ハイライト点灯、武器タップ時は親が点灯せず子のみ発火',
        (tester) async {
      int statusTap = 0;
      int equipTap = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 500,
              child: StatusBarInteractiveView(
                statusLines: const [
                  r'\B0000000A,075:HP:12/16\b  \Lequipment:武器:ロングソード\l  地形:床',
                ],
                statusDisplayMode: 0,
                statusFontSize: 14.0,
                onStatusTap: () => statusTap++,
                onEquipmentTap: () => equipTap++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final statusOverlay = find.byKey(const ValueKey<String>('status_bar_highlight_overlay'));

      // 1. 武器表示を押下 -> 親の前面白オーバーレイは点灯せず、武器コールバックのみ発火
      final weaponCenter = tester.getCenter(
        find.text('武器:ロングソード', findRichText: true),
      );
      final weaponGesture = await tester.startGesture(weaponCenter);
      await tester.pump();
      expect(statusOverlay, findsNothing);
      await weaponGesture.up();
      await tester.pumpAndSettle();
      expect(equipTap, equals(1));
      expect(statusTap, equals(0));

      // 2. 武器以外の通常ステータス領域を押下 -> 親の前面白オーバーレイが点灯し、離し後フェード完了
      final barRect = tester.getRect(find.byType(StatusBarInteractiveView));
      final plainPos = Offset(barRect.right - 20, barRect.center.dy);
      final statusGesture = await tester.startGesture(plainPos);
      await tester.pump();
      expect(statusOverlay, findsOneWidget);
      expect(
        tester.widget<ColoredBox>(statusOverlay).color.a,
        closeTo(TapHighlightStyle.highlightColor(opacity: 1.0).a, 1e-6),
      );
      await statusGesture.up();
      await tester.pumpAndSettle();
      expect(statusTap, equals(1));
      expect(statusOverlay, findsNothing);

      // 3. ステータス領域を長押し -> 長押し中は白点灯が継続し、離し後フェードアウト
      final longGesture = await tester.startGesture(plainPos);
      await tester.pump();
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 100));
      expect(equipTap, equals(2));
      expect(statusOverlay, findsOneWidget);
      await longGesture.up();
      await tester.pumpAndSettle();
      expect(statusOverlay, findsNothing);
    });

    testWidgets('水平ステータス領域: コールバック null（操作不可時）は白ハイライトが点灯しないこと', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              child: StatusBarInteractiveView(
                statusLines: [r'Dlvl:1  \Lequipment:武器:剣\l  地形:床'],
                statusDisplayMode: 1,
                statusFontSize: 13.0,
                onStatusTap: null,
                onEquipmentTap: null,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final barCenter = tester.getCenter(find.byType(StatusBarInteractiveView));
      final gesture = await tester.startGesture(barCenter);
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('status_bar_highlight_overlay')),
        findsNothing,
      );
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('縦ステータス領域 (VerticalStatusPanelView): 前面白ハイライトと武器タップ分離が機能すること',
        (tester) async {
      int statusTap = 0;
      int equipTap = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 400,
              child: VerticalStatusPanelView(
                statusLines: const [
                  r'Dlvl:1  \Lequipment:武器:ダガー\l  地形:床',
                ],
                statusFontSize: 13.0,
                isRight: false,
                onStatusTap: () => statusTap++,
                onEquipmentTap: () => equipTap++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final vertOverlay = find.byKey(
        const ValueKey<String>('vertical_status_highlight_overlay'),
      );

      // 武器タップ -> 親ハイライト不発・equipTap のみ発火
      final weaponCenter = tester.getCenter(
        find.text('武器:ダガー', findRichText: true),
      );
      final weaponGesture = await tester.startGesture(weaponCenter);
      await tester.pump();
      expect(vertOverlay, findsNothing);
      await weaponGesture.up();
      await tester.pumpAndSettle();
      expect(equipTap, equals(1));
      expect(statusTap, equals(0));

      // 下部の余白（通常ステータス領域）を押下 -> opacity 0.85 連動の前面白オーバーレイが点灯
      final panelRect = tester.getRect(find.byType(VerticalStatusPanelView));
      final blankPos = Offset(panelRect.center.dx, panelRect.bottom - 20);
      final statusGesture = await tester.startGesture(blankPos);
      await tester.pump();
      expect(vertOverlay, findsOneWidget);
      expect(
        tester.widget<ColoredBox>(vertOverlay).color.a,
        closeTo(TapHighlightStyle.highlightColor(opacity: 0.85).a, 1e-6),
      );
      await statusGesture.up();
      await tester.pumpAndSettle();
      expect(statusTap, equals(1));
      expect(vertOverlay, findsNothing);
    });
  });

  group('既存ウィジェットの TapHighlightStyle 統一検証', () {
    setUp(() async {
      await AppPrefs.setMockInitialValues({});
    });

    testWidgets('NetHackCmdPanel / NetHackShortcutPad / NetHackKeyboard が低 opacity でも TapHighlightStyle と一致すること',
        (tester) async {
      const testOpacity = 0.3;
      final expectedHighlight = TapHighlightStyle.highlightColor(opacity: testOpacity);
      final expectedSplash = TapHighlightStyle.splashColor(opacity: testOpacity);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                NetHackCmdPanel(
                  opacity: testOpacity,
                  onKeyPress: (_) {},
                  onRawKeyCode: (_) {},
                  onToggleMode: () {},
                ),
                NetHackShortcutPad(
                  opacity: testOpacity,
                  onKeyPress: (_) {},
                  onRawKeyCode: (_) {},
                  onShortcut: (_) {},
                ),
                NetHackKeyboard(
                  opacity: testOpacity,
                  onKeyPress: (_) {},
                  onRawKeyCode: (_) {},
                  onToggleMode: () {},
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (final type in [NetHackCmdPanel, NetHackShortcutPad, NetHackKeyboard]) {
        final inkWells = tester.widgetList<InkWell>(
          find.descendant(of: find.byType(type), matching: find.byType(InkWell)),
        );
        expect(inkWells, isNotEmpty, reason: '$type に InkWell が存在すること');
        for (final inkWell in inkWells) {
          expect(inkWell.highlightColor, equals(expectedHighlight));
          expect(inkWell.splashColor, equals(expectedSplash));
        }
      }
    });

    testWidgets('PermanentInventoryPanel のタップ可能行が TapHighlightStyle と一致すること',
        (tester) async {
      final notifier = ValueNotifier<PermInventState>(
        PermInventState(
          enabledByCore: true,
          items: [
            MenuItemData(
              ident: 1,
              accelerator: 'a'.codeUnitAt(0),
              groupacc: 0,
              attr: 0,
              text: 'ロングソード',
              preselected: 0,
              color: 15,
              tile: -1,
            ),
          ],
        ),
      );
      addTearDown(notifier.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PermanentInventoryPanel(
              permInventNotifier: notifier,
              scrollController: ScrollController(),
              width: 220,
              isLeftSide: false,
              isScrollMode: false,
              canTapItem: true,
              useTiles: false,
              tileImage: null,
              tileWidth: 32,
              tileHeight: 32,
              onItemTap: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final inkWell = tester.widget<InkWell>(
        find.descendant(
          of: find.byType(PermanentInventoryPanel),
          matching: find.byType(InkWell),
        ),
      );
      expect(inkWell.highlightColor, equals(TapHighlightStyle.highlightColor()));
      expect(inkWell.splashColor, equals(TapHighlightStyle.splashColor()));
    });
  });
}
