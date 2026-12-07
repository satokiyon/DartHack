import '../nethack_cmd_panel.dart';

/// ヘルプテキスト 1 行から抽出したコマンドキー位置とボタンラベル情報
class HelpCommandLineMatch {
  /// 行頭インデント＋キー部分の終了位置（この直後にラベルバッジを挿入する）
  final int insertAfterOffset;

  /// 検出したコマンドキー文字列（例: `^D`, `c`, `#jump`）
  final String commandKey;

  /// `NetHackCmdPanel.commandLabelDictionary` から解決したボタンラベル
  final String label;

  const HelpCommandLineMatch({
    required this.insertAfterOffset,
    required this.commandKey,
    required this.label,
  });
}

/// ガイドブック「4 コマンド」の項目行から抽出したコマンドキーとラベル情報
class GuidebookCommandMatch {
  /// バッククォート内のコマンドキー文字列（例: `a`, `^D`, `#adjust`, `` ` ``）
  final String commandKey;

  /// `NetHackCmdPanel.commandLabelDictionary` から解決したボタンラベル
  final String label;

  const GuidebookCommandMatch({
    required this.commandKey,
    required this.label,
  });
}

enum _HelpDocKind {
  none,
  longHelp, // dat/help, dat/help_jp
  shortHelp, // dat/hh, dat/hh_jp
  keyList, // dokeylist()
}

/// `NetHackCmdPanel.commandLabelDictionary` を単一情報源として、
/// ヘルプ画面・ガイドブック等からボタンラベルを解決する純関数ユーティリティ。
class CommandLabelHelper {
  const CommandLabelHelper._();

  /// 直接キー・コントロールキー・Meta キーから C コア `extcmdlist[].ef_txt` への対応表。
  /// `&` コマンド (`dowhatdoes`) が参照する `extcmdlist[].ef_desc` を `extCmdList` から引くために使用する。
  static const Map<String, String> _keyToExtCmdName = {
    'i': 'inventory',
    'I': 'inventtype',
    'a': 'apply',
    ',': 'pickup',
    'd': 'drop',
    'D': 'droptype',
    'q': 'quaff',
    'r': 'read',
    'e': 'eat',
    'w': 'wield',
    'x': 'swap',
    'X': 'twoweapon',
    't': 'throw',
    'f': 'fire',
    'Q': 'quiver',
    'z': 'zap',
    'Z': 'cast',
    '+': 'showspells',
    'W': 'wear',
    'T': 'takeoff',
    'A': 'takeoffall',
    'P': 'puton',
    'R': 'remove',
    'E': 'engrave',
    'C': 'call',
    'o': 'open',
    'c': 'close',
    's': 'search',
    '<': 'up',
    '>': 'down',
    '.': 'wait',
    '_': 'travel',
    '?': 'help',
    '/': 'whatis',
    ';': 'glance',
    ':': 'look',
    '&': 'whatdoes',
    r'\': 'known',
    'v': 'chronicle',
    'V': 'versionshort',
    'O': 'options',
    'S': 'save',
    'p': 'pay',
    'F': 'fight',
    '*': 'seeall',
    '^': 'showtrap',
    '^a': 'repeat',
    '^d': 'kick',
    '^t': 'teleport',
    '^p': 'prevmsg',
    '^x': 'attributes',
    '^o': 'overview',
    '^r': 'redraw',
    '^_': 'retravel',
    '[': 'seearmor',
    '=': 'seerings',
    '(': 'seetools',
    ')': 'seeweapon',
    '"': 'seeamulet',
    r'$': 'showgold',
    '@': 'autopickup',
    '|': 'perminv',
    '`': 'knownclass',
    'm': 'reqmenu',
    'G': 'run',
    'g': 'rush',
    'M-e': 'enhance',
    'M-t': 'turn',
    'M-m': 'monster',
    'M-i': 'invoke',
    'M-l': 'loot',
    'M-d': 'dip',
    'M-r': 'rub',
    'M-T': 'tip',
    'M-p': 'pray',
    'M-o': 'offer',
    'M-j': 'jump',
    'M-u': 'untrap',
    'M-R': 'ride',
    'M-A': 'annotate',
    'M-s': 'sit',
    'M-f': 'force',
    'M-C': 'conduct',
    'M-V': 'vanquished',
    'M-g': 'genocided',
    'M-w': 'wipe',
    'M-c': 'chat',
    'M-a': 'adjust',
    'M-n': 'name',
    'M-X': 'exploremode',
    'M-v': 'version',
    'M-O': 'overview',
    'M-q': 'quit',
  };

  /// `GetExtCmdsFlutter()` に含まれない特殊コマンドおよび DartHack 固有マクロの 1 行解説。
  /// `#`・`M-?` は C コア `cmd.c` の `extcmdlist[].ef_desc` と完全一致させている。
  static const Map<String, Map<String, String>> _specialDescriptions = {
    '#': {
      'ja': '拡張コマンドを入力して実行する',
      'en': 'enter and perform an extended command',
    },
    'M-?': {
      'ja': 'すべての拡張コマンドを一覧表示する',
      'en': 'list all extended commands',
    },
    '[Kbd]': {
      'ja': 'ソフトウェアキーボードを表示・切替する',
      'en': 'Show or toggle the software keyboard',
    },
    '20s': {
      'ja': '周囲の隠し扉や罠を連続で 20 回捜索する',
      'en': 'Search for secret doors and traps 20 times in a row',
    },
    '_>.': {
      'ja': '現在フロアの下り階段まで最短経路で移動する',
      'en': 'Travel via shortest path to the downstairs',
    },
    '_<.': {
      'ja': '現在フロアの上り階段まで最短経路で移動する',
      'en': 'Travel via shortest path to the upstairs',
    },
    r'\e': {
      'ja': '現在の入力やメニューをキャンセルする (Esc)',
      'en': 'Cancel current input or menu (Esc)',
    },
    r'\n': {
      'ja': '入力や選択を確定する (Enter)',
      'en': 'Confirm current input or selection (Enter)',
    },
    r'\s': {
      'ja': 'メッセージを次へ進める・決定する (Space)',
      'en': 'Advance message or select (Space)',
    },
    r'\b': {
      'ja': '直前の文字を削除する (Backspace)',
      'en': 'Delete previous character (Backspace)',
    },
  };

  /// `extCmdList` が未提供（オフライン／テスト時専用）の場合のフォールバック 1 行解説。
  /// 実機プレイ中は C コア `extcmdlist[].ef_desc`（`&` コマンド公式説明）が
  /// `extCmdList` 経由で最優先参照されるため、この辞書はフォールバック用途に限定される。
  static const Map<String, Map<String, String>> _fallbackExtCmdDescriptions = {
    'inventory': {'ja': '持ち物を表示する', 'en': 'show your inventory'},
    'inventtype': {'ja': '特定の物品クラスの持ち物を表示する', 'en': 'inventory specific item types'},
    'apply': {'ja': '道具を使う (つるはし、鍵、ランプなど)', 'en': 'apply (use) a tool (pick-axe, key, lamp...)'},
    'pickup': {'ja': '足元の物を拾う', 'en': 'pick up things at your feet'},
    'drop': {'ja': '物品を落とす', 'en': 'drop an item'},
    'droptype': {'ja': '特定種類の物品を落とす', 'en': 'drop specific item types'},
    'quaff': {'ja': '何かを飲む (薬、水など)', 'en': 'quaff (drink) something (potion, water, etc)'},
    'read': {'ja': '巻物や呪文書を読む', 'en': 'read a scroll or spellbook'},
    'eat': {'ja': '何かを食べる', 'en': 'eat something'},
    'wield': {'ja': '武器を構える', 'en': 'wield a weapon'},
    'swap': {'ja': '主武器と副武器を入れ替える', 'en': 'swap wielded and secondary weapons'},
    'twoweapon': {'ja': '二刀流を切り替える', 'en': 'toggle two-weapon combat'},
    'throw': {'ja': '物品を投げる', 'en': 'throw something'},
    'fire': {'ja': '矢筒にある矢弾を発射する', 'en': 'fire ammunition from quiver'},
    'quiver': {'ja': '矢筒に矢弾を準備する', 'en': 'ready ammunition for quiver'},
    'zap': {'ja': '杖を振る', 'en': 'zap a wand'},
    'cast': {'ja': '呪文を唱える', 'en': 'zap (cast) a spell'},
    'showspells': {'ja': '覚えている呪文を一覧表示・並べ替えする', 'en': 'list and reorder known spells'},
    'wear': {'ja': '防具を着る', 'en': 'wear a piece of armor'},
    'takeoff': {'ja': '防具を1つ脱ぐ', 'en': 'take off one piece of armor'},
    'takeoffall': {'ja': '複数の防具や装身具をまとめて脱ぐ', 'en': 'take off multiple worn items'},
    'puton': {'ja': '装身具 (指輪、魔除けなど) を身に着ける', 'en': 'put on an accessory (ring, amulet, etc)'},
    'remove': {'ja': '装身具を外す', 'en': 'remove an accessory'},
    'engrave': {'ja': '床に文字を彫る', 'en': 'engrave writing on the floor'},
    'call': {'ja': 'モンスター、特定の物体、または物体の種類に名前を付ける', 'en': 'name a monster, specific object, or type of object'},
    'name': {'ja': 'モンスター、特定の物体、または物体の種類に名前を付ける', 'en': 'name a monster, specific object, or type of object'},
    'open': {'ja': '扉を開ける', 'en': 'open a door'},
    'close': {'ja': '扉を閉める', 'en': 'close a door'},
    'search': {'ja': '周囲の隠し扉や罠を探す', 'en': 'search for traps and secret doors'},
    'up': {'ja': '階段を上る', 'en': 'go up a staircase'},
    'down': {'ja': '階段を下りる', 'en': 'go down a staircase'},
    'wait': {'ja': '1ターン待機する', 'en': 'wait one turn'},
    'travel': {'ja': 'マップ上の指定地点へ移動する', 'en': 'travel to a map location'},
    'retravel': {'ja': '前回の目的地への移動を再開する', 'en': 'resume travelling to previous destination'},
    'help': {'ja': 'ヘルプメッセージを表示する', 'en': 'display help message'},
    'whatis': {'ja': 'マップ上の記号や名前を調べる', 'en': 'explain what a map symbol represents'},
    'glance': {'ja': '地図記号が何を表すか表示する', 'en': 'show what type of thing a map symbol corresponds to'},
    'look': {'ja': '足元にあるものを見る', 'en': 'describe what is at your feet'},
    'whatdoes': {'ja': '指定したキーのコマンド説明を表示する', 'en': 'tell what command a keystroke invokes'},
    'known': {'ja': '識別・発見済みアイテム一覧を表示する', 'en': 'display list of discovered objects'},
    'knownclass': {'ja': '指定種別の発見済みアイテム一覧を表示する', 'en': 'display discovered objects of one class'},
    'chronicle': {'ja': '主な出来事の記録を表示する', 'en': 'show journal of major events'},
    'options': {'ja': 'ゲームオプションを表示・変更する', 'en': 'show or change option settings'},
    'save': {'ja': 'ゲームをセーブして終了する', 'en': 'save the game and exit'},
    'pay': {'ja': '店の勘定を支払う', 'en': 'pay your shopping bill'},
    'fight': {'ja': '接頭辞: モンスターが見えなくても強制的に戦う', 'en': 'prefix: force fight even if you don\'t see a monster'},
    'seeall': {'ja': '装備中のアイテムをすべて表示する', 'en': 'show all equipment in use'},
    'showtrap': {'ja': '隣接する発見済みの罠の種類を確認する', 'en': 'show type of adjacent trap'},
    'repeat': {'ja': '直前のコマンドを再実行する', 'en': 'redo the previous command'},
    'kick': {'ja': '何か (主に扉や箱) を蹴る', 'en': 'kick something (usually a door or box)'},
    'teleport': {'ja': 'フロア内でテレポートする', 'en': 'teleport around the level'},
    'prevmsg': {'ja': '以前のメッセージを再表示する', 'en': 'repeat previous messages'},
    'attributes': {'ja': '能力値を表示する', 'en': 'show your attributes'},
    'overview': {'ja': '訪れた階層の概要を表示する', 'en': 'list interesting levels you have visited'},
    'redraw': {'ja': '画面を再描画する', 'en': 'redraw the screen'},
    'enhance': {'ja': '武器と呪文のスキルを上げるか確認する', 'en': 'advance or check weapon and spell skills'},
    'turn': {'ja': 'アンデッドを退散させる', 'en': 'turn undead'},
    'monster': {'ja': 'へんげ中にモンスターの特殊能力を使う', 'en': 'use a monster\'s special ability'},
    'invoke': {'ja': '物体の特殊能力を発動する', 'en': 'invoke an object\'s special powers'},
    'loot': {'ja': '足元の箱や袋をあさる', 'en': 'loot a box or bag on the floor'},
    'dip': {'ja': '物体を何かに浸す', 'en': 'dip an object into something'},
    'rub': {'ja': 'ランプや石をこする', 'en': 'rub a lamp or a stone'},
    'tip': {'ja': '容器をひっくり返して中身を空にする', 'en': 'empty a container by tipping it'},
    'pray': {'ja': '神に助けを祈る', 'en': 'pray to the gods for help'},
    'offer': {'ja': '神に捧げ物をする', 'en': 'offer a sacrifice to the gods'},
    'jump': {'ja': '別の場所に跳ぶ', 'en': 'jump to another location'},
    'untrap': {'ja': '罠を解除する', 'en': 'untrap something'},
    'ride': {'ja': '乗騎に乗る・降りる', 'en': 'mount or dismount a steed'},
    'annotate': {'ja': '現在の階に名前を付ける', 'en': 'name current level'},
    'sit': {'ja': 'その場に座る', 'en': 'sit down'},
    'force': {'ja': '鍵をこじ開ける', 'en': 'force a lock'},
    'conduct': {'ja': '維持してきた任意チャレンジを一覧表示する', 'en': 'list voluntary challenges you have maintained'},
    'vanquished': {'ja': '倒したモンスターの一覧を表示する', 'en': 'list vanquished monsters'},
    'genocided': {'ja': '虐殺・絶滅したモンスターの一覧を表示する', 'en': 'list genocided or extinct monsters'},
    'wipe': {'ja': '顔を拭く', 'en': 'wipe off your face'},
    'chat': {'ja': '誰かと会話する', 'en': 'talk to someone'},
    'terrain': {'ja': '障害物のない地形マップを表示する', 'en': 'show map without monsters/objects'},
    'herecmdmenu': {'ja': 'ここで使えるコマンドのメニューを表示する', 'en': 'show menu of commands available here'},
    'therecmdmenu': {'ja': '指定した場所で使えるコマンドのメニューを表示する', 'en': 'show menu of commands available there'},
    'adjust': {'ja': '持ち物の英字割り当てを調整する', 'en': 'adjust inventory letters'},
    'exploremode': {'ja': '探索(発見)モードに入る', 'en': 'enter explore (discovery) mode'},
    'version': {'ja': '詳細なバージョン情報を表示する', 'en': 'show detailed version info'},
    'versionshort': {'ja': 'バージョン番号を表示する', 'en': 'show version number'},
    'seearmor': {'ja': '装備中の防具を表示する', 'en': 'show worn armor'},
    'seerings': {'ja': '装備中の指輪を表示する', 'en': 'show worn rings'},
    'seetools': {'ja': '使用中の道具を表示する', 'en': 'show tools in use'},
    'seeweapon': {'ja': '装備中の武器を表示する', 'en': 'show wielded weapon'},
    'seeamulet': {'ja': '装備中の魔除けを表示する', 'en': 'show worn amulet'},
    'showgold': {'ja': '所持金を数える', 'en': 'count your gold'},
    'autopickup': {'ja': '自動拾いオプションを切り替える', 'en': 'toggle the \'autopickup\' option on/off'},
    'perminv': {'ja': '常設所持品ウィンドウを操作する', 'en': 'interact with persistent inventory window'},
    'reqmenu': {'ja': '接頭辞: メニュー表示を要求する', 'en': 'prefix: request menu interface'},
    'run': {'ja': '接頭辞: 何か興味深いものが見えるまで走る', 'en': 'prefix: run until something interesting is seen'},
    'rush': {'ja': '接頭辞: 何かが見えるか分岐まで走る', 'en': 'prefix: run until something or a fork is seen'},
    'quit': {'ja': 'セーブせずにゲームを終了する', 'en': 'quit without saving'},
  };

  /// キーまたは拡張コマンド文字列を C コア `extcmdlist[].ef_txt` 名へ解決する。
  static String? resolveCommandName(String rawKeyOrCmd) {
    final trimmed = rawKeyOrCmd.trim();
    if (trimmed.isEmpty) return null;

    final normalized = _normalizeKey(trimmed);
    final mapped = _keyToExtCmdName[normalized];
    if (mapped != null) return mapped;

    if (normalized.startsWith('#') && normalized.length > 1) {
      final body = normalized.substring(1).toLowerCase();
      final aliased = _commandAliases['#$body'] ?? _commandAliases[body];
      if (aliased != null && aliased.startsWith('#')) {
        return aliased.substring(1);
      }
      return body;
    }

    final lower = normalized.toLowerCase();
    final aliasTarget = _commandAliases[lower];
    if (aliasTarget != null) {
      if (aliasTarget.startsWith('#')) {
        return aliasTarget.substring(1);
      }
      return _keyToExtCmdName[aliasTarget];
    }

    if (RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(lower) && lower.length >= 2) {
      return lower;
    }
    return null;
  }

  /// コマンドの 1 行解説を返す。
  /// `extCmdList` が渡されている場合は C コア `extcmdlist[].ef_desc`（`&` コマンドと完全同一）を最優先で参照する。
  static String? lookupDescription(
    String rawKeyOrCmd, {
    required String langCode,
    List<Map<String, String>>? extCmdList,
  }) {
    final trimmed = rawKeyOrCmd.trim();
    if (trimmed.isEmpty) return null;

    final normalized = _normalizeKey(trimmed);

    // 1. 特殊コマンド・DartHack 固有マクロ
    final special = _specialDescriptions[normalized];
    if (special != null) {
      return special[langCode] ?? special['en'];
    }

    // 2. C コア extcmdlist[].ef_desc（& コマンド公式説明）を最優先参照
    final cmdName = resolveCommandName(normalized);
    if (cmdName != null && extCmdList != null && extCmdList.isNotEmpty) {
      for (final entry in extCmdList) {
        final rawCmd = (entry['command'] ?? '').trim();
        final entryName =
            rawCmd.startsWith('#') ? rawCmd.substring(1).toLowerCase() : rawCmd.toLowerCase();
        if (entryName == cmdName) {
          final desc = (entry['description'] ?? '').trim();
          if (desc.isNotEmpty) {
            return desc;
          }
        }
      }
    }

    // 3. オフライン／テスト時のフォールバック辞書
    if (cmdName != null) {
      final fallback = _fallbackExtCmdDescriptions[cmdName];
      if (fallback != null) {
        return fallback[langCode] ?? fallback['en'];
      }
    }
    return null;
  }

  /// 一部のヘルプ表記と辞書キーのエイリアス対応
  static const Map<String, String> _commandAliases = {
    '#explore': '#exploremode',
    'explore': '#exploremode',
    'xchange': '#swap',
    'what-is': '#whatis',
    'what-does': '#whatdoes',
    'trap_id': '#showtrap',
    'classkn': '#knownclass',
    'rest': '#wait',
    'farlook': '#glance',
    'gold': '#showgold',
    'spells': '#showspells',
    'invent': '#inventory',
    'tport': '#teleport',
    'show': '#attributes',
    'options': '#options',
    'run': 'G',
    'rush': 'g',
  };

  /// キーまたは拡張コマンド文字列から、指定言語のボタンラベルを返す。
  /// 該当なしの場合は `null`。
  static String? lookupLabel(String rawKeyOrCmd, {required String langCode}) {
    final trimmed = rawKeyOrCmd.trim();
    if (trimmed.isEmpty) return null;

    final normalized = _normalizeKey(trimmed);

    // 1. 直接辞書引き
    final direct = NetHackCmdPanel.commandLabelDictionary[normalized];
    if (direct != null) {
      return direct[langCode] ?? direct['en'];
    }

    // 2. エイリアス辞書引き（小文字化）
    final lower = normalized.toLowerCase();
    final aliasTarget = _commandAliases[lower];
    if (aliasTarget != null) {
      final aliased = NetHackCmdPanel.commandLabelDictionary[aliasTarget];
      if (aliased != null) {
        return aliased[langCode] ?? aliased['en'];
      }
    }

    // 3. 英小文字のみのコマンド名（例: dokeylist の ef_txt "close"）は "#<name>" として検索
    if (RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(lower) && lower.length >= 2) {
      final hashEntry = NetHackCmdPanel.commandLabelDictionary['#$lower'];
      if (hashEntry != null) {
        return hashEntry[langCode] ?? hashEntry['en'];
      }
    }

    return null;
  }

  /// コントロールキーの表記揺れ（`^D` / `Ctrl-D` / `Ctrl+D` → `^d`）を正規化する。
  /// Meta キー（`M-a` と `M-A`）は大文字・小文字を区別するため変更しない。
  static String _normalizeKey(String key) {
    final ctrlNamed = RegExp(r'^Ctrl[-+]([A-Za-z_])$', caseSensitive: false)
        .firstMatch(key);
    if (ctrlNamed != null) {
      return '^${ctrlNamed.group(1)!.toLowerCase()}';
    }
    if (key.length == 2 && key.startsWith('^')) {
      final second = key[1];
      if (second.codeUnitAt(0) >= 65 && second.codeUnitAt(0) <= 90) {
        return '^${second.toLowerCase()}';
      }
    }
    return key;
  }

  /// テキストウィンドウの内容がコマンドヘルプ系ドキュメントかどうかを判定する。
  static bool isCommandHelpDocument(List<String> lines) {
    return _detectDocKind(lines) != _HelpDocKind.none;
  }

  static _HelpDocKind _detectDocKind(List<String> lines) {
    bool hasWelcome = false;
    bool hasCommandsHeader = false;
    bool hasMoveHeader = false;
    bool hasGeneralHeader = false;

    for (final raw in lines) {
      final t = raw.trim();
      if (t.isEmpty) continue;
      if (t.contains('Full Current Key Bindings List') ||
          t.contains('現在のキー割り当て一覧')) {
        return _HelpDocKind.keyList;
      }
      if (t.contains('Welcome to NetHack!') || t.contains('NetHack へようこそ')) {
        hasWelcome = true;
      }
      if (t == 'Commands:' || t == 'コマンド:') {
        hasCommandsHeader = true;
      }
      if (t.contains('Move commands:') || t.startsWith('移動コマンド:')) {
        hasMoveHeader = true;
      }
      if (t == 'General commands:' || t == '一般コマンド:') {
        hasGeneralHeader = true;
      }
    }

    if (hasWelcome && hasCommandsHeader) {
      return _HelpDocKind.longHelp;
    }
    if (hasMoveHeader && hasGeneralHeader) {
      return _HelpDocKind.shortHelp;
    }
    return _HelpDocKind.none;
  }

  /// コマンドヘルプドキュメントの全行を走査し、行インデックスごとのラベル付与情報を返す。
  /// 非ヘルプドキュメントの場合は空のリスト（全要素 `null`）を返す。
  static List<HelpCommandLineMatch?> matchHelpLines(
    List<String> lines, {
    required String langCode,
  }) {
    final kind = _detectDocKind(lines);
    if (kind == _HelpDocKind.none) {
      return List<HelpCommandLineMatch?>.filled(lines.length, null);
    }

    final results = List<HelpCommandLineMatch?>.filled(lines.length, null);

    switch (kind) {
      case _HelpDocKind.longHelp:
        _matchLongHelpLines(lines, results, langCode);
        break;
      case _HelpDocKind.shortHelp:
        _matchShortHelpLines(lines, results, langCode);
        break;
      case _HelpDocKind.keyList:
        _matchKeyListLines(lines, results, langCode);
        break;
      case _HelpDocKind.none:
        break;
    }
    return results;
  }

  static void _matchLongHelpLines(
    List<String> lines,
    List<HelpCommandLineMatch?> results,
    String langCode,
  ) {
    bool inCommandsSection = false;
    final lineRegex = RegExp(r'^(\s*)(\S+)\s{2,}(.+)$');

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final trimmed = line.trim();
      if (!inCommandsSection) {
        if (trimmed == 'Commands:' || trimmed == 'コマンド:') {
          inCommandsSection = true;
        }
        continue;
      }
      if (trimmed.isEmpty) continue;

      final m = lineRegex.firstMatch(line);
      if (m == null) continue;

      final indent = m.group(1)!;
      final token = m.group(2)!;
      // サブ例示行（D の下の "Da - ..." や I の下の "I* - ..."、E- など）は除外
      if (token.length >= 2 &&
          !token.startsWith('^') &&
          !token.startsWith('M-') &&
          !token.startsWith('#')) {
        continue;
      }

      final label = lookupLabel(token, langCode: langCode);
      if (label != null) {
        results[i] = HelpCommandLineMatch(
          insertAfterOffset: indent.length + token.length,
          commandKey: token,
          label: label,
        );
      }
    }
  }

  static void _matchShortHelpLines(
    List<String> lines,
    List<HelpCommandLineMatch?> results,
    String langCode,
  ) {
    bool inCommandsSection = false;
    bool inNumpadSection = false;
    final twoColRegex = RegExp(r'^(\s*)(\S+)\s{2,}(\S+)(?:\s+(.+))?$');

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final trimmed = line.trim();
      if (trimmed == 'General commands:' ||
          trimmed == '一般コマンド:' ||
          trimmed == 'Game commands:' ||
          trimmed == 'ゲームコマンド:') {
        inCommandsSection = true;
        inNumpadSection = false;
        continue;
      }
      if (trimmed.startsWith("If the 'number_pad' option is on") ||
          trimmed.startsWith('number_pad オプションが有効な場合')) {
        inCommandsSection = true;
        inNumpadSection = true;
        continue;
      }
      if (!inCommandsSection || trimmed.isEmpty) continue;

      // 先頭に大きなインデントがある継続説明行はスキップ
      if (line.startsWith('    ')) continue;

      final m = twoColRegex.firstMatch(line);
      if (m == null) continue;

      final indent = m.group(1)!;
      final keyToken = m.group(2)!;
      final secondToken = m.group(3)!;

      // 複数記号列挙行 " ),[,=,",( " などはスキップ
      if (keyToken.contains(',') && keyToken.length > 1) continue;

      String? label;
      if (inNumpadSection) {
        // number_pad 節はキー文字が通常移動キーと被るため、第 2 列のコマンド名から解決
        label = lookupLabel(secondToken, langCode: langCode);
      } else {
        label = lookupLabel(keyToken, langCode: langCode) ??
            lookupLabel(secondToken, langCode: langCode);
      }

      if (label != null) {
        results[i] = HelpCommandLineMatch(
          insertAfterOffset: indent.length + keyToken.length,
          commandKey: keyToken,
          label: label,
        );
      }
    }
  }

  static void _matchKeyListLines(
    List<String> lines,
    List<HelpCommandLineMatch?> results,
    String langCode,
  ) {
    bool inCommandListSection = false;
    final hashCmdRegex = RegExp(r'^(\s*)(#[a-z0-9_]+)\s+(.+)$');
    final keyCmdRegex = RegExp(r'^(\s*)(\S+)\s+([a-z][a-z0-9_]*)\s+(.+)$');

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final trimmed = line.trim();

      if (trimmed == '一般コマンド:' ||
          trimmed == 'ゲームコマンド:' ||
          trimmed == 'General commands:' ||
          trimmed == 'Game commands:') {
        inCommandListSection = true;
        continue;
      }
      if (trimmed == 'デバッグモードのコマンド:' ||
          trimmed == 'Debug mode commands:') {
        inCommandListSection = false;
        continue;
      }
      if (!inCommandListSection || trimmed.isEmpty) continue;

      final hm = hashCmdRegex.firstMatch(line);
      if (hm != null) {
        final indent = hm.group(1)!;
        final cmdToken = hm.group(2)!;
        final label = lookupLabel(cmdToken, langCode: langCode);
        if (label != null) {
          results[i] = HelpCommandLineMatch(
            insertAfterOffset: indent.length + cmdToken.length,
            commandKey: cmdToken,
            label: label,
          );
        }
        continue;
      }

      final km = keyCmdRegex.firstMatch(line);
      if (km != null) {
        final indent = km.group(1)!;
        final keyToken = km.group(2)!;
        final cmdName = km.group(3)!;
        // コマンド名（ef_txt）を優先し、見つからなければキー文字で解決
        final label = lookupLabel(cmdName, langCode: langCode) ??
            lookupLabel(keyToken, langCode: langCode);
        if (label != null) {
          results[i] = HelpCommandLineMatch(
            insertAfterOffset: indent.length + keyToken.length,
            commandKey: keyToken,
            label: label,
          );
        }
      }
    }
  }

  /// ガイドブック「4 コマンド」章内の項目テキスト（例: `- \`a\` : ...`, `- \`\` \` \`\` : ...`）
  /// から先頭コマンドキーと対応ボタンラベルを抽出する。
  static GuidebookCommandMatch? extractGuidebookCommand(
    String rawText, {
    required String langCode,
  }) {
    final trimmed = rawText.trimLeft();
    // 1. バッククォート二重囲み（`` ` ``）
    final doubleTick =
        RegExp(r'^-\s+``\s*(.+?)\s*``\s*:').firstMatch(trimmed);
    if (doubleTick != null) {
      final cmd = doubleTick.group(1)!;
      final label = lookupLabel(cmd, langCode: langCode);
      if (label != null) {
        return GuidebookCommandMatch(commandKey: cmd, label: label);
      }
      return null;
    }

    // 2. 通常バッククォート囲み（`a`, `^D`, `#adjust` 等）
    final singleTick =
        RegExp(r'^-\s+`([^`\r\n]+)`\s*:').firstMatch(trimmed);
    if (singleTick != null) {
      final cmd = singleTick.group(1)!;
      final label = lookupLabel(cmd, langCode: langCode);
      if (label != null) {
        return GuidebookCommandMatch(commandKey: cmd, label: label);
      }
    }
    return null;
  }
}
