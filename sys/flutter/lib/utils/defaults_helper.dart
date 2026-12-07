import 'dart:io';
import 'package:flutter/material.dart';
import 'app_prefs.dart';

/// NetHack の defaults.nh ファイルおよび SharedPreferences との連動を管理するヘルパークラス
class DefaultsHelper {
  /// アプリの設定画面から管理・変更を行うオプションキーの集合
  /// これ以外のオプション（例: color, dumplog 等）は一切改変せず保持する
  static const Set<String> managedKeys = {
    'name',
    'tutorial',
    'tutorial_mode',
    'autopickup',
    'pickup_types',
    'time',
    'showexp',
    'price_quotes',
    'dogname',
    'catname',
    'horsename',
    'fruit',
    'hitpointbar',
    'hilite_status',
    'menucolor',
    'cmdassist',
    'safe_wait',
    'autoquiver',
    'number_pad',
    'blind',
    'nudist',
    'deaf',
    'pauper',
    'bones',
    'symset',
    'roguesymset',
    'runmode',
    'statuslines',
    'weaponstatus',
    'armorstatus',
    'terrainstatus',
    'perm_invent',
  };

  /// NetHack 5.0 symbols で定義されている有効な通常階層用シンボルセット名
  static const Set<String> validSymsets = {
    'Default',
    'IBMGraphics_1',
    'IBMGraphics_2',
    'DECgraphics',
    'MACgraphics',
    'Enhanced1',
    'Enhanced2',
  };

  /// NetHack 5.0 symbols で定義されている有効なローグ階層用シンボルセット名 (Restrictions: rogue)
  static const Set<String> validRogueSymsets = {
    'Default',
    'RogueIBM',
    'RogueEpyx',
    'RogueWindows',
  };

  static const String managedHeaderComment = '# *** Managed Options by Settings ***';
  static const String cmdassistMigrationKey = '__cmdassist_default_migrated_v1__';

  /// 旧デフォルトの `OPTIONS=!cmdassist`（単独行）が未変更のまま残っている既存ユーザーのみ、
  /// 1 回限り `OPTIONS=cmdassist`（有効）へ安全に移行する。
  /// 既に `nh_opt_cmdassist` が保存済み、または複合行等で独自編集されている場合は変更しない。
  static Future<bool> migrateLegacyCmdassistIfNeeded(
    String filePath,
    AppPrefs prefs,
  ) async {
    if (prefs.getBool(cmdassistMigrationKey) ?? false) {
      return false;
    }

    bool migrated = false;
    if (!prefs.containsKey('nh_opt_cmdassist')) {
      final file = File(filePath);
      if (await file.exists()) {
        final content = await file.readAsString();
        final legacyLinePattern =
            RegExp(r'^([ \t]*)OPTIONS\s*=\s*!cmdassist([ \t]*)$', multiLine: true);
        if (legacyLinePattern.hasMatch(content)) {
          final updated = content.replaceAllMapped(
            legacyLinePattern,
            (m) => '${m.group(1)}OPTIONS=cmdassist${m.group(2)}',
          );
          await file.writeAsString(updated, flush: true);
          await prefs.setBool('nh_opt_cmdassist', true);
          migrated = true;
        }
      }
    }

    await prefs.setBool(cmdassistMigrationKey, true);
    return migrated;
  }

  /// defaults.nh 内の管理対象オプション保持用マップ
  final Map<String, String> _options = {};

  /// 文字列を指定した文字数（UTF-8 のルーン数/文字単位）で切り詰める（改行コードは自動除去）
  static String truncateUtf8Chars(String text, int maxChars) {
    if (text.isEmpty || maxChars <= 0) return '';
    final sanitized = text.replaceAll(RegExp(r'[\r\n]'), '');
    final characters = sanitized.characters;
    if (characters.length <= maxChars) return sanitized;
    return characters.take(maxChars).toString();
  }

  /// defaults.nh ファイルを読み込み、管理対象の OPTIONS をパースする
  Future<void> loadFromFile(String filePath) async {
    _options.clear();
    final file = File(filePath);
    if (!await file.exists()) {
      debugPrint("defaults.nh not found at $filePath");
      return;
    }

    try {
      final lines = await file.readAsLines();
      bool hasActiveHiliteStatus = false;
      bool hasActiveMenuColor = false;

      for (var line in lines) {
        final trimmed = line.trim();

        // hilite_status と MENUCOLOR / menucolors の有効行（先頭コメントなし）の存在チェック
        if (!trimmed.startsWith('#')) {
          if (trimmed.startsWith('OPTIONS=hilite_status:') || trimmed.startsWith('OPTIONS=statushilites')) {
            hasActiveHiliteStatus = true;
          }
          if (trimmed.startsWith('MENUCOLOR=') || trimmed.startsWith('MENUCOLOR ') || trimmed.contains('menucolors') || trimmed.contains('menucolor')) {
            hasActiveMenuColor = true;
          }
        }

        // コメント行や空行はパースからはスキップ
        if (trimmed.isEmpty || trimmed.startsWith('#')) continue;

        if (trimmed.startsWith('OPTIONS=')) {
          final content = trimmed.substring('OPTIONS='.length);
          _parseOptionsLine(content);
        }
      }

      // hilite_status および menucolor の全体判定結果を保存（テンプレートが存在する限りデフォルト ON (true)）
      _options['hilite_status'] = hasActiveHiliteStatus ? 'true' : 'false';
      _options['menucolor'] = hasActiveMenuColor ? 'true' : 'false';
    } catch (e) {
      debugPrint("Error reading defaults.nh: $e");
    }
  }

  /// 1行の OPTIONS=... 内容（カンマ区切りを含む）から管理対象オプションのみパースする
  void _parseOptionsLine(String lineContent) {
    final tokens = _splitCommaTokens(lineContent);
    for (var token in tokens) {
      token = token.trim();
      if (token.isEmpty) continue;

      String key = '';
      String val = '';
      bool isBool = false;
      bool boolVal = true;

      if (token.contains(':')) {
        final colonIdx = token.indexOf(':');
        key = token.substring(0, colonIdx).trim();
        val = token.substring(colonIdx + 1).trim();
      } else if (token.startsWith('!')) {
        key = token.substring(1).trim();
        isBool = true;
        boolVal = false;
      } else if (token == 'DECgraphics' || token == 'IBMgraphics') {
        key = 'symset';
        val = token;
        isBool = false;
      } else {
        key = token.trim();
        isBool = true;
        boolVal = true;
      }

      // hilite_status は個別の _parseOptionsLine ではなく行単位の全走査で一括判定するためここでの単独登録はスキップ
      if (key == 'hilite_status' || key == 'menucolor') continue;

      if (managedKeys.contains(key)) {
        if (key == 'number_pad') {
          if (isBool) {
            _options[key] = boolVal ? '1' : '0';
          } else {
            _options[key] = val;
          }
        } else if (key == 'statuslines') {
          if (isBool) {
            _options[key] = '2';
          } else {
            _options[key] = val.trim() == '3' ? '3' : '2';
          }
        } else if (isBool) {
          _options[key] = boolVal ? 'true' : 'false';
        } else {
          _options[key] = val;
        }
      }
    }
  }

  /// 引用符や文字列内のカンマを保護しながらカンマ分割
  List<String> _splitCommaTokens(String content) {
    final result = <String>[];
    final buffer = StringBuffer();
    bool inQuote = false;

    for (int i = 0; i < content.length; i++) {
      final char = content[i];
      if (char == '"' || char == "'") {
        inQuote = !inQuote;
        buffer.write(char);
      } else if (char == ',' && !inQuote) {
        result.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(char);
      }
    }
    if (buffer.isNotEmpty) {
      result.add(buffer.toString());
    }
    return result;
  }

  /// 指定キーのオプション値を取得
  String? getOption(String key) => _options[key];

  /// ブールオプションの値を取得 (未設定時のデフォルト値を指定可能)
  bool getBoolOption(String key, {bool defaultValue = false}) {
    final val = _options[key];
    if (val == null) return defaultValue;
    return val.toLowerCase() == 'true';
  }

  /// オプションの値をセットする
  void setOption(String key, String value) {
    if (managedKeys.contains(key)) {
      _options[key] = value;
    }
  }

  /// ブールオプションの値をセットする
  void setBoolOption(String key, bool value) {
    if (managedKeys.contains(key)) {
      _options[key] = value ? 'true' : 'false';
    }
  }

  /// 現在の _options の状態を defaults.nh ファイルに反映・保存する
  Future<void> saveToFile(String filePath) async {
    final file = File(filePath);
    List<String> lines = [];
    if (await file.exists()) {
      lines = await file.readAsLines();
    }

    final newLines = <String>[];
    bool headerAlreadyPresent = false;

    final hiliteStatusOn = getBoolOption('hilite_status', defaultValue: true);
    final menucolorOn = getBoolOption('menucolor', defaultValue: true);

    final handledKeys = <String>{'hilite_status', 'menucolor'};

    for (var line in lines) {
      var trimmed = line.trim();

      // 重複ヘッダーコメントの除去
      if (trimmed == managedHeaderComment) {
        if (headerAlreadyPresent) {
          continue;
        }
        headerAlreadyPresent = true;
      }

      // 1. hilite_status 行のコメントアウト／コメント解除トグル処理
      final isHiliteLine = trimmed.startsWith('OPTIONS=hilite_status:') ||
          trimmed.startsWith('#OPTIONS=hilite_status:') ||
          trimmed.startsWith('# OPTIONS=hilite_status:') ||
          trimmed.startsWith('OPTIONS=statushilites') ||
          trimmed.startsWith('#OPTIONS=statushilites') ||
          trimmed.startsWith('# OPTIONS=statushilites');

      if (isHiliteLine) {
        if (hiliteStatusOn) {
          if (trimmed.startsWith('#')) {
            var activeLine = trimmed.substring(1).trim();
            newLines.add(activeLine);
          } else {
            newLines.add(line);
          }
        } else {
          if (!trimmed.startsWith('#')) {
            newLines.add('#$trimmed');
          } else {
            newLines.add(line);
          }
        }
        continue;
      }

      // 2. MENUCOLOR 行のコメントアウト／コメント解除トグル処理
      final isMenuColorLine = trimmed.startsWith('MENUCOLOR=') ||
          trimmed.startsWith('MENUCOLOR ') ||
          trimmed.startsWith('#MENUCOLOR=') ||
          trimmed.startsWith('# MENUCOLOR=') ||
          trimmed.startsWith('#MENUCOLOR ') ||
          trimmed.startsWith('# MENUCOLOR ') ||
          trimmed.contains('menucolors') ||
          trimmed.contains('menucolor');

      if (isMenuColorLine) {
        if (menucolorOn) {
          if (trimmed.startsWith('#')) {
            var activeLine = trimmed.substring(1).trim();
            newLines.add(activeLine);
          } else {
            newLines.add(line);
          }
        } else {
          if (!trimmed.startsWith('#')) {
            newLines.add('#$trimmed');
          } else {
            newLines.add(line);
          }
        }
        continue;
      }

      // 3. 既存の OPTIONS= 行内のインプレース（その場）直接更新・置換処理
      if (trimmed.startsWith('OPTIONS=')) {
        final content = trimmed.substring('OPTIONS='.length);
        final tokens = _splitCommaTokens(content);
        final updatedTokens = <String>[];
        bool lineModified = false;

        for (var token in tokens) {
          final t = token.trim();
          if (t.isEmpty) continue;

          String key = '';
          if (t.contains(':')) {
            key = t.substring(0, t.indexOf(':')).trim();
          } else if (t.startsWith('!')) {
            key = t.substring(1).trim();
          } else {
            key = t.trim();
          }

          if (managedKeys.contains(key) && _options.containsKey(key)) {
            final val = _options[key]!;
            handledKeys.add(key);
            lineModified = true;

            if (key == 'number_pad') {
              updatedTokens.add('number_pad:${val.trim()}');
            } else if (key == 'statuslines') {
              updatedTokens.add('statuslines:${val.trim() == '3' ? '3' : '2'}');
            } else if (key == 'tutorial' || key == 'tutorial_mode') {
              if (val == 'always_tutorial' || val == 'true') {
                updatedTokens.add('tutorial');
              } else if (val == 'always_normal' || val == 'false') {
                updatedTokens.add('!tutorial');
              } else {
                // ask (0: 毎回確認) や未設定の場合はトークンを除外する
              }
            } else if (val.toLowerCase() == 'true') {
              updatedTokens.add(key);
            } else if (val.toLowerCase() == 'false') {
              updatedTokens.add('!$key');
            } else if (val.trim().isNotEmpty) {
              updatedTokens.add('$key:${val.trim()}');
            } else {
              // 空文字列（設定解除・削除）の場合はトークンを追加せず除外する
            }
          } else if (t == 'DECgraphics' || t == 'IBMgraphics' || key == 'symset') {
            handledKeys.add('symset');
            lineModified = true;
            var targetSymset = _options['symset'] ?? 'IBMGraphics_2';
            if (!validSymsets.contains(targetSymset)) {
              targetSymset = 'IBMGraphics_2';
            }
            updatedTokens.add('symset:$targetSymset');
          } else if (key == 'roguesymset') {
            handledKeys.add('roguesymset');
            lineModified = true;
            var targetRogue = _options['roguesymset'] ?? 'Default';
            if (!validRogueSymsets.contains(targetRogue)) {
              targetRogue = 'Default';
            }
            updatedTokens.add('roguesymset:$targetRogue');
          } else {
            updatedTokens.add(t);
          }
        }

        if (updatedTokens.isNotEmpty) {
          final normalizedLine = 'OPTIONS=${updatedTokens.join(', ')}';
          // 管理対象キーを含む行、または100文字を超える危険な長大OPTIONS行のみを安全に正規化・修復する
          if (lineModified || (line.trim().length > 100 && normalizedLine != line.trim())) {
            newLines.add(normalizedLine);
            continue;
          }
        } else if (lineModified) {
          // その OPTIONS= 行の全トークンが削除されて空になった場合は行自体を除去する
          continue;
        }
      }

      // その他のコメント・空行・未処理行はそのまま100%保持
      newLines.add(line);
    }

    // ファイル内に一度も登場しなかった「完全未処理の新規キー」のみを末尾管理セクションに追加
    final pendingLines = <String>[];
    _options.forEach((key, val) {
      if (handledKeys.contains(key)) return;
      // symset および roguesymset は後続の専用ブロックで一括制御するため汎用ループからは除外
      if (key == 'symset' || key == 'roguesymset') return;

      if (key == 'tutorial' || key == 'tutorial_mode') {
        if (val == 'always_tutorial' || val == 'true') {
          pendingLines.add('OPTIONS=tutorial');
        } else if (val == 'always_normal' || val == 'false') {
          pendingLines.add('OPTIONS=!tutorial');
        }
        return;
      }

      if (key == 'number_pad') {
        pendingLines.add('OPTIONS=number_pad:$val');
      } else if (key == 'statuslines') {
        pendingLines.add('OPTIONS=statuslines:${val.trim() == '3' ? '3' : '2'}');
      } else if (val.toLowerCase() == 'true') {
        pendingLines.add('OPTIONS=$key');
      } else if (val.toLowerCase() == 'false') {
        pendingLines.add('OPTIONS=!$key');
      } else if (val.trim().isNotEmpty) {
        pendingLines.add('OPTIONS=$key:$val');
      }
    });

    if (!handledKeys.contains('symset')) {
      var targetSymset = _options['symset'] ?? 'IBMGraphics_2';
      if (!validSymsets.contains(targetSymset)) {
        targetSymset = 'IBMGraphics_2';
      }
      pendingLines.add('OPTIONS=symset:$targetSymset');
      handledKeys.add('symset');
    }
    if (!handledKeys.contains('roguesymset') && _options.containsKey('roguesymset')) {
      var targetRogue = _options['roguesymset']!.trim();
      if (!validRogueSymsets.contains(targetRogue)) {
        targetRogue = 'Default';
      }
      if (targetRogue.isNotEmpty) {
        pendingLines.add('OPTIONS=roguesymset:$targetRogue');
        handledKeys.add('roguesymset');
      }
    }

    if (pendingLines.isNotEmpty) {
      if (!headerAlreadyPresent) {
        newLines.add(managedHeaderComment);
      }
      newLines.addAll(pendingLines);
    }

    try {
      await file.writeAsString('${newLines.join('\n')}\n', flush: true);
    } catch (e) {
      debugPrint("Error writing to defaults.nh: $e");
    }
  }

  /// SharedPreferences と defaults.nh 間の同期
  Future<void> syncFromFileToPrefs(String filePath) async {
    await loadFromFile(filePath);
    final prefs = await AppPrefs.getInstance();

    // チュートリアル確認 (0: 毎回確認, 1: 常に開始, 2: 常に通常プレイ)
    final tutorialVal = getOption('tutorial');
    if (tutorialVal != null) {
      if (tutorialVal.startsWith('!')) {
        await prefs.setInt('nh_opt_tutorial_mode', 2);
      } else {
        await prefs.setInt('nh_opt_tutorial_mode', 1);
      }
    } else {
      await prefs.setInt('nh_opt_tutorial_mode', 0);
    }

    // 自動拾い (autopickup): デフォルト ON (true)
    final autopickupVal = getOption('autopickup');
    if (autopickupVal != null) {
      await prefs.setBool('nh_opt_autopickup', autopickupVal.toLowerCase() == 'true');
    } else {
      if (!prefs.containsKey('nh_opt_autopickup')) {
        await prefs.setBool('nh_opt_autopickup', true);
      }
    }

    // 自動拾い種別 (pickup_types)
    final pickupTypesVal = getOption('pickup_types');
    if (pickupTypesVal != null) {
      await prefs.setString('nh_opt_pickup_types', pickupTypesVal);
    } else if (!prefs.containsKey('nh_opt_pickup_types')) {
      await prefs.setString('nh_opt_pickup_types', r'$"=/!?+');
    }

    // 経過ターン表示 (time)
    final timeVal = getOption('time');
    if (timeVal != null) {
      await prefs.setBool('nh_opt_time', timeVal.toLowerCase() == 'true');
    }

    // 経験値表示 (showexp)
    final showexpVal = getOption('showexp');
    if (showexpVal != null) {
      await prefs.setBool('nh_opt_showexp', showexpVal.toLowerCase() == 'true');
    }

    // 価格見積表示 (price_quotes)
    final priceQuotesVal = getOption('price_quotes');
    if (priceQuotesVal != null) {
      await prefs.setBool('nh_opt_price_quotes', priceQuotesVal.toLowerCase() == 'true');
    }

    // HPバー表示 (hitpointbar): defaults.nh に指定があれば優先、なければデフォルト ON (true)
    final hitpointbarVal = getOption('hitpointbar');
    if (hitpointbarVal != null) {
      await prefs.setBool('nh_opt_hitpointbar', hitpointbarVal.toLowerCase() == 'true');
    } else {
      if (!prefs.containsKey('nh_opt_hitpointbar')) {
        await prefs.setBool('nh_opt_hitpointbar', true);
      }
    }

    // ステータスハイライト (hilite_status): デフォルト ON (true)
    final hiliteStatusVal = getOption('hilite_status');
    if (hiliteStatusVal != null) {
      await prefs.setBool('nh_opt_hilite_status', hiliteStatusVal.toLowerCase() == 'true');
    } else {
      if (!prefs.containsKey('nh_opt_hilite_status')) {
        await prefs.setBool('nh_opt_hilite_status', true);
      }
    }

    // メニューのカラー表示 (menucolor): デフォルト ON (true)
    final menucolorVal = getOption('menucolor');
    if (menucolorVal != null) {
      await prefs.setBool('nh_opt_menucolor', menucolorVal.toLowerCase() == 'true');
    } else {
      if (!prefs.containsKey('nh_opt_menucolor')) {
        await prefs.setBool('nh_opt_menucolor', true);
      }
    }

    // 操作アシスト (cmdassist): デフォルト ON (true)
    final cmdassistVal = getOption('cmdassist');
    if (cmdassistVal != null) {
      await prefs.setBool('nh_opt_cmdassist', cmdassistVal.toLowerCase() == 'true');
    } else if (!prefs.containsKey('nh_opt_cmdassist')) {
      await prefs.setBool('nh_opt_cmdassist', true);
    }

    // 隣接敵がいる際の誤待機防止 (safe_wait): C コア既定に合わせデフォルト ON (true)
    final safeWaitVal = getOption('safe_wait');
    if (safeWaitVal != null) {
      await prefs.setBool('nh_opt_safe_wait', safeWaitVal.toLowerCase() == 'true');
    } else if (!prefs.containsKey('nh_opt_safe_wait')) {
      await prefs.setBool('nh_opt_safe_wait', true);
    }

    // 射撃時の矢弾自動装填 (autoquiver): C コア既定に合わせデフォルト OFF (false)
    final autoquiverVal = getOption('autoquiver');
    if (autoquiverVal != null) {
      await prefs.setBool('nh_opt_autoquiver', autoquiverVal.toLowerCase() == 'true');
    } else if (!prefs.containsKey('nh_opt_autoquiver')) {
      await prefs.setBool('nh_opt_autoquiver', false);
    }

    // 主人公名 & ペット名 & 果物名 (defaults.nh に指定がない場合は空文字＝設定なしに更新)
    final nameVal = getOption('name');
    await prefs.setString('nh_opt_name', nameVal ?? '');

    final dognameVal = getOption('dogname');
    await prefs.setString('nh_opt_dogname', dognameVal ?? '');

    final catnameVal = getOption('catname');
    await prefs.setString('nh_opt_catname', catnameVal ?? '');

    final horsenameVal = getOption('horsename');
    await prefs.setString('nh_opt_horsename', horsenameVal ?? '');

    final fruitVal = getOption('fruit');
    await prefs.setString('nh_opt_fruit', fruitVal ?? '');

    // テンキー移動 (number_pad): int型 (デフォルト: 0)
    final numberPadVal = getOption('number_pad');
    if (numberPadVal != null) {
      final parsedInt = int.tryParse(numberPadVal) ?? (numberPadVal.toLowerCase() == 'true' ? 1 : 0);
      await prefs.setInt('nh_opt_number_pad', parsedInt);
    } else {
      if (!prefs.containsKey('nh_opt_number_pad')) {
        await prefs.setInt('nh_opt_number_pad', 0);
      }
    }

    // ハードモード・縛りプレイ設定 (デフォルト: blind, nudist, deaf, pauper は false、bones は true)
    final blindVal = getOption('blind');
    await prefs.setBool('nh_opt_blind', blindVal?.toLowerCase() == 'true');

    final nudistVal = getOption('nudist');
    await prefs.setBool('nh_opt_nudist', nudistVal?.toLowerCase() == 'true');

    final deafVal = getOption('deaf');
    await prefs.setBool('nh_opt_deaf', deafVal?.toLowerCase() == 'true');

    final pauperVal = getOption('pauper');
    await prefs.setBool('nh_opt_pauper', pauperVal?.toLowerCase() == 'true');

    final bonesVal = getOption('bones');
    if (bonesVal != null) {
      await prefs.setBool('nh_opt_bones', bonesVal.toLowerCase() == 'true');
    } else {
      if (!prefs.containsKey('nh_opt_bones')) {
        await prefs.setBool('nh_opt_bones', true);
      }
    }

    // シンボルセット設定 (symset / roguesymset)
    final symsetVal = getOption('symset');
    if (symsetVal != null && symsetVal.isNotEmpty) {
      await prefs.setString('nh_opt_symset', symsetVal);
    } else if (!prefs.containsKey('nh_opt_symset')) {
      await prefs.setString('nh_opt_symset', 'IBMGraphics_2');
    }

    final roguesymsetVal = getOption('roguesymset');
    if (roguesymsetVal != null && roguesymsetVal.isNotEmpty) {
      await prefs.setString('nh_opt_roguesymset', roguesymsetVal);
    } else if (!prefs.containsKey('nh_opt_roguesymset')) {
      await prefs.setString('nh_opt_roguesymset', 'RogueEpyx');
    }

    // 走行時マップ更新 (runmode): デフォルト walk
    final runmodeVal = getOption('runmode');
    if (runmodeVal != null && runmodeVal.isNotEmpty) {
      await prefs.setString('nh_opt_runmode', runmodeVal);
    } else if (!prefs.containsKey('nh_opt_runmode')) {
      await prefs.setString('nh_opt_runmode', 'walk');
    }

    // ステータス行数 (statuslines): int型 (2 or 3, デフォルト: 2)
    final statuslinesVal = getOption('statuslines');
    if (statuslinesVal != null) {
      final parsedLines = (int.tryParse(statuslinesVal.trim()) ?? 2) >= 3 ? 3 : 2;
      await prefs.setInt('nh_opt_statuslines', parsedLines);
    } else if (!prefs.containsKey('nh_opt_statuslines')) {
      await prefs.setInt('nh_opt_statuslines', 2);
    }

    // 追加ステータス項目 (weaponstatus / armorstatus / terrainstatus) および常時表示インベントリ (perm_invent): デフォルト false
    for (final entry in const {
      'weaponstatus': 'nh_opt_weaponstatus',
      'armorstatus': 'nh_opt_armorstatus',
      'terrainstatus': 'nh_opt_terrainstatus',
      'perm_invent': 'nh_opt_perm_invent',
    }.entries) {
      final val = getOption(entry.key);
      if (val != null) {
        await prefs.setBool(entry.value, val.toLowerCase() == 'true');
      } else if (!prefs.containsKey(entry.value)) {
        await prefs.setBool(entry.value, false);
      }
    }
  }

  /// SharedPreferences の現在値を defaults.nh ファイルに反映保存する
  Future<void> syncFromPrefsToFile(String filePath) async {
    await loadFromFile(filePath);
    final prefs = await AppPrefs.getInstance();

    final tutorialMode = prefs.getInt('nh_opt_tutorial_mode') ?? 0;
    if (tutorialMode == 1) {
      setOption('tutorial', 'always_tutorial');
    } else if (tutorialMode == 2) {
      setOption('tutorial', 'always_normal');
    } else {
      setOption('tutorial', 'ask');
    }
    if (prefs.containsKey('nh_opt_autopickup')) {
      setBoolOption('autopickup', prefs.getBool('nh_opt_autopickup') ?? true);
    }
    if (prefs.containsKey('nh_opt_pickup_types')) {
      final pTypes = prefs.getString('nh_opt_pickup_types') ?? '';
      setOption('pickup_types', pTypes.isEmpty ? r'$"=/!?+' : pTypes);
    } else if (prefs.getBool('nh_opt_autopickup') == true) {
      setOption('pickup_types', r'$"=/!?+');
      await prefs.setString('nh_opt_pickup_types', r'$"=/!?+');
    }
    if (prefs.containsKey('nh_opt_time')) {
      setBoolOption('time', prefs.getBool('nh_opt_time') ?? true);
    }
    if (prefs.containsKey('nh_opt_showexp')) {
      setBoolOption('showexp', prefs.getBool('nh_opt_showexp') ?? true);
    }
    if (prefs.containsKey('nh_opt_price_quotes')) {
      setBoolOption('price_quotes', prefs.getBool('nh_opt_price_quotes') ?? true);
    }
    if (prefs.containsKey('nh_opt_hitpointbar')) {
      setBoolOption('hitpointbar', prefs.getBool('nh_opt_hitpointbar') ?? true);
    }
    if (prefs.containsKey('nh_opt_hilite_status')) {
      setBoolOption('hilite_status', prefs.getBool('nh_opt_hilite_status') ?? true);
    }
    if (prefs.containsKey('nh_opt_menucolor')) {
      setBoolOption('menucolor', prefs.getBool('nh_opt_menucolor') ?? true);
    }
    if (prefs.containsKey('nh_opt_cmdassist')) {
      setBoolOption('cmdassist', prefs.getBool('nh_opt_cmdassist') ?? true);
    }
    if (prefs.containsKey('nh_opt_safe_wait')) {
      setBoolOption('safe_wait', prefs.getBool('nh_opt_safe_wait') ?? true);
    }
    if (prefs.containsKey('nh_opt_autoquiver')) {
      setBoolOption('autoquiver', prefs.getBool('nh_opt_autoquiver') ?? false);
    }
    if (prefs.containsKey('nh_opt_name')) {
      setOption('name', prefs.getString('nh_opt_name') ?? '');
    }

    if (prefs.containsKey('nh_opt_dogname')) {
      setOption('dogname', prefs.getString('nh_opt_dogname') ?? '');
    }
    if (prefs.containsKey('nh_opt_catname')) {
      setOption('catname', prefs.getString('nh_opt_catname') ?? '');
    }
    if (prefs.containsKey('nh_opt_horsename')) {
      setOption('horsename', prefs.getString('nh_opt_horsename') ?? '');
    }
    if (prefs.containsKey('nh_opt_fruit')) {
      setOption('fruit', prefs.getString('nh_opt_fruit') ?? '');
    }
    if (prefs.containsKey('nh_opt_number_pad')) {
      setOption('number_pad', (prefs.getInt('nh_opt_number_pad') ?? 0).toString());
    }

    // ハードモード・縛りプレイ設定
    if (prefs.containsKey('nh_opt_blind')) {
      setBoolOption('blind', prefs.getBool('nh_opt_blind') ?? false);
    }
    if (prefs.containsKey('nh_opt_nudist')) {
      setBoolOption('nudist', prefs.getBool('nh_opt_nudist') ?? false);
    }
    if (prefs.containsKey('nh_opt_deaf')) {
      setBoolOption('deaf', prefs.getBool('nh_opt_deaf') ?? false);
    }
    if (prefs.containsKey('nh_opt_pauper')) {
      setBoolOption('pauper', prefs.getBool('nh_opt_pauper') ?? false);
    }
    if (prefs.containsKey('nh_opt_bones')) {
      setBoolOption('bones', prefs.getBool('nh_opt_bones') ?? true);
    }
    if (prefs.containsKey('nh_opt_statuslines')) {
      final rawLines = prefs.getInt('nh_opt_statuslines') ?? 2;
      final safeLines = rawLines >= 3 ? 3 : 2;
      setOption('statuslines', safeLines.toString());
      if (rawLines != safeLines) {
        await prefs.setInt('nh_opt_statuslines', safeLines);
      }
    }
    if (prefs.containsKey('nh_opt_weaponstatus')) {
      setBoolOption('weaponstatus', prefs.getBool('nh_opt_weaponstatus') ?? false);
    }
    if (prefs.containsKey('nh_opt_armorstatus')) {
      setBoolOption('armorstatus', prefs.getBool('nh_opt_armorstatus') ?? false);
    }
    if (prefs.containsKey('nh_opt_terrainstatus')) {
      setBoolOption('terrainstatus', prefs.getBool('nh_opt_terrainstatus') ?? false);
    }
    if (prefs.containsKey('nh_opt_perm_invent')) {
      setBoolOption('perm_invent', prefs.getBool('nh_opt_perm_invent') ?? false);
    }

    final prefSymset = prefs.getString('nh_opt_symset');
    if (prefSymset != null && prefSymset.isNotEmpty) {
      if (validSymsets.contains(prefSymset)) {
        setOption('symset', prefSymset);
      } else {
        setOption('symset', 'IBMGraphics_2');
        await prefs.setString('nh_opt_symset', 'IBMGraphics_2');
      }
    }
    final prefRogue = prefs.getString('nh_opt_roguesymset');
    if (prefRogue != null && prefRogue.isNotEmpty) {
      if (validRogueSymsets.contains(prefRogue)) {
        setOption('roguesymset', prefRogue);
      } else {
        setOption('roguesymset', 'Default');
        await prefs.setString('nh_opt_roguesymset', 'Default');
      }
    }

    final prefRunmode = prefs.getString('nh_opt_runmode');
    if (prefRunmode != null && prefRunmode.isNotEmpty) {
      const validRunmodes = {'walk', 'run', 'crawl', 'teleport'};
      if (validRunmodes.contains(prefRunmode)) {
        setOption('runmode', prefRunmode);
      } else {
        setOption('runmode', 'walk');
        await prefs.setString('nh_opt_runmode', 'walk');
      }
    }

    await saveToFile(filePath);
  }

  /// アセットの defaults.nh と SharedPreferences のユーザー設定を安全に双方向マージする
  /// - 新規キー: アセットのデフォルト値を補完追加
  /// - 廃止キー: SharedPreferences から削除
  /// - 無効値: デフォルト値にフォールバック
  /// - 有効な既存設定: そのまま優先維持
  Future<void> mergeAssetDefaultsWithPrefs(String assetFilePath, String targetFilePath) async {
    final prefs = await AppPrefs.getInstance();

    // 1. アセット側の最新 defaults.nh を読込
    await loadFromFile(assetFilePath);
    final Map<String, String> assetDefaults = Map.from(_options);

    // 2. 廃止された旧オプションキーの安全クリーンアップ (無差別削除は行わず、明示的廃止キーのみ対処)
    const obsoleteKeys = <String>{'nh_opt_old_unused_key'};
    for (final prefKey in obsoleteKeys) {
      if (prefs.containsKey(prefKey)) {
        await prefs.remove(prefKey);
        debugPrint("DefaultsHelper: Removed obsolete option key '$prefKey'");
      }
    }

    // 3. 各 managedKeys の比較・補完・検証
    for (final optKey in managedKeys) {
      final prefKey = 'nh_opt_$optKey';
      final assetDefaultVal = assetDefaults[optKey];

      if (!prefs.containsKey(prefKey)) {
        // 新規キーの補完追加
        final defaultVal = (optKey == 'pickup_types' && (assetDefaultVal == null || assetDefaultVal.isEmpty))
            ? r'$"=/!?+'
            : assetDefaultVal;
        if (defaultVal != null) {
          if (optKey == 'number_pad' || optKey == 'tutorial_mode') {
            final int iVal = int.tryParse(defaultVal) ?? 0;
            await prefs.setInt(prefKey, iVal);
          } else if (optKey == 'statuslines') {
            final int iVal = (int.tryParse(defaultVal) ?? 2) >= 3 ? 3 : 2;
            await prefs.setInt(prefKey, iVal);
          } else if (optKey == 'name' || optKey == 'pickup_types' || optKey == 'dogname' || optKey == 'catname' || optKey == 'horsename' || optKey == 'fruit' || optKey == 'symset' || optKey == 'roguesymset' || optKey == 'runmode') {
            await prefs.setString(prefKey, defaultVal);
          } else {
            final bool bVal = defaultVal.toLowerCase() == 'true';
            await prefs.setBool(prefKey, bVal);
          }
          debugPrint("DefaultsHelper: Added new option '$prefKey' = $defaultVal");
        } else if (optKey == 'statuslines') {
          await prefs.setInt(prefKey, 2);
          debugPrint("DefaultsHelper: Added default option '$prefKey' = 2");
        } else if (optKey == 'runmode') {
          await prefs.setString(prefKey, 'walk');
          debugPrint("DefaultsHelper: Added default option '$prefKey' = walk");
        } else if (optKey == 'bones') {
          await prefs.setBool(prefKey, true);
          debugPrint("DefaultsHelper: Added default option '$prefKey' = true");
        } else if (optKey == 'blind' ||
            optKey == 'nudist' ||
            optKey == 'deaf' ||
            optKey == 'pauper' ||
            optKey == 'weaponstatus' ||
            optKey == 'armorstatus' ||
            optKey == 'terrainstatus' ||
            optKey == 'perm_invent') {
          await prefs.setBool(prefKey, false);
          debugPrint("DefaultsHelper: Added default option '$prefKey' = false");
        }
      } else {
        // 既存設定の検証と範囲外値のフォールバック
        if (optKey == 'number_pad') {
          final currentVal = prefs.getInt(prefKey);
          if (currentVal == null || currentVal < -1 || currentVal > 4) {
            await prefs.setInt(prefKey, 0);
          }
        } else if (optKey == 'statuslines') {
          final currentVal = prefs.getInt(prefKey);
          if (currentVal == null || (currentVal != 2 && currentVal != 3)) {
            await prefs.setInt(prefKey, 2);
          }
        } else if (optKey == 'tutorial_mode') {
          final currentVal = prefs.getInt(prefKey);
          if (currentVal == null || currentVal < 0 || currentVal > 2) {
            await prefs.setInt(prefKey, 0);
          }
        } else if (optKey == 'pickup_types') {
          final currentVal = prefs.getString(prefKey) ?? '';
          // 有効なピックアップ文字以外の不正文字が含まれる場合はデフォルトへリセット
          final validChars = RegExp(r'^[a-zA-Z0-9\$\"=/!\?\+\*\-\%\`\[\]\)\(\@\_\#]+$');
          if (currentVal.isNotEmpty && !validChars.hasMatch(currentVal)) {
            final defaultPickup = assetDefaultVal ?? r'$"=/!?+';
            await prefs.setString(prefKey, defaultPickup);
            debugPrint("DefaultsHelper: Invalid pickup_types '$currentVal' reset to '$defaultPickup'");
          }
        } else if (optKey == 'symset') {
          final currentVal = prefs.getString(prefKey);
          if (currentVal == null || currentVal.isEmpty || !validSymsets.contains(currentVal)) {
            await prefs.setString(prefKey, (assetDefaultVal != null && validSymsets.contains(assetDefaultVal)) ? assetDefaultVal : 'IBMGraphics_2');
          }
        } else if (optKey == 'roguesymset') {
          final currentVal = prefs.getString(prefKey);
          if (currentVal == null || currentVal.isEmpty || !validRogueSymsets.contains(currentVal)) {
            await prefs.setString(prefKey, (assetDefaultVal != null && validRogueSymsets.contains(assetDefaultVal)) ? assetDefaultVal : 'Default');
          }
        } else if (optKey == 'runmode') {
          final currentVal = prefs.getString(prefKey);
          const validRunmodes = {'walk', 'run', 'crawl', 'teleport'};
          if (currentVal == null || !validRunmodes.contains(currentVal)) {
            await prefs.setString(prefKey, (assetDefaultVal != null && validRunmodes.contains(assetDefaultVal)) ? assetDefaultVal : 'walk');
          }
        }
      }
    }

    // 4. ターゲットファイルが存在しないか不完全（MENUCOLOR/hilite_status等のルールが不足）な場合はアセットのフルテンプレートで初期化
    final targetFile = File(targetFilePath);
    if (!await targetFile.exists()) {
      final assetFile = File(assetFilePath);
      if (await assetFile.exists()) {
        await assetFile.copy(targetFilePath);
        debugPrint("DefaultsHelper: Target defaults.nh did not exist. Copied full asset template to '$targetFilePath'");
      }
    } else {
      try {
        final content = await targetFile.readAsString();
        if (content.trim().isEmpty) {
          final assetFile = File(assetFilePath);
          if (await assetFile.exists()) {
            await assetFile.copy(targetFilePath);
            debugPrint("DefaultsHelper: Target defaults.nh was empty. Reset with full asset template.");
          }
        }
      } catch (e) {
        debugPrint("Warning: Exception while checking target defaults.nh completeness: $e");
      }
    }

    // 5. マージ完了後の最新設定をターゲットdefaults.nhファイルに書き出し
    await syncFromPrefsToFile(targetFilePath);
  }
}

