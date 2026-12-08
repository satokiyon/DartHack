import 'package:flutter/foundation.dart';

class GlyphData {
  final String char;
  final int color;
  final int tile;
  final int bktile;
  final String bkchar;
  final int bkcolor;
  final int special;

  GlyphData({
    required this.char,
    required this.color,
    required this.tile,
    this.bktile = -1,
    this.bkchar = ' ',
    this.bkcolor = 0,
    required this.special,
  });

  factory GlyphData.empty() => GlyphData(
        char: ' ',
        color: 0,
        tile: -1,
        bktile: -1,
        bkchar: ' ',
        bkcolor: 0,
        special: 0,
      );
}

class MenuItemData {
  final int ident;
  final int accelerator;
  final int groupacc;
  final int attr;
  final String text;
  final int preselected;
  final int color;
  final int tile;

  MenuItemData({
    required this.ident,
    required this.accelerator,
    required this.groupacc,
    required this.attr,
    required this.text,
    required this.preselected,
    required this.color,
    required this.tile,
  });

  MenuItemData copyWith({
    int? ident,
    int? accelerator,
    int? groupacc,
    int? attr,
    String? text,
    int? preselected,
    int? color,
    int? tile,
  }) {
    return MenuItemData(
      ident: ident ?? this.ident,
      accelerator: accelerator ?? this.accelerator,
      groupacc: groupacc ?? this.groupacc,
      attr: attr ?? this.attr,
      text: text ?? this.text,
      preselected: preselected ?? this.preselected,
      color: color ?? this.color,
      tile: tile ?? this.tile,
    );
  }
}

class PermInventState {
  final bool enabledByCore;
  final List<MenuItemData> items;
  final int revision;

  const PermInventState({
    this.enabledByCore = false,
    this.items = const [],
    this.revision = 0,
  });
}

class NetHackScreen extends ChangeNotifier {
  /// 常時表示インベントリ専用の状態通知（マップ再描画と分離）
  final ValueNotifier<PermInventState> permInventNotifier =
      ValueNotifier<PermInventState>(const PermInventState());

  PermInventState get permInventState => permInventNotifier.value;

  /// C 側の `\x1E` / `\x1F` 区切りスナップショットをパースして更新する
  void applyPermInventSnapshot(String payload) {
    final parsed = <MenuItemData>[];
    if (payload.isNotEmpty) {
      final records = payload.split('\x1E');
      for (final rec in records) {
        if (rec.isEmpty) continue;
        final cols = rec.split('\x1F');
        if (cols.length < 7) continue;
        final ident = int.tryParse(cols[0]) ?? 0;
        final accelerator = int.tryParse(cols[1]) ?? 0;
        final groupacc = int.tryParse(cols[2]) ?? 0;
        final attr = int.tryParse(cols[3]) ?? 0;
        final color = int.tryParse(cols[4]) ?? -1;
        final tile = int.tryParse(cols[5]) ?? -1;
        final text = cols.sublist(6).join('\x1F');
        parsed.add(MenuItemData(
          ident: ident,
          accelerator: accelerator,
          groupacc: groupacc,
          attr: attr,
          text: text,
          preselected: 0,
          color: color,
          tile: tile,
        ));
      }
    }
    permInventNotifier.value = PermInventState(
      enabledByCore: true,
      items: List<MenuItemData>.unmodifiable(parsed),
      revision: permInventNotifier.value.revision + 1,
    );
  }

  /// 常時表示インベントリをクリア・非表示状態にする
  void clearPermInvent() {
    final cur = permInventNotifier.value;
    if (!cur.enabledByCore && cur.items.isEmpty) return;
    permInventNotifier.value = PermInventState(
      enabledByCore: false,
      items: const [],
      revision: cur.revision + 1,
    );
  }
  // ウィンドウタイプ定義
  static const int nhwMessage = 1;
  static const int nhwStatus = 2;
  static const int nhwMap = 3;
  static const int nhwMenu = 4;
  static const int nhwText = 5;

  // ウィンドウID -> ウィンドウタイプ
  final Map<int, int> _winTypes = {};

  // メッセージ
  final List<String> _messages = [];
  List<String> get messages => _messages;

  // メッセージ履歴 (clearWindow で消去されない永続バッファ)
  final List<String> _messageHistory = [];
  List<String> get messageHistory => _messageHistory;

  // Topline (ATR_NOHISTORY 付き putstr)。
  // farlook カーソル移動時の説明や autodescribe のような
  // 「履歴に積まず、 現在の最下行だけ更新する」 用途で使われる。
  // null のときは topline 未アクティブ。
  String? _topline;
  String? get topline => _topline;

  // MORE（メッセージ入力待ち）状態
  bool _isMoreActive = false;
  bool get isMoreActive => _isMoreActive;

  void setMoreActive(bool active) {
    if (_isMoreActive != active) {
      _isMoreActive = active;
      notifyListeners();
    }
  }

  // ステータス (1〜3行対応)
  final List<String> _statusLines = ["", "", ""];
  List<String> get statusLines => _statusLines;

  // マップ (21行 x 80列)
  static const int mapRows = 21;
  static const int mapCols = 80;
  final List<List<GlyphData>> _mapGrid = List.generate(
    mapRows,
    (_) => List.generate(mapCols, (_) => GlyphData.empty()),
  );
  List<List<GlyphData>> get mapGrid => _mapGrid;

  // テキスト表示用バッファ (NHW_TEXT 用)
  final List<String> _textLines = [];
  List<String> get textLines => _textLines;
  final List<int> _textAttrs = [];
  List<int> get textAttrs => _textAttrs;
  // テキスト行に対応するタイル ID (`/` 結果リストの putmixed 経由)。
  // -1 のときはタイル無し (テキストのみ表示)。
  final List<int> _textTiles = [];
  List<int> get textTiles => _textTiles;
  bool _isTextWindowVisible = false;
  bool get isTextWindowVisible => _isTextWindowVisible && _menuItems.isEmpty;
  bool _isPlainDialog = false;
  bool get isPlainDialog => _isPlainDialog;
  int _plainType = 0;
  int get plainType => _plainType;
  int _textWindowRevision = 0;
  int get textWindowRevision => _textWindowRevision;

  // メニュー表示用バッファ (NHW_MENU 用)
  final List<MenuItemData> _menuItems = [];
  List<MenuItemData> get menuItems => _menuItems;
  String _menuPrompt = "";
  String get menuPrompt => _menuPrompt;
  bool _isMenuWindowVisible = false;
  bool get isMenuWindowVisible => _isMenuWindowVisible;
  int _menuHow = 0;
  int get menuHow => _menuHow;
  int _activeMenuWinId = -1;
  int get activeMenuWinId => _activeMenuWinId;

  // カーソル
  int _cursorX = 0;
  int _cursorY = 0;
  int get cursorX => _cursorX;
  int get cursorY => _cursorY;
  int _statusCursorY = 0;

  // プレイヤー位置 (u.ux, u.uy)。C 側の flutter_cliparound から通知される。
  // 未初期化時は -1 とし、マップタップでの #herecmdmenu 判定に使用する。
  int _playerX = -1;
  int _playerY = -1;
  int get playerX => _playerX;
  int get playerY => _playerY;

  NetHackScreen() {
    _clearMapGrid();
  }

  void _clearMapGrid() {
    for (int r = 0; r < mapRows; r++) {
      for (int c = 0; c < mapCols; c++) {
        _mapGrid[r][c] = GlyphData.empty();
      }
    }
  }

  void createWindow(int winId, int type) {
    _winTypes[winId] = type;
    if (type == nhwText) {
      // テキストウィンドウはまだ非表示。display_nhwindow が呼ばれた時に表示する。
      _textLines.clear();
      _textAttrs.clear();
      _textTiles.clear();
      _isTextWindowVisible = false;
    }
    if (type == nhwMenu) {
      _textLines.clear();
      _textAttrs.clear();
      _textTiles.clear();
      _isTextWindowVisible = false;
      _menuItems.clear();
      _menuPrompt = "";
    }
    if (type == nhwMessage) {
      _messageHistory.clear();
      _topline = null;
      _isMoreActive = false;
    }
    notifyListeners();
  }

  void clearWindow(int winId) {
    final type = _winTypes[winId];
    if (type == nhwMap) {
      _clearMapGrid();
    } else if (type == nhwMessage) {
      _messages.clear();
      _topline = null;
      _isMoreActive = false;
    } else if (type == nhwStatus) {
      for (int i = 0; i < _statusLines.length; i++) {
        _statusLines[i] = "";
      }
    } else if (type == nhwText || type == nhwMenu) {
      _textLines.clear();
      _textAttrs.clear();
      _textTiles.clear();
    }
    if (type == nhwMenu) {
      _menuItems.clear();
      _menuPrompt = "";
    }
    notifyListeners();
  }

  void destroyWindow(int winId) {
    final type = _winTypes[winId];
    _winTypes.remove(winId);
    if (type == nhwText || type == nhwMenu) {
      _isTextWindowVisible = false;
      _textLines.clear();
      _textAttrs.clear();
      _textTiles.clear();
    }
    if (type == nhwMenu) {
      _isMenuWindowVisible = false;
      _menuItems.clear();
      _menuPrompt = "";
    }
    if (type == nhwMessage) {
      _isMoreActive = false;
    }
    notifyListeners();
  }

  void setCursor(int winId, int x, int y) {
    final type = _winTypes[winId];
    if (type == nhwMap || winId == 3 /* WIN_MAP */) {
      _cursorX = x;
      _cursorY = y;
      notifyListeners();
    } else if (type == nhwStatus || winId == 2 /* WIN_STATUS */) {
      _statusCursorY = y;
    }
  }

  // プレイヤー位置 (u.ux, u.uy) を C 側から受け取り保持する。
  // マップの主人公タップ → #herecmdmenu 起動の判定に利用する。
  // 値が変わったときのみ notifyListeners() を呼んで再描画を抑える。
  void setPlayerPos(int x, int y) {
    if (_playerX == x && _playerY == y) {
      return;
    }
    _playerX = x;
    _playerY = y;
    notifyListeners();
  }

  void putString(int winId, int attr, String text) {
    final type = _winTypes[winId];
    final bool noHistory = (attr & 0x8000) != 0;
    final bool isTopline = (attr & 0x0020) != 0; /* ATR_NOHISTORY */

    if (type == nhwMessage || winId == 1 /* WIN_MESSAGE */) {
      if (isTopline) {
        // farlook カーソル移動時の説明や autodescribe など、
        // 「履歴に積まず現在の最下行だけ更新」 する用途。
        _topline = text.replaceAll('\r', '').replaceAll('\n', ' ').trim();
        notifyListeners();
        return;
      }
      // 通常メッセージが届いたら、 以前の topline があれば
      // 履歴に commit してから新しいメッセージを積む。
      if (_topline != null) {
        _messageHistory.add(_topline!);
        if (_messageHistory.length > 100) {
          _messageHistory.removeAt(0);
        }
        _topline = null;
      }
      final lines = text.split(RegExp(r'[\r\n]+')).map((l) => l.trim()).where((l) => l.isNotEmpty);
      for (final line in lines) {
        _messages.add(line);
        if (_messages.length > 100) {
          _messages.removeAt(0);
        }
        if (!noHistory) {
          _messageHistory.add(line);
          if (_messageHistory.length > 100) {
            _messageHistory.removeAt(0);
          }
        }
      }
    } else if (type == nhwStatus || winId == 2 /* WIN_STATUS */) {
      _putStatusLine(text);
    } else if (type == nhwText || type == nhwMenu) {
      final lines = text.split(RegExp(r'[\r\n]+'));
      for (final l in lines) {
        _textLines.add(l);
        _textAttrs.add(attr);
        // putstr 経路では tile 情報は無いので -1 を入れて長さを合わせる。
        _textTiles.add(-1);
      }
    }
    notifyListeners();
  }

  // putmixed タイル ID 付き送信 (`/` 結果リスト用)。
  // WIN_MESSAGE / WIN_STATUS では従来の putstr 相当の処理を行い、
  // NHW_TEXT / NHW_MENU では _textLines と並列に _textTiles を更新する。
  void putMixedWithTile(int winId, int attr, int tile, String text) {
    final type = _winTypes[winId];
    final bool noHistory = (attr & 0x8000) != 0;
    final bool isTopline = (attr & 0x0020) != 0; /* ATR_NOHISTORY */

    if (type == nhwMessage || winId == 1 /* WIN_MESSAGE */) {
      if (isTopline) {
        _topline = text;
        notifyListeners();
        return;
      }
      if (_topline != null) {
        _messageHistory.add(_topline!);
        if (_messageHistory.length > 100) {
          _messageHistory.removeAt(0);
        }
        _topline = null;
      }
      _messages.add(text);
      if (_messages.length > 100) {
        _messages.removeAt(0);
      }
      if (!noHistory) {
        _messageHistory.add(text);
        if (_messageHistory.length > 100) {
          _messageHistory.removeAt(0);
        }
      }
    } else if (type == nhwStatus || winId == 2 /* WIN_STATUS */) {
      _putStatusLine(text);
    } else if (type == nhwText || type == nhwMenu) {
      _textLines.add(text);
      _textAttrs.add(attr);
      _textTiles.add(tile);
    }
    notifyListeners();
  }

  void _putStatusLine(String text) {
    if (_statusCursorY >= 0 && _statusCursorY < _statusLines.length) {
      _statusLines[_statusCursorY] = text;
      return;
    }
    final emptyIdx = _statusLines.indexWhere((line) => line.isEmpty);
    if (emptyIdx != -1) {
      _statusLines[emptyIdx] = text;
      return;
    }
    for (int i = 0; i < _statusLines.length - 1; i++) {
      _statusLines[i] = _statusLines[i + 1];
    }
    _statusLines[_statusLines.length - 1] = text;
  }

  void displayWindow(int winId, bool blocking, {bool isPlain = false, int plainType = 0}) {
    final type = _winTypes[winId];
    _isPlainDialog = isPlain || plainType > 0;
    _plainType = plainType > 0 ? plainType : (isPlain ? 1 : 0);

    if (type == nhwMessage || winId == 1 /* WIN_MESSAGE */) {
      if (_isMoreActive != blocking) {
        _isMoreActive = blocking;
        notifyListeners();
      }
      return;
    }

    if (type == nhwText) {
      _isTextWindowVisible = true;
      _isMenuWindowVisible = false;
      _textWindowRevision++;
      notifyListeners();
      return;
    }

    if (type == nhwMenu) {
      if (_menuItems.isNotEmpty) {
        _isMenuWindowVisible = true;
        _isTextWindowVisible = false;
      } else if (_textLines.isNotEmpty) {
        _isTextWindowVisible = true;
        _isMenuWindowVisible = false;
        _textWindowRevision++;
      }
      notifyListeners();
      return;
    }
  }

  void printGlyph(
    int winId,
    int x,
    int y,
    int tile,
    int ch,
    int color,
    int special, [
    int bktile = -1,
    int bkch = 32,
    int bkcolor = 0,
  ]) {
    final type = _winTypes[winId];
    if ((type == nhwMap || winId == 3 /* WIN_MAP */) && x >= 0 && x < mapCols && y >= 0 && y < mapRows) {
      final charStr = String.fromCharCode(ch);
      final bkCharStr = bkch > 0 ? String.fromCharCode(bkch) : ' ';
      _mapGrid[y][x] = GlyphData(
        char: charStr.isNotEmpty ? charStr : ' ',
        color: color,
        tile: tile,
        bktile: bktile,
        bkchar: bkCharStr.isNotEmpty ? bkCharStr : ' ',
        bkcolor: bkcolor,
        special: special,
      );
      notifyListeners();
    }
  }

  // ----------------------------------------------------
  // メニュー関連制御メソッド
  // ----------------------------------------------------

  void startMenu(int winId) {
    _textLines.clear();
    _textAttrs.clear();
    _textTiles.clear();
    _isTextWindowVisible = false;
    _isMenuWindowVisible = false;
    _menuItems.clear();
    _menuPrompt = "";
    notifyListeners();
  }

  void addMenu(
    int winId,
    int ident,
    int accelerator,
    int groupacc,
    int attr,
    String text,
    int preselected,
    int color,
    int tile,
  ) {
    _menuItems.add(MenuItemData(
      ident: ident,
      accelerator: accelerator,
      groupacc: groupacc,
      attr: attr,
      text: text,
      preselected: preselected,
      color: color,
      tile: tile,
    ));
    notifyListeners();
  }

  void endMenu(int winId, String prompt) {
    _menuPrompt = prompt;
    notifyListeners();
  }

  void selectMenu(int winId, int how) {
    _isMenuWindowVisible = true;
    _menuHow = how;
    _activeMenuWinId = winId;

    final isExtCmd = _menuPrompt.contains('拡張コマンド') ||
        _menuPrompt.toLowerCase().contains('extended') ||
        _menuPrompt.trimLeft().startsWith('#');

    // PICK_ONE (1) または PICK_ANY (2) の選択メニューでは、
    // アクセラレータ未指定 (0) の選択可能項目に 'a'..'z', 'A'..'Z' を自動採番する。
    // PICK_NONE (0: 閲覧専用メニュー) では採番しない。
    if (how > 0 && !isExtCmd) {
      final usedAccels = <int>{};
      for (final item in _menuItems) {
        if (item.accelerator != 0) {
          usedAccels.add(item.accelerator);
        }
      }

      const accelPool = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ';
      int poolIdx = 0;
      for (int i = 0; i < _menuItems.length; i++) {
        final item = _menuItems[i];
        if (item.ident != 0 && item.ident != 4294967294 && item.accelerator == 0) {
          while (poolIdx < accelPool.length &&
              usedAccels.contains(accelPool.codeUnitAt(poolIdx))) {
            poolIdx++;
          }
          if (poolIdx < accelPool.length) {
            final code = accelPool.codeUnitAt(poolIdx);
            _menuItems[i] = item.copyWith(accelerator: code);
            usedAccels.add(code);
            poolIdx++;
          }
        }
      }
    }

    notifyListeners();
  }

  void clearMenu() {
    _isMenuWindowVisible = false;
    _isTextWindowVisible = false;
    _menuItems.clear();
    _menuPrompt = "";
    _activeMenuWinId = -1;
    notifyListeners();
  }
}
