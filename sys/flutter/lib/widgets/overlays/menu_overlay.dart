import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../nethack_screen.dart';
import '../../utils/dialog_header_helper.dart';
import '../../utils/nethack_colors.dart';
import '../../utils/responsive_window_layout.dart';
import '../menu_item_tile_painter.dart';
import '../../services/font_manager.dart';
import '../../input/hardware_key_router.dart';
import '../../utils/item_count_parser.dart';
import '../../utils/menu_tab_layout.dart';
import '../../utils/automation_telemetry.dart';

/// メニュー画面での Tab キーフォーカス対象
enum MenuFocusTarget {
  none,
  selectAll,
  deselectAll,
  invertAll,
  confirm,
  cancel,
}

class MenuOverlay extends StatefulWidget {
  final String menuPrompt;
  final List<MenuItemData> menuItems;
  final int menuHow;
  final Map<int, int> initialSelectedCounts;
  final String initialSearchQuery;
  final Function(int ident) onSingleSelect;
  final Function(Map<int, int> selectedCounts) onMultiSelect;
  final Function(Map<int, int> selectedCounts)? onSelectionChanged;
  final VoidCallback? onCancel;
  final Function(MenuItemData item) onItemLongPress;
  final double bottomInset;
  final int? pendingCount;
  final bool useTiles;
  final ui.Image? tileImage;
  final int tileWidth;
  final int tileHeight;
  final bool usePhysicalKeyboardNotation;

  const MenuOverlay({
    super.key,
    required this.menuPrompt,
    required this.menuItems,
    required this.menuHow,
    required this.initialSelectedCounts,
    required this.initialSearchQuery,
    required this.onSingleSelect,
    required this.onMultiSelect,
    this.onSelectionChanged,
    this.onCancel,
    required this.onItemLongPress,
    required this.bottomInset,
    this.pendingCount,
    required this.useTiles,
    required this.tileImage,
    required this.tileWidth,
    required this.tileHeight,
    this.usePhysicalKeyboardNotation = false,
  });

  @override
  State<MenuOverlay> createState() => MenuOverlayState();
}

class MenuOverlayState extends State<MenuOverlay> {
  late TextEditingController _filterController;
  late String _filterQuery;
  late Map<int, int> _selectedCounts;
  late ScrollController _scrollController;
  late ScrollController _horizontalScrollController;
  int? _selectedExtCmdIndex;
  MenuFocusTarget _currentFocusTarget = MenuFocusTarget.none;
  final GlobalKey _telemetryCardKey = GlobalKey();
  final Map<int, GlobalKey> _telemetryItemKeys = {};
  List<MenuItemData> _telemetryLastItems = const [];

  /// テレメトリ有効時にメニューカード外枠と表示中アイテム行の実画面座標を返す。
  Map<String, dynamic> collectTelemetryBounds(double devicePixelRatio) {
    if (!AutomationTelemetry.isActive) return const {};
    final cardRect = AutomationTelemetry.captureKeyBounds(
      _telemetryCardKey,
      devicePixelRatio,
    );
    final itemRects = <Map<String, dynamic>>[];
    for (int i = 0; i < _telemetryLastItems.length; i++) {
      final key = _telemetryItemKeys[i];
      if (key == null) continue;
      final rect = AutomationTelemetry.captureKeyBounds(key, devicePixelRatio);
      if (rect == null) continue;
      final item = _telemetryLastItems[i];
      itemRects.add({
        'index': i,
        'ident': item.ident,
        'accel': item.accelerator >= 0x21 && item.accelerator <= 0x7E
            ? String.fromCharCode(item.accelerator)
            : '',
        'text': item.text,
        ...rect,
      });
    }
    return {
      'menuContainer': ?cardRect,
      'menuItemRects': itemRects,
    };
  }

  MenuFocusTarget get currentFocusTarget => _currentFocusTarget;
  ScrollController get scrollController => _scrollController;
  ScrollController get horizontalScrollController => _horizontalScrollController;

  @override
  void initState() {
    super.initState();
    _filterQuery = widget.initialSearchQuery;
    _filterController = TextEditingController(text: _filterQuery);
    _selectedCounts = Map<int, int>.from(widget.initialSelectedCounts);
    _scrollController = ScrollController();
    _horizontalScrollController = ScrollController();
    _selectedExtCmdIndex = null;
  }

  @override
  void didUpdateWidget(covariant MenuOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSelectedCounts != oldWidget.initialSelectedCounts) {
      _selectedCounts = Map<int, int>.from(widget.initialSelectedCounts);
    }
    if (widget.menuItems != oldWidget.menuItems) {
      _selectedExtCmdIndex = null;
    }
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    _scrollController.dispose();
    _filterController.dispose();
    super.dispose();
  }

  /// 矢印キー（↑ / ↓）による行スクロール
  void scroll(int direction) {
    if (!_scrollController.hasClients) return;
    const step = 40.0;
    final nextOffset = (_scrollController.offset + direction * step)
        .clamp(0.0, _scrollController.position.maxScrollExtent);
    _scrollController.animateTo(
      nextOffset,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
    );
  }

  /// 矢印キー（← / →）による横スクロール
  void scrollHorizontal(int direction) {
    if (!_horizontalScrollController.hasClients) return;
    final maxExtent = _horizontalScrollController.position.maxScrollExtent;
    if (maxExtent <= 0.0) return;

    const step = 80.0;
    final nextOffset = (_horizontalScrollController.offset + direction * step)
        .clamp(0.0, maxExtent);
    _horizontalScrollController.animateTo(
      nextOffset,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
    );
  }

  /// 一覧の左端 (toLeft = true) または右端 (toLeft = false) にジャンプ
  void jumpToHorizontalEdge(bool toLeft) {
    if (!_horizontalScrollController.hasClients) return;
    final maxExtent = _horizontalScrollController.position.maxScrollExtent;
    if (maxExtent <= 0.0) return;

    final targetOffset = toLeft ? 0.0 : maxExtent;
    _horizontalScrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
    );
  }

  /// PageUp / PageDown / Space / < / > によるページ送り
  void pageScroll(int direction) {
    if (!_scrollController.hasClients) return;
    final viewport = _scrollController.position.viewportDimension;
    final step = viewport > 0 ? viewport * 0.85 : 320.0;
    final nextOffset = (_scrollController.offset + direction * step)
        .clamp(0.0, _scrollController.position.maxScrollExtent);
    _scrollController.animateTo(
      nextOffset,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
    );
  }

  /// 一覧の先頭 (toTop = true) または末尾 (toTop = false) にジャンプ
  void jumpToEdge(bool toTop) {
    if (!_scrollController.hasClients) return;
    final targetOffset = toTop ? 0.0 : _scrollController.position.maxScrollExtent;
    _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
    );
  }

  /// Space キーによる操作（スクロール余地ありなら1ページ下送り、最下部なら選択決定または閉鎖）
  void handleSpace() {
    if (_scrollController.hasClients &&
        _scrollController.position.maxScrollExtent > 10.0 &&
        _scrollController.offset < _scrollController.position.maxScrollExtent - 5.0) {
      pageScroll(1);
      return;
    }

    final isExtCmdMenu = isExtCmdMenuPrompt(widget.menuPrompt);
    final isMultiSelectMenu = !isExtCmdMenu && widget.menuHow > 1;
    final hasValidSelection = _selectedCounts.keys.any(
      (ident) => ident != 0 && ident != 4294967294,
    );

    if (isMultiSelectMenu && hasValidSelection) {
      submit();
    } else {
      widget.onSingleSelect(-1);
    }
  }

  /// 外部（キー入力等）からの選択トグル
  void toggleSelectionById(int ident) {
    _toggleSelection(ident);
  }

  /// 外部（ダイアログ等）からの特定アイテムの選択個数更新
  void setSelectedCount(int ident, int count) {
    setState(() {
      if (count > 0) {
        _selectedCounts[ident] = count;
      } else {
        _selectedCounts.remove(ident);
      }
    });
  }

  Map<int, int> get selectedCounts => _selectedCounts;

  int _parseMaxCount(String text) => ItemCountParser.parseMaxCount(text);

  void _handleItemLongPress(MenuItemData item) {
    if (!ItemCountParser.isQuantitySelectionAllowed(widget.menuPrompt, widget.menuHow)) {
      // 個数指定が無効な画面ではガードし、通常の選択（またはトグル）として扱う
      if (widget.menuHow > 1) {
        _toggleSelection(item.ident);
      } else {
        widget.onSingleSelect(item.ident);
      }
      return;
    }
    widget.onItemLongPress(item);
  }

  bool _isMenuDividerText(String text) {
    final t = text.trim();
    if (t.isEmpty) return true;
    return RegExp(r'^[-=\s]+$').hasMatch(t);
  }

  bool _isMenuCategoryItem(MenuItemData item) {
    if (item.ident != 0) return false;
    if (_isMenuDividerText(item.text)) return false;
    if (item.attr > 0) return true;
    return DialogHeaderHelper.isDialogTitleHeader(item.text);
  }

  /// query_category 画面における純粋なアイテムカテゴリ (武器、防具、巻物、薬など) かどうかを判定
  /// Cコアのアイテムクラス定数 (1: ILLOBJ_CLASS ～ 17: VENOM_CLASS) に合致し、
  /// 65以上のASCII文字コード (A: 自動選択, B: 祝福, C: 呪い, P: 直前取得, U: 未呪い, X: 状態不明, u: 未払い 等) を除外
  bool _isPureItemCategoryItem(MenuItemData item) {
    if (item.ident <= 0 || item.ident == 4294967294 || _isMenuCategoryItem(item)) {
      return false;
    }
    if (item.ident >= 65) {
      return false;
    }
    return true;
  }

  void _toggleSelection(int ident) {
    if (ident == 0 || ident == 4294967294) return;
    setState(() {
      final isAllTypesItem = ident == -2;
      final hasAllTypesInMenu = widget.menuItems.any((i) => i.ident == -2);

      if (isAllTypesItem) {
        final isCurrentlySelected = _selectedCounts.containsKey(-2);
        if (!isCurrentlySelected) {
          // 「a - 全種類」が選択されたら、純粋なアイテムカテゴリのみすべてにチェックを入れる
          _selectedCounts[-2] = 1;
          for (final item in widget.menuItems) {
            if (_isPureItemCategoryItem(item)) {
              _selectedCounts[item.ident] = _parseMaxCount(item.text);
            }
          }
        } else {
          // 「a - 全種類」が解除されたら、純粋なカテゴリのみ解除（メタ項目のチェック状態は保持）
          _selectedCounts.remove(-2);
          for (final item in widget.menuItems) {
            if (_isPureItemCategoryItem(item)) {
              _selectedCounts.remove(item.ident);
            }
          }
        }
      } else {
        if (_selectedCounts.containsKey(ident)) {
          _selectedCounts.remove(ident);
        } else {
          try {
            final item = widget.menuItems.firstWhere((i) => i.ident == ident);
            final maxCount = _parseMaxCount(item.text);
            _selectedCounts[ident] = maxCount;
          } catch (_) {
            _selectedCounts[ident] = 1;
          }
        }

        // 個別カテゴリの選択状態に応じて「a - 全種類」(-2) のチェックを連動
        if (hasAllTypesInMenu) {
          final pureCategoryItems = widget.menuItems
              .where((i) => _isPureItemCategoryItem(i))
              .toList();
          if (pureCategoryItems.isNotEmpty) {
            final allCategorySelected = pureCategoryItems
                .every((i) => _selectedCounts.containsKey(i.ident));
            if (allCategorySelected) {
              _selectedCounts[-2] = 1;
            } else {
              _selectedCounts.remove(-2);
            }
          }
        }
      }
      widget.onSelectionChanged?.call(_selectedCounts);
    });
  }

  void _handleCancel() {
    if (widget.onCancel != null) {
      widget.onCancel!();
    } else {
      widget.onSingleSelect(-1);
    }
  }

  /// 複数選択メニューの確定送信処理
  void submit() {
    if (_currentFocusTarget == MenuFocusTarget.cancel) {
      _handleCancel();
      return;
    }
    if (_currentFocusTarget == MenuFocusTarget.selectAll) {
      _handleSelectAll();
      return;
    }
    if (_currentFocusTarget == MenuFocusTarget.deselectAll) {
      _handleDeselectAll();
      return;
    }
    if (_currentFocusTarget == MenuFocusTarget.invertAll) {
      _handleInvertAll();
      return;
    }

    final cleanCounts = <int, int>{};
    _selectedCounts.forEach((ident, count) {
      if (ident != 0 && ident != 4294967294) {
        cleanCounts[ident] = count;
      }
    });

    // query_category メニュー（ident == -2 が存在）において、
    // 'A' (ident == 65) のみが選択され、他のカテゴリが1つも選択されていない場合、
    // Cコアで「関連するアイテムが選択されなかった」とリジェクトされるのを防ぐため、
    // 自動的に 'a' (全種類: -2) も補完して送信する。
    final hasAllTypesItem = widget.menuItems.any((i) => i.ident == -2);
    if (hasAllTypesItem && cleanCounts.containsKey(65)) {
      final hasOtherSelection = cleanCounts.keys.any((id) => id != 65);
      if (!hasOtherSelection) {
        cleanCounts[-2] = 1;
      }
    }

    widget.onMultiSelect(cleanCounts);
  }

  /// Tab キーによるアクションボタンのフォーカス循環
  void cycleFocus([bool forward = true]) {
    final isExtCmd = isExtCmdMenuPrompt(widget.menuPrompt);
    if (isExtCmd) {
      // 拡張コマンドメニュー画面では Tab / Shift+Tab は補完・順送り専用
      autocompleteExtCmdCandidate(true, forward);
      return;
    }

    final isMulti = widget.menuHow == 2 /* PICK_ANY */;
    final targets = <MenuFocusTarget>[
      MenuFocusTarget.none,
      if (isMulti) ...[
        MenuFocusTarget.selectAll,
        MenuFocusTarget.deselectAll,
        MenuFocusTarget.invertAll,
        MenuFocusTarget.confirm,
      ],
      MenuFocusTarget.cancel,
    ];

    final currentIndex = targets.indexOf(_currentFocusTarget);
    final safeIndex = currentIndex == -1 ? 0 : currentIndex;
    final nextIndex = forward
        ? (safeIndex + 1) % targets.length
        : (safeIndex - 1 + targets.length) % targets.length;

    setState(() {
      _currentFocusTarget = targets[nextIndex];
    });
  }

  /// 外部または物理キー（. キー）からの全選択
  void handleSelectAll() => _handleSelectAll();

  /// 外部または物理キー（- キー）からの全解除
  void handleDeselectAll() => _handleDeselectAll();

  /// 外部または物理キー（@ キー）からの全反転
  void handleInvertAll() => _handleInvertAll();

  void _handleSelectAll() {
    final filteredItems = _getFilteredItems();
    setState(() {
      final hasAllTypesInMenu = filteredItems.any((i) => i.ident == -2);
      if (hasAllTypesInMenu) {
        // query_category 画面では、メタ項目(A, B, C等)を除外して純粋カテゴリと -2 のみ選択
        _selectedCounts[-2] = 1;
        for (final item in filteredItems) {
          if (_isPureItemCategoryItem(item)) {
            _selectedCounts[item.ident] = _parseMaxCount(item.text);
          }
        }
      } else {
        _selectedCounts = <int, int>{};
        for (final item in filteredItems) {
          if (item.ident != 0 && item.ident != 4294967294 && !_isMenuCategoryItem(item)) {
            _selectedCounts[item.ident] = _parseMaxCount(item.text);
          }
        }
      }
    });
    widget.onSelectionChanged?.call(_selectedCounts);
  }

  void _handleDeselectAll() {
    setState(() {
      _selectedCounts.clear();
    });
    widget.onSelectionChanged?.call(_selectedCounts);
  }

  void _handleInvertAll() {
    final filteredItems = _getFilteredItems();
    setState(() {
      final hasAllTypesInMenu = filteredItems.any((i) => i.ident == -2);
      if (hasAllTypesInMenu) {
        // query_category 画面では純粋カテゴリを反転し、連動して -2 を更新
        for (final item in filteredItems) {
          if (_isPureItemCategoryItem(item)) {
            if (_selectedCounts.containsKey(item.ident)) {
              _selectedCounts.remove(item.ident);
            } else {
              _selectedCounts[item.ident] = _parseMaxCount(item.text);
            }
          }
        }
        final allCategorySelected = filteredItems
            .where((i) => _isPureItemCategoryItem(i))
            .every((i) => _selectedCounts.containsKey(i.ident));
        if (allCategorySelected) {
          _selectedCounts[-2] = 1;
        } else {
          _selectedCounts.remove(-2);
        }
      } else {
        for (final item in filteredItems) {
          if (item.ident != 0 && item.ident != 4294967294 && !_isMenuCategoryItem(item)) {
            if (_selectedCounts.containsKey(item.ident)) {
              _selectedCounts.remove(item.ident);
            } else {
              _selectedCounts[item.ident] = _parseMaxCount(item.text);
            }
          }
        }
      }
    });
    widget.onSelectionChanged?.call(_selectedCounts);
  }

  List<MenuItemData> _getFilteredItems() {
    final isExtCmdMenu = isExtCmdMenuPrompt(widget.menuPrompt);
    final extCmdQuery = _filterQuery.trim().toLowerCase();
    return widget.menuItems.where((item) {
      final text = item.text.trim();
      if (isExtCmdMenu) {
        if (text == "#" || text == "?") {
          return false;
        }
        if (extCmdQuery.isEmpty) {
          return true;
        }
        final tabIndex = text.indexOf('\t');
        final commandText = (tabIndex >= 0 ? text.substring(0, tabIndex) : text).trim().toLowerCase();
        final descriptionText = (tabIndex >= 0 ? text.substring(tabIndex + 1) : "").trim().toLowerCase();
        return commandText.contains(extCmdQuery) || descriptionText.contains(extCmdQuery);
      }
      return true;
    }).toList();
  }

  List<MenuItemData> _getSelectableExtCmdItems(List<MenuItemData> filteredItems) {
    return filteredItems
        .where((i) => i.ident > 0 && i.ident != 4294967294 && !_isMenuCategoryItem(i))
        .toList();
  }

  /// 拡張コマンド検索欄へのフォーカスレス文字追記
  void appendFilterText(String text) {
    final current = _filterController.text;
    final selection = _filterController.selection;
    String newText;
    int newOffset;
    if (selection.isValid && selection.start >= 0 && selection.end >= selection.start) {
      newText = current.replaceRange(selection.start, selection.end, text);
      newOffset = selection.start + text.length;
    } else {
      newText = current + text;
      newOffset = newText.length;
    }
    setState(() {
      _filterQuery = newText;
      _selectedExtCmdIndex = null;
      _filterController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newOffset),
      );
    });
  }

  /// 拡張コマンド検索欄の1文字削除 (Backspace)
  void deleteFilterChar() {
    final current = _filterController.text;
    if (current.isEmpty) return;
    final selection = _filterController.selection;
    String newText;
    int newOffset;
    if (selection.isValid && selection.start >= 0 && selection.end > selection.start) {
      newText = current.replaceRange(selection.start, selection.end, '');
      newOffset = selection.start;
    } else {
      final offset = (selection.isValid && selection.start > 0) ? selection.start : current.length;
      if (offset <= 0) return;
      newText = current.substring(0, offset - 1) + current.substring(offset);
      newOffset = offset - 1;
    }
    setState(() {
      _filterQuery = newText;
      _selectedExtCmdIndex = null;
      _filterController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: newOffset),
      );
    });
  }

  /// 拡張コマンド検索欄の全消去 (Delete)
  void clearFilterText() {
    setState(() {
      _filterQuery = '';
      _selectedExtCmdIndex = null;
      _filterController.clear();
    });
  }

  /// 拡張コマンド候補の上下移動
  void moveExtCmdCandidate(int delta) {
    final filteredItems = _getFilteredItems();
    final selectable = _getSelectableExtCmdItems(filteredItems);
    if (selectable.isEmpty) return;
    setState(() {
      if (_selectedExtCmdIndex == null) {
        // 未選択時: 下キー (delta > 0) なら先頭、上キー (delta < 0) なら末尾を選択
        _selectedExtCmdIndex = delta > 0 ? 0 : selectable.length - 1;
      } else {
        _selectedExtCmdIndex = (_selectedExtCmdIndex! + delta).clamp(0, selectable.length - 1);
      }
    });
    if (_scrollController.hasClients && _selectedExtCmdIndex != null) {
      final selectedItem = selectable[_selectedExtCmdIndex!];
      final itemIndexInFiltered = filteredItems.indexOf(selectedItem);
      final index = itemIndexInFiltered >= 0 ? itemIndexInFiltered : _selectedExtCmdIndex!;

      // 1項目の推定高さ: ListTile(dense, 2 lines) + vertical padding(8) + border ≈ 76.0px
      const estimatedItemHeight = 76.0;
      // 画面端から約1行分の余裕を持たせるセーフマージン
      const scrollMargin = 76.0;

      final itemTop = 6.0 + index * estimatedItemHeight;
      final itemBottom = itemTop + estimatedItemHeight;
      final currentOffset = _scrollController.offset;
      final viewportHeight = _scrollController.position.viewportDimension;
      final maxScroll = _scrollController.position.maxScrollExtent;

      if (itemTop - scrollMargin < currentOffset) {
        // 画面上端に近づいた場合は上にスクロール
        final targetOffset = (itemTop - scrollMargin).clamp(0.0, maxScroll);
        _scrollController.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
        );
      } else if (itemBottom + scrollMargin > currentOffset + viewportHeight) {
        // 画面下端に近づいた場合は下にスクロール
        final targetOffset = (itemBottom + scrollMargin - viewportHeight).clamp(0.0, maxScroll);
        _scrollController.animateTo(
          targetOffset,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
        );
      }
    }
  }

  /// Tab キーによる拡張コマンド候補名の補完（未選択なら先頭を選択、選択中ならその候補を補完、cycle=trueなら順送り巡回）
  void autocompleteExtCmdCandidate([bool cycle = false, bool forward = true]) {
    final selectable = _getSelectableExtCmdItems(_getFilteredItems());
    if (selectable.isEmpty) return;

    setState(() {
      if (_selectedExtCmdIndex == null) {
        _selectedExtCmdIndex = forward ? 0 : selectable.length - 1;
      } else if (cycle) {
        _selectedExtCmdIndex = forward
            ? (_selectedExtCmdIndex! + 1) % selectable.length
            : (_selectedExtCmdIndex! - 1 + selectable.length) % selectable.length;
      }
    });

    final targetIdx = _selectedExtCmdIndex!.clamp(0, selectable.length - 1);
    final text = selectable[targetIdx].text.trim();
    final tabIdx = text.indexOf('\t');
    var cmd = (tabIdx >= 0 ? text.substring(0, tabIdx) : text).trim();
    if (cmd.startsWith('#')) {
      cmd = cmd.substring(1).trim();
    }
    if (cmd.startsWith('(')) return; // "(すべて表示)" などは入力欄補完の対象外

    _filterController.value = TextEditingValue(
      text: cmd,
      selection: TextSelection.collapsed(offset: cmd.length),
    );

    // 選択項目が見える位置へスクロール追従
    if (_scrollController.hasClients) {
      final selectedItem = selectable[targetIdx];
      final itemIndexInFiltered = _getFilteredItems().indexOf(selectedItem);
      final index = itemIndexInFiltered >= 0 ? itemIndexInFiltered : targetIdx;
      const itemHeight = 44.0;
      final targetOffset = index * itemHeight;
      final currentOffset = _scrollController.offset;
      final viewportHeight = _scrollController.position.viewportDimension;
      final maxScroll = _scrollController.position.maxScrollExtent;

      if (targetOffset < currentOffset) {
        _scrollController.animateTo(
          targetOffset.clamp(0.0, maxScroll),
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
        );
      } else if (targetOffset + itemHeight > currentOffset + viewportHeight) {
        _scrollController.animateTo(
          (targetOffset + itemHeight - viewportHeight).clamp(0.0, maxScroll),
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
        );
      }
    }
  }

  /// Enter キーによる拡張コマンド決定
  void submitExtCmdSelection() {
    final filteredItems = _getFilteredItems();
    final selectable = _getSelectableExtCmdItems(filteredItems);
    if (_selectedExtCmdIndex != null &&
        selectable.isNotEmpty &&
        _selectedExtCmdIndex! >= 0 &&
        _selectedExtCmdIndex! < selectable.length) {
      widget.onSingleSelect(selectable[_selectedExtCmdIndex!].ident);
      return;
    }
    _submitExtCmd(filteredItems);
  }

  /// 拡張コマンド検索時の Enter 決定処理（優先度: 完全一致 > 前方一致 > 部分一致 > 説明文一致）
  void _submitExtCmd(List<MenuItemData> filteredItems) {
    final query = _filterQuery.trim().toLowerCase();
    final selectableItems = filteredItems
        .where((i) => i.ident > 0 && i.ident != 4294967294 && !_isMenuCategoryItem(i))
        .toList();

    if (selectableItems.isEmpty) {
      // 候補がなく「(すべて表示)」項目がある場合はそれを選択して全コマンドを展開
      for (final item in widget.menuItems) {
        if (item.text.contains('(すべて表示)') || item.text.contains('(all)')) {
          if (item.ident > 0) {
            widget.onSingleSelect(item.ident);
          }
          return;
        }
      }
      return;
    }

    if (query.isEmpty) {
      widget.onSingleSelect(selectableItems.first.ident);
      return;
    }

    // 優先度 1: 完全一致
    for (final item in selectableItems) {
      final text = item.text.trim();
      final tabIdx = text.indexOf('\t');
      var cmd = (tabIdx >= 0 ? text.substring(0, tabIdx) : text).trim().toLowerCase();
      if (cmd.startsWith('#')) cmd = cmd.substring(1).trim();
      if (cmd == query) {
        widget.onSingleSelect(item.ident);
        return;
      }
    }

    // 優先度 2: 前方一致
    for (final item in selectableItems) {
      final text = item.text.trim();
      final tabIdx = text.indexOf('\t');
      var cmd = (tabIdx >= 0 ? text.substring(0, tabIdx) : text).trim().toLowerCase();
      if (cmd.startsWith('#')) cmd = cmd.substring(1).trim();
      if (cmd.startsWith(query)) {
        widget.onSingleSelect(item.ident);
        return;
      }
    }

    // 優先度 3: 部分一致
    for (final item in selectableItems) {
      final text = item.text.trim();
      final tabIdx = text.indexOf('\t');
      var cmd = (tabIdx >= 0 ? text.substring(0, tabIdx) : text).trim().toLowerCase();
      if (cmd.startsWith('#')) cmd = cmd.substring(1).trim();
      if (cmd.contains(query)) {
        widget.onSingleSelect(item.ident);
        return;
      }
    }

    // 優先度 4: 説明文一致 または 先頭項目
    widget.onSingleSelect(selectableItems.first.ident);
  }

  Widget _buildMenuItemTile(int tile) {
    if (!widget.useTiles || widget.tileImage == null || tile < 0) {
      return const SizedBox(width: 24, height: 24);
    }
    return SizedBox(
      width: 24,
      height: 24,
      child: CustomPaint(
        painter: MenuItemTilePainter(
          image: widget.tileImage!,
          tileIndex: tile,
          tileWidth: widget.tileWidth,
          tileHeight: widget.tileHeight,
        ),
      ),
    );
  }

  Widget _buildTabSeparatedRow(
    String text,
    TextStyle baseStyle, {
    bool isHeader = false,
    String accLabel = "",
    String suffixLabel = "",
    MenuTabColumnLayout? tabLayout,
  }) {
    final parts = text.split('\t');
    if (parts.length < 2) {
      return Text(
        "$accLabel$text$suffixLabel",
        style: baseStyle,
      );
    }

    final children = <Widget>[];
    final colAligns = MenuTabColumnLayout.alignmentsForColumnCount(parts.length);
    final colSpacing = tabLayout?.columnSpacing ?? 12.0;

    for (int i = 0; i < parts.length; i++) {
      final partText = parts[i].trim();
      final displayStyle = isHeader
          ? baseStyle.copyWith(
              color: baseStyle.color?.withValues(alpha: 0.8) ?? Colors.white70,
              fontWeight: FontWeight.bold,
            )
          : baseStyle;

      var colText = partText;
      if (i == 0 && accLabel.isNotEmpty) {
        colText = "$accLabel$colText";
      }
      if (i == parts.length - 1 && suffixLabel.isNotEmpty) {
        colText = "$colText$suffixLabel";
      }

      final textWidget = Text(
        colText,
        style: displayStyle,
        textAlign: colAligns[i],
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
      );

      if (i == 0) {
        children.add(Expanded(child: textWidget));
      } else {
        final colWidth = tabLayout?.widthForColumn(i) ?? 80.0;
        children.add(SizedBox(
          width: colWidth,
          child: textWidget,
        ));
      }

      if (i < parts.length - 1) {
        children.add(SizedBox(width: colSpacing));
      }
    }

    return Row(children: children);
  }

  Widget _buildMenuCategoryRow(String text, {MenuTabColumnLayout? tabLayout}) {
    final hasTab = text.contains('\t');
    if (!hasTab) {
      return DialogHeaderHelper.buildTitleHeaderBadge(text);
    }
    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF2E2214),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFFFC107).withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          const Icon(Icons.label_important_outline_rounded, size: 16, color: Color(0xFFFFD54F)),
          SizedBox(width: hasTab ? 14 : 6),
          Expanded(
            child: _buildTabSeparatedRow(
              text,
              TextStyle(
                color: Color(0xFFFFD54F),
                fontFamily: FontManager.instance.getSelectedFont(FontTarget.menu).fontFamily,
                fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
              isHeader: true,
              tabLayout: tabLayout,
            ),
          ),
        ],
      ),
    );
  }

  String _adjustMenuIndent(String rawText, int minLeadingSpaces) {
    if (minLeadingSpaces <= 0) return rawText.trimRight();
    int spaces = 0;
    while (spaces < rawText.length && rawText[spaces] == ' ') {
      spaces++;
    }
    int spacesToRemove = spaces < minLeadingSpaces ? spaces : minLeadingSpaces;
    return rawText.substring(spacesToRemove).trimRight();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isExtCmdMenu = isExtCmdMenuPrompt(widget.menuPrompt);
    final isEnhanceMenu = widget.menuPrompt.contains("スキル") ||
        widget.menuPrompt.toLowerCase().contains("skill");
    final isMultiSelectMenu = !isExtCmdMenu && widget.menuHow > 1;

    final filteredItems = _getFilteredItems();
    final selectableExtCmds = isExtCmdMenu ? _getSelectableExtCmdItems(filteredItems) : const <MenuItemData>[];
    final int? highlightedExtCmdIdent = (isExtCmdMenu &&
            selectableExtCmds.isNotEmpty &&
            _selectedExtCmdIndex != null &&
            _selectedExtCmdIndex! >= 0 &&
            _selectedExtCmdIndex! < selectableExtCmds.length)
        ? selectableExtCmds[_selectedExtCmdIndex!].ident
        : null;

    int minLeadingSpaces = 999;
    for (final item in filteredItems) {
      if (_isMenuCategoryItem(item) || _isMenuDividerText(item.text)) continue;
      if (item.text.trim().isEmpty) continue;

      int spaces = 0;
      while (spaces < item.text.length && item.text[spaces] == ' ') {
        spaces++;
      }
      if (spaces < minLeadingSpaces) {
        minLeadingSpaces = spaces;
      }
    }
    if (minLeadingSpaces == 999) minLeadingSpaces = 0;

    final menuTextScaler = TextScaler.linear(FontManager.instance.menuFontSize / 14.0);
    final menuFontFamily = FontManager.instance.getSelectedFont(FontTarget.menu).fontFamily;
    final hasTabMenu = !isExtCmdMenu && filteredItems.any((item) => item.text.contains('\t'));

    MenuTabColumnLayout? tabLayout;
    if (hasTabMenu) {
      final rowSpecs = <MenuTabRowSpec>[];
      for (final item in filteredItems) {
        final commandText = _adjustMenuIndent(item.text, minLeadingSpaces);
        if (!commandText.contains('\t')) continue;
        final parts = commandText.split('\t').map((p) => p.trim()).toList();
        if (parts.length < 2) continue;

        final isCategory = _isMenuCategoryItem(item);
        final isSelectable =
            widget.menuHow > 0 && item.ident != 0 && item.ident != 4294967294 && !isCategory;
        final isPrintableAccel = item.accelerator >= 0x21 && item.accelerator <= 0x7E;
        final accLabel = (!isCategory && !(isEnhanceMenu && isSelectable) && isPrintableAccel)
            ? "${String.fromCharCode(item.accelerator)} - "
            : "";

        if (accLabel.isNotEmpty) {
          parts[0] = "$accLabel${parts[0]}";
        }

        if (isMultiSelectMenu && isSelectable && _selectedCounts.containsKey(item.ident)) {
          final selectedCount = _selectedCounts[item.ident] ?? 0;
          final maxCount = _parseMaxCount(item.text);
          final countLabel =
              l10n?.selectedCountLabel(selectedCount, maxCount) ?? " ($selectedCount個選択中 / $maxCount)";
          parts[parts.length - 1] = "${parts[parts.length - 1]}$countLabel";
        }

        rowSpecs.add(MenuTabRowSpec(cells: parts, isHeader: isCategory));
      }

      final horizontalChromeWidth = isEnhanceMenu
          ? 128.0
          : (isMultiSelectMenu ? 92.0 : 64.0);

      tabLayout = MenuTabColumnLayout.measure(
        rows: rowSpecs,
        bodyStyle: TextStyle(
          fontFamily: menuFontFamily,
          fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
        headerStyle: TextStyle(
          fontFamily: menuFontFamily,
          fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
        textScaler: menuTextScaler,
        horizontalChromeWidth: horizontalChromeWidth,
      );
    }

    final screenSize = MediaQuery.sizeOf(context);
    final shouldConstrain = ResponsiveWindowLayout.shouldConstrainWidth(screenSize);
    double? constrainedCardWidth;

    if (shouldConstrain) {
      final uiScale = ResponsiveWindowLayout.effectiveUiFontScale(context);
      final menuScale = FontManager.instance.menuFontSize / 14.0;
      final controlScale = math.max(uiScale, menuScale);
      final safetyMargin = ResponsiveWindowLayout.safetyMarginForFont(menuScale);

      double preferredWidth;
      if (tabLayout != null) {
        // タブ区切りメニュー（魔法一覧・スキル一覧等）は既存の実測合計幅に
        // Card余白(24) + 枠線(2) + ListView余白(12) + ゆとり幅を加算
        preferredWidth = tabLayout.minTotalWidth + 38.0 + safetyMargin;
      } else {
        final displayStrings = <String>[];
        final extCmdDescStrings = <String>[];
        bool hasSelectableItem = false;
        bool hasCanAdvanceSkill = false;

        for (final item in filteredItems) {
          final isCategory = _isMenuCategoryItem(item);
          final isSelectable = widget.menuHow > 0 &&
              item.ident != 0 &&
              item.ident != 4294967294 &&
              !isCategory;
          if (isSelectable) {
            hasSelectableItem = true;
          }

          final isPrintableAccel =
              item.accelerator >= 0x21 && item.accelerator <= 0x7E;
          final accLabel = (!isCategory &&
                  !(isEnhanceMenu && isSelectable) &&
                  isPrintableAccel)
              ? "${String.fromCharCode(item.accelerator)} - "
              : "";

          if (isExtCmdMenu) {
            final itemText = item.text.trim();
            if (itemText.isEmpty) continue;
            final tabIndex = itemText.indexOf('\t');
            if (tabIndex >= 0) {
              final cmd = itemText.substring(0, tabIndex).trim();
              final desc = itemText.substring(tabIndex + 1).trim();
              if (cmd.isNotEmpty) displayStrings.add("$accLabel$cmd");
              if (desc.isNotEmpty) extCmdDescStrings.add(desc);
            } else {
              displayStrings.add("$accLabel$itemText");
            }
            continue;
          }

          final commandText = _adjustMenuIndent(item.text, minLeadingSpaces);
          if (commandText.isEmpty) continue;
          if (isEnhanceMenu && isSelectable && item.text.contains('#')) {
            hasCanAdvanceSkill = true;
          }

          String suffix = "";
          if (isMultiSelectMenu &&
              isSelectable &&
              _selectedCounts.containsKey(item.ident)) {
            final selectedCount = _selectedCounts[item.ident] ?? 0;
            final maxCount = _parseMaxCount(item.text);
            suffix = l10n?.selectedCountLabel(selectedCount, maxCount) ??
                " ($selectedCount個選択中 / $maxCount)";
          }
          displayStrings.add("$accLabel$commandText$suffix");
        }

        double maxItemWidth = ResponsiveWindowLayout.measureMaxLineWidth(
          lines: displayStrings,
          style: TextStyle(
            fontFamily: menuFontFamily,
            fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          textScaler: menuTextScaler,
          context: context,
        );

        if (extCmdDescStrings.isNotEmpty) {
          final maxDescWidth = ResponsiveWindowLayout.measureMaxLineWidth(
            lines: extCmdDescStrings,
            style: TextStyle(
              fontFamily: menuFontFamily,
              fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
              fontSize: 12,
            ),
            textScaler: menuTextScaler,
            context: context,
          );
          if (maxDescWidth > maxItemWidth) {
            maxItemWidth = maxDescWidth;
          }
        }

        final promptWidth = widget.menuPrompt.isNotEmpty
            ? ResponsiveWindowLayout.measureMaxLineWidth(
                  lines: [widget.menuPrompt],
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                  textScaler: MediaQuery.textScalerOf(context),
                  context: context,
                ) +
                64.0 +
                safetyMargin +
                ((widget.pendingCount != null && widget.pendingCount! > 0)
                    ? 100.0
                    : 0.0)
            : 0.0;

        // 実消費クローム幅（タイル有無に関わらず leading 24px 枠が常に存在）:
        // - isPlain 行 (#attributes 等): Card(24)+Border(2)+ListView(12)+RowPadding(20)+Tile(24)+Gap(6) = 88px
        // - 単一選択 / 拡張コマンド ListTile: Card(24)+Border(2)+ListView(12)+contentPadding(16)+minLeadingWidth(40)+gap(8) = 102px
        // - 複数選択 ListTile+Checkbox: Card(24)+Border(2)+ListView(12)+contentPadding(16)+Tile(24)+Gap(4)+Checkbox(24)+gap(8) = 114px
        // - #enhance 強化可能行 (trailing アイコンあり): 102 + 38 = 140px
        final double actualChrome;
        if (hasCanAdvanceSkill) {
          actualChrome = 140.0;
        } else if (isMultiSelectMenu && hasSelectableItem) {
          actualChrome = 114.0;
        } else if (hasSelectableItem || isExtCmdMenu) {
          actualChrome = 102.0;
        } else {
          actualChrome = 88.0;
        }
        final itemChrome = actualChrome + safetyMargin;
        preferredWidth = math.max(maxItemWidth + itemChrome, promptWidth);
      }

      final minWidth = isExtCmdMenu
          ? ResponsiveWindowLayout.scaleWidthForFont(520.0, uiScale)
          : isMultiSelectMenu
              ? ResponsiveWindowLayout.scaleWidthForFont(460.0, uiScale)
              : ResponsiveWindowLayout.scaleWidthForFont(
                  380.0,
                  controlScale,
                  minScale: 0.85,
                  maxScale: 1.5,
                );
      final maxWidth = screenSize.width * 0.92;

      constrainedCardWidth = ResponsiveWindowLayout.computeConstrainedWidth(
        screenSize: screenSize,
        preferredWidth: preferredWidth,
        minWidth: minWidth,
        maxWidth: maxWidth,
        outerHorizontalMargin: 32.0,
      );
    }

    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.92),
        padding: EdgeInsets.fromLTRB(16, 16, 16, widget.bottomInset),
        child: Align(
          alignment: Alignment.center,
          child: SizedBox(
            width: constrainedCardWidth ?? double.infinity,
            height: double.infinity,
            child: Card(
          key: kEnableAutomationTelemetry ? _telemetryCardKey : null,
          margin: EdgeInsets.zero,
          color: const Color(0xFF12161D),
          elevation: 12,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.menuPrompt.isNotEmpty || (widget.pendingCount != null && widget.pendingCount! > 0)) ...[
                  Row(
                    children: [
                      if (widget.menuPrompt.isNotEmpty) ...[
                        Icon(
                          isMultiSelectMenu ? Icons.checklist_rounded : Icons.menu_book_rounded,
                          size: 18,
                          color: Colors.amber[300],
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.menuPrompt,
                            style: const TextStyle(
                              color: Colors.amber,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ] else ...[
                        const Spacer(),
                      ],
                      if (widget.pendingCount != null && widget.pendingCount! > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.amber, width: 1.5),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.tag, size: 14, color: Colors.amber),
                              const SizedBox(width: 4),
                              Text(
                                '${Localizations.localeOf(context).languageCode == 'ja' ? '数量' : 'Count'}: ${widget.pendingCount}',
                                style: const TextStyle(
                                  color: Colors.amber,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  Divider(color: Colors.white.withValues(alpha: 0.15), height: 1),
                  const SizedBox(height: 8),
                ],
                if (isExtCmdMenu) ...[
                  TextField(
                    controller: _filterController,
                    autofocus: false,
                    textInputAction: TextInputAction.go,
                    onSubmitted: (_) => submitExtCmdSelection(),
                    decoration: InputDecoration(
                      hintText: l10n?.filterCmds ?? '拡張コマンドを検索...',
                      prefixIcon: const Icon(Icons.search, size: 18),
                      isDense: true,
                      filled: true,
                      fillColor: const Color(0xFF0E1117),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onChanged: (val) {
                      setState(() {
                        _filterQuery = val;
                        _selectedExtCmdIndex = 0;
                      });
                    },
                  ),
                  const SizedBox(height: 8),
                ],
                Expanded(
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(FontManager.instance.menuFontSize / 14.0),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          if (kEnableAutomationTelemetry) {
                            _telemetryLastItems = filteredItems;
                          }
                          final listView = ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                          itemCount: filteredItems.length,
                          itemBuilder: (context, index) {
                            Widget buildRow() {
                            final item = filteredItems[index];
                            final isSelectable = widget.menuHow > 0 && item.ident != 0 && item.ident != 4294967294 && !_isMenuCategoryItem(item);
                            final isCategory = _isMenuCategoryItem(item);
                            final isDivider = !isSelectable && _isMenuDividerText(item.text);
                            final isPlain = !isSelectable && !isCategory && !isDivider;
                            final isPrintableAccel = item.accelerator >= 0x21 && item.accelerator <= 0x7E;
                            final accLabel = isPrintableAccel
                                ? "${String.fromCharCode(item.accelerator)} - "
                                : "";

                            String commandText;
                            String descriptionText = "";
                            if (isExtCmdMenu) {
                              final itemText = item.text.trim();
                              final tabIndex = itemText.indexOf('\t');
                              if (tabIndex >= 0) {
                                commandText = itemText.substring(0, tabIndex).trim();
                                descriptionText = itemText.substring(tabIndex + 1).trim();
                              } else {
                                commandText = itemText;
                              }
                            } else {
                              commandText = _adjustMenuIndent(item.text, minLeadingSpaces);
                            }

                            if (isCategory) {
                              return _buildMenuCategoryRow(commandText, tabLayout: tabLayout);
                            }
                            if (isDivider) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                child: Divider(color: Colors.white.withValues(alpha: 0.14), height: 1),
                              );
                            }

                            Color itemColor = Colors.white;
                            if (!isExtCmdMenu && item.color >= 0 && item.color < 16) {
                              itemColor = NethackColors.getNhColor(item.color);
                            }

                            if (isPlain) {
                              final hasTab = commandText.contains('\t');
                              // 先行スペースを持つ非選択テキスト行（説明文）は白70%・通常ウェイトで表示して見やすく階層化
                              final isIndentedDescription = commandText.startsWith('  ') || commandText.startsWith('\t');
                              final plainTextColor = isIndentedDescription
                                  ? (itemColor == Colors.white ? Colors.white70 : itemColor.withValues(alpha: 0.85))
                                  : itemColor;
                              final plainFontWeight = isIndentedDescription ? FontWeight.w400 : FontWeight.w700;

                              return Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: isIndentedDescription ? 2 : 4,
                                ),
                                child: Row(
                                  children: [
                                    _buildMenuItemTile(item.tile),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: hasTab
                                          ? _buildTabSeparatedRow(
                                              commandText,
                                              TextStyle(
                                                color: plainTextColor,
                                                fontFamily: FontManager.instance.getSelectedFont(FontTarget.menu).fontFamily,
                fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
                                                fontSize: 14,
                                                fontWeight: plainFontWeight,
                                              ),
                                              accLabel: accLabel,
                                              tabLayout: tabLayout,
                                            )
                                          : Text(
                                              "$accLabel$commandText",
                                              style: TextStyle(
                                                color: plainTextColor,
                                                fontFamily: FontManager.instance.getSelectedFont(FontTarget.menu).fontFamily,
                fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
                                                fontSize: 14,
                                                fontWeight: plainFontWeight,
                                              ),
                                            ),
                                    ),
                                  ],
                                ),
                              );
                            }

                            if (isMultiSelectMenu) {
                              final checked = _selectedCounts.containsKey(item.ident);
                              final selectedCount = _selectedCounts[item.ident] ?? 0;
                              final maxCount = _parseMaxCount(item.text);
                              final countLabel = checked
                                  ? (l10n?.selectedCountLabel(selectedCount, maxCount) ?? " ($selectedCount個選択中 / $maxCount)")
                                  : "";
                              final hasTab = commandText.contains('\t');
                              return Material(
                                color: Colors.transparent,
                                child: ListTile(
                                  dense: true,
                                  contentPadding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
                                  horizontalTitleGap: 8,
                                  leading: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _buildMenuItemTile(item.tile),
                                      const SizedBox(width: 4),
                                      SizedBox(
                                        width: 24,
                                        height: 24,
                                        child: Checkbox(
                                          value: checked,
                                          onChanged: (_) => _toggleSelection(item.ident),
                                          activeColor: Colors.tealAccent[400],
                                          checkColor: Colors.black,
                                        ),
                                      ),
                                    ],
                                  ),
                                  title: hasTab
                                      ? _buildTabSeparatedRow(
                                          commandText,
                                          TextStyle(
                                            color: checked ? Colors.tealAccent[400] : itemColor,
                                            fontFamily: FontManager.instance.getSelectedFont(FontTarget.menu).fontFamily,
                fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                          ),
                                          accLabel: accLabel,
                                          suffixLabel: countLabel,
                                          tabLayout: tabLayout,
                                        )
                                      : Text(
                                          "$accLabel$commandText$countLabel",
                                          style: TextStyle(
                                            color: checked ? Colors.tealAccent[400] : itemColor,
                                            fontFamily: FontManager.instance.getSelectedFont(FontTarget.menu).fontFamily,
                fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                  onTap: () => _toggleSelection(item.ident),
                                  onLongPress: () => _handleItemLongPress(item),
                                ),
                              );
                            }

                            if (isExtCmdMenu) {
                              final isHighlighted = highlightedExtCmdIdent != null && item.ident == highlightedExtCmdIdent;
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 4.0),
                                child: Container(
                                  decoration: BoxDecoration(
                                    border: Border.all(
                                      color: isHighlighted ? Colors.tealAccent : Colors.white12,
                                      width: isHighlighted ? 1.5 : 1.0,
                                    ),
                                    borderRadius: BorderRadius.circular(8.0),
                                  ),
                                  child: Material(
                                    color: isHighlighted
                                        ? Colors.teal.withValues(alpha: 0.25)
                                        : const Color(0xFF2C2C2C),
                                    borderRadius: BorderRadius.circular(8.0),
                                    clipBehavior: Clip.antiAlias,
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
                                      horizontalTitleGap: 8,
                                      leading: _buildMenuItemTile(item.tile),
                                      title: Text(
                                        "$accLabel$commandText",
                                        style: TextStyle(
                                          color: isHighlighted ? Colors.amber[200] : itemColor,
                                          fontFamily: FontManager.instance.getSelectedFont(FontTarget.menu).fontFamily,
                fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      subtitle: descriptionText.isNotEmpty
                                          ? Text(
                                              descriptionText,
                                              style: TextStyle(
                                                color: Colors.white70,
                                                fontFamily: FontManager.instance.getSelectedFont(FontTarget.menu).fontFamily,
                fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
                                                fontSize: 12,
                                              ),
                                            )
                                          : null,
                                      onTap: () => widget.onSingleSelect(item.ident),
                                    ),
                                  ),
                                ),
                              );
                            }

                            if (isEnhanceMenu && isSelectable) {
                              final hasTab = commandText.contains('\t');
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2.0),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(6.0),
                                    border: Border.all(
                                      color: Colors.amber.withValues(alpha: 0.35),
                                      width: 1.0,
                                    ),
                                  ),
                                  child: Material(
                                    color: Colors.transparent,
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
                                      horizontalTitleGap: 8,
                                      leading: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _buildMenuItemTile(item.tile),
                                          if (isPrintableAccel) ...[
                                            const SizedBox(width: 4),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                              decoration: BoxDecoration(
                                                color: Colors.amber.withValues(alpha: 0.25),
                                                borderRadius: BorderRadius.circular(4),
                                                border: Border.all(
                                                  color: Colors.amber.withValues(alpha: 0.6),
                                                  width: 1,
                                                ),
                                              ),
                                              child: Text(
                                                String.fromCharCode(item.accelerator),
                                                style: TextStyle(
                                                  color: Color(0xFFFFD54F),
                                                  fontFamily: FontManager.instance.getSelectedFont(FontTarget.menu).fontFamily,
                fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                      title: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          hasTab
                                              ? _buildTabSeparatedRow(
                                                  commandText,
                                                  TextStyle(
                                                    color: Color(0xFFFFE082),
                                                    fontFamily: FontManager.instance.getSelectedFont(FontTarget.menu).fontFamily,
                fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                  tabLayout: tabLayout,
                                                )
                                              : Text(
                                                  commandText,
                                                  style: TextStyle(
                                                    color: Color(0xFFFFE082),
                                                    fontFamily: FontManager.instance.getSelectedFont(FontTarget.menu).fontFamily,
                fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                        ],
                                      ),
                                      trailing: const Icon(
                                        Icons.upgrade_rounded,
                                        color: Color(0xFFFFD54F),
                                        size: 22,
                                      ),
                                      onTap: () => widget.onSingleSelect(item.ident),
                                      onLongPress: () => _handleItemLongPress(item),
                                    ),
                                  ),
                                ),
                              );
                            }

                            final hasTab = commandText.contains('\t');
                            final isPreselectedSingle = widget.menuHow == 1 && _selectedCounts.containsKey(item.ident);
                            final effectiveColor = isPreselectedSingle ? (Colors.tealAccent[400] ?? itemColor) : itemColor;
                            return Material(
                              color: isPreselectedSingle
                                  ? Colors.teal.withValues(alpha: 0.18)
                                  : Colors.transparent,
                              child: ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
                                horizontalTitleGap: 8,
                                leading: _buildMenuItemTile(item.tile),
                                title: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    hasTab
                                        ? _buildTabSeparatedRow(
                                            commandText,
                                            TextStyle(
                                              color: effectiveColor,
                                              fontFamily: FontManager.instance.getSelectedFont(FontTarget.menu).fontFamily,
                fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                            accLabel: accLabel,
                                            tabLayout: tabLayout,
                                          )
                                        : Text(
                                            "$accLabel$commandText",
                                            style: TextStyle(
                                              color: effectiveColor,
                                              fontFamily: FontManager.instance.getSelectedFont(FontTarget.menu).fontFamily,
                fontFamilyFallback: FontManager.defaultJapaneseFallbacks,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                  ],
                                ),
                                onTap: () => widget.onSingleSelect(item.ident),
                                onLongPress: () => _handleItemLongPress(item),
                              ),
                            );
                            }
                            final row = buildRow();
                            if (!kEnableAutomationTelemetry) return row;
                            final key = _telemetryItemKeys.putIfAbsent(
                              index,
                              GlobalKey.new,
                            );
                            return KeyedSubtree(key: key, child: row);
                          },
                        );
                        final needsHorizontalScroll =
                            tabLayout != null && tabLayout.minTotalWidth > constraints.maxWidth;
                        return needsHorizontalScroll
                            ? Scrollbar(
                                controller: _horizontalScrollController,
                                thumbVisibility: true,
                                child: SingleChildScrollView(
                                  controller: _horizontalScrollController,
                                  scrollDirection: Axis.horizontal,
                                  child: SizedBox(
                                    width: tabLayout.minTotalWidth,
                                    child: listView,
                                  ),
                                ),
                              )
                            : listView;
                      },
                    ),
                  ),
                ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: ExcludeFocus(
                    excluding: true,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        if (isMultiSelectMenu) ...[
                          ElevatedButton(
                            onPressed: _handleSelectAll,
                            style: ElevatedButton.styleFrom(
                              side: _currentFocusTarget == MenuFocusTarget.selectAll
                                  ? const BorderSide(color: Colors.amberAccent, width: 2.5)
                                  : null,
                            ),
                            child: Text(widget.usePhysicalKeyboardNotation
                                ? AppLocalizations.of(context)!.selectAll
                                : AppLocalizations.of(context)!
                                    .selectAll
                                    .replaceFirst(RegExp(r'^[.\-@]:'), '')),
                          ),
                          ElevatedButton(
                            onPressed: _handleDeselectAll,
                            style: ElevatedButton.styleFrom(
                              side: _currentFocusTarget == MenuFocusTarget.deselectAll
                                  ? const BorderSide(color: Colors.amberAccent, width: 2.5)
                                  : null,
                            ),
                            child: Text(widget.usePhysicalKeyboardNotation
                                ? AppLocalizations.of(context)!.deselectAll
                                : AppLocalizations.of(context)!
                                    .deselectAll
                                    .replaceFirst(RegExp(r'^[.\-@]:'), '')),
                          ),
                          ElevatedButton(
                            onPressed: _handleInvertAll,
                            style: ElevatedButton.styleFrom(
                              side: _currentFocusTarget == MenuFocusTarget.invertAll
                                  ? const BorderSide(color: Colors.amberAccent, width: 2.5)
                                  : null,
                            ),
                            child: Text(widget.usePhysicalKeyboardNotation
                                ? AppLocalizations.of(context)!.invertAll
                                : AppLocalizations.of(context)!
                                    .invertAll
                                    .replaceFirst(RegExp(r'^[.\-@]:'), '')),
                          ),
                          ElevatedButton(
                            onPressed: submit,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF004D40), // 深いダークティール (決定ボタンとして際立たせる)
                              side: _currentFocusTarget == MenuFocusTarget.confirm
                                  ? const BorderSide(color: Colors.amberAccent, width: 2.5)
                                  : null,
                            ),
                            child: const Text("OK"),
                          ),
                        ],
                        ElevatedButton(
                          onPressed: _handleCancel,
                          style: ElevatedButton.styleFrom(
                            side: _currentFocusTarget == MenuFocusTarget.cancel
                                ? const BorderSide(color: Colors.amberAccent, width: 2.5)
                                : null,
                          ),
                          child: Text(widget.usePhysicalKeyboardNotation
                              ? (Localizations.localeOf(context).languageCode == 'ja'
                                  ? 'Esc:${AppLocalizations.of(context)!.cancel}'
                                  : 'Esc: ${AppLocalizations.of(context)!.cancel}')
                              : AppLocalizations.of(context)!.cancel),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
          ),
        ),
      ),
    );
  }
}
