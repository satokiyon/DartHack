import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/nethack_cmd_panel.dart';
import 'package:darthack/nethack_shortcut_pad.dart';
import 'package:darthack/utils/command_label_helper.dart';

void main() {
  group('CommandLabelHelper.lookupLabel', () {
    test('直接キー・コントロールキー大小正規化・Metaキー・#コマンドを日英で解決できること', () {
      expect(CommandLabelHelper.lookupLabel('c', langCode: 'ja'), '閉める');
      expect(CommandLabelHelper.lookupLabel('c', langCode: 'en'), 'Close');

      // コントロールキーは大文字・Ctrl-表記ともに正規化される
      expect(CommandLabelHelper.lookupLabel('^D', langCode: 'ja'), '蹴る');
      expect(CommandLabelHelper.lookupLabel('^d', langCode: 'ja'), '蹴る');
      expect(CommandLabelHelper.lookupLabel('Ctrl-D', langCode: 'en'), 'Kick');
      expect(CommandLabelHelper.lookupLabel('Ctrl+A', langCode: 'ja'), '再実行');

      // Meta キーは大文字・小文字を区別する
      expect(CommandLabelHelper.lookupLabel('M-a', langCode: 'ja'), '整理');
      expect(CommandLabelHelper.lookupLabel('M-A', langCode: 'ja'), '注釈');
      expect(CommandLabelHelper.lookupLabel('M-u', langCode: 'ja'), '罠解除');
      expect(CommandLabelHelper.lookupLabel('M-u', langCode: 'en'), 'Untrap');

      // #拡張コマンドとコマンド名単体（dokeylist の ef_txt）
      expect(CommandLabelHelper.lookupLabel('#jump', langCode: 'ja'), '跳ぶ');
      expect(CommandLabelHelper.lookupLabel('jump', langCode: 'en'), 'Jump');
      expect(CommandLabelHelper.lookupLabel('#explore', langCode: 'ja'), '探索Mode');

      // 移動キーや未定義コマンドは null
      expect(CommandLabelHelper.lookupLabel('h', langCode: 'ja'), isNull);
      expect(CommandLabelHelper.lookupLabel('unknown_cmd', langCode: 'ja'), isNull);
    });
  });

  group('CommandLabelHelper.matchHelpLines', () {
    test('help_jp では記号説明節を除外し、コマンド節のみラベル付与すること', () {
      final lines = [
        '        NetHack へようこそ!',
        '        ?       巻物。',
        '        [       防具。',
        'コマンド:',
        '        ?       ヘルプメニュー。',
        '        ^D      蹴る（主に扉）。',
        '        c       扉を閉める。',
        '        Da      確認なしで全アイテムを落とす。',
      ];
      expect(CommandLabelHelper.isCommandHelpDocument(lines), isTrue);

      final matches = CommandLabelHelper.matchHelpLines(lines, langCode: 'ja');
      // 記号説明節には付与されない
      expect(matches[1], isNull);
      expect(matches[2], isNull);
      // コマンド節のみ付与される
      expect(matches[4]?.label, 'ヘルプ');
      expect(matches[5]?.label, '蹴る');
      expect(matches[6]?.label, '閉める');
      // サブ例示行 Da は除外される
      expect(matches[7], isNull);
    });

    test('hh_jp の一般コマンド・ゲームコマンド・Meta・number_pad 節を正しく解析すること', () {
      final lines = [
        '移動コマンド:',
        'y k u   7 8 9',
        '一般コマンド:',
        '?     help       ヘルプ文章を表示',
        'ゲームコマンド:',
        '^D    kick       蹴る（扉や箱など）',
        'M-u   untrap     罠を解除する',
        '),[,=,",(        指定した記号の装備中のアイテムを表示',
        'number_pad オプションが有効な場合、通常の移動キーが以下のコマンドに',
        'k     kick       何かを蹴る（主に扉）',
      ];
      expect(CommandLabelHelper.isCommandHelpDocument(lines), isTrue);

      final matches = CommandLabelHelper.matchHelpLines(lines, langCode: 'ja');
      expect(matches[3]?.label, 'ヘルプ');
      expect(matches[5]?.label, '蹴る');
      expect(matches[6]?.label, '罠解除');
      expect(matches[7], isNull);
      expect(matches[9]?.label, '蹴る');
    });

    test('dokeylist（日英）で一般・ゲームコマンドに付与し、デバッグ節には付与しないこと', () {
      final lines = [
        '    Full Current Key Bindings List',
        'Direction keys:',
        'h       west',
        'General commands:',
        '?       help          display help',
        'Game commands:',
        '^D      kick          kick something',
        '#jump                 jump to another location',
        'Debug mode commands:',
        '^W      wish          wish for something',
      ];
      expect(CommandLabelHelper.isCommandHelpDocument(lines), isTrue);

      final matches = CommandLabelHelper.matchHelpLines(lines, langCode: 'en');
      expect(matches[2], isNull);
      expect(matches[4]?.label, 'Help');
      expect(matches[6]?.label, 'Kick');
      expect(matches[7]?.label, 'Jump');
      expect(matches[9], isNull);
    });

    test('非ヘルプテキスト（通常メッセージ・スコア表等）では一切付与しないこと', () {
      final lines = [
        'No  Points     Name',
        ' 1     1000    Wizard-Elf-Mal',
        'c       close   普通の文章',
      ];
      expect(CommandLabelHelper.isCommandHelpDocument(lines), isFalse);
      final matches = CommandLabelHelper.matchHelpLines(lines, langCode: 'ja');
      expect(matches.every((e) => e == null), isTrue);
    });
  });

  group('CommandLabelHelper.extractGuidebookCommand', () {
    test('ガイドブックの箇条書きコマンド行から日英ラベルを抽出できること', () {
      final m1 = CommandLabelHelper.extractGuidebookCommand(
        '- `^D` : 何かを蹴ります（kick）。',
        langCode: 'ja',
      );
      expect(m1?.commandKey, '^D');
      expect(m1?.label, '蹴る');

      final m2 = CommandLabelHelper.extractGuidebookCommand(
        '- `` ` `` : Display known items for one class.',
        langCode: 'en',
      );
      expect(m2?.commandKey, '`');
      expect(m2?.label, 'KwnClass');

      final m3 = CommandLabelHelper.extractGuidebookCommand(
        '- `#twoweapon` : Toggle two-weapon combat.',
        langCode: 'en',
      );
      expect(m3?.label, 'TwoWep');
    });
  });

  group('CommandLabelHelper.lookupDescription（&コマンド公式説明との整合）', () {
    test('extCmdList が渡された場合は C コア公式説明 (ef_desc) を最優先で返すこと', () {
      final mockExtCmds = [
        {'command': '#kick', 'description': '公式テスト説明: 扉を蹴る'},
        {'command': 'tip', 'description': '公式テスト説明: 容器を空にする'},
      ];

      expect(
        CommandLabelHelper.lookupDescription(
          '^d',
          langCode: 'ja',
          extCmdList: mockExtCmds,
        ),
        '公式テスト説明: 扉を蹴る',
      );
      expect(
        CommandLabelHelper.lookupDescription(
          'M-T',
          langCode: 'ja',
          extCmdList: mockExtCmds,
        ),
        '公式テスト説明: 容器を空にする',
      );
    });

    test('初期コマンドパネル全4枚および初期ショートカット9枠の全ボタンに日英の1行解説が存在すること', () {
      final allCmds = <String>{};
      for (final panel in NetHackCmdPanel.defaultPanels) {
        for (final item in CmdItem.parseCmds(panel['cmds']!)) {
          allCmds.add(item.command);
        }
      }
      for (final raw in NetHackShortcutPad.defaultShortcuts) {
        for (final item in CmdItem.parseCmds(raw)) {
          allCmds.add(item.command);
        }
      }

      for (final cmd in allCmds) {
        final descJa = CommandLabelHelper.lookupDescription(cmd, langCode: 'ja');
        final descEn = CommandLabelHelper.lookupDescription(cmd, langCode: 'en');
        expect(descJa, isNotNull, reason: '日本語解説が欠落: $cmd');
        expect(descJa!.trim(), isNotEmpty, reason: '日本語解説が空: $cmd');
        expect(descEn, isNotNull, reason: '英語解説が欠落: $cmd');
        expect(descEn!.trim(), isNotEmpty, reason: '英語解説が空: $cmd');
      }
    });
  });
}
