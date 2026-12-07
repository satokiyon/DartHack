import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';
import '../../utils/text_formatter.dart';
import '../../utils/dialog_header_helper.dart';
import '../../utils/command_label_helper.dart';
import '../../utils/responsive_window_layout.dart';
import '../../models/tombstone_data.dart';
import '../../models/topten_entry.dart';
import '../tombstone_widget.dart';
import '../topten_widget.dart';
import '../menu_item_tile_painter.dart';
import '../../services/font_manager.dart';

/// TextOverlay での Tab キーフォーカス対象
enum TextOverlayFocusTarget {
  none,
  ok,
  history,
}

class TextOverlay extends StatefulWidget {
  final List<String> textLines;
  final List<int> textAttrs;
  final List<int> textTiles;
  final bool isPlainDialog;
  final int plainType;
  final int tombstoneDisplayMode;
  final VoidCallback onDismiss;
  final VoidCallback onShowMsgHistory;
  final double bottomInset;
  final bool useTiles;
  final ui.Image? tileImage;
  final int tileWidth;
  final int tileHeight;
  final String? assetsPath;
  final VoidCallback? onRestoreGameFocus;
  final int windowRevision;
  final bool usePhysicalKeyboardNotation;
  final bool showCommandLabels;

  const TextOverlay({
    super.key,
    required this.textLines,
    required this.textAttrs,
    required this.textTiles,
    required this.isPlainDialog,
    this.plainType = 0,
    required this.tombstoneDisplayMode,
    required this.onDismiss,
    required this.onShowMsgHistory,
    required this.bottomInset,
    required this.useTiles,
    required this.tileImage,
    required this.tileWidth,
    required this.tileHeight,
    this.assetsPath,
    this.onRestoreGameFocus,
    this.windowRevision = 0,
    this.usePhysicalKeyboardNotation = false,
    this.showCommandLabels = false,
  });

  @override
  State<TextOverlay> createState() => TextOverlayState();
}

class TextOverlayState extends State<TextOverlay> {
  static final RegExp _enScoreHeaderNoRegExp = RegExp(r'\bno\b');

  late ScrollController _scrollController;
  final GlobalKey<TopTenWidgetState> _topTenKey = GlobalKey<TopTenWidgetState>();
  TextOverlayFocusTarget _currentFocusTarget = TextOverlayFocusTarget.none;
  bool _cachedIsTopTen = false;
  List<TopTenEntry> _cachedTopTenEntries = const [];
  String? _cachedUnrecordedMessage;
  bool? _cachedIsJp;
  // 呼び出し元からミュータブル List 参照が渡されても内容変化を確実に検知できるよう、
  // キャッシュ算出時のスナップショットとウィンドウリビジョンを保持する。
  List<String> _cachedSourceLines = const [];
  List<int> _cachedSourceAttrs = const [];
  String? _cachedAssetsPath;
  int _cachedWindowRevision = -1;

  ScrollController get scrollController => _scrollController;
  TextOverlayFocusTarget get currentFocusTarget => _currentFocusTarget;
  bool get isTopTen => _cachedIsTopTen;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isJp = Localizations.localeOf(context).languageCode == 'ja';
    if (_cachedIsJp != isJp || _needsCacheRefresh(isJp)) {
      _refreshTopTenCache(isJp);
    }
  }

  @override
  void didUpdateWidget(covariant TextOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final isJp = Localizations.localeOf(context).languageCode == 'ja';
    final revisionChanged =
        widget.windowRevision > 0 && _cachedWindowRevision != widget.windowRevision;
    if (revisionChanged || _needsCacheRefresh(isJp)) {
      final prevIsTopTen = _cachedIsTopTen;
      _refreshTopTenCache(isJp);
      if (revisionChanged || prevIsTopTen != _cachedIsTopTen) {
        _currentFocusTarget = TextOverlayFocusTarget.none;
        if (_scrollController.hasClients) {
          // 通常テキスト画面は先頭へ戻す。TopTenWidget 表示時は直後のポストフレームで
          // TopTenWidget 側の自動スクロール処理が今回スコア位置（中央／末尾）へ補正する。
          _scrollController.jumpTo(0.0);
        }
      }
    }
  }

  bool _needsCacheRefresh(bool isJp) {
    return _cachedIsJp != isJp ||
        _cachedWindowRevision != widget.windowRevision ||
        _cachedAssetsPath != widget.assetsPath ||
        !listEquals(_cachedSourceLines, widget.textLines) ||
        !listEquals(_cachedSourceAttrs, widget.textAttrs);
  }

  void _refreshTopTenCache(bool isJp) {
    _cachedIsJp = isJp;
    _cachedSourceLines = List<String>.of(widget.textLines);
    _cachedSourceAttrs = List<int>.of(widget.textAttrs);
    _cachedAssetsPath = widget.assetsPath;
    _cachedWindowRevision = widget.windowRevision;

    final hasScoreHeader = widget.textLines.any((line) {
      final l = line.toLowerCase();
      return (line.contains('順位') && line.contains('点数') && line.contains('名前')) ||
          (_enScoreHeaderNoRegExp.hasMatch(l) &&
              l.contains('points') &&
              l.contains('name'));
    });

    if (!hasScoreHeader) {
      _cachedIsTopTen = false;
      _cachedTopTenEntries = const [];
      _cachedUnrecordedMessage = null;
      return;
    }

    final parsed = TopTenEntry.parse(widget.textLines, widget.textAttrs, isJp: isJp);
    if (parsed.isEmpty) {
      _cachedIsTopTen = false;
      _cachedTopTenEntries = const [];
      _cachedUnrecordedMessage = null;
      return;
    }

    _cachedIsTopTen = true;
    _cachedUnrecordedMessage = TopTenEntry.extractUnrecordedNotice(
      widget.textLines,
      parsed,
      isJp: isJp,
    );
    _cachedTopTenEntries = enrichTopTenEntriesWithXLog(
      parsed,
      assetsPath: widget.assetsPath,
      isJp: isJp,
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// Tab キーによるフォーカス循環ナビゲーション
  void cycleFocus([bool forward = true]) {
    if (_cachedIsTopTen) {
      if (_currentFocusTarget == TextOverlayFocusTarget.none) {
        // カード一覧内でフォーカス移動を試みる
        final inList = _topTenKey.currentState?.cycleFocus(forward) ?? false;
        if (!inList) {
          // リストの境界を超えた場合、下部ボタン群へ遷移
          setState(() {
            _currentFocusTarget =
                forward ? TextOverlayFocusTarget.ok : TextOverlayFocusTarget.history;
          });
        }
      } else if (_currentFocusTarget == TextOverlayFocusTarget.ok) {
        if (forward) {
          setState(() => _currentFocusTarget = TextOverlayFocusTarget.history);
        } else {
          // 逆順でリスト末尾側へ戻る
          setState(() => _currentFocusTarget = TextOverlayFocusTarget.none);
          _topTenKey.currentState?.cycleFocus(false);
        }
      } else if (_currentFocusTarget == TextOverlayFocusTarget.history) {
        if (forward) {
          // 正順でリスト先頭側へ戻る
          setState(() => _currentFocusTarget = TextOverlayFocusTarget.none);
          _topTenKey.currentState?.cycleFocus(true);
        } else {
          setState(() => _currentFocusTarget = TextOverlayFocusTarget.ok);
        }
      }
      return;
    }

    final targets = <TextOverlayFocusTarget>[
      TextOverlayFocusTarget.none,
      TextOverlayFocusTarget.ok,
      TextOverlayFocusTarget.history,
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

  /// 画面を閉じる
  void dismiss() {
    widget.onDismiss();
  }

  /// Enter キーまたは決定操作による実行
  void submit() {
    if (_cachedIsTopTen) {
      if (_currentFocusTarget == TextOverlayFocusTarget.history) {
        widget.onShowMsgHistory();
        return;
      }
      if (_currentFocusTarget == TextOverlayFocusTarget.ok) {
        widget.onDismiss();
        return;
      }
      // カード一覧にフォーカスがある場合、選択カードの詳細を表示
      final opened = _topTenKey.currentState?.openDetail(context) ?? false;
      if (!opened) {
        // カードが選択されていない場合は閉じる
        widget.onDismiss();
      }
      return;
    }

    if (_currentFocusTarget == TextOverlayFocusTarget.history) {
      widget.onShowMsgHistory();
      return;
    }
    // ok または none の時は即座に画面を閉じる
    widget.onDismiss();
  }

  /// Space キー処理: スクロール余地があれば1ページ下へ、最下部に達していれば閉じる
  void handleSpace() {
    if (_cachedIsTopTen) {
      if (_currentFocusTarget != TextOverlayFocusTarget.none) {
        setState(() => _currentFocusTarget = TextOverlayFocusTarget.none);
      }
      _topTenKey.currentState?.moveFocus(5);
      return;
    }

    if (_scrollController.hasClients &&
        _scrollController.position.maxScrollExtent > 10.0 &&
        _scrollController.offset < _scrollController.position.maxScrollExtent - 5.0) {
      final viewport = _scrollController.position.viewportDimension;
      final step = viewport > 0 ? viewport * 0.85 : 320.0;
      final nextOffset = (_scrollController.offset + step)
          .clamp(0.0, _scrollController.position.maxScrollExtent);
      _scrollController.animateTo(
        nextOffset,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
      );
    } else {
      widget.onDismiss();
    }
  }

  /// 矢印キー（↑ / ↓）による行スクロール
  void scroll(int direction) {
    if (_cachedIsTopTen) {
      if (_currentFocusTarget != TextOverlayFocusTarget.none) {
        setState(() => _currentFocusTarget = TextOverlayFocusTarget.none);
      }
      _topTenKey.currentState?.moveFocus(direction > 0 ? 1 : -1);
      return;
    }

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

  /// PageUp / PageDown / < / > によるページ送り
  void pageScroll(int direction, [int stepMultiplier = 1]) {
    if (_cachedIsTopTen) {
      if (_currentFocusTarget != TextOverlayFocusTarget.none) {
        setState(() => _currentFocusTarget = TextOverlayFocusTarget.none);
      }
      _topTenKey.currentState?.moveFocus(direction * (stepMultiplier > 1 ? 10 : 5));
      return;
    }

    if (!_scrollController.hasClients) return;
    final viewport = _scrollController.position.viewportDimension;
    final step = viewport > 0 ? viewport * 0.85 : 320.0;
    final nextOffset = (_scrollController.offset + direction * step * stepMultiplier)
        .clamp(0.0, _scrollController.position.maxScrollExtent);
    _scrollController.animateTo(
      nextOffset,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
    );
  }

  /// 一覧の先頭 (toTop = true) または末尾 (toTop = false) にジャンプ
  void jumpToEdge(bool toTop) {
    if (_cachedIsTopTen) {
      if (_currentFocusTarget != TextOverlayFocusTarget.none) {
        setState(() => _currentFocusTarget = TextOverlayFocusTarget.none);
      }
      _topTenKey.currentState?.jumpFocus(toTop);
      return;
    }

    if (!_scrollController.hasClients) return;
    final targetOffset = toTop ? 0.0 : _scrollController.position.maxScrollExtent;
    _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
    );
  }

  Widget _buildCommandLabelBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      margin: const EdgeInsets.only(left: 4, right: 2),
      decoration: BoxDecoration(
        color: const Color(0xFF103A35),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: Colors.tealAccent.withValues(alpha: 0.45),
          width: 0.8,
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFFA7FFEB),
          fontSize: 11,
          fontWeight: FontWeight.w600,
          height: 1.15,
        ),
      ),
    );
  }

  Widget _buildHelpAnnotatedLine(
    String displayLine,
    HelpCommandLineMatch match,
    TextStyle baseStyle,
  ) {
    final safeOffset = match.insertAfterOffset.clamp(0, displayLine.length);
    final prefix = displayLine.substring(0, safeOffset);
    final suffix = displayLine.substring(safeOffset);
    return Text.rich(
      TextSpan(
        style: baseStyle,
        children: [
          TextSpan(
            text: prefix,
            style: baseStyle.copyWith(color: Colors.cyanAccent.shade100),
          ),
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: _buildCommandLabelBadge(match.label),
          ),
          TextSpan(text: suffix),
        ],
      ),
    );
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

  String _adjustTextIndent(String rawText, int minLeadingSpaces) {
    if (minLeadingSpaces <= 0) return rawText.trimRight();
    int spaces = 0;
    while (spaces < rawText.length && rawText[spaces] == ' ') {
      spaces++;
    }
    int spacesToRemove = spaces < minLeadingSpaces ? spaces : minLeadingSpaces;
    return rawText.substring(spacesToRemove).trimRight();
  }

  List<String> _dedentTombstoneForMeasure(List<String> source) {
    int? minSpaces;
    for (final line in source) {
      if (line.trim().isEmpty) continue;
      int count = 0;
      while (count < line.length && line.codeUnitAt(count) == 0x20) {
        count++;
      }
      if (minSpaces == null || count < minSpaces) {
        minSpaces = count;
      }
    }
    if (minSpaces == null || minSpaces <= 0) return source;
    final cut = minSpaces;
    return source
        .map((line) => line.length >= cut ? line.substring(cut) : line.trimLeft())
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isJp = _cachedIsJp ?? (Localizations.localeOf(context).languageCode == 'ja');
    final screenSize = MediaQuery.sizeOf(context);
    final shouldConstrain = ResponsiveWindowLayout.shouldConstrainWidth(screenSize);
    final uiScale = ResponsiveWindowLayout.effectiveUiFontScale(context);
    final menuScale = FontManager.instance.menuFontSize / 14.0;
    final menuTextScaler = TextScaler.linear(menuScale);

    final isTombstone = widget.textLines.length >= 13 &&
        ((widget.textLines.any((line) => line.contains('REST')) &&
            widget.textLines.any((line) => line.contains('PEACE'))) ||
        widget.textLines.any((line) => line.contains('REST    \\')));

    final hasAnyTile = widget.useTiles &&
        widget.tileImage != null &&
        widget.textTiles.any((t) => t >= 0);

    // 横長画面・大画面（shouldConstrain == true）では原本の約80桁改行をそのまま維持し、
    // 縦長スマホ画面でのみスマートフォン向け改行結合（TextFormatter.reformatLines）を適用する。
    bool shouldReformat = false;
    if (!isTombstone && !_cachedIsTopTen && !shouldConstrain) {
      // 1. Cコアからの明示的なプレーンテキスト種別フラグ判定
      // PLAIN_TEXT_QUEST = 2 (クエスト文章), PLAIN_TEXT_DATABASE = 3 (データベース検索結果)
      if (widget.plainType == 2 || widget.plainType == 3) {
        shouldReformat = true;
      } else {
        // 2. 先頭10行のスキャンによるオプトイン判定 (小説、歴史、ライセンスのみ)
        for (int i = 0; i < widget.textLines.length && i < 10; i++) {
          final l = widget.textLines[i].trim();

          // 小説 (tribute / tribute_jp)
          if (l.contains('Terry Pratchett') ||
              l.contains('テリー・プラチェット 著') ||
              l.contains('『魔法の色』')) {
            shouldReformat = true;
            break;
          }

          // 一般ヘルプのうち「NetHack の簡易な歴史」と「NetHack ライセンス」
          if (l.contains('NetHack 5.0 版履歴ファイル') ||
              l.contains('NetHack History file for release') ||
              l.contains('見よ、定命の者よ。NetHackの起源を') ||
              l.contains('Behold, mortal, the origins of NetHack') ||
              l.contains('NETHACK GENERAL PUBLIC LICENSE') ||
              l.contains('NetHack General Public License')) {
            shouldReformat = true;
            break;
          }
        }
      }
    }

    final displayLines = shouldReformat
        ? TextFormatter.reformatLines(widget.textLines)
        : widget.textLines;

    int minLeadingSpaces = 999;
    if (!isTombstone && !_cachedIsTopTen) {
      for (final line in displayLines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty || RegExp(r'^[-=\s]+$').hasMatch(trimmed)) continue;
        if (DialogHeaderHelper.isDialogTitleHeader(line)) continue;

        int spaces = 0;
        while (spaces < line.length && line[spaces] == ' ') {
          spaces++;
        }
        if (spaces < minLeadingSpaces) {
          minLeadingSpaces = spaces;
        }
      }
      if (minLeadingSpaces == 999) minLeadingSpaces = 0;
    } else {
      minLeadingSpaces = 0;
    }

    double? constrainedCardWidth;
    if (shouldConstrain) {
      final safetyMargin = ResponsiveWindowLayout.safetyMarginForFont(menuScale);
      if (isTombstone) {
        if (widget.tombstoneDisplayMode == 0) {
          final preferred = ResponsiveWindowLayout.scaleWidthForFont(
            482.0,
            uiScale,
            minScale: 1.0,
            maxScale: 1.2,
          );
          constrainedCardWidth = ResponsiveWindowLayout.computeConstrainedWidth(
            screenSize: screenSize,
            preferredWidth: preferred,
            minWidth: 360.0,
            maxWidth: 560.0,
            outerHorizontalMargin: 32.0,
          );
        } else {
          final dedentedTombLines = _dedentTombstoneForMeasure(widget.textLines);
          final maxLineWidth = ResponsiveWindowLayout.measureMaxLineWidth(
            lines: dedentedTombLines,
            style: FontManager.platformMonospaceStyle(
              fontSize: 13,
              height: 1.25,
              color: Colors.white,
            ),
            textScaler: menuTextScaler,
            context: context,
          );
          constrainedCardWidth = ResponsiveWindowLayout.computeConstrainedWidth(
            screenSize: screenSize,
            preferredWidth: maxLineWidth + 48.0 + safetyMargin,
            minWidth: ResponsiveWindowLayout.scaleWidthForFont(360.0, uiScale),
            maxWidth: screenSize.width * 0.92,
            outerHorizontalMargin: 32.0,
          );
        }
      } else if (_cachedIsTopTen) {
        constrainedCardWidth = ResponsiveWindowLayout.computeFixedMaxWidth(
          screenSize: screenSize,
          maxWidth: 640.0,
          fontScale: math.max(menuScale, uiScale),
          outerHorizontalMargin: 32.0,
        );
      } else {
        final measuredLines = displayLines
            .map((line) => _adjustTextIndent(line, minLeadingSpaces))
            .where((line) => line.isNotEmpty);
        final hasTitleHeader = displayLines.any(DialogHeaderHelper.isDialogTitleHeader);
        final maxLineWidth = ResponsiveWindowLayout.measureMaxLineWidth(
          lines: measuredLines,
          style: FontManager.instance.getStyle(
            FontTarget.menu,
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            height: 1.35,
          ),
          textScaler: menuTextScaler,
          context: context,
        );
        // 実消費クローム: Card(24)+Border(2)+ContainerPadding(20)=46px (タイル有+30px、タイトルバッジ有は最小88px)
        final actualChrome = math.max(
          46.0 + (hasAnyTile ? 30.0 : 0.0),
          hasTitleHeader ? 88.0 : 0.0,
        );
        final horizontalChrome = actualChrome + safetyMargin;
        constrainedCardWidth = ResponsiveWindowLayout.computeConstrainedWidth(
          screenSize: screenSize,
          preferredWidth: maxLineWidth + horizontalChrome,
          minWidth: ResponsiveWindowLayout.scaleWidthForFont(380.0, uiScale),
          maxWidth: screenSize.width * 0.92,
          outerHorizontalMargin: 32.0,
        );
      }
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
                Expanded(
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: menuTextScaler,
                    ),
                    child: () {
                    if (isTombstone) {
                      if (widget.tombstoneDisplayMode == 0) {
                        final data = TombstoneData.parse(widget.textLines);
                        return UniversalTombstoneWidget(
                          mode: TombstoneDisplayMode.image,
                          data: data,
                          lines: widget.textLines,
                          scrollController: _scrollController,
                        );
                      }
                      return UniversalTombstoneWidget(
                        mode: TombstoneDisplayMode.text,
                        lines: widget.textLines,
                        scrollController: _scrollController,
                      );
                    }

                    if (_cachedIsTopTen) {
                      return TopTenWidget(
                        key: _topTenKey,
                        entries: _cachedTopTenEntries,
                        isJp: isJp,
                        usePhysicalKeyboardNotation: widget.usePhysicalKeyboardNotation,
                        scrollController: _scrollController,
                        onDetailClosed: widget.onRestoreGameFocus,
                        unrecordedMessage: _cachedUnrecordedMessage,
                      );
                    }

                    final adjustedDisplayLines = List<String>.generate(
                      displayLines.length,
                      (idx) => _adjustTextIndent(displayLines[idx], minLeadingSpaces),
                    );
                    final langCode =
                        Localizations.maybeLocaleOf(context)?.languageCode ?? 'ja';
                    final helpLabelMatches = widget.showCommandLabels
                        ? CommandLabelHelper.matchHelpLines(
                            adjustedDisplayLines,
                            langCode: langCode,
                          )
                        : const <HelpCommandLineMatch?>[];

                    return Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      child: ListView.builder(
                        controller: _scrollController,
                        padding: EdgeInsets.zero,
                        itemCount: displayLines.length,
                        itemBuilder: (context, index) {
                          final line = displayLines[index];
                          final trimmed = line.trim();
                          final isDivider = trimmed.isEmpty || RegExp(r'^[-=\s]+$').hasMatch(trimmed);

                          if (isDivider) {
                            if (trimmed.isEmpty) {
                              return const SizedBox(height: 6);
                            }
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Divider(color: Colors.white.withValues(alpha: 0.14), height: 1),
                            );
                          }

                          if (DialogHeaderHelper.isDialogTitleHeader(line)) {
                            return DialogHeaderHelper.buildTitleHeaderBadge(line);
                          }

                          final displayLine = adjustedDisplayLines[index];
                          final tile = (index < widget.textTiles.length)
                              ? widget.textTiles[index]
                              : -1;
                          final helpMatch = (index < helpLabelMatches.length)
                              ? helpLabelMatches[index]
                              : null;
                          final textStyle = FontManager.instance.getStyle(
                            FontTarget.menu,
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            height: 1.35,
                          );

                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                if (hasAnyTile) ...[
                                  _buildMenuItemTile(tile),
                                  const SizedBox(width: 6),
                                ],
                                Expanded(
                                  child: helpMatch != null
                                      ? _buildHelpAnnotatedLine(
                                          displayLine,
                                          helpMatch,
                                          textStyle,
                                        )
                                      : Text(
                                          displayLine,
                                          style: textStyle,
                                        ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    );
                  }(),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: ExcludeFocus(
                    excluding: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed: widget.onShowMsgHistory,
                          icon: const Icon(Icons.history_rounded, size: 16),
                          label: Text(l10n?.history ?? 'History'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _currentFocusTarget == TextOverlayFocusTarget.history
                                ? Colors.blueGrey[700]
                                : Colors.blueGrey[900],
                            foregroundColor: Colors.amber[200],
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            side: _currentFocusTarget == TextOverlayFocusTarget.history
                                ? const BorderSide(color: Colors.amberAccent, width: 2.5)
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: widget.onDismiss,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _currentFocusTarget == TextOverlayFocusTarget.ok
                                ? Colors.teal[400]
                                : Colors.teal[500],
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            side: _currentFocusTarget == TextOverlayFocusTarget.ok
                                ? const BorderSide(color: Colors.amberAccent, width: 2.5)
                                : null,
                          ),
                          child: Text(
                            _cachedIsTopTen
                                ? (widget.usePhysicalKeyboardNotation
                                    ? (isJp ? "Esc:閉じる" : "Esc: Close")
                                    : (isJp ? "閉じる" : "Close"))
                                : "OK",
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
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
