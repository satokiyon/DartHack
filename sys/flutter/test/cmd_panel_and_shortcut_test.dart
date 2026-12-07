import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/l10n/app_localizations.dart';
import 'package:darthack/nethack_cmd_panel.dart';
import 'package:darthack/nethack_shortcut_pad.dart';
import 'package:darthack/utils/app_prefs.dart';
import 'package:darthack/widgets/shortcut_edit_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NetHackCmdPanel & ShortcutPad 仕様検証テスト', () {
    test('デフォルトパネルが4枚（標準・戦闘・道具・情報）正しく定義されていること', () {
      expect(NetHackCmdPanel.defaultPanels.length, 4);
      expect(NetHackCmdPanel.defaultPanels[0]['nameJp'], '標準');
      expect(NetHackCmdPanel.defaultPanels[0]['nameEn'], 'Default');
      expect(NetHackCmdPanel.defaultPanels[1]['nameJp'], '戦闘');
      expect(NetHackCmdPanel.defaultPanels[1]['nameEn'], 'Combat');
      expect(NetHackCmdPanel.defaultPanels[2]['nameJp'], '道具');
      expect(NetHackCmdPanel.defaultPanels[2]['nameEn'], 'Items');
      expect(NetHackCmdPanel.defaultPanels[3]['nameJp'], '情報');
      expect(NetHackCmdPanel.defaultPanels[3]['nameEn'], 'Info');

      // 最大パネル数が 7 であること
      expect(NetHackCmdPanel.maxPanelCount, 7);
    });

    test('標準パネルの内容に 20s が含まれ、重複コマンド（t, f, x, a 等の戦闘特化）および除外対象が含まれないこと', () {
      final defaultCmds = NetHackCmdPanel.defaultPanels[0]['cmds']!;
      final items = CmdItem.parseCmds(defaultCmds).map((e) => e.command).toList();

      // 20s が含まれていること
      expect(items.contains('20s'), isTrue);
      // 下階段へ・上階段へコマンドが含まれていること
      expect(items.contains('_>.'), isTrue);
      expect(items.contains('_<.'), isTrue);
      // 閉める (c) が「拭く (M-w)」と「下階段へ (_>.)」の間に含まれていること
      final wipeIdx = items.indexOf('M-w');
      final closeIdx = items.indexOf('c');
      final downStairIdx = items.indexOf('_>.');
      final upStairIdx = items.indexOf('_<.');
      final downIdx = items.indexOf('>');
      final upIdx = items.indexOf('<');
      expect(wipeIdx, greaterThanOrEqualTo(0));
      expect(closeIdx, wipeIdx + 1);
      expect(downStairIdx, closeIdx + 1);
      // 下りる (>)・上る (<) が末尾（_<. の直後）に含まれていること
      expect(downIdx, upStairIdx + 1);
      expect(upIdx, downIdx + 1);
      // ユーザー指示で追加・配置されたコマンド（f はショートカットへ移動し、跡地に ^a を配置）
      expect(items.contains('t'), isTrue);
      expect(items.contains('^a'), isTrue);
      expect(items.contains('f'), isFalse);
      expect(items.contains('x'), isTrue);
      expect(items.contains('a'), isTrue);
      final throwIdx = items.indexOf('t');
      final againIdx = items.indexOf('^a');
      final swapIdx = items.indexOf('x');
      expect(againIdx, throwIdx + 1);
      expect(swapIdx, againIdx + 1);
      // 削除されたコマンド（i, o, ,, F, ^x, ^o, ? 等）
      expect(items.contains('i'), isFalse);
      expect(items.contains('o'), isFalse);
      expect(items.contains(','), isFalse);
      expect(items.contains('F'), isFalse);
      expect(items.contains('^x'), isFalse);
      expect(items.contains('^o'), isFalse);
      expect(items.contains('?'), isFalse);
    });

    test('戦闘パネルの内容に Esc (\\e) が含まれず、死霊退散 (M-t) 等が含まれること', () {
      final combatCmds = NetHackCmdPanel.defaultPanels[1]['cmds']!;
      final items = CmdItem.parseCmds(combatCmds).map((e) => e.command).toList();

      expect(items.contains(r'\e'), isFalse);
      expect(items.contains('M-t'), isTrue);
      expect(items.contains('M-j'), isTrue);
      expect(items.contains('t'), isTrue);
      expect(items.contains('f'), isTrue);
      expect(items.contains('z'), isTrue);
      expect(items.contains('Z'), isTrue);
    });

    test('道具パネルの内容に罠解除 (M-u) が含まれること', () {
      final itemsCmds = NetHackCmdPanel.defaultPanels[2]['cmds']!;
      final items = CmdItem.parseCmds(itemsCmds).map((e) => e.command).toList();

      expect(items.contains('M-u'), isTrue);
      expect(items.last, 'M-u');
    });

    test('デフォルトショートカットが新 9 枠（3x3）正しく定義されていること', () {
      expect(NetHackShortcutPad.defaultShortcuts.length, 9);
      expect(NetHackShortcutPad.defaultShortcuts, [
        'i', '/', ',',
        '#therecmdmenu', '#herecmdmenu', '#chat',
        'e', 'f', r'\e',
      ]);
    });

    test('標準パネルへの c(閉める) 自動マイグレーションが旧デフォルト一致時のみ1回限り動作すること', () async {
      const legacyDefault =
          r'[Kbd] # 20s . : ; d q t f x a E ^p ^t D p M-p M-o M-w _>. _<.';
      final expectedNew = NetHackCmdPanel.defaultPanels[0]['cmds']!;

      // 1. 旧デフォルト値が保存されている場合は新デフォルトへ更新される
      await AppPrefs.setMockInitialValues({
        'panel_count': 4,
        'pCmdString_0': legacyDefault,
      });
      var prefs = await AppPrefs.getInstance();
      await NetHackCmdPanel.migrateDefaultPanelsIfNeeded(prefs);
      expect(prefs.getString('pCmdString_0'), expectedNew);

      // 2. マイグレーション完了後にユーザーが c を削除して旧デフォルトと同じ文字列に戻しても再復活しない
      await prefs.setString('pCmdString_0', legacyDefault);
      await NetHackCmdPanel.migrateDefaultPanelsIfNeeded(prefs);
      expect(prefs.getString('pCmdString_0'), legacyDefault);

      // 3. 既にカスタマイズ済みの場合は変更されない
      const customCmds = r'[Kbd] # 20s . i';
      await AppPrefs.setMockInitialValues({
        'panel_count': 4,
        'pCmdString_0': customCmds,
      });
      prefs = await AppPrefs.getInstance();
      await NetHackCmdPanel.migrateDefaultPanelsIfNeeded(prefs);
      expect(prefs.getString('pCmdString_0'), customCmds);
    });

    test('標準・戦闘・道具パネルへのチュートリアル主要コマンド自動マイグレーション検証', () async {
      const legacyV2Panel0 =
          r'[Kbd] # 20s . : ; d q t ^a x a E ^p ^t D p M-p M-o M-w c _>. _<.';
      const legacyPanel1 =
          r't f Q r z Z + ^d x X w a W P R T A M-e M-t M-m M-i';
      const legacyPanel2 =
          r'i a , d D M-l q r M-d C M-r M-T *';

      await AppPrefs.setMockInitialValues({
        'panel_count': 4,
        '__cmd_panel_close_migrated_v1__': true,
        'pCmdString_0': legacyV2Panel0,
        'pCmdString_1': legacyPanel1,
        'pCmdString_2': legacyPanel2,
      });
      var prefs = await AppPrefs.getInstance();
      await NetHackCmdPanel.migrateDefaultPanelsIfNeeded(prefs);

      expect(prefs.getString('pCmdString_0'), NetHackCmdPanel.defaultPanels[0]['cmds']);
      expect(prefs.getString('pCmdString_1'), NetHackCmdPanel.defaultPanels[1]['cmds']);
      expect(prefs.getString('pCmdString_2'), NetHackCmdPanel.defaultPanels[2]['cmds']);

      // 移行後にユーザーが削除して旧文字列に戻しても再復活しない
      await prefs.setString('pCmdString_1', legacyPanel1);
      await NetHackCmdPanel.migrateDefaultPanelsIfNeeded(prefs);
      expect(prefs.getString('pCmdString_1'), legacyPanel1);
    });

    test('CmdItem.getEffectiveLabel の日本語ラベル辞書引き検証', () {
      // 20s -> '20探索'
      final item20s = const CmdItem(command: '20s');
      expect(item20s.getEffectiveLabel(showLabel: true, langCode: 'ja'), '20探索');

      // v -> '実績'
      final itemV = const CmdItem(command: 'v');
      expect(itemV.getEffectiveLabel(showLabel: true, langCode: 'ja'), '実績');

      // ^o -> '迷宮概要'
      final itemCtrlO = const CmdItem(command: '^o');
      expect(itemCtrlO.getEffectiveLabel(showLabel: true, langCode: 'ja'), '迷宮概要');

      // #overview -> '迷宮概要'
      final itemOverview = const CmdItem(command: '#overview');
      expect(itemOverview.getEffectiveLabel(showLabel: true, langCode: 'ja'), '迷宮概要');

      // #chronicle -> '実績'
      final itemChronicle = const CmdItem(command: '#chronicle');
      expect(itemChronicle.getEffectiveLabel(showLabel: true, langCode: 'ja'), '実績');

      // #therecmdmenu -> 'そこ'
      final itemThere = const CmdItem(command: '#therecmdmenu');
      expect(itemThere.getEffectiveLabel(showLabel: true, langCode: 'ja'), 'そこ');

      // #herecmdmenu -> 'ここ'
      final itemHere = const CmdItem(command: '#herecmdmenu');
      expect(itemHere.getEffectiveLabel(showLabel: true, langCode: 'ja'), 'ここ');

      // i -> '持ち物'
      final itemI = const CmdItem(command: 'i');
      expect(itemI.getEffectiveLabel(showLabel: true, langCode: 'ja'), '持ち物');

      // #inventory -> '持ち物'
      final itemInv = const CmdItem(command: '#inventory');
      expect(itemInv.getEffectiveLabel(showLabel: true, langCode: 'ja'), '持ち物');

      // D -> '複数置'
      final itemD = const CmdItem(command: 'D');
      expect(itemD.getEffectiveLabel(showLabel: true, langCode: 'ja'), '複数置');

      // #droptype -> '複数置'
      final itemDropType = const CmdItem(command: '#droptype');
      expect(itemDropType.getEffectiveLabel(showLabel: true, langCode: 'ja'), '複数置');

      // M-t -> '死霊退散'
      final itemTurn = const CmdItem(command: 'M-t');
      expect(itemTurn.getEffectiveLabel(showLabel: true, langCode: 'ja'), '死霊退散');

      // _>. -> '下階段へ'
      final itemDownStair = const CmdItem(command: '_>.');
      expect(itemDownStair.getEffectiveLabel(showLabel: true, langCode: 'ja'), '下階段へ');

      // _<. -> '上階段へ'
      final itemUpStair = const CmdItem(command: '_<.');
      expect(itemUpStair.getEffectiveLabel(showLabel: true, langCode: 'ja'), '上階段へ');

      // 個別ラベルが設定されている場合は辞書引きより優先されること
      final customItem = const CmdItem(command: '20s', label: 'マイ探索');
      expect(customItem.getEffectiveLabel(showLabel: true, langCode: 'ja'), 'マイ探索');

      // showLabel が false の場合はコマンド名がそのまま返ること
      expect(item20s.getEffectiveLabel(showLabel: false, langCode: 'ja'), '20s');
    });

    test('CmdItem.getEffectiveLabel の英語ラベル辞書引き検証', () {
      final item20s = const CmdItem(command: '20s');
      expect(item20s.getEffectiveLabel(showLabel: true, langCode: 'en'), '20Srch');

      final itemV = const CmdItem(command: 'v');
      expect(itemV.getEffectiveLabel(showLabel: true, langCode: 'en'), 'Chron');

      final itemCtrlO = const CmdItem(command: '^o');
      expect(itemCtrlO.getEffectiveLabel(showLabel: true, langCode: 'en'), 'Overvw');

      final itemOverview = const CmdItem(command: '#overview');
      expect(itemOverview.getEffectiveLabel(showLabel: true, langCode: 'en'), 'Overvw');

      final itemThere = const CmdItem(command: '#therecmdmenu');
      expect(itemThere.getEffectiveLabel(showLabel: true, langCode: 'en'), 'There');

      final itemHere = const CmdItem(command: '#herecmdmenu');
      expect(itemHere.getEffectiveLabel(showLabel: true, langCode: 'en'), 'Here');

      final itemTurn = const CmdItem(command: 'M-t');
      expect(itemTurn.getEffectiveLabel(showLabel: true, langCode: 'en'), 'Turn');

      final itemDownStair = const CmdItem(command: '_>.');
      expect(itemDownStair.getEffectiveLabel(showLabel: true, langCode: 'en'), 'DownStair');

      final itemUpStair = const CmdItem(command: '_<.');
      expect(itemUpStair.getEffectiveLabel(showLabel: true, langCode: 'en'), 'UpStair');
    });

    test('CmdItem.parseCmds における特殊キー \\e, \\n, \\s のパースおよびエスケープ保持検証', () {
      // 生の \e が "e" に化けず \e（Esc）としてパースされること
      final parsedRawEsc = CmdItem.parseCmds(r'\e');
      expect(parsedRawEsc.length, 1);
      expect(parsedRawEsc.first.command, r'\e');
      expect(parsedRawEsc.first.displayLabel, 'Esc');

      // \\e（シリアライズされたEsc）も \e としてパースされること
      final parsedEscapedEsc = CmdItem.parseCmds(r'\\e');
      expect(parsedEscapedEsc.length, 1);
      expect(parsedEscapedEsc.first.command, r'\e');
      expect(parsedEscapedEsc.first.displayLabel, 'Esc');

      // 複数コマンド内の \e も正しくパースされること
      final multiCmds = CmdItem.parseCmds(r't f Q \e M-m');
      expect(multiCmds.map((e) => e.command).toList(), ['t', 'f', 'Q', r'\e', 'M-m']);

      // 区切り文字のエスケープ（\| や \ ）が正常に機能すること
      final pipeCmd = CmdItem.parseCmds(r'foo\|bar|ラベル');
      expect(pipeCmd.length, 1);
      expect(pipeCmd.first.command, 'foo|bar');
      expect(pipeCmd.first.label, 'ラベル');
    });

    test('新規追加コマンド群（直接キー、#拡張コマンド、特殊キー）の日英既定ラベル検証', () {
      // Group A: 直接キー
      final directTests = {
        '[': ('鎧一覧', 'Armors'),
        '=': ('指輪一覧', 'Rings'),
        '(': ('道具一覧', 'Tools'),
        ')': ('武器一覧', 'Weapons'),
        '"': ('護符一覧', 'Amulet'),
        r'$': ('所持金', 'Gold'),
        'I': ('種別所持', 'TypeInv'),
        '@': ('自動拾い', 'AutoPick'),
        'V': ('版詳細', 'VerInfo'),
        'M-a': ('整理', 'Adjust'),
        'M-n': ('名付け', 'Name'),
        'M-X': ('探索Mode', 'Explore'),
        'M-v': ('版情報', 'Version'),
        'M-?': ('コマンド', 'CmdList'),
        '^r': ('再描画', 'Redraw'),
        '^_': ('再移動', 'ReTravel'),
        'm': ('メニュー', 'ReqMenu'),
        'G': ('走る', 'Run'),
        'g': ('急ぐ', 'Rush'),
        '|': ('所持スク', 'PermInv'),
        '`': ('既知種別', 'KwnClass'),
        r'\b': ('BS', 'BS'),
      };

      for (final entry in directTests.entries) {
        final item = CmdItem(command: entry.key);
        expect(item.getEffectiveLabel(showLabel: true, langCode: 'ja'), entry.value.$1,
            reason: 'Direct key ${entry.key} ja label mismatch');
        expect(item.getEffectiveLabel(showLabel: true, langCode: 'en'), entry.value.$2,
            reason: 'Direct key ${entry.key} en label mismatch');
      }

      // Group B: # 拡張コマンド
      final extTests = {
        '#pray': ('祈る', 'Pray'),
        '#eat': ('食べる', 'Eat'),
        '#loot': ('あさる', 'Loot'),
        '#dip': ('浸す', 'Dip'),
        '#enhance': ('スキル', 'Enhan'),
        '#cast': ('詠唱', 'Cast'),
        '#open': ('開ける', 'Open'),
        '#force': ('こじ開', 'Force'),
        '#ride': ('乗る', 'Ride'),
        '#untrap': ('罠解除', 'Untrap'),
        '#search': ('捜索', 'Search'),
        '#quaff': ('飲む', 'Quaff'),
        '#read': ('読む', 'Read'),
        '#wield': ('構える', 'Wield'),
        '#swap': ('持ち替', 'Swap'),
        '#twoweapon': ('二刀流', 'TwoWep'),
        '#kick': ('蹴る', 'Kick'),
        '#teleport': ('テレポ', 'Tele'),
        '#quit': ('終了', 'Quit'),
        '#save': ('セーブ', 'Save'),
        '#options': ('設定', 'Option'),
        '#attributes': ('属性', 'Attrib'),
        '#conduct': ('禁忌', 'Cond'),
        '#genocided': ('虐殺', 'Geno'),
        '#vanquished': ('討伐', 'Vanq'),
        '#seeall': ('装備一覧', 'SeeAll'),
        '#seearmor': ('鎧一覧', 'Armors'),
        '#showgold': ('所持金', 'Gold'),
      };

      for (final entry in extTests.entries) {
        final item = CmdItem(command: entry.key);
        expect(item.getEffectiveLabel(showLabel: true, langCode: 'ja'), entry.value.$1,
            reason: 'Ext cmd ${entry.key} ja label mismatch');
        expect(item.getEffectiveLabel(showLabel: true, langCode: 'en'), entry.value.$2,
            reason: 'Ext cmd ${entry.key} en label mismatch');
      }

      // 未定義コマンド（ウィザードコマンド等）はコマンド名がそのまま返ること
      final wizCmd = const CmdItem(command: '#wizwish');
      expect(wizCmd.getEffectiveLabel(showLabel: true, langCode: 'ja'), '#wizwish');
      expect(wizCmd.getEffectiveLabel(showLabel: true, langCode: 'en'), '#wizwish');

      // [kbd] / [pad] は辞書未登録のためそのまま返ること
      final kbdCmd = const CmdItem(command: '[kbd]');
      expect(kbdCmd.getEffectiveLabel(showLabel: true, langCode: 'ja'), '[kbd]');
    });

    testWidgets('表示ラベル変更ヘルパー説明文の日英およびモード切替の文言検証', (tester) async {
      late AppLocalizations l10nJa;
      late AppLocalizations l10nEn;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: Builder(
            builder: (context) {
              l10nJa = AppLocalizations.of(context)!;
              return const SizedBox();
            },
          ),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Builder(
            builder: (context) {
              l10nEn = AppLocalizations.of(context)!;
              return const SizedBox();
            },
          ),
        ),
      );

      // 日本語
      expect(l10nJa.btnLabelHelperDefault, '空にすると既定のラベル（未定義時はコマンド名）が表示されます');
      expect(l10nJa.btnLabelHelperCommand, '空にするとコマンド名がそのまま表示されます');

      // 英語
      expect(l10nEn.btnLabelHelperDefault, 'Leave empty to use default label or command name');
      expect(l10nEn.btnLabelHelperCommand, 'Leave empty to use command name');
    });

    testWidgets('NetHackCmdPanel から #terrain 等の拡張コマンド実行時に onShortcut または onKeyPress へ改行付きで送信されること', (tester) async {
      await AppPrefs.setMockInitialValues({});
      String? sentShortcut;
      String? sentKey;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: Scaffold(
            body: NetHackCmdPanel(
              isExpanded: true,
              onKeyPress: (key) => sentKey = key,
              onRawKeyCode: (_) {},
              onShortcut: (cmd) => sentShortcut = cmd,
              onToggleMode: () {},
            ),
          ),
        ),
      );
      // 非同期ロード待ち
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final terrainFinder = find.text('地形');
      expect(terrainFinder, findsWidgets);
      await tester.tap(terrainFinder.first);
      await tester.pump();
      expect(sentShortcut, '#terrain\n');

      // onShortcut が null の場合でも onKeyPress に改行付きで送られること
      sentShortcut = null;
      sentKey = null;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: Scaffold(
            body: NetHackCmdPanel(
              isExpanded: true,
              onKeyPress: (key) => sentKey = key,
              onRawKeyCode: (_) {},
              onShortcut: null,
              onToggleMode: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final terrainFinder2 = find.text('地形');
      expect(terrainFinder2, findsWidgets);
      await tester.tap(terrainFinder2.first);
      await tester.pump();
      expect(sentKey, '#terrain\n');
    });

    testWidgets('NetHackCmdPanel 境界バーのタップによる展開・折りたたみ検証', (WidgetTester tester) async {
      bool? isExpandedState;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: Scaffold(
            body: NetHackCmdPanel(
              position: 'bottom',
              onKeyPress: (_) {},
              onRawKeyCode: (_) {},
              onShortcut: (_) {},
              onToggleMode: () {},
              onExpandedChanged: (expanded) {
                isExpandedState = expanded;
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // 折りたたみ時は「タップまたはスワイプで全パネルを表示」が表示されていること
      final openBarFinder = find.text('タップまたはスワイプで全パネルを表示');
      expect(openBarFinder, findsOneWidget);

      // バーをタップして全パネルを展開
      await tester.tap(openBarFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(isExpandedState, isTrue);

      // 展開後は「タップまたはスワイプでパネルを閉じる」が表示されていること
      final closeBarFinder = find.text('タップまたはスワイプでパネルを閉じる');
      expect(closeBarFinder, findsOneWidget);

      // 再度タップして閉じる
      await tester.tap(closeBarFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(isExpandedState, isFalse);
    });

    testWidgets('NetHackCmdPanel 垂直配置（left）境界バーのタップによる展開・折りたたみ検証', (WidgetTester tester) async {
      bool? isExpandedState;

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: Scaffold(
            body: NetHackCmdPanel(
              position: 'left',
              isVertical: true,
              onKeyPress: (_) {},
              onRawKeyCode: (_) {},
              onShortcut: (_) {},
              onToggleMode: () {},
              onExpandedChanged: (expanded) {
                isExpandedState = expanded;
              },
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final openBarFinder = find.text('タップまたはスワイプで展開');
      expect(openBarFinder, findsOneWidget);

      await tester.tap(openBarFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(isExpandedState, isTrue);

      final closeBarFinder = find.text('← タップまたはスワイプで閉じる');
      expect(closeBarFinder, findsOneWidget);

      await tester.tap(closeBarFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));

      expect(isExpandedState, isFalse);
    });

    testWidgets('コマンドパネルの「説明」モード ON 中はボタンに重ならない位置にインライン説明バーが表示されること（bottom 1段・全展開・top）',
        (tester) async {
      await AppPrefs.setMockInitialValues({});
      final pressedKeys = <String>[];
      double reportedHeight = 58.0;

      // 1. bottom 配置（標準パネル1段 → 全パネル展開）
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return Align(
                  alignment: Alignment.bottomCenter,
                  child: SizedBox(
                    height: reportedHeight,
                    child: NetHackCmdPanel(
                      position: 'bottom',
                      isVertical: false,
                      extCmdList: const [
                        {'command': '#wait', 'description': '1ターン待機する'},
                      ],
                      onPanelHeightChanged: (h) {
                        if (reportedHeight != h) {
                          setState(() => reportedHeight = h);
                        }
                      },
                      onKeyPress: (k) => pressedKeys.add(k),
                      onRawKeyCode: (_) {},
                      onShortcut: (_) {},
                      onToggleMode: () {},
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 説明モード ON
      await tester.tap(find.byKey(const ValueKey<String>('cmd_panel_inspect_toggle')));
      await tester.pumpAndSettle();

      // 標準1段で「20探索」をタップ → 実行されず、ボタンより上側にインラインバーが表示される
      final searchBtn = find.text('20探索');
      await tester.tap(searchBtn);
      await tester.pumpAndSettle();

      expect(pressedKeys, isEmpty);
      final barFinder = find.byKey(const ValueKey<String>('cmd_panel_inspect_bar'));
      expect(barFinder, findsOneWidget);
      expect(find.textContaining('20s [20探索]'), findsOneWidget);

      final barRectCollapsed = tester.getRect(barFinder);
      final btnRectCollapsed = tester.getRect(searchBtn);
      expect(
        barRectCollapsed.bottom,
        lessThanOrEqualTo(btnRectCollapsed.top),
        reason: 'bottom配置(1段)では説明バーがボタン行より上に表示され重ならないこと',
      );

      // 続けて別ボタン「待機」をタップすると即座に内容が切り替わる
      final waitBtn = find.text('待機');
      await tester.tap(waitBtn);
      await tester.pumpAndSettle();
      expect(find.textContaining('. [待機]'), findsOneWidget);

      // 全パネル展開状態でも、最上段ボタンより上に表示され重ならないこと
      await tester.tap(find.text('説明モード: ボタンをタップで解説表示'));
      await tester.pumpAndSettle();
      final barRectExpanded = tester.getRect(barFinder);
      final topBtnRectExpanded = tester.getRect(searchBtn);
      expect(
        barRectExpanded.bottom,
        lessThanOrEqualTo(topBtnRectExpanded.top),
        reason: 'bottom配置(全展開)でも説明バーが最上段ボタンより上に表示され重ならないこと',
      );

      // 長押し編集ダイアログにコマンド説明カードが表示されること
      await tester.longPress(searchBtn);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('cmd_description_card')), findsOneWidget);
      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();

      // ×ボタンで説明バーだけ閉じられること
      await tester.tap(find.byKey(const ValueKey<String>('cmd_panel_inspect_close')));
      await tester.pumpAndSettle();
      expect(barFinder, findsNothing);

      // 2. top 配置では説明バーがボタン行より下側に表示され重ならないこと
      reportedHeight = 58.0;
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    height: reportedHeight,
                    child: NetHackCmdPanel(
                      key: const ValueKey<String>('top_panel_test'),
                      position: 'top',
                      isVertical: false,
                      onPanelHeightChanged: (h) {
                        if (reportedHeight != h) {
                          setState(() => reportedHeight = h);
                        }
                      },
                      onKeyPress: (_) {},
                      onRawKeyCode: (_) {},
                      onShortcut: (_) {},
                      onToggleMode: () {},
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('cmd_panel_inspect_toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('20探索'));
      await tester.pumpAndSettle();

      final barRectTop = tester.getRect(barFinder);
      final btnRectTop = tester.getRect(find.text('20探索'));
      expect(
        barRectTop.top,
        greaterThanOrEqualTo(btnRectTop.bottom),
        reason: 'top配置では説明バーがボタン行より下に表示され重ならないこと',
      );
    });

    testWidgets('垂直配置（left）でも説明モードのインライン説明バーが表示されボタンと重ならないこと',
        (tester) async {
      await AppPrefs.setMockInitialValues({});
      final pressedKeys = <String>[];

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: Scaffold(
            body: SizedBox(
              width: 130,
              height: 500,
              child: NetHackCmdPanel(
                key: const ValueKey<String>('vertical_inspect_test'),
                position: 'left',
                isVertical: true,
                onKeyPress: (k) => pressedKeys.add(k),
                onRawKeyCode: (_) {},
                onShortcut: (_) {},
                onToggleMode: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey<String>('cmd_panel_inspect_toggle')));
      await tester.pumpAndSettle();

      final searchBtn = find.text('20探索');
      await tester.tap(searchBtn);
      await tester.pumpAndSettle();

      expect(pressedKeys, isEmpty);
      final barFinder = find.byKey(const ValueKey<String>('cmd_panel_inspect_bar'));
      expect(barFinder, findsOneWidget);

      final barRect = tester.getRect(barFinder);
      final btnRect = tester.getRect(searchBtn);
      expect(
        barRect.bottom,
        lessThanOrEqualTo(btnRect.top),
        reason: '縦向き配置では説明バーがボタン領域より上に表示され重ならないこと',
      );

      await tester.tap(find.byKey(const ValueKey<String>('cmd_panel_inspect_close')));
      await tester.pumpAndSettle();
      expect(barFinder, findsNothing);
    });

    testWidgets('コマンドパネル長押し時の編集タイトルが表示形式（label / cmd）とカスタムラベルに連動すること',
        (tester) async {
      // 1. 日本語 + button_display_mode == 'label'（デフォルト）
      await AppPrefs.setMockInitialValues({
        'button_display_mode': 'label',
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: Scaffold(
            body: NetHackCmdPanel(
              onKeyPress: (_) {},
              onRawKeyCode: (_) {},
              onShortcut: (_) {},
              onToggleMode: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.longPress(find.text('20探索'));
      await tester.pumpAndSettle();
      expect(find.text('ボタン編集: 20探索'), findsOneWidget);
      expect(find.text('未設定 (既定のラベルを表示)'), findsOneWidget);
      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();

      // 2. 英語 + button_display_mode == 'label'
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: NetHackCmdPanel(
              key: const ValueKey<String>('en_label_panel'),
              onKeyPress: (_) {},
              onRawKeyCode: (_) {},
              onShortcut: (_) {},
              onToggleMode: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.longPress(find.text('20Srch'));
      await tester.pumpAndSettle();
      expect(find.text('Edit Button: 20Srch'), findsOneWidget);
      expect(find.text('Not set (Show default label)'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // 3. 日本語 + button_display_mode == 'cmd'（コマンドキー表示）＋未定義コマンド
      await AppPrefs.setMockInitialValues({
        'button_display_mode': 'cmd',
        'panel_count': 1,
        'pCmdString_0': '20s i|マイ持ち物 #wizwish',
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: Scaffold(
            body: NetHackCmdPanel(
              key: const ValueKey<String>('ja_cmd_panel'),
              onKeyPress: (_) {},
              onRawKeyCode: (_) {},
              onShortcut: (_) {},
              onToggleMode: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // カスタムラベルなし -> コマンドキー表示 & サブタイトルもコマンド名表示
      await tester.longPress(find.text('20s'));
      await tester.pumpAndSettle();
      expect(find.text('ボタン編集: 20s'), findsOneWidget);
      expect(find.text('未設定 (コマンド名を表示)'), findsOneWidget);
      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();

      // カスタムラベルあり -> カスタムラベル表示
      await tester.longPress(find.text('マイ持ち物'));
      await tester.pumpAndSettle();
      expect(find.text('ボタン編集: マイ持ち物'), findsOneWidget);
      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();

      // 未定義コマンド '#wizwish' -> 説明カードの見出しが括弧重複しないこと
      await tester.longPress(find.text('#wizwish'));
      await tester.pumpAndSettle();
      expect(find.text('コマンド: #wizwish'), findsOneWidget);
      expect(find.text('コマンド: #wizwish（#wizwish）'), findsNothing);
      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();
    });

    testWidgets('コマンドパネルのコマンド変更・追加ダイアログで Ctrl / Meta チップがカーソル位置に入力されること',
        (tester) async {
      await AppPrefs.setMockInitialValues({
        'button_display_mode': 'label',
        'panel_count': 1,
        'pCmdString_0': 'p',
      });
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: Scaffold(
            body: NetHackCmdPanel(
              onKeyPress: (_) {},
              onRawKeyCode: (_) {},
              onShortcut: (_) {},
              onToggleMode: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. コマンドを変更ダイアログ
      await tester.longPress(find.text('支払う'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('コマンドを変更'));
      await tester.pumpAndSettle();

      final editFieldFinder = find.byType(TextField);
      expect(editFieldFinder, findsOneWidget);
      final editField = tester.widget<TextField>(editFieldFinder);

      // 初期コマンド 'p' のリアルタイム説明カードが表示され、初期状態は未フォーカス・選択未確定であること
      expect(find.byKey(const ValueKey<String>('cmd_edit_description_card')), findsOneWidget);
      expect(find.text('コマンド: p（支払う）'), findsOneWidget);
      expect(editField.focusNode!.hasFocus, isFalse);
      expect(editField.controller!.selection.isValid, isFalse);

      // 未フォーカス状態で Meta (M-) チップをタップ -> 末尾に追記され、未フォーカスのまま維持されること
      await tester.tap(find.widgetWithText(ActionChip, 'Meta (M-)'));
      await tester.pump();
      expect(editField.controller!.text, 'pM-');
      expect(editField.controller!.selection, const TextSelection.collapsed(offset: 3));
      expect(editField.focusNode!.hasFocus, isFalse);

      // 入力欄をタップしてフォーカスを当て、全選択して Meta (M-) をタップ -> 'M-' に置き換わり入力ガイド表示＆フォーカス維持
      await tester.tap(editFieldFinder);
      await tester.pump();
      expect(editField.focusNode!.hasFocus, isTrue);
      editField.controller!.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
      await tester.tap(find.widgetWithText(ActionChip, 'Meta (M-)'));
      await tester.pump();
      expect(editField.controller!.text, 'M-');
      expect(editField.controller!.selection, const TextSelection.collapsed(offset: 2));
      expect(editField.focusNode!.hasFocus, isTrue);
      expect(find.text('続けてキーを入力してください（例: M-p, M-e）'), findsOneWidget);

      // 続けて 'p' を入力した状態にすると即座に 'M-p（祈る）' の説明へ更新されること
      await tester.enterText(editFieldFinder, 'M-p');
      await tester.pump();
      expect(find.text('コマンド: M-p（祈る）'), findsOneWidget);

      // 全選択して Ctrl (^) チップをタップ -> '^'
      editField.controller!.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
      await tester.tap(find.widgetWithText(ActionChip, 'Ctrl (^)'));
      await tester.pump();
      expect(editField.controller!.text, '^');
      expect(editField.controller!.selection, const TextSelection.collapsed(offset: 1));
      expect(editField.focusNode!.hasFocus, isTrue);
      expect(find.text('コマンド: ^（罠確認）'), findsOneWidget);

      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();

      // 2. 後にボタンを追加ダイアログ
      await tester.longPress(find.text('支払う'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('後にボタンを追加'));
      await tester.pumpAndSettle();

      // 初期状態（空欄）では説明カードは非表示・未フォーカス
      expect(find.byKey(const ValueKey<String>('cmd_add_description_card')), findsNothing);
      // 重複していた OutlinedButton「[kbd] / [pad] (キーボード切替) を追加」は削除され、ActionChip のみ存在すること
      expect(find.text('[kbd] / [pad] (キーボード切替) を追加'), findsNothing);
      expect(find.widgetWithText(ActionChip, '[kbd] / [pad]'), findsOneWidget);

      final addField = tester.widget<TextField>(find.byType(TextField));
      expect(addField.focusNode!.hasFocus, isFalse);

      // 未フォーカス状態で Ctrl (^) をタップ -> '^' が追記され、未フォーカスのまま維持されること
      await tester.tap(find.widgetWithText(ActionChip, 'Ctrl (^)'));
      await tester.pump();
      expect(addField.controller!.text, '^');
      expect(addField.focusNode!.hasFocus, isFalse);
      expect(find.byKey(const ValueKey<String>('cmd_add_description_card')), findsOneWidget);
      expect(find.text('コマンド: ^（罠確認）'), findsOneWidget);

      // 入力欄にフォーカスを当てて Meta (M-) をタップ -> 末尾追記されフォーカス維持
      await tester.tap(find.byType(TextField));
      await tester.pump();
      expect(addField.focusNode!.hasFocus, isTrue);
      await tester.tap(find.widgetWithText(ActionChip, 'Meta (M-)'));
      await tester.pump();
      expect(addField.controller!.text, '^M-');
      expect(addField.focusNode!.hasFocus, isTrue);

      // 直接入力で 'M-p' に変更すると即座に説明カードが更新されること
      await tester.enterText(find.byType(TextField), 'M-p');
      await tester.pump();
      expect(find.text('コマンド: M-p（祈る）'), findsOneWidget);

      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();

      // 3. 英語ロケールでの LiveCommandDescriptionCard 表示・入力ガイド・重複ボタン非存在検証
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: Scaffold(
            body: NetHackCmdPanel(
              key: const ValueKey<String>('en_edit_panel'),
              onKeyPress: (_) {},
              onRawKeyCode: (_) {},
              onShortcut: (_) {},
              onToggleMode: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.longPress(find.text('Pay'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Button After'));
      await tester.pumpAndSettle();

      expect(find.text('Add [kbd] / [pad] (Toggle Keyboard)'), findsNothing);
      await tester.tap(find.widgetWithText(ActionChip, 'Meta (M-)'));
      await tester.pump();
      expect(find.text('Enter a key after M- (e.g. M-p, M-e)'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'M-p');
      await tester.pump();
      expect(find.text('Command: M-p (Pray)'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    });

    testWidgets('ショートカットボタン編集ダイアログで Ctrl / Meta チップがカーソル位置に入力されること',
        (tester) async {
      await AppPrefs.setMockInitialValues({
        'button_display_mode': 'label',
        'shortcut_btn_0': 'p',
      });

      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('ja'),
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showShortcutEditDialog(
                    context: context,
                    index: 0,
                    extCmdList: const [],
                    onSaved: () {},
                  );
                },
                child: const Text('開く'),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('開く'));
      await tester.pumpAndSettle();

      final cmdField = tester.widget<TextField>(find.byType(TextField).first);
      expect(cmdField.controller!.text, 'p');
      expect(cmdField.focusNode!.hasFocus, isFalse);
      expect(cmdField.controller!.selection.isValid, isFalse);
      expect(find.byKey(const ValueKey<String>('shortcut_description_card')), findsOneWidget);
      expect(find.text('コマンド: p（支払う）'), findsOneWidget);

      // 未フォーカス状態で Meta (M-) をタップ -> 末尾に追記され、未フォーカスのまま維持されること
      await tester.tap(find.widgetWithText(ActionChip, 'Meta (M-)'));
      await tester.pump();
      expect(cmdField.controller!.text, 'pM-');
      expect(cmdField.controller!.selection, const TextSelection.collapsed(offset: 3));
      expect(cmdField.focusNode!.hasFocus, isFalse);

      // 入力欄にフォーカスを当て、全選択して Meta (M-) をタップ -> 'M-' に置き換わりガイド表示＆フォーカス維持
      await tester.tap(find.byType(TextField).first);
      await tester.pump();
      expect(cmdField.focusNode!.hasFocus, isTrue);
      cmdField.controller!.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
      await tester.tap(find.widgetWithText(ActionChip, 'Meta (M-)'));
      await tester.pump();
      expect(cmdField.controller!.text, 'M-');
      expect(cmdField.controller!.selection, const TextSelection.collapsed(offset: 2));
      expect(cmdField.focusNode!.hasFocus, isTrue);
      expect(find.text('続けてキーを入力してください（例: M-p, M-e）'), findsOneWidget);

      // 'M-p' を入力すると即座に説明カードが更新されること
      await tester.enterText(find.byType(TextField).first, 'M-p');
      await tester.pump();
      expect(find.text('コマンド: M-p（祈る）'), findsOneWidget);

      // 全選択して Ctrl (^) チップをタップ -> '^'
      cmdField.controller!.selection = const TextSelection(baseOffset: 0, extentOffset: 3);
      await tester.tap(find.widgetWithText(ActionChip, 'Ctrl (^)'));
      await tester.pump();
      expect(cmdField.controller!.text, '^');
      expect(cmdField.controller!.selection, const TextSelection.collapsed(offset: 1));
      expect(cmdField.focusNode!.hasFocus, isTrue);

      await tester.tap(find.text('キャンセル'));
      await tester.pumpAndSettle();
    });
  });
}
