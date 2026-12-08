import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../l10n/app_localizations.dart';
import '../nethack_screen.dart';
import '../nethack_map_painter.dart';
import '../services/font_manager.dart';
import '../utils/map_camera.dart';
import 'keyboard_help_dialog.dart';

Future<Offset?> showFullMapDialog({
  required BuildContext context,
  required NetHackScreen screen,
  required bool useTiles,
  required ui.Image? tileImage,
  required int tileWidth,
  required int tileHeight,
  bool isTransparentTileset = false,
  Rect? visibleMapCellsRect,
}) {
  final l10n = AppLocalizations.of(context)!;
  return showDialog<Offset?>(
    context: context,
    barrierDismissible: true,
    builder: (context) {
      return Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Colors.deepPurpleAccent, width: 1.5),
        ),
        child: _FullMapDialogContent(
          screen: screen,
          useTiles: useTiles,
          tileImage: tileImage,
          tileWidth: tileWidth,
          tileHeight: tileHeight,
          isTransparentTileset: isTransparentTileset,
          visibleMapCellsRect: visibleMapCellsRect,
          l10n: l10n,
        ),
      );
    },
  );
}

class _FullMapDialogContent extends StatefulWidget {
  final NetHackScreen screen;
  final bool useTiles;
  final ui.Image? tileImage;
  final int tileWidth;
  final int tileHeight;
  final bool isTransparentTileset;
  final Rect? visibleMapCellsRect;
  final AppLocalizations l10n;

  const _FullMapDialogContent({
    required this.screen,
    required this.useTiles,
    required this.tileImage,
    required this.tileWidth,
    required this.tileHeight,
    this.isTransparentTileset = false,
    this.visibleMapCellsRect,
    required this.l10n,
  });

  @override
  State<_FullMapDialogContent> createState() => _FullMapDialogContentState();
}

class _FullMapDialogContentState extends State<_FullMapDialogContent>
    with TickerProviderStateMixin {
  final GlobalKey _viewerKey = GlobalKey();
  late final TransformationController _transformationController;
  late final AnimationController _animationController;
  late final AnimationController _introPulseController;
  late final FocusNode _focusNode;
  Animation<Matrix4>? _animation;
  TapDownDetails? _doubleTapDetails;
  bool _isCloseButtonFocused = false;

  @override
  void initState() {
    super.initState();
    _transformationController = TransformationController();
    _focusNode = FocusNode();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    )..addListener(() {
        if (_animation != null) {
          _transformationController.value = _animation!.value;
        }
      });
    // ダイアログ表示直後に主人公位置へ1回だけ収束するピン波紋（自動停止）
    _introPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward(from: 0.0);
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _introPulseController.dispose();
    _animationController.dispose();
    _transformationController.dispose();
    super.dispose();
  }

  void _onLongPressStart(LongPressStartDetails details, double cellW, double cellH) {
    if (cellW <= 0.0 || cellH <= 0.0) return;
    final cellX = (details.localPosition.dx / cellW)
        .clamp(0.0, NetHackScreen.mapCols.toDouble());
    final cellY = (details.localPosition.dy / cellH)
        .clamp(0.0, NetHackScreen.mapRows.toDouble());
    HapticFeedback.selectionClick();
    Navigator.of(context).pop(Offset(cellX, cellY));
  }

  void _onDoubleTap() {
    _toggleZoom(focalPoint: _doubleTapDetails?.localPosition);
  }

  /// 画面中心または指定座標を中心に拡大（6倍）と全体表示（等倍）をアニメーショントグル
  void _toggleZoom({Offset? focalPoint}) {
    if (_animationController.isAnimating) return;

    final currentMatrix = _transformationController.value;
    final currentScale = MapCamera.extractScale(currentMatrix);

    final Matrix4 endMatrix;
    if (currentScale > 1.05) {
      // 拡大中の場合は初期（全体表示）にスムーズにリセット
      endMatrix = Matrix4.identity();
    } else {
      // 全体表示中の場合は指定位置（またはビューポート中心）を中心に約6倍にズームイン
      const targetScale = 6.0;
      final RenderBox? box = _viewerKey.currentContext?.findRenderObject() as RenderBox?;
      final size = box?.size ?? const Size(400, 300);
      final center = focalPoint ?? Offset(size.width / 2, size.height / 2);
      final x = -center.dx * (targetScale - 1);
      final y = -center.dy * (targetScale - 1);
      endMatrix = MapCamera.buildTransform(scale: targetScale, tx: x, ty: y);
    }

    _animation = Matrix4Tween(
      begin: currentMatrix,
      end: endMatrix,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    ));

    _animationController.forward(from: 0.0);
  }

  /// ズームを全体表示（等倍）にリセット
  void _resetZoom() {
    if (_animationController.isAnimating) return;
    final currentMatrix = _transformationController.value;
    if (currentMatrix.isIdentity()) return;

    _animation = Matrix4Tween(
      begin: currentMatrix,
      end: Matrix4.identity(),
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOutCubic,
    ));
    _animationController.forward(from: 0.0);
  }

  /// ビューポート中心を基準に段階的にズームイン・アウト
  void _zoomBy(double factor) {
    if (_animationController.isAnimating) return;

    final currentMatrix = _transformationController.value;
    final currentScale = MapCamera.extractScale(currentMatrix);
    final targetScale = (currentScale * factor).clamp(0.8, 30.0);
    if ((targetScale - currentScale).abs() < 0.001) return;

    final effectiveFactor = targetScale / currentScale;
    final RenderBox? box = _viewerKey.currentContext?.findRenderObject() as RenderBox?;
    final size = box?.size ?? const Size(400, 300);
    final cx = size.width / 2;
    final cy = size.height / 2;

    final tx = currentMatrix.storage[12];
    final ty = currentMatrix.storage[13];
    final newTx = cx - effectiveFactor * (cx - tx);
    final newTy = cy - effectiveFactor * (cy - ty);

    final newMatrix = MapCamera.buildTransform(scale: targetScale, tx: newTx, ty: newTy);

    _transformationController.value = newMatrix;
  }

  /// マップのパン（平行移動）
  void _panBy(double dx, double dy) {
    final matrix = _transformationController.value.clone();
    matrix.translateByDouble(dx, dy, 0.0, 1.0);
    _transformationController.value = matrix;
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    final isDown = event is KeyDownEvent;
    final isRepeat = event is KeyRepeatEvent;
    if (!isDown && !isRepeat) return KeyEventResult.ignored;

    final key = event.logicalKey;
    final isShift = HardwareKeyboard.instance.isShiftPressed;
    final isCtrl = HardwareKeyboard.instance.isControlPressed;
    final isAlt = HardwareKeyboard.instance.isAltPressed;

    // 閉じる: Escape / q / Space / F9 / Alt+z
    if (key == LogicalKeyboardKey.escape ||
        (key == LogicalKeyboardKey.keyQ && !isCtrl) ||
        key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.f9 ||
        (key == LogicalKeyboardKey.keyZ && isAlt)) {
      if (isDown) Navigator.of(context).pop();
      return KeyEventResult.handled;
    }

    // 決定: Enter / NumpadEnter
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      if (isDown) Navigator.of(context).pop();
      return KeyEventResult.handled;
    }

    // Tab / Shift+Tab: フォーカス循環 (none ↔ closeButton)
    if (key == LogicalKeyboardKey.tab) {
      if (isDown) {
        setState(() {
          _isCloseButtonFocused = !_isCloseButtonFocused;
        });
      }
      return KeyEventResult.handled;
    }

    // ズームリセット: 0 / Home
    if (key == LogicalKeyboardKey.digit0 ||
        key == LogicalKeyboardKey.numpad0 ||
        key == LogicalKeyboardKey.home) {
      if (isDown) _resetZoom();
      return KeyEventResult.handled;
    }

    // 拡大トグル: z (Altなし)
    if (key == LogicalKeyboardKey.keyZ && !isCtrl && !isAlt) {
      if (isDown) _toggleZoom();
      return KeyEventResult.handled;
    }

    // ズームイン: + / = / NumpadAdd
    if (event.character == '+' ||
        key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.numpadAdd) {
      _zoomBy(1.25);
      return KeyEventResult.handled;
    }

    // ズームアウト: - / NumpadSubtract
    if (event.character == '-' ||
        key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      _zoomBy(0.8);
      return KeyEventResult.handled;
    }

    // F1 / Alt-h: 操作ヘルプの表示
    final isHelpKey = key == LogicalKeyboardKey.f1 ||
        (isAlt && key == LogicalKeyboardKey.keyH);
    if (isHelpKey) {
      if (isDown) {
        KeyboardHelpDialog.show(
          context,
          helpContext: KeyboardHelpContext.fullMap,
          isJapanese: widget.l10n.localeName.startsWith('ja'),
        );
      }
      return KeyEventResult.handled;
    }

    // パン移動量 (Shiftで2倍高速)
    final panStep = isShift ? 80.0 : 40.0;

    // パン（平行移動）: 矢印キーおよび Viキー (h, j, k, l, y, u, b, n)
    if (key == LogicalKeyboardKey.arrowLeft || (key == LogicalKeyboardKey.keyH && !isCtrl && !isAlt)) {
      _panBy(panStep, 0.0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowRight || (key == LogicalKeyboardKey.keyL && !isCtrl && !isAlt)) {
      _panBy(-panStep, 0.0);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowUp || (key == LogicalKeyboardKey.keyK && !isCtrl && !isAlt)) {
      _panBy(0.0, panStep);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.arrowDown || (key == LogicalKeyboardKey.keyJ && !isCtrl && !isAlt)) {
      _panBy(0.0, -panStep);
      return KeyEventResult.handled;
    }
    // 斜め Vi キー
    if (key == LogicalKeyboardKey.keyY && !isCtrl && !isAlt) {
      _panBy(panStep, panStep);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyU && !isCtrl && !isAlt) {
      _panBy(-panStep, panStep);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyB && !isCtrl && !isAlt) {
      _panBy(panStep, -panStep);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.keyN && !isCtrl && !isAlt) {
      _panBy(-panStep, -panStep);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final cellSize = FontManager.instance.getMapCellSize(
      useTiles: widget.useTiles,
      tileWidth: widget.tileWidth,
      tileHeight: widget.tileHeight,
    );
    final cellW = cellSize.width;
    final cellH = cellSize.height;
    final mapWidth = NetHackScreen.mapCols * cellW;
    final mapHeight = NetHackScreen.mapRows * cellH;

    final mediaQuery = MediaQuery.of(context);
    final isPortrait = mediaQuery.orientation == Orientation.portrait;

    final mapWidget = Padding(
      padding: const EdgeInsets.all(8.0),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fitScale = MapCamera.fitScale(
            viewportSize: Size(constraints.maxWidth, constraints.maxHeight),
            mapWidth: mapWidth,
            mapHeight: mapHeight,
          );
          return GestureDetector(
            onDoubleTapDown: (details) => _doubleTapDetails = details,
            onDoubleTap: _onDoubleTap,
            child: InteractiveViewer(
              key: _viewerKey,
              transformationController: _transformationController,
              minScale: 0.8,
              maxScale: 30.0,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: mapWidth,
                    height: mapHeight,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onLongPressStart: (details) =>
                          _onLongPressStart(details, cellW, cellH),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CustomPaint(
                            painter: NetHackMapPainter(
                              screen: widget.screen,
                              tileImage: widget.tileImage,
                              tileWidth: widget.tileWidth,
                              tileHeight: widget.tileHeight,
                              useTiles: widget.useTiles,
                              isTransparentTileset: widget.isTransparentTileset,
                              fontId: FontManager.instance
                                  .getSelectedFont(FontTarget.map)
                                  .id,
                            ),
                          ),
                          IgnorePointer(
                            child: CustomPaint(
                              painter: FullMapOverlayPainter(
                                screen: widget.screen,
                                cellWidth: cellW,
                                cellHeight: cellH,
                                fitScale: fitScale,
                                transformationController:
                                    _transformationController,
                                introPulseAnimation: _introPulseController,
                                visibleMapCellsRect: widget.visibleMapCellsRect,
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
        },
      ),
    );

    Widget dialogContent = Column(
      mainAxisSize: isPortrait ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Container(
          color: Colors.deepPurple[900],
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.map, color: Colors.amberAccent, size: 20),
              const SizedBox(width: 8),
              Text(
                widget.l10n.fullLevelMap,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const Spacer(),
              Container(
                decoration: BoxDecoration(
                  color: _isCloseButtonFocused
                      ? Colors.amberAccent.withValues(alpha: 0.25)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: _isCloseButtonFocused ? Colors.amberAccent : Colors.transparent,
                    width: 1.5,
                  ),
                ),
                child: IconButton(
                  icon: Icon(
                    Icons.close,
                    color: _isCloseButtonFocused ? Colors.amberAccent : Colors.white,
                    size: 20,
                  ),
                  padding: const EdgeInsets.all(4),
                  constraints: const BoxConstraints(),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
        if (isPortrait)
          Expanded(child: mapWidget)
        else
          Flexible(child: mapWidget),
        Container(
          color: Colors.black54,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  widget.l10n.fullMapHint,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (isPortrait) {
      dialogContent = SizedBox(
        width: double.infinity,
        height: mediaQuery.size.height * 0.65,
        child: dialogContent,
      );
    }

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _onKeyEvent,
      child: dialogContent,
    );
  }
}

/// 全体マップ上に「現在メイン画面に表示されている領域の枠線」と
/// 「主人公（@）の強調マーカー」を描画する専用オーバーレイペインター。
///
/// どのステージ（通常迷宮・鉱山・ゲヘナ・城・精霊界等）や表示モード（タイル/ASCII）でも
/// 背景色へ同化しないよう、黒ハロー＋高コントラスト色＋白ハイライトの多層構造で描画し、
/// 実効表示倍率（fitScale × viewerScale）から画面ピクセル基準で線幅・半径を正規化する。
class FullMapOverlayPainter extends CustomPainter {
  final NetHackScreen screen;
  final double cellWidth;
  final double cellHeight;
  final double fitScale;
  final TransformationController transformationController;
  final Animation<double> introPulseAnimation;
  final Rect? visibleMapCellsRect;

  FullMapOverlayPainter({
    required this.screen,
    required this.cellWidth,
    required this.cellHeight,
    required this.fitScale,
    required this.transformationController,
    required this.introPulseAnimation,
    required this.visibleMapCellsRect,
  }) : super(
          repaint: Listenable.merge([
            screen,
            transformationController,
            introPulseAnimation,
          ]),
        );

  @override
  void paint(Canvas canvas, Size size) {
    final viewerScale = MapCamera.extractScale(transformationController.value);
    final totalScale = (fitScale * viewerScale).clamp(0.02, 100.0);

    // 画面上の論理ピクセル寸法をマップ座標系へ変換するヘルパー
    double px(double screenPx) => screenPx / totalScale;

    // 1. 現在表示エリアの枠線（黒ハロー＋白実線＋四隅L字コーナー強調）
    final visibleRect = visibleMapCellsRect;
    if (visibleRect != null && !visibleRect.isEmpty) {
      _paintViewportFrame(canvas, visibleRect, px);
    }

    // 2. 主人公（@）位置の強調マーカー（黒ハロー＋アンバー単一円＋初回1回収束波紋）
    _paintPlayerMarker(canvas, px);
  }

  void _paintViewportFrame(
    Canvas canvas,
    Rect cellsRect,
    double Function(double) px,
  ) {
    final rect = Rect.fromLTRB(
      cellsRect.left * cellWidth,
      cellsRect.top * cellHeight,
      cellsRect.right * cellWidth,
      cellsRect.bottom * cellHeight,
    );

    // 太めの黒下地（ハロー）で暗背景・明背景どちらにも最大コントラストを確保
    final haloPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = px(4.6)
      ..strokeJoin = StrokeJoin.miter;
    canvas.drawRect(rect, haloPaint);

    // 高輝度白実線
    final framePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = px(2.0)
      ..strokeJoin = StrokeJoin.miter;
    canvas.drawRect(rect, framePaint);

    // 四隅の L 字コーナー強調（ASCII の部屋壁 '-' / '|' と一目で区別する）
    final maxArm = math.min(rect.width, rect.height) * 0.35;
    final armLen = math.min(px(10.0), maxArm);
    if (armLen > 0.0) {
      final cornerPath = Path()
        // 左上
        ..moveTo(rect.left, rect.top + armLen)
        ..lineTo(rect.left, rect.top)
        ..lineTo(rect.left + armLen, rect.top)
        // 右上
        ..moveTo(rect.right - armLen, rect.top)
        ..lineTo(rect.right, rect.top)
        ..lineTo(rect.right, rect.top + armLen)
        // 左下
        ..moveTo(rect.left, rect.bottom - armLen)
        ..lineTo(rect.left, rect.bottom)
        ..lineTo(rect.left + armLen, rect.bottom)
        // 右下
        ..moveTo(rect.right - armLen, rect.bottom)
        ..lineTo(rect.right, rect.bottom)
        ..lineTo(rect.right, rect.bottom - armLen);

      final cornerHaloPaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = px(6.6)
        ..strokeCap = StrokeCap.square
        ..strokeJoin = StrokeJoin.miter;
      canvas.drawPath(cornerPath, cornerHaloPaint);

      final cornerWhitePaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = px(3.4)
        ..strokeCap = StrokeCap.square
        ..strokeJoin = StrokeJoin.miter;
      canvas.drawPath(cornerPath, cornerWhitePaint);
    }
  }

  void _paintPlayerMarker(Canvas canvas, double Function(double) px) {
    final hasPlayer = screen.playerX >= 0 && screen.playerY >= 0;
    final cellX = hasPlayer ? screen.playerX : screen.cursorX;
    final cellY = hasPlayer ? screen.playerY : screen.cursorY;
    if (cellX < 0 ||
        cellX >= NetHackScreen.mapCols ||
        cellY < 0 ||
        cellY >= NetHackScreen.mapRows) {
      return;
    }

    final center = Offset(
      (cellX + 0.5) * cellWidth,
      (cellY + 0.5) * cellHeight,
    );

    final cellUnit = math.max(cellWidth, cellHeight);
    final ringRadius = math.max(px(6.5), cellUnit * 0.58);

    // 1) ダイアログ表示直後の1回収束ピン波紋（完了後は描画しない）
    final rawPulse = introPulseAnimation.value;
    if (rawPulse > 0.0 && rawPulse < 1.0) {
      final t = Curves.easeOutCubic.transform(rawPulse);
      final pulseRadius = ui.lerpDouble(ringRadius * 2.6, ringRadius, t)!;
      final pulseAlpha = rawPulse < 0.15
          ? (rawPulse / 0.15)
          : ((1.0 - rawPulse) / 0.85).clamp(0.0, 1.0);

      canvas.drawCircle(
        center,
        pulseRadius,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.75 * pulseAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = px(4.2),
      );
      canvas.drawCircle(
        center,
        pulseRadius,
        Paint()
          ..color = Colors.amberAccent.withValues(alpha: 0.95 * pulseAlpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = px(2.0),
      );
    }

    // 2) シンプルな単一リング（黒ハロー＋アンバー）で地図の視認性を妨げずに現在地を示す
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = px(4.2),
    );
    canvas.drawCircle(
      center,
      ringRadius,
      Paint()
        ..color = Colors.amberAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = px(2.0),
    );
  }

  @override
  bool shouldRepaint(covariant FullMapOverlayPainter oldDelegate) {
    return oldDelegate.screen != screen ||
        oldDelegate.cellWidth != cellWidth ||
        oldDelegate.cellHeight != cellHeight ||
        oldDelegate.fitScale != fitScale ||
        oldDelegate.transformationController != transformationController ||
        oldDelegate.introPulseAnimation != introPulseAnimation ||
        oldDelegate.visibleMapCellsRect != visibleMapCellsRect;
  }
}
