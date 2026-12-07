import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/utils/command_label_helper.dart';

void main() {
  const movementCommands = {
    'movewest',
    'movesouth',
    'movenorth',
    'moveeast',
    'movesouthwest',
    'movenortheast',
    'movesoutheast',
    'movenorthwest',
  };

  /// Lua ファイル内の `tut_cmd_labels = { ... };` を抽出して Map に変換する
  Map<String, String> parseTutCmdLabels(String luaContent) {
    final blockMatch = RegExp(
      r'local\s+tut_cmd_labels\s*=\s*\{([\s\S]*?)\};',
    ).firstMatch(luaContent);
    expect(blockMatch, isNotNull, reason: 'tut_cmd_labels テーブルが存在すること');

    final map = <String, String>{};
    for (final m in RegExp(r'([a-zA-Z0-9_]+)\s*=\s*"([^"]+)"')
        .allMatches(blockMatch!.group(1)!)) {
      map[m.group(1)!] = m.group(2)!;
    }
    return map;
  }

  /// Lua ファイル内で `tut_key("...")` に渡されている全コマンド名を抽出する
  Set<String> extractTutKeyCalls(String luaContent) {
    return RegExp(r'tut_key\("([^"]+)"\)')
        .allMatches(luaContent)
        .map((m) => m.group(1)!)
        .toSet();
  }

  group('チュートリアル刻印とボタンラベル辞書の整合性検証', () {
    for (final spec in [
      (
        name: 'tut-1.lua (JP)',
        corePath: '../../c_core/nethack_jp/dat/tut-1.lua',
        assetPath: 'assets/nethackdir/tut-1_jp.lua',
        langCode: 'ja',
      ),
      (
        name: 'tut-2.lua (JP)',
        corePath: '../../c_core/nethack_jp/dat/tut-2.lua',
        assetPath: 'assets/nethackdir/tut-2_jp.lua',
        langCode: 'ja',
      ),
      (
        name: 'tut-1.lua (EN)',
        corePath: '../../c_core/nethack_en/dat/tut-1.lua',
        assetPath: 'assets/nethackdir/tut-1.lua',
        langCode: 'en',
      ),
      (
        name: 'tut-2.lua (EN)',
        corePath: '../../c_core/nethack_en/dat/tut-2.lua',
        assetPath: 'assets/nethackdir/tut-2.lua',
        langCode: 'en',
      ),
    ]) {
      test('${spec.name}: ラベル辞書一致・漏れなし・バイト長上限・アセット同期', () {
        final coreFile = File(spec.corePath);
        final assetFile = File(spec.assetPath);
        expect(coreFile.existsSync(), isTrue, reason: '${spec.corePath} が存在すること');
        expect(assetFile.existsSync(), isTrue, reason: '${spec.assetPath} が存在すること');

        final coreContent = coreFile.readAsStringSync();
        final assetContent = assetFile.readAsStringSync();
        expect(
          assetContent.replaceAll('\r\n', '\n'),
          coreContent.replaceAll('\r\n', '\n'),
          reason: '${spec.assetPath} が c_core 原本と同期されていること',
        );

        final labels = parseTutCmdLabels(coreContent);
        final usedCmds = extractTutKeyCalls(coreContent)
            .where((c) => !movementCommands.contains(c))
            .toSet();

        // 1. すべての非移動 tut_key() コマンドが tut_cmd_labels に登録されていること
        for (final cmd in usedCmds) {
          expect(
            labels.containsKey(cmd),
            isTrue,
            reason: '${spec.name}: tut_key("$cmd") のラベルが未登録',
          );
        }

        // 2. 登録ラベルが NetHackCmdPanel.commandLabelDictionary と 100% 一致すること
        for (final entry in labels.entries) {
          final expected = CommandLabelHelper.lookupLabel(
            entry.key,
            langCode: spec.langCode,
          );
          expect(
            entry.value,
            expected,
            reason:
                '${spec.name}: ${entry.key} のラベル (${entry.value}) が辞書 ($expected) と不一致',
          );
        }

        // 3. 全刻印行の展開後 UTF-8 バイト長が engrave.c の安全上限 (200B) 以内であること
        final engravingLines = coreContent
            .split('\n')
            .where((l) => l.contains('des.engraving('))
            .toList();
        expect(engravingLines, isNotEmpty);

        for (final line in engravingLines) {
          final textMatch = RegExp(r'text\s*=\s*(.+?),\s*degrade').firstMatch(line);
          if (textMatch == null) continue;
          var expr = textMatch.group(1)!;
          // 文字列連結を展開して最大長を見積もる（キー最大6文字 "Ctrl-D" を想定）
          expr = expr.replaceAllMapped(RegExp(r'tut_key\("([^"]+)"\)'), (m) {
            final cmd = m.group(1)!;
            final label = labels[cmd];
            return label != null ? '"Ctrl-X [$label]"' : '"h"';
          });
          expr = expr
              .replaceAll('movekeys', '"h j k l"')
              .replaceAll('diagmovekeys', '"b u n y"')
              .replaceAll('tut_ctrl_key', '"D"');
          final parts = RegExp(r'"((?:\\.|[^"\\])*)"')
              .allMatches(expr)
              .map((m) => m.group(1)!)
              .join();
          final byteLen = utf8.encode(parts).length;
          expect(
            byteLen,
            lessThanOrEqualTo(200),
            reason: '${spec.name}: 刻印が長すぎます ($byteLen B): $parts',
          );
        }
      });
    }

    test('dat/hh_jp がゲームコマンド・Meta キー節を含む完全版でありアセット同期済みであること', () {
      final coreHhJp = File('../../c_core/nethack_jp/dat/hh_jp');
      final assetHhJp = File('assets/nethackdir/hh_jp');
      expect(coreHhJp.existsSync(), isTrue);
      expect(assetHhJp.existsSync(), isTrue);

      final coreText = coreHhJp.readAsStringSync();
      final assetText = assetHhJp.readAsStringSync();
      expect(
        assetText.replaceAll('\r\n', '\n'),
        coreText.replaceAll('\r\n', '\n'),
      );
      expect(coreText.contains('ゲームコマンド:'), isTrue);
      expect(coreText.contains('^D    kick'), isTrue);
      expect(coreText.contains('M-u   untrap'), isTrue);
      expect(coreText.contains('M-w   wipe'), isTrue);
    });

    test('tut-1.lua (日英) に斜めすり抜け・[ここ]/[そこ] 案内刻印が存在し辞書ラベルと一致すること', () {
      final jpText = File('../../c_core/nethack_jp/dat/tut-1.lua').readAsStringSync();
      final enText = File('../../c_core/nethack_en/dat/tut-1.lua').readAsStringSync();

      final hereJp = CommandLabelHelper.lookupLabel('#herecmdmenu', langCode: 'ja');
      final thereJp = CommandLabelHelper.lookupLabel('#therecmdmenu', langCode: 'ja');
      final hereEn = CommandLabelHelper.lookupLabel('#herecmdmenu', langCode: 'en');
      final thereEn = CommandLabelHelper.lookupLabel('#therecmdmenu', langCode: 'en');

      expect(jpText.contains('coord = { 3,2 }'), isTrue);
      expect(jpText.contains('coord = { 3,7 }'), isTrue);
      expect(jpText.contains('[$hereJp]'), isTrue);
      expect(jpText.contains('coord = { 4,8 }'), isTrue);
      expect(jpText.contains('[$thereJp]'), isTrue);

      expect(enText.contains('coord = { 3,2 }'), isTrue);
      expect(enText.contains('coord = { 3,7 }'), isTrue);
      expect(enText.contains('[$hereEn]'), isTrue);
      expect(enText.contains('coord = { 4,8 }'), isTrue);
      expect(enText.contains('[$thereEn]'), isTrue);

      // パネル展開・#検索・持ち物・調べる・出口ガイドの5刻印と [Esc]/スライダー補足が存在すること
      for (final coord in [
        'coord = { 5,8 }',
        'coord = { 17,13 }',
        'coord = { 20,16 }',
        'coord = { 23,14 }',
        'coord = { 25,16 }',
      ]) {
        expect(jpText.contains(coord), isTrue, reason: 'JP に $coord が存在すること');
        expect(enText.contains(coord), isTrue, reason: 'EN に $coord が存在すること');
      }
      expect(jpText.contains('[Esc]'), isTrue);
      expect(enText.contains('[Esc]'), isTrue);
      expect(jpText.contains('スライダー'), isTrue);
      expect(enText.contains('slider'), isTrue);
    });
  });
}
