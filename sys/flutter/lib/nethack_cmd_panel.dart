import 'package:flutter/material.dart';
import 'utils/app_prefs.dart';
import 'utils/command_label_helper.dart';
import 'utils/tap_highlight_style.dart';
import 'utils/text_insert_helper.dart';
import 'widgets/command_description_card.dart';
import 'l10n/app_localizations.dart';

class CmdItem {
  final String command;
  final String label;

  const CmdItem({required this.command, this.label = ''});

  String get displayLabel {
    if (label.isNotEmpty) return label;
    if (command == r'\n' || command == r'\r' || command == '\n' || command == '\r') return 'Enter';
    if (command == r'\s' || command == ' ') return 'Space';
    if (command == r'\e' || command == '\x1b' || command == '^[') return 'Esc';
    return command;
  }

  String getEffectiveLabel({required bool showLabel, required String langCode}) {
    if (label.isNotEmpty) return label;
    if (command == r'\n' || command == r'\r' || command == '\n' || command == '\r') return 'Enter';
    if (command == r'\s' || command == ' ') return 'Space';
    if (command == r'\e' || command == '\x1b' || command == '^[') return 'Esc';

    if (showLabel) {
      final dict = NetHackCmdPanel.commandLabelDictionary[command];
      if (dict != null) {
        return dict[langCode] ?? dict['en'] ?? command;
      }
    }
    return command;
  }
  bool get hasLabel => label.isNotEmpty;

  static String escape(String str) {
    return str.replaceAll('\\', '\\\\').replaceAll('|', '\\|').replaceAll(' ', '\\ ');
  }

  static List<CmdItem> parseCmds(String cmds) {
    if (cmds.trim().isEmpty) return [];
    final List<CmdItem> items = [];
    final List<String> parts = [];
    StringBuffer sb = StringBuffer();
    bool esc = false;
    bool hasLabel = false;

    for (int i = 0; i < cmds.length; i++) {
      final char = cmds[i];
      if (esc) {
        sb.write(char);
        esc = false;
      } else if (char == '\\') {
        if (i + 1 < cmds.length) {
          final nextChar = cmds[i + 1];
          if (nextChar == '\\' || nextChar == '|' || nextChar == ' ') {
            esc = true;
            continue;
          }
        }
        sb.write(char);
      } else if (char == '|') {
        parts.add(sb.toString());
        sb = StringBuffer();
        hasLabel = true;
      } else if (char == ' ') {
        parts.add(sb.toString());
        sb = StringBuffer();
        if (!hasLabel) parts.add("");
        hasLabel = false;
      } else {
        sb.write(char);
      }
    }
    if (sb.isNotEmpty || hasLabel) {
      parts.add(sb.toString());
      if (!hasLabel) parts.add("");
    }

    for (int i = 0; i < parts.length - 1; i += 2) {
      items.add(CmdItem(command: parts[i], label: parts[i + 1]));
    }
    return items;
  }

  static String serializeCmds(List<CmdItem> items) {
    final List<String> encoded = [];
    for (final item in items) {
      String s = escape(item.command);
      if (item.hasLabel) {
        s += '|${escape(item.label)}';
      }
      encoded.add(s);
    }
    return encoded.join(' ');
  }
}

class NetHackCmdPanel extends StatefulWidget {
  final Function(String) onKeyPress;
  final Function(int) onRawKeyCode;
  final Function(String)? onShortcut;
  final VoidCallback onToggleMode;
  final ValueChanged<double>? onPanelHeightChanged;
  final bool showPanelNames;
  final double opacity;
  final List<Map<String, String>>? extCmdList;

  final bool isVertical;
  final String position;
  final bool isKeyboardMode;

  final bool? isExpanded;
  final ValueChanged<bool>? onExpandedChanged;

  const NetHackCmdPanel({
    super.key,
    required this.onKeyPress,
    required this.onRawKeyCode,
    this.onShortcut,
    required this.onToggleMode,
    this.onPanelHeightChanged,
    this.showPanelNames = true,
    this.opacity = 1.0,
    this.extCmdList,
    this.isVertical = false,
    this.position = 'top',
    this.isKeyboardMode = false,
    this.isExpanded,
    this.onExpandedChanged,
  });

  static const int maxPanelCount = 7;

  static const String _legacyDefaultPanel0Cmds =
      r'[Kbd] # 20s . : ; d q t f x a E ^p ^t D p M-p M-o M-w _>. _<.';
  static const String _legacyDefaultPanel0CmdsV2 =
      r'[Kbd] # 20s . : ; d q t ^a x a E ^p ^t D p M-p M-o M-w c _>. _<.';
  static const String _legacyDefaultPanel1Cmds =
      r't f Q r z Z + ^d x X w a W P R T A M-e M-t M-m M-i';
  static const String _legacyDefaultPanel2Cmds =
      r'i a , d D M-l q r M-d C M-r M-T *';
  static const String _closeMigrationKey = '__cmd_panel_close_migrated_v1__';
  static const String _tutorialCmdsMigrationKey =
      '__cmd_panel_tutorial_cmds_migrated_v1__';

  static const List<Map<String, String>> defaultPanels = [
    {
      'nameJp': '標準',
      'nameEn': 'Default',
      'cmds': r'[Kbd] # 20s . : ; d q t ^a x a E ^p ^t D p M-p M-o M-w c _>. _<. > <',
    },
    {
      'nameJp': '戦闘',
      'nameEn': 'Combat',
      'cmds': r't f Q r z Z + ^d x X w a W P R T A M-e M-t M-m M-i M-j',
    },
    {
      'nameJp': '道具',
      'nameEn': 'Items',
      'cmds': r'i a , d D M-l q r M-d C M-r M-T * M-u',
    },
    {
      'nameJp': '情報',
      'nameEn': 'Info',
      'cmds': r'? & / ; : ^x + \\ v M-e M-C ^p ^o M-A #terrain O M-V M-g',
    },
  ];

  /// 旧デフォルト値がそのまま保存されている既存ユーザーに対してのみ、
  /// 新デフォルト値へ1回限り自動更新する（独自カスタマイズ済みのパネルは変更しない）。
  static Future<void> migrateDefaultPanelsIfNeeded(AppPrefs prefs) async {
    if (!(prefs.getBool(_closeMigrationKey) ?? false)) {
      final savedCmds = prefs.getString('pCmdString_0');
      if (savedCmds == _legacyDefaultPanel0Cmds) {
        await prefs.setString('pCmdString_0', defaultPanels[0]['cmds']!);
      }
      await prefs.setBool(_closeMigrationKey, true);
    }

    if (!(prefs.getBool(_tutorialCmdsMigrationKey) ?? false)) {
      final saved0 = prefs.getString('pCmdString_0');
      if (saved0 == _legacyDefaultPanel0Cmds ||
          saved0 == _legacyDefaultPanel0CmdsV2) {
        await prefs.setString('pCmdString_0', defaultPanels[0]['cmds']!);
      }

      final saved1 = prefs.getString('pCmdString_1');
      if (saved1 == _legacyDefaultPanel1Cmds) {
        await prefs.setString('pCmdString_1', defaultPanels[1]['cmds']!);
      }

      final saved2 = prefs.getString('pCmdString_2');
      if (saved2 == _legacyDefaultPanel2Cmds) {
        await prefs.setString('pCmdString_2', defaultPanels[2]['cmds']!);
      }

      await prefs.setBool(_tutorialCmdsMigrationKey, true);
    }
  }

  static const Map<String, Map<String, String>> commandLabelDictionary = {
    'i': {'ja': '持ち物', 'en': 'Inv'},
    'a': {'ja': '使用', 'en': 'Apply'},
    ',': {'ja': '拾う', 'en': 'Pick'},
    'd': {'ja': '置く', 'en': 'Drop'},
    'D': {'ja': '複数置', 'en': 'DropT'},
    'q': {'ja': '飲む', 'en': 'Quaff'},
    'r': {'ja': '読む', 'en': 'Read'},
    'e': {'ja': '食べる', 'en': 'Eat'},
    'w': {'ja': '構える', 'en': 'Wield'},
    'x': {'ja': '持ち替', 'en': 'Swap'},
    'X': {'ja': '二刀流', 'en': 'TwoWep'},
    't': {'ja': '投げる', 'en': 'Throw'},
    'f': {'ja': '射撃', 'en': 'Fire'},
    'Q': {'ja': '矢筒', 'en': 'Quiver'},
    'z': {'ja': '杖', 'en': 'Zap'},
    'Z': {'ja': '詠唱', 'en': 'Cast'},
    '+': {'ja': '呪文', 'en': 'Spells'},
    'W': {'ja': '着る', 'en': 'Wear'},
    'T': {'ja': '脱ぐ', 'en': 'Takeoff'},
    'A': {'ja': '全脱', 'en': 'TakeAll'},
    'P': {'ja': 'はめる', 'en': 'Puton'},
    'R': {'ja': '外す', 'en': 'Remove'},
    'E': {'ja': '刻む', 'en': 'Engr'},
    'C': {'ja': '名付け', 'en': 'Name'},
    'o': {'ja': '開ける', 'en': 'Open'},
    'c': {'ja': '閉める', 'en': 'Close'},
    's': {'ja': '捜索', 'en': 'Search'},
    '<': {'ja': '上る', 'en': 'Up'},
    '>': {'ja': '下りる', 'en': 'Down'},
    '.': {'ja': '待機', 'en': 'Wait'},
    '20s': {'ja': '20探索', 'en': '20Srch'},
    '_': {'ja': '移動', 'en': 'Travel'},
    '_>.': {'ja': '下階段へ', 'en': 'DownStair'},
    '_<.': {'ja': '上階段へ', 'en': 'UpStair'},
    '?': {'ja': 'ヘルプ', 'en': 'Help'},
    '/': {'ja': '調べる', 'en': 'WhatIs'},
    ';': {'ja': '遠見', 'en': 'Glance'},
    ':': {'ja': '足元', 'en': 'Here'},
    '&': {'ja': 'コマンド', 'en': 'WhatDo'},
    r'\': {'ja': '発見品', 'en': 'Discov'},
    'v': {'ja': '実績', 'en': 'Chron'},
    '#chronicle': {'ja': '実績', 'en': 'Chron'},
    'O': {'ja': '設定', 'en': 'Option'},
    'S': {'ja': 'セーブ', 'en': 'Save'},
    'p': {'ja': '支払う', 'en': 'Pay'},
    'F': {'ja': '強制攻撃', 'en': 'Fight'},
    '*': {'ja': '装備一覧', 'en': 'SeeAll'},
    '^': {'ja': '罠確認', 'en': 'Trap'},
    '^a': {'ja': '再実行', 'en': 'Again'},
    '^d': {'ja': '蹴る', 'en': 'Kick'},
    '^t': {'ja': 'テレポ', 'en': 'Tele'},
    '^p': {'ja': '履歴', 'en': 'Prev'},
    '^x': {'ja': '属性', 'en': 'Attrib'},
    '^o': {'ja': '迷宮概要', 'en': 'Overvw'},
    '#overview': {'ja': '迷宮概要', 'en': 'Overvw'},
    'M-e': {'ja': 'スキル', 'en': 'Enhan'},
    'M-t': {'ja': '死霊退散', 'en': 'Turn'},
    'M-m': {'ja': '怪物能力', 'en': 'Monst'},
    'M-i': {'ja': '発動', 'en': 'Invoke'},
    'M-l': {'ja': 'あさる', 'en': 'Loot'},
    'M-d': {'ja': '浸す', 'en': 'Dip'},
    'M-r': {'ja': 'こする', 'en': 'Rub'},
    'M-T': {'ja': '空にする', 'en': 'Tip'},
    'M-p': {'ja': '祈る', 'en': 'Pray'},
    'M-o': {'ja': '捧げる', 'en': 'Offer'},
    'M-j': {'ja': '跳ぶ', 'en': 'Jump'},
    'M-u': {'ja': '罠解除', 'en': 'Untrap'},
    'M-R': {'ja': '乗る', 'en': 'Ride'},
    'M-A': {'ja': '注釈', 'en': 'Annot'},
    'M-s': {'ja': '座る', 'en': 'Sit'},
    'M-f': {'ja': 'こじ開', 'en': 'Force'},
    'M-C': {'ja': '禁忌', 'en': 'Cond'},
    'M-V': {'ja': '討伐', 'en': 'Vanq'},
    'M-g': {'ja': '虐殺', 'en': 'Geno'},
    'M-w': {'ja': '拭く', 'en': 'Wipe'},
    'M-c': {'ja': '会話', 'en': 'Chat'},
    '#chat': {'ja': '会話', 'en': 'Chat'},
    '#terrain': {'ja': '地形', 'en': 'Terrain'},
    '#therecmdmenu': {'ja': 'そこ', 'en': 'There'},
    '#herecmdmenu': {'ja': 'ここ', 'en': 'Here'},
    r'\e': {'ja': 'Esc', 'en': 'Esc'},
    r'\n': {'ja': 'Enter', 'en': 'Enter'},
    r'\s': {'ja': 'Space', 'en': 'Space'},
    r'\b': {'ja': 'BS', 'en': 'BS'},
    '[': {'ja': '鎧一覧', 'en': 'Armors'},
    '=': {'ja': '指輪一覧', 'en': 'Rings'},
    '(': {'ja': '道具一覧', 'en': 'Tools'},
    ')': {'ja': '武器一覧', 'en': 'Weapons'},
    '"': {'ja': '護符一覧', 'en': 'Amulet'},
    r'$': {'ja': '所持金', 'en': 'Gold'},
    'I': {'ja': '種別所持', 'en': 'TypeInv'},
    '@': {'ja': '自動拾い', 'en': 'AutoPick'},
    'V': {'ja': '版詳細', 'en': 'VerInfo'},
    'M-a': {'ja': '整理', 'en': 'Adjust'},
    'M-n': {'ja': '名付け', 'en': 'Name'},
    'M-X': {'ja': '探索Mode', 'en': 'Explore'},
    'M-v': {'ja': '版情報', 'en': 'Version'},
    'M-?': {'ja': 'コマンド', 'en': 'CmdList'},
    '^r': {'ja': '再描画', 'en': 'Redraw'},
    '^_': {'ja': '再移動', 'en': 'ReTravel'},
    'm': {'ja': 'メニュー', 'en': 'ReqMenu'},
    'G': {'ja': '走る', 'en': 'Run'},
    'g': {'ja': '急ぐ', 'en': 'Rush'},
    '|': {'ja': '所持スク', 'en': 'PermInv'},
    '`': {'ja': '既知種別', 'en': 'KwnClass'},
    '#adjust': {'ja': '整理', 'en': 'Adjust'},
    '#annotate': {'ja': '注釈', 'en': 'Annot'},
    '#apply': {'ja': '使用', 'en': 'Apply'},
    '#attributes': {'ja': '属性', 'en': 'Attrib'},
    '#autopickup': {'ja': '自動拾い', 'en': 'AutoPick'},
    '#call': {'ja': '名付け', 'en': 'Name'},
    '#name': {'ja': '名付け', 'en': 'Name'},
    '#cast': {'ja': '詠唱', 'en': 'Cast'},
    '#close': {'ja': '閉める', 'en': 'Close'},
    '#conduct': {'ja': '禁忌', 'en': 'Cond'},
    '#dip': {'ja': '浸す', 'en': 'Dip'},
    '#down': {'ja': '下りる', 'en': 'Down'},
    '#drop': {'ja': '置く', 'en': 'Drop'},
    '#droptype': {'ja': '複数置', 'en': 'DropT'},
    '#eat': {'ja': '食べる', 'en': 'Eat'},
    '#engrave': {'ja': '刻む', 'en': 'Engr'},
    '#enhance': {'ja': 'スキル', 'en': 'Enhan'},
    '#exploremode': {'ja': '探索Mode', 'en': 'Explore'},
    '#fight': {'ja': '強制攻撃', 'en': 'Fight'},
    '#fire': {'ja': '射撃', 'en': 'Fire'},
    '#force': {'ja': 'こじ開', 'en': 'Force'},
    '#genocided': {'ja': '虐殺', 'en': 'Geno'},
    '#glance': {'ja': '遠見', 'en': 'Glance'},
    '#help': {'ja': 'ヘルプ', 'en': 'Help'},
    '#history': {'ja': '歴史', 'en': 'History'},
    '#inventory': {'ja': '持ち物', 'en': 'Inv'},
    '#inventtype': {'ja': '種別所持', 'en': 'TypeInv'},
    '#invoke': {'ja': '発動', 'en': 'Invoke'},
    '#jump': {'ja': '跳ぶ', 'en': 'Jump'},
    '#kick': {'ja': '蹴る', 'en': 'Kick'},
    '#known': {'ja': '発見品', 'en': 'Discov'},
    '#knownclass': {'ja': '既知種別', 'en': 'KwnClass'},
    '#look': {'ja': '足元', 'en': 'Here'},
    '#lookaround': {'ja': '周囲', 'en': 'Around'},
    '#loot': {'ja': 'あさる', 'en': 'Loot'},
    '#monster': {'ja': '怪物能力', 'en': 'Monst'},
    '#offer': {'ja': '捧げる', 'en': 'Offer'},
    '#open': {'ja': '開ける', 'en': 'Open'},
    '#options': {'ja': '設定', 'en': 'Option'},
    '#pay': {'ja': '支払う', 'en': 'Pay'},
    '#perminv': {'ja': '所持スク', 'en': 'PermInv'},
    '#pickup': {'ja': '拾う', 'en': 'Pick'},
    '#pray': {'ja': '祈る', 'en': 'Pray'},
    '#prevmsg': {'ja': '履歴', 'en': 'Prev'},
    '#puton': {'ja': 'はめる', 'en': 'Puton'},
    '#quaff': {'ja': '飲む', 'en': 'Quaff'},
    '#quit': {'ja': '終了', 'en': 'Quit'},
    '#quiver': {'ja': '矢筒', 'en': 'Quiver'},
    '#read': {'ja': '読む', 'en': 'Read'},
    '#redraw': {'ja': '再描画', 'en': 'Redraw'},
    '#remove': {'ja': '外す', 'en': 'Remove'},
    '#repeat': {'ja': '再実行', 'en': 'Again'},
    '#reqmenu': {'ja': 'メニュー', 'en': 'ReqMenu'},
    '#ride': {'ja': '乗る', 'en': 'Ride'},
    '#rub': {'ja': 'こする', 'en': 'Rub'},
    '#save': {'ja': 'セーブ', 'en': 'Save'},
    '#search': {'ja': '捜索', 'en': 'Search'},
    '#seeall': {'ja': '装備一覧', 'en': 'SeeAll'},
    '#seeamulet': {'ja': '護符一覧', 'en': 'Amulet'},
    '#seearmor': {'ja': '鎧一覧', 'en': 'Armors'},
    '#seerings': {'ja': '指輪一覧', 'en': 'Rings'},
    '#seetools': {'ja': '道具一覧', 'en': 'Tools'},
    '#seeweapon': {'ja': '武器一覧', 'en': 'Weapons'},
    '#showgold': {'ja': '所持金', 'en': 'Gold'},
    '#showspells': {'ja': '呪文', 'en': 'Spells'},
    '#showtrap': {'ja': '罠確認', 'en': 'Trap'},
    '#sit': {'ja': '座る', 'en': 'Sit'},
    '#swap': {'ja': '持ち替', 'en': 'Swap'},
    '#takeoff': {'ja': '脱ぐ', 'en': 'Takeoff'},
    '#takeoffall': {'ja': '全脱', 'en': 'TakeAll'},
    '#teleport': {'ja': 'テレポ', 'en': 'Tele'},
    '#throw': {'ja': '投げる', 'en': 'Throw'},
    '#tip': {'ja': '空にする', 'en': 'Tip'},
    '#travel': {'ja': '移動', 'en': 'Travel'},
    '#turn': {'ja': '退散', 'en': 'Turn'},
    '#twoweapon': {'ja': '二刀流', 'en': 'TwoWep'},
    '#untrap': {'ja': '罠解除', 'en': 'Untrap'},
    '#up': {'ja': '上る', 'en': 'Up'},
    '#vanquished': {'ja': '討伐', 'en': 'Vanq'},
    '#version': {'ja': '版情報', 'en': 'Version'},
    '#versionshort': {'ja': '版詳細', 'en': 'VerInfo'},
    '#wait': {'ja': '待機', 'en': 'Wait'},
    '#wear': {'ja': '着る', 'en': 'Wear'},
    '#whatdoes': {'ja': 'コマンド', 'en': 'WhatDo'},
    '#whatis': {'ja': '調べる', 'en': 'WhatIs'},
    '#wield': {'ja': '構える', 'en': 'Wield'},
    '#wipe': {'ja': '拭く', 'en': 'Wipe'},
    '#zap': {'ja': '杖', 'en': 'Zap'},
  };

  @override
  State<NetHackCmdPanel> createState() => _NetHackCmdPanelState();
}

class _NetHackCmdPanelState extends State<NetHackCmdPanel> {
  final List<Map<String, dynamic>> _panels = [];
  bool _isLoading = true;
  bool _isExpanded = false;
  bool _isInspectMode = false;
  String? _inspectedCmdInfo;
  double _lastReportedHeight = -1;

  bool get _effectiveIsExpanded => widget.isExpanded ?? _isExpanded;

  void _setExpanded(bool value) {
    if (!value && _isInspectMode) {
      setState(() {
        _isInspectMode = false;
        _inspectedCmdInfo = null;
      });
    }
    if (widget.isExpanded != null) {
      widget.onExpandedChanged?.call(value);
    } else {
      setState(() {
        _isExpanded = value;
      });
      widget.onExpandedChanged?.call(value);
    }
  }

  String _formatCommandDescription(BuildContext context, CmdItem item) {
    final langCode = Localizations.localeOf(context).languageCode;
    final isJp = langCode == 'ja';
    final label = item.getEffectiveLabel(showLabel: true, langCode: langCode);
    final desc = CommandLabelHelper.lookupDescription(
      item.command,
      langCode: langCode,
      extCmdList: widget.extCmdList,
    );
    final cmdText = item.command;
    final header = (label.isNotEmpty && label != cmdText)
        ? '$cmdText [$label]'
        : cmdText;
    if (desc != null && desc.isNotEmpty) {
      return '$header : $desc';
    }
    return isJp ? '$header : コマンドの説明はありません' : '$header : No description available';
  }

  void _showInspectInfo(BuildContext context, CmdItem item) {
    setState(() {
      _inspectedCmdInfo = _formatCommandDescription(context, item);
    });
  }

  Widget _buildInspectInfoBar(bool isJp, {bool isVertical = false}) {
    final info = _inspectedCmdInfo;
    if (!_isInspectMode || info == null) {
      return const SizedBox.shrink();
    }
    return Container(
      key: const ValueKey<String>('cmd_panel_inspect_bar'),
      height: isVertical ? null : 36.0,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF103A35).withValues(alpha: 0.96),
        border: Border(
          top: BorderSide(color: Colors.tealAccent.withValues(alpha: 0.45), width: 0.8),
          bottom: BorderSide(color: Colors.tealAccent.withValues(alpha: 0.45), width: 0.8),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const Icon(Icons.info_outline, size: 14, color: Color(0xFFA7FFEB)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              info,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w500,
                height: 1.2,
              ),
              maxLines: isVertical ? 4 : 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          InkWell(
            key: const ValueKey<String>('cmd_panel_inspect_close'),
            onTap: () {
              setState(() {
                _inspectedCmdInfo = null;
              });
            },
            highlightColor: TapHighlightStyle.highlightColor(opacity: widget.opacity),
            splashColor: TapHighlightStyle.splashColor(opacity: widget.opacity),
            borderRadius: BorderRadius.circular(10),
            child: const Padding(
              padding: EdgeInsets.all(2),
              child: Icon(Icons.close, size: 14, color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInspectToggleButton(bool isJp) {
    return Tooltip(
      message: isJp
          ? (_isInspectMode ? '説明モードを終了' : 'ボタン説明モード（実行せず解説を表示）')
          : (_isInspectMode ? 'Exit help mode' : 'Button info mode (tap to see description)'),
      child: InkWell(
        key: const ValueKey<String>('cmd_panel_inspect_toggle'),
        onTap: () {
          setState(() {
            _isInspectMode = !_isInspectMode;
            if (!_isInspectMode) {
              _inspectedCmdInfo = null;
            }
          });
        },
        highlightColor: TapHighlightStyle.highlightColor(opacity: widget.opacity),
        splashColor: TapHighlightStyle.splashColor(opacity: widget.opacity),
        borderRadius: BorderRadius.circular(4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          margin: const EdgeInsets.only(right: 6),
          decoration: BoxDecoration(
            color: _isInspectMode
                ? Colors.amber.withValues(alpha: 0.25)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: _isInspectMode ? Colors.amberAccent : Colors.white24,
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.help_outline,
                size: 12,
                color: _isInspectMode ? Colors.amberAccent : Colors.white70,
              ),
              const SizedBox(width: 2),
              Text(
                isJp ? '説明' : 'Info',
                style: TextStyle(
                  color: _isInspectMode ? Colors.amberAccent : Colors.white70,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static const List<Map<String, String>> fallbackExtCmdsEn = [
    {'command': '#adjust', 'description': 'Adjust item letter'},
    {'command': '#annotate', 'description': 'Name level'},
    {'command': '#apply', 'description': 'Apply item'},
    {'command': '#attributes', 'description': 'Attributes'},
    {'command': '#cast', 'description': 'Cast spell'},
    {'command': '#chat', 'description': 'Chat/Talk'},
    {'command': '#chronicle', 'description': 'Record events'},
    {'command': '#close', 'description': 'Close door'},
    {'command': '#force', 'description': 'Force lock'},
    {'command': '#invoke', 'description': 'Invoke object'},
    {'command': '#jump', 'description': 'Jump'},
    {'command': '#loot', 'description': 'Loot container'},
    {'command': '#monster', 'description': 'Monster power'},
    {'command': '#name', 'description': 'Name item/monster'},
    {'command': '#offer', 'description': 'Offer sacrifice'},
    {'command': '#open', 'description': 'Open door'},
    {'command': '#overview', 'description': 'Dungeon overview'},
    {'command': '#pay', 'description': 'Pay bill'},
    {'command': '#pray', 'description': 'Pray to god'},
    {'command': '#quaff', 'description': 'Quaff potion'},
    {'command': '#quit', 'description': 'Quit game'},
    {'command': '#read', 'description': 'Read scroll/book'},
    {'command': '#rest', 'description': 'Rest/Wait'},
    {'command': '#ride', 'description': 'Ride steed'},
    {'command': '#rub', 'description': 'Rub lamp/stone'},
    {'command': '#search', 'description': 'Search area'},
    {'command': '#sit', 'description': 'Sit down'},
    {'command': '#surrender', 'description': 'Surrender'},
    {'command': '#takeoff', 'description': 'Take off armor'},
    {'command': '#teleport', 'description': 'Teleport'},
    {'command': '#terrain', 'description': 'Show terrain'},
    {'command': '#therecmdmenu', 'description': 'Menu at cursor'},
    {'command': '#turn', 'description': 'Turn undead'},
    {'command': '#untrap', 'description': 'Untrap'},
    {'command': '#version', 'description': 'Version info'},
    {'command': '#wear', 'description': 'Wear armor'},
    {'command': '#wield', 'description': 'Wield weapon'},
    {'command': '#wipe', 'description': 'Wipe face'},
  ];

  static const List<Map<String, String>> fallbackExtCmdsJp = [
    {'command': '#adjust', 'description': 'アイテムの文字を付け替える'},
    {'command': '#annotate', 'description': 'レベル注釈'},
    {'command': '#apply', 'description': '道具を使う'},
    {'command': '#attributes', 'description': '属性・状態'},
    {'command': '#cast', 'description': '呪文を唱える'},
    {'command': '#chat', 'description': '話しかける'},
    {'command': '#chronicle', 'description': '出来事の記録'},
    {'command': '#close', 'description': 'ドアを閉める'},
    {'command': '#force', 'description': '鍵を壊す'},
    {'command': '#invoke', 'description': '発動する'},
    {'command': '#jump', 'description': 'ジャンプする'},
    {'command': '#loot', 'description': 'あさる'},
    {'command': '#monster', 'description': 'モンスターの特殊能力'},
    {'command': '#name', 'description': '名前をつける'},
    {'command': '#offer', 'description': '捧げる'},
    {'command': '#open', 'description': 'ドアを開ける'},
    {'command': '#overview', 'description': 'ダンジョン概要'},
    {'command': '#pay', 'description': '支払う'},
    {'command': '#pray', 'description': '祈る'},
    {'command': '#quaff', 'description': '飲む'},
    {'command': '#quit', 'description': 'ゲームを終了'},
    {'command': '#read', 'description': '読む'},
    {'command': '#rest', 'description': '待機'},
    {'command': '#ride', 'description': '乗る'},
    {'command': '#rub', 'description': 'こする'},
    {'command': '#search', 'description': '探す'},
    {'command': '#sit', 'description': '座る'},
    {'command': '#surrender', 'description': '投降する'},
    {'command': '#takeoff', 'description': '脱ぐ'},
    {'command': '#teleport', 'description': 'テレポート'},
    {'command': '#terrain', 'description': '地形を表示'},
    {'command': '#therecmdmenu', 'description': 'カーソル位置のメニュー'},
    {'command': '#turn', 'description': 'アンデッド退散'},
    {'command': '#untrap', 'description': '罠を解除'},
    {'command': '#version', 'description': 'バージョン情報'},
    {'command': '#wear', 'description': '着る'},
    {'command': '#wield', 'description': '構える'},
    {'command': '#wipe', 'description': '顔を拭く'},
  ];

  String _buttonDisplayMode = 'label';

  @override
  void initState() {
    super.initState();
    _loadPanels();
  }

  Future<void> _loadPanels() async {
    final prefs = await AppPrefs.getInstance();
    await NetHackCmdPanel.migrateDefaultPanelsIfNeeded(prefs);
    _buttonDisplayMode = prefs.getString('button_display_mode') ?? 'label';
    final bool hasSavedPanels = prefs.containsKey('panel_count');
    final int count = prefs.getInt('panel_count') ?? NetHackCmdPanel.defaultPanels.length;

    _panels.clear();

    for (int i = 0; i < count; i++) {
      String defaultName = "パネル ${i + 1}";
      String defaultCmds = "";
      if (i < NetHackCmdPanel.defaultPanels.length) {
        defaultName = NetHackCmdPanel.defaultPanels[i]['nameJp']!;
        defaultCmds = NetHackCmdPanel.defaultPanels[i]['cmds']!;
      }

      final name = prefs.getString('pName_$i') ?? defaultName;
      final cmdsStr = prefs.getString('pCmdString_$i') ?? (hasSavedPanels && i >= NetHackCmdPanel.defaultPanels.length ? "" : defaultCmds);
      _panels.add({
        'name': name,
        'cmds': CmdItem.parseCmds(cmdsStr),
      });
    }

    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _savePanel(int panelIndex) async {
    final prefs = await AppPrefs.getInstance();
    final cmds = _panels[panelIndex]['cmds'] as List<CmdItem>;
    final serialized = CmdItem.serializeCmds(cmds);
    await prefs.setString('pCmdString_$panelIndex', serialized);
    setState(() {});
  }

  Future<void> _resetPanelToDefault(int panelIndex) async {
    final prefs = await AppPrefs.getInstance();
    await prefs.remove('pCmdString_$panelIndex');
    if (panelIndex >= 0 && panelIndex < NetHackCmdPanel.defaultPanels.length) {
      _panels[panelIndex]['cmds'] = CmdItem.parseCmds(NetHackCmdPanel.defaultPanels[panelIndex]['cmds']!);
    } else {
      _panels[panelIndex]['cmds'] = <CmdItem>[];
    }
    setState(() {});
  }

  List<Map<String, String>> get _effectiveExtCmds {
    if (widget.extCmdList != null && widget.extCmdList!.isNotEmpty) {
      return widget.extCmdList!;
    }
    final lang = Localizations.localeOf(context).languageCode;
    return lang == 'ja' ? fallbackExtCmdsJp : fallbackExtCmdsEn;
  }

  String _getPanelDisplayName(int index, String rawName, AppLocalizations? l10n, bool isJp) {
    if (index >= 0 && index < NetHackCmdPanel.defaultPanels.length) {
      final def = NetHackCmdPanel.defaultPanels[index];
      final defJp = def['nameJp']!;
      final defEn = def['nameEn']!;
      if (rawName.isEmpty || rawName == defJp || rawName == defEn || (index == 0 && (rawName == "標準パネル" || rawName == "Default Panel"))) {
        switch (index) {
          case 0:
            return l10n?.panelNameDefault ?? (isJp ? "標準" : "Default");
          case 1:
            return l10n?.panelNameCombat ?? (isJp ? "戦闘" : "Combat");
          case 2:
            return l10n?.panelNameItems ?? (isJp ? "道具" : "Items");
          case 3:
            return l10n?.panelNameInfo ?? (isJp ? "情報" : "Info");
        }
      }
    }
    final defaultJp = "パネル ${index + 1}";
    final defaultEn = "Panel ${index + 1}";
    if (rawName.isEmpty || rawName == defaultJp || rawName == defaultEn) {
      return l10n?.panelNName(index + 1) ?? (isJp ? defaultJp : defaultEn);
    }
    return rawName;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isJp = Localizations.localeOf(context).languageCode == 'ja';

    if (_isLoading) {
      _reportPanelHeight(50);
      return Container(
        height: 50,
        color: Colors.grey[950],
        alignment: Alignment.center,
        child: const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    final visiblePanels = _effectiveIsExpanded ? _panels : [_panels.first];

    if (widget.isVertical) {
      const double panelWidth = 130.0;
      _reportPanelHeight(panelWidth);

      return GestureDetector(
        onHorizontalDragEnd: (details) {
          if (details.primaryVelocity == null) return;
          final velocity = details.primaryVelocity!;
          if (widget.position == 'left') {
            if (velocity > 100 && _panels.length > 1) {
              _setExpanded(true);
            } else if (velocity < -100) {
              _setExpanded(false);
            }
          } else if (widget.position == 'right') {
            if (velocity < -100 && _panels.length > 1) {
              _setExpanded(true);
            } else if (velocity > 100) {
              _setExpanded(false);
            }
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.fastOutSlowIn,
          width: panelWidth,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.87 * widget.opacity),
            border: Border(
              left: BorderSide(color: Colors.white.withValues(alpha: 0.1 * widget.opacity), width: 0.5),
              right: BorderSide(color: Colors.white.withValues(alpha: 0.1 * widget.opacity), width: 0.5),
            ),
          ),
          child: Column(
            children: [
              Material(
                color: _isInspectMode
                    ? const Color(0xFF2B2414).withValues(alpha: widget.opacity)
                    : (Colors.grey[900] ?? const Color(0xFF212121)).withValues(alpha: widget.opacity),
                child: SizedBox(
                  height: 22,
                  width: double.infinity,
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: _panels.length > 1 ? () => _setExpanded(!_effectiveIsExpanded) : null,
                          mouseCursor: _panels.length > 1 ? SystemMouseCursors.click : MouseCursor.defer,
                          highlightColor: TapHighlightStyle.highlightColor(opacity: widget.opacity),
                          splashColor: TapHighlightStyle.splashColor(opacity: widget.opacity),
                          child: Container(
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Text(
                              _isInspectMode
                                  ? (isJp ? "説明モード" : "Info mode")
                                  : (_panels.length > 1
                                      ? (widget.position == 'left'
                                          ? (_effectiveIsExpanded
                                              ? (isJp ? "← タップまたはスワイプで閉じる" : "← Tap or swipe to close")
                                              : (isJp ? "タップまたはスワイプで展開" : "Tap or swipe to expand"))
                                          : (_effectiveIsExpanded
                                              ? (isJp ? "タップまたはスワイプで閉じる →" : "Tap or swipe to close →")
                                              : (isJp ? "タップまたはスワイプで展開" : "Tap or swipe to expand")))
                                      : _getPanelDisplayName(0, _panels.first['name'], l10n, isJp)),
                              style: TextStyle(
                                color: _isInspectMode ? Colors.amberAccent : Colors.white60,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                      _buildInspectToggleButton(isJp),
                    ],
                  ),
                ),
              ),
              _buildInspectInfoBar(isJp, isVertical: true),
              Expanded(
                child: ListView.builder(
                  scrollDirection: Axis.vertical,
                  itemCount: visiblePanels.length,
                  itemBuilder: (context, pIdx) {
                    final panel = visiblePanels[pIdx];
                    final List<CmdItem> cmds = panel['cmds'] as List<CmdItem>;

                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        border: Border(
                          bottom: BorderSide(color: Colors.white.withValues(alpha: 0.1 * widget.opacity), width: 0.5),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.showPanelNames)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                              child: Text(
                                _getPanelDisplayName(pIdx, panel['name'], l10n, isJp),
                                style: const TextStyle(color: Colors.amberAccent, fontSize: 9, fontWeight: FontWeight.bold),
                              ),
                            ),
                          Wrap(
                            spacing: 3,
                            runSpacing: 3,
                            alignment: WrapAlignment.start,
                            children: cmds
                                .asMap()
                                .entries
                                .map((entry) => _buildCmdButton(context, pIdx, entry.key, entry.value))
                                .toList(),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    }

    const double headerHeight = 18;
    const double rowHeight = 40;
    final double inspectBarHeight =
        (_isInspectMode && _inspectedCmdInfo != null) ? 36.0 : 0.0;
    final double totalHeight =
        headerHeight + (visiblePanels.length * rowHeight) + inspectBarHeight;
    _reportPanelHeight(totalHeight);

    return GestureDetector(
      onVerticalDragEnd: (details) {
        if (details.primaryVelocity == null) return;
        if (widget.position == 'top') {
          if (details.primaryVelocity! > 100) {
            if (_panels.length > 1 && !_effectiveIsExpanded) {
              _setExpanded(true);
            }
          } else if (details.primaryVelocity! < -100) {
            if (_effectiveIsExpanded) {
              _setExpanded(false);
            }
          }
        } else {
          if (details.primaryVelocity! < -100) {
            if (_panels.length > 1 && !_effectiveIsExpanded) {
              _setExpanded(true);
            }
          } else if (details.primaryVelocity! > 100) {
            if (_effectiveIsExpanded) {
              _setExpanded(false);
            }
          }
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.fastOutSlowIn,
        height: totalHeight,
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.87 * widget.opacity),
          border: Border(
            top: BorderSide(color: Colors.white.withValues(alpha: 0.1 * widget.opacity), width: 0.5),
            bottom: BorderSide(color: Colors.white.withValues(alpha: 0.1 * widget.opacity), width: 0.5),
          ),
        ),
        child: Column(
          children: [
            if (widget.position != 'top') _buildInspectInfoBar(isJp),
            Material(
              color: _isInspectMode
                  ? const Color(0xFF2B2414).withValues(alpha: widget.opacity)
                  : (Colors.grey[900] ?? const Color(0xFF212121)).withValues(alpha: widget.opacity),
              child: SizedBox(
                height: headerHeight,
                width: double.infinity,
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _panels.length > 1 ? () => _setExpanded(!_effectiveIsExpanded) : null,
                        mouseCursor: _panels.length > 1 ? SystemMouseCursors.click : MouseCursor.defer,
                        highlightColor: TapHighlightStyle.highlightColor(opacity: widget.opacity),
                        splashColor: TapHighlightStyle.splashColor(opacity: widget.opacity),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_panels.length > 1) ...[
                              Icon(
                                widget.position == 'top'
                                    ? (_effectiveIsExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down)
                                    : (_effectiveIsExpanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up),
                                color: _isInspectMode ? Colors.amberAccent : Colors.white60,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                            ],
                            Flexible(
                              child: Text(
                                _isInspectMode
                                    ? (isJp ? "説明モード: ボタンをタップで解説表示" : "Info mode: tap a button for description")
                                    : (_effectiveIsExpanded
                                        ? (isJp ? "タップまたはスワイプでパネルを閉じる" : "Tap or swipe to close panel")
                                        : (_panels.length > 1
                                            ? (isJp ? "タップまたはスワイプで全パネルを表示" : "Tap or swipe to show all panels")
                                            : _getPanelDisplayName(0, _panels.first['name'], l10n, isJp))),
                                style: TextStyle(
                                  color: _isInspectMode ? Colors.amberAccent : Colors.white60,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _buildInspectToggleButton(isJp),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                physics: const NeverScrollableScrollPhysics(),
                itemCount: visiblePanels.length,
                itemBuilder: (context, pIdx) {
                  final panel = visiblePanels[pIdx];
                  final List<CmdItem> cmds = panel['cmds'] as List<CmdItem>;

                  return Container(
                    height: rowHeight,
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: pIdx < visiblePanels.length - 1
                            ? BorderSide(color: Colors.white.withValues(alpha: 0.1 * widget.opacity), width: 0.5)
                            : BorderSide.none,
                      ),
                    ),
                    child: Row(
                      children: [
                        if (widget.showPanelNames)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            margin: const EdgeInsets.only(left: 6, right: 2),
                            decoration: BoxDecoration(
                              color: (Colors.grey[800] ?? const Color(0xFF424242)).withValues(alpha: widget.opacity),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _getPanelDisplayName(pIdx, panel['name'], l10n, isJp),
                              style: const TextStyle(color: Colors.amberAccent, fontSize: 9, fontWeight: FontWeight.bold),
                            ),
                          ),
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Row(
                              children: cmds
                                  .asMap()
                                  .entries
                                  .map((entry) => _buildCmdButton(context, pIdx, entry.key, entry.value))
                                  .toList(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            if (widget.position == 'top') _buildInspectInfoBar(isJp),
          ],
        ),
      ),
    );
  }

  void _reportPanelHeight(double height) {
    if (widget.onPanelHeightChanged == null) {
      return;
    }
    if ((_lastReportedHeight - height).abs() < 0.1) {
      return;
    }
    _lastReportedHeight = height;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      widget.onPanelHeightChanged?.call(height);
    });
  }

  bool _isKbdToggleCmd(String cmd) {
    final lower = cmd.toLowerCase();
    return lower == '[kbd]' || lower == '[pad]';
  }

  Widget _buildCmdButton(BuildContext context, int panelIndex, int itemIndex, CmdItem item) {
    final isKbdToggle = _isKbdToggleCmd(item.command);
    final buttonColor = isKbdToggle
        ? (Colors.deepPurple[900] ?? const Color(0xFF311B92))
        : (Colors.grey[900] ?? const Color(0xFF212121));
    final textColor = isKbdToggle ? Colors.amber : Colors.white70;

    final langCode = Localizations.localeOf(context).languageCode;
    final displayLabel = isKbdToggle
        ? (widget.isKeyboardMode ? '[pad]' : '[kbd]')
        : item.getEffectiveLabel(
            showLabel: _buttonDisplayMode == 'label',
            langCode: langCode,
          );

    final int labelLength = displayLabel.length;
    final double horizontalPadding = labelLength > 1 ? 5.5 : 7.0;
    final double fontSize = labelLength >= 3 ? 10.0 : (labelLength == 2 ? 11.0 : 12.0);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 3),
      decoration: _isInspectMode
          ? BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: Colors.amberAccent.withValues(alpha: 0.55),
                width: 0.9,
              ),
            )
          : null,
      child: Material(
        color: buttonColor.withValues(alpha: widget.opacity),
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          onTap: () {
            if (_isInspectMode) {
              _showInspectInfo(context, item);
            } else {
              _handleCmdPress(item.command);
            }
          },
          onLongPress: () => _showButtonCustomizeDialog(panelIndex, itemIndex, item),
          highlightColor: TapHighlightStyle.highlightColor(opacity: widget.opacity),
          splashColor: TapHighlightStyle.splashColor(opacity: widget.opacity),
          borderRadius: BorderRadius.circular(4),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
            alignment: Alignment.center,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 34),
            child: Text(
              displayLabel,
              style: TextStyle(
                color: textColor,
                fontSize: fontSize,
                fontWeight: (item.hasLabel || isKbdToggle) ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _handleCmdPress(String cmd) {
    if (_isKbdToggleCmd(cmd)) {
      widget.onToggleMode();
    } else if (cmd.startsWith('#')) {
      if (widget.onShortcut != null) {
        widget.onShortcut!(cmd.length > 1 && !cmd.endsWith('\n') ? '$cmd\n' : cmd);
      } else {
        widget.onKeyPress(cmd.length > 1 && !cmd.endsWith('\n') ? '$cmd\n' : cmd);
      }
    } else if (cmd.startsWith('^') && cmd.length == 2) {
      final charCode = cmd.codeUnitAt(1);
      if (charCode >= 97 && charCode <= 122) {
        final ctrlCode = charCode - 96;
        widget.onRawKeyCode(ctrlCode);
      } else if (charCode >= 65 && charCode <= 90) {
        final ctrlCode = charCode - 64;
        widget.onRawKeyCode(ctrlCode);
      } else {
        widget.onKeyPress(cmd);
      }
    } else {
      widget.onKeyPress(cmd);
    }
  }

  void _showButtonCustomizeDialog(int panelIndex, int itemIndex, CmdItem item) {
    final l10n = AppLocalizations.of(context);
    final langCode = Localizations.localeOf(context).languageCode;
    final isJp = langCode == 'ja';
    final isKbdToggle = _isKbdToggleCmd(item.command);
    final titleLabel = isKbdToggle
        ? (widget.isKeyboardMode ? '[pad]' : '[kbd]')
        : item.getEffectiveLabel(
            showLabel: _buttonDisplayMode == 'label',
            langCode: langCode,
          );
    final showLabelMode = _buttonDisplayMode == 'label';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isJp ? "ボタン編集: $titleLabel" : "Edit Button: $titleLabel"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CommandDescriptionCard(
                cardKey: const ValueKey<String>('cmd_description_card'),
                rawCmd: item.command,
                isJp: isJp,
                extCmdList: _effectiveExtCmds,
                margin: const EdgeInsets.only(bottom: 8),
              ),
              ListTile(
                leading: const Icon(Icons.edit, color: Colors.blueAccent),
                title: Text(isJp ? "コマンドを変更" : "Change Command"),
                subtitle: Text(isJp ? "現在: ${item.command}" : "Current: ${item.command}"),
                onTap: () {
                  Navigator.pop(ctx);
                  _showCommandEditDialog(panelIndex, itemIndex, item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.label, color: Colors.amberAccent),
                title: Text(isJp ? "表示ラベルを変更" : "Change Display Label"),
                subtitle: Text(isJp
                    ? (item.hasLabel
                        ? "現在: ${item.label}"
                        : (showLabelMode ? "未設定 (既定のラベルを表示)" : "未設定 (コマンド名を表示)"))
                    : (item.hasLabel
                        ? "Current: ${item.label}"
                        : (showLabelMode ? "Not set (Show default label)" : "Not set (Show command name)"))),
                onTap: () {
                  Navigator.pop(ctx);
                  _showLabelEditDialog(panelIndex, itemIndex, item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.playlist_add, color: Colors.greenAccent),
                title: Text(isJp ? "前にボタンを追加" : "Add Button Before"),
                onTap: () {
                  Navigator.pop(ctx);
                  _showAddButtonDialog(panelIndex, itemIndex, isBefore: true);
                },
              ),
              ListTile(
                leading: const Icon(Icons.playlist_add, color: Colors.tealAccent),
                title: Text(isJp ? "後にボタンを追加" : "Add Button After"),
                onTap: () {
                  Navigator.pop(ctx);
                  _showAddButtonDialog(panelIndex, itemIndex + 1, isBefore: false);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.redAccent),
                title: Text(isJp ? "ボタンを削除" : "Delete Button"),
                onTap: () {
                  Navigator.pop(ctx);
                  _removeButton(panelIndex, itemIndex);
                },
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.refresh, color: Colors.orangeAccent),
                title: Text(isJp ? "パネルをデフォルトに戻す" : "Reset Panel to Default"),
                onTap: () {
                  Navigator.pop(ctx);
                  _confirmResetPanel(panelIndex);
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n?.cancel ?? (isJp ? "キャンセル" : "Cancel")),
          ),
        ],
      ),
    );
  }

  void _showCommandEditDialog(int panelIndex, int itemIndex, CmdItem item) {
    final l10n = AppLocalizations.of(context);
    final isJp = Localizations.localeOf(context).languageCode == 'ja';
    final controller = TextEditingController(text: item.command);
    final focusNode = FocusNode();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        title: Text(isJp ? "コマンドの変更" : "Change Command"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LiveCommandDescriptionCard(
                cardKey: const ValueKey<String>('cmd_edit_description_card'),
                controller: controller,
                isJp: isJp,
                extCmdList: _effectiveExtCmds,
              ),
              TextField(
                controller: controller,
                focusNode: focusNode,
                decoration: InputDecoration(
                  hintText: isJp ? "例: e, d, #adjust, #terrain 等" : "e.g. e, d, #adjust, #terrain etc.",
                  helperText: isJp ? "#で始まるものは拡張コマンドとして実行されます" : "Commands starting with # are run as extended commands",
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ActionChip(
                    label: const Text('Enter'),
                    onPressed: () => controller.text = r'\n',
                  ),
                  ActionChip(
                    label: const Text('Space'),
                    onPressed: () => controller.text = r'\s',
                  ),
                  ActionChip(
                    label: const Text('Esc'),
                    onPressed: () => controller.text = r'\e',
                  ),
                  ActionChip(
                    label: const Text('Ctrl (^)'),
                    onPressed: () => insertTextAtCursor(controller, '^', focusNode: focusNode),
                  ),
                  ActionChip(
                    label: const Text('Meta (M-)'),
                    onPressed: () => insertTextAtCursor(controller, 'M-', focusNode: focusNode),
                  ),
                  ActionChip(
                    label: const Text('[kbd] / [pad]'),
                    onPressed: () => controller.text = '[kbd]',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.list),
                label: Text(isJp ? "拡張コマンドから選択..." : "Select from extended commands..."),
                onPressed: () {
                  _selectExtCmdDialog((selectedCmd) {
                    controller.text = selectedCmd;
                  });
                },
              ),
            ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n?.cancel ?? (isJp ? "キャンセル" : "Cancel")),
          ),
          ElevatedButton(
            onPressed: () {
              final newCmd = controller.text.trim();
              if (newCmd.isNotEmpty) {
                final cmds = _panels[panelIndex]['cmds'] as List<CmdItem>;
                cmds[itemIndex] = CmdItem(command: newCmd, label: item.label);
                _savePanel(panelIndex);
              }
              Navigator.pop(ctx);
            },
            child: const Text("OK"),
          ),
        ],
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.dispose();
        focusNode.dispose();
      });
    });
  }

  void _showLabelEditDialog(int panelIndex, int itemIndex, CmdItem item) {
    final l10n = AppLocalizations.of(context);
    final isJp = Localizations.localeOf(context).languageCode == 'ja';
    final controller = TextEditingController(text: item.label);
    final helperText = (_buttonDisplayMode == 'label')
        ? (l10n?.btnLabelHelperDefault ?? (isJp ? "空にすると既定のラベル（未定義時はコマンド名）が表示されます" : "Leave empty to use default label or command name"))
        : (l10n?.btnLabelHelperCommand ?? (isJp ? "空にするとコマンド名がそのまま表示されます" : "Leave empty to use command name"));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        title: Text(isJp ? "表示ラベルの変更" : "Change Display Label"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: controller,
                decoration: InputDecoration(
                  hintText: isJp ? "例: 食べる, 道具, #整理" : "e.g. Eat, Tools, #adjust",
                  helperText: helperText,
                ),
              ),
            ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n?.cancel ?? (isJp ? "キャンセル" : "Cancel")),
          ),
          ElevatedButton(
            onPressed: () {
              final newLabel = controller.text.trim();
              final cmds = _panels[panelIndex]['cmds'] as List<CmdItem>;
              cmds[itemIndex] = CmdItem(command: item.command, label: newLabel);
              _savePanel(panelIndex);
              Navigator.pop(ctx);
            },
            child: const Text("OK"),
          ),
        ],
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.dispose();
      });
    });
  }

  void _showAddButtonDialog(int panelIndex, int insertIndex, {required bool isBefore}) {
    final l10n = AppLocalizations.of(context);
    final isJp = Localizations.localeOf(context).languageCode == 'ja';
    final controller = TextEditingController();
    final focusNode = FocusNode();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        title: Text(isBefore
            ? (isJp ? "前にボタンを追加" : "Add Button Before")
            : (isJp ? "後にボタンを追加" : "Add Button After")),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LiveCommandDescriptionCard(
                cardKey: const ValueKey<String>('cmd_add_description_card'),
                controller: controller,
                isJp: isJp,
                extCmdList: _effectiveExtCmds,
              ),
              TextField(
                controller: controller,
                focusNode: focusNode,
                decoration: InputDecoration(
                  hintText: isJp ? "例: e, d, #adjust 等" : "e.g. e, d, #adjust etc.",
                  helperText: isJp ? "#で始まるものは拡張コマンドとして実行されます" : "Commands starting with # are run as extended commands",
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  ActionChip(
                    label: const Text('Enter'),
                    onPressed: () => controller.text = r'\n',
                  ),
                  ActionChip(
                    label: const Text('Space'),
                    onPressed: () => controller.text = r'\s',
                  ),
                  ActionChip(
                    label: const Text('Esc'),
                    onPressed: () => controller.text = r'\e',
                  ),
                  ActionChip(
                    label: const Text('Ctrl (^)'),
                    onPressed: () => insertTextAtCursor(controller, '^', focusNode: focusNode),
                  ),
                  ActionChip(
                    label: const Text('Meta (M-)'),
                    onPressed: () => insertTextAtCursor(controller, 'M-', focusNode: focusNode),
                  ),
                  ActionChip(
                    label: const Text('[kbd] / [pad]'),
                    onPressed: () => controller.text = '[kbd]',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.list),
                label: Text(isJp ? "拡張コマンドから選択..." : "Select from extended commands..."),
                onPressed: () {
                  _selectExtCmdDialog((selectedCmd) {
                    controller.text = selectedCmd;
                  });
                },
              ),
            ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n?.cancel ?? (isJp ? "キャンセル" : "Cancel")),
          ),
          ElevatedButton(
            onPressed: () {
              final newCmd = controller.text.trim();
              if (newCmd.isNotEmpty) {
                final cmds = _panels[panelIndex]['cmds'] as List<CmdItem>;
                final idx = insertIndex.clamp(0, cmds.length);
                cmds.insert(idx, CmdItem(command: newCmd));
                _savePanel(panelIndex);
              }
              Navigator.pop(ctx);
            },
            child: const Text("OK"),
          ),
        ],
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        controller.dispose();
        focusNode.dispose();
      });
    });
  }

  void _removeButton(int panelIndex, int itemIndex) {
    final isJp = Localizations.localeOf(context).languageCode == 'ja';
    final cmds = _panels[panelIndex]['cmds'] as List<CmdItem>;
    if (cmds.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isJp ? "これ以上ボタンを削除できません" : "Cannot delete any more buttons")),
      );
      return;
    }
    cmds.removeAt(itemIndex);
    _savePanel(panelIndex);
  }

  void _confirmResetPanel(int panelIndex) {
    final l10n = AppLocalizations.of(context);
    final isJp = Localizations.localeOf(context).languageCode == 'ja';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isJp ? "パネル初期化の確認" : "Confirm Panel Reset"),
        content: Text(isJp ? "このパネルのボタン配置を初期設定に戻しますか？" : "Reset button layout for this panel to default?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n?.cancel ?? (isJp ? "キャンセル" : "Cancel")),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              Navigator.pop(ctx);
              _resetPanelToDefault(panelIndex);
            },
            child: Text(isJp ? "初期化" : "Reset", style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _selectExtCmdDialog(Function(String) onSelect) {
    final l10n = AppLocalizations.of(context);
    final isJp = Localizations.localeOf(context).languageCode == 'ja';
    String filterText = '';
    final extCmds = _effectiveExtCmds;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setStateDialog) {
            final filtered = extCmds.where((item) {
              final cmd = (item['command'] ?? '').toLowerCase();
              final desc = (item['description'] ?? '').toLowerCase();
              final query = filterText.toLowerCase();
              return cmd.contains(query) || desc.contains(query);
            }).toList();

            return AlertDialog(
              insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              title: Text(isJp ? "拡張コマンドから選択" : "Select Extended Command"),
              content: SizedBox(
                width: double.maxFinite,
                height: MediaQuery.of(context).size.height * 0.45,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      decoration: InputDecoration(
                        hintText: l10n?.searchCmdOrDesc ?? (isJp ? "コマンド名や説明で検索..." : "Search by command or description..."),
                        prefixIcon: const Icon(Icons.search),
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      onChanged: (val) {
                        setStateDialog(() {
                          filterText = val;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: filtered.isEmpty
                          ? Center(
                              child: Text(
                                l10n?.noCmdFound ?? (isJp ? "該当するコマンドがありません" : "No matching commands found."),
                                style: const TextStyle(color: Colors.grey),
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: filtered.length,
                              itemBuilder: (context, idx) {
                                final item = filtered[idx];
                                var cmd = item['command'] ?? '';
                                final desc = item['description'] ?? '';
                                if (!cmd.startsWith('#') && !cmd.startsWith('?')) {
                                  cmd = '#$cmd';
                                }

                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 2.0),
                                  child: Material(
                                    color: const Color(0xFF2C2C2C),
                                    borderRadius: BorderRadius.circular(6.0),
                                    clipBehavior: Clip.antiAlias,
                                    child: ListTile(
                                      title: Text(
                                        cmd,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          fontSize: 14,
                                        ),
                                      ),
                                      subtitle: desc.isNotEmpty
                                          ? Text(
                                              desc,
                                              style: const TextStyle(
                                                color: Colors.white70,
                                                fontSize: 11,
                                              ),
                                            )
                                          : null,
                                      onTap: () {
                                        onSelect(cmd);
                                        Navigator.pop(dialogCtx);
                                      },
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: Text(l10n?.cancel ?? (isJp ? "キャンセル" : "Cancel")),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
