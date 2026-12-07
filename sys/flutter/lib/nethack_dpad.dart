import 'dart:math' as math;
import 'package:flutter/material.dart';

class NetHackDPad extends StatefulWidget {
  final Map<String, String> directionLabels;
  final String centerLabel;
  final void Function(String) onDirectionPress;
  final void Function(String)? onDirectionLongPress;
  final VoidCallback onCenterTap;
  final VoidCallback onCenterLongPress;

  final double opacity;

  const NetHackDPad({
    super.key,
    required this.directionLabels,
    required this.centerLabel,
    required this.onDirectionPress,
    required this.onCenterTap,
    required this.onCenterLongPress,
    this.onDirectionLongPress,
    this.opacity = 1.0,
  });

  @override
  State<NetHackDPad> createState() => _NetHackDPadState();
}

class _NetHackDPadState extends State<NetHackDPad> {
  // 現在押されているキー（ハイライト表示用）
  String? _pressedKey;

  // 9分割セルのキー配置（左上→右下の順）
  // 'c' は中央ボタン
  static const List<String> _keys = [
    'y', 'k', 'u',
    'h', 'c', 'l',
    'b', 'j', 'n',
  ];

  void _onCellTapDown(String key) {
    setState(() => _pressedKey = key);
  }

  void _onCellTapUp(String key) {
    if (key == 'c') {
      widget.onCenterTap();
    } else {
      widget.onDirectionPress(key);
    }
    setState(() => _pressedKey = null);
  }

  void _onCellTapCancel() {
    setState(() => _pressedKey = null);
  }

  void _onCellLongPress(String key) {
    setState(() => _pressedKey = null);
    if (key == 'c') {
      widget.onCenterLongPress();
    } else {
      widget.onDirectionLongPress?.call(key);
    }
  }

  @override
  Widget build(BuildContext context) {
    const double padSize = 150.0;
    const double cellSize = padSize / 3;

    return SizedBox(
      width: padSize,
      height: padSize,
      child: Stack(
        children: [
          // ─── 見た目レイヤー ──────────────────────────────────
          // GridView で五角形/円ボタンを描画（タッチ判定なし・見た目のみ）
          Positioned.fill(
            child: Container(
              padding: const EdgeInsets.all(4),
              child: GridView.count(
                crossAxisCount: 3,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
                children: [
                  _buildDirectionVisual('y'),
                  _buildDirectionVisual('k'),
                  _buildDirectionVisual('u'),
                  _buildDirectionVisual('h'),
                  _buildCenterVisual(),
                  _buildDirectionVisual('l'),
                  _buildDirectionVisual('b'),
                  _buildDirectionVisual('j'),
                  _buildDirectionVisual('n'),
                ],
              ),
            ),
          ),

          // ─── タッチ判定レイヤー ──────────────────────────────
          // 9分割の透明な四角形をすき間なく並べ、各方向・中央ボタンの判定を担う
          ...List.generate(9, (i) {
            final col = i % 3;
            final row = i ~/ 3;
            final key = _keys[i];
            return Positioned(
              left: col * cellSize,
              top: row * cellSize,
              width: cellSize,
              height: cellSize,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque, // 透明領域でもヒット判定あり
                onTapDown: (_) => _onCellTapDown(key),
                onTapUp: (_) => _onCellTapUp(key),
                onTapCancel: _onCellTapCancel,
                onLongPress: () => _onCellLongPress(key),
                onLongPressStart: (_) => setState(() => _pressedKey = key),
                onLongPressEnd: (_) => setState(() => _pressedKey = null),
              ),
            );
          }),
        ],
      ),
    );
  }

  double _getAngle(String viKey) {
    switch (viKey) {
      case 'k':
        return 0.0;
      case 'u':
        return math.pi / 4;
      case 'l':
        return math.pi / 2;
      case 'n':
        return 3 * math.pi / 4;
      case 'j':
        return math.pi;
      case 'b':
        return 5 * math.pi / 4;
      case 'h':
        return 3 * math.pi / 2;
      case 'y':
        return 7 * math.pi / 4;
      default:
        return 0.0;
    }
  }

  /// 見た目のみの方向ボタン（五角形）。タッチ判定は持たない
  Widget _buildDirectionVisual(String viKey) {
    final angle = _getAngle(viKey);
    final isPressed = _pressedKey == viKey;
    final baseColor = isPressed
        ? const Color(0xFF4E4E4E) // 押下時は少し明るく
        : const Color(0xFF1E1E1E);
    return ClipPath(
      clipper: ArrowClipper(angle),
      child: CustomPaint(
        painter: ArrowPainter(
          angle: angle,
          borderColor: const Color(0xFF3E3E3E).withValues(alpha: widget.opacity),
          borderWidth: 3.0,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: baseColor.withValues(alpha: widget.opacity),
          ),
          child: Container(
            alignment: Alignment.center,
            child: Text(
              widget.directionLabels[viKey] ?? viKey,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 見た目のみの中央ボタン（円）。タッチ判定は持たない
  Widget _buildCenterVisual() {
    final isPressed = _pressedKey == 'c';
    final baseColor = isPressed
        ? const Color(0xFF4E4E4E) // 押下時は少し明るく
        : const Color(0xFF1E1E1E);
    return Container(
      decoration: BoxDecoration(
        color: baseColor.withValues(alpha: widget.opacity),
        shape: BoxShape.circle,
        border: Border.all(
          color: const Color(0xFF3E3E3E).withValues(alpha: widget.opacity),
          width: 1.5,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Container(
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              widget.centerLabel,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 上向き基準の釣り鐘型パス（中心 (0,0) 基準）を作成する関数
Path _createBellPath(double w, double h) {
  final arrowWidth = w * 0.75;
  final halfW = arrowWidth / 2;
  final topY = -h * 0.46;
  final shoulderY = -h * 0.05;
  final bottomY = h * 0.46;
  const r = 5.0; // 底角の丸み半径

  final path = Path();
  path.moveTo(0, topY);

  // 右側のドーム状アーチ
  path.cubicTo(
    halfW * 0.55,
    topY,
    halfW,
    topY + (shoulderY - topY) * 0.35,
    halfW,
    shoulderY,
  );

  // 右側面
  path.lineTo(halfW, bottomY - r);

  // 右下角丸
  path.quadraticBezierTo(halfW, bottomY, halfW - r, bottomY);

  // 底辺
  path.lineTo(-halfW + r, bottomY);

  // 左下角丸
  path.quadraticBezierTo(-halfW, bottomY, -halfW, bottomY - r);

  // 左側面
  path.lineTo(-halfW, shoulderY);

  // 左側のドーム状アーチ
  path.cubicTo(
    -halfW,
    topY + (shoulderY - topY) * 0.35,
    -halfW * 0.55,
    topY,
    0,
    topY,
  );

  path.close();
  return path;
}

class ArrowClipper extends CustomClipper<Path> {
  final double angle;

  ArrowClipper(this.angle);

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    final centerX = w / 2;
    final centerY = h / 2;

    final path = _createBellPath(w, h);

    final matrix = Matrix4.translationValues(centerX, centerY, 0.0)
      ..rotateZ(angle);

    return path.transform(matrix.storage);
  }

  @override
  bool shouldReclip(covariant ArrowClipper oldClipper) => oldClipper.angle != angle;
}

class ArrowPainter extends CustomPainter {
  final double angle;
  final Color borderColor;
  final double borderWidth;

  ArrowPainter({
    required this.angle,
    required this.borderColor,
    required this.borderWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final centerX = w / 2;
    final centerY = h / 2;

    final path = _createBellPath(w, h);

    final matrix = Matrix4.translationValues(centerX, centerY, 0.0)
      ..rotateZ(angle);

    final transformedPath = path.transform(matrix.storage);

    final paint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = borderWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(transformedPath, paint);
  }

  @override
  bool shouldRepaint(covariant ArrowPainter oldDelegate) {
    return oldDelegate.angle != angle ||
        oldDelegate.borderColor != borderColor ||
        oldDelegate.borderWidth != borderWidth;
  }
}

/// 方向入力プロンプト中のみ D-Pad の画面内側に並べて表示する上下方向（< / >）ボタン。
/// D-Pad の上向き・下向きボタンと完全に同一の形状・色・フォント・サイズ比率を使用する。
/// - `Axis.vertical`: 50×150（上: `<`・中段空白・下: `>`）
/// - `Axis.horizontal`: 150×50（左: `<`・中央空白・右: `>`）
class NetHackVerticalDirPad extends StatefulWidget {
  final VoidCallback onUpPress;
  final VoidCallback onDownPress;
  final double opacity;
  final Axis axis;

  const NetHackVerticalDirPad({
    super.key,
    required this.onUpPress,
    required this.onDownPress,
    this.opacity = 1.0,
    this.axis = Axis.vertical,
  });

  @override
  State<NetHackVerticalDirPad> createState() => _NetHackVerticalDirPadState();
}

class _NetHackVerticalDirPadState extends State<NetHackVerticalDirPad> {
  String? _pressedKey;

  void _onTapDown(String key) {
    setState(() => _pressedKey = key);
  }

  void _onTapUp(String key) {
    if (key == '<') {
      widget.onUpPress();
    } else {
      widget.onDownPress();
    }
    setState(() => _pressedKey = null);
  }

  void _onTapCancel() {
    setState(() => _pressedKey = null);
  }

  @override
  Widget build(BuildContext context) {
    final bool isHorizontal = widget.axis == Axis.horizontal;
    final double padWidth = isHorizontal ? 150.0 : 50.0;
    final double padHeight = isHorizontal ? 50.0 : 150.0;
    const double cellSize = 50.0;

    return SizedBox(
      width: padWidth,
      height: padHeight,
      child: Stack(
        children: [
          // 見た目レイヤー（D-Pad の上向き・下向きボタンと同等のパディング・間隔）
          Positioned.fill(
            child: Container(
              padding: const EdgeInsets.all(4),
              child: isHorizontal
                  ? Row(
                      children: [
                        Expanded(child: _buildArrowVisual('<', 0.0)),
                        const SizedBox(width: 2),
                        const Expanded(child: SizedBox.shrink()),
                        const SizedBox(width: 2),
                        Expanded(child: _buildArrowVisual('>', math.pi)),
                      ],
                    )
                  : Column(
                      children: [
                        Expanded(child: _buildArrowVisual('<', 0.0)),
                        const SizedBox(height: 2),
                        const Expanded(child: SizedBox.shrink()),
                        const SizedBox(height: 2),
                        Expanded(child: _buildArrowVisual('>', math.pi)),
                      ],
                    ),
            ),
          ),
          // タッチ判定レイヤー（'<', '>' のみ。中央/中段は空白でタッチ無効）
          Positioned(
            left: 0,
            top: 0,
            width: cellSize,
            height: cellSize,
            child: GestureDetector(
              key: const ValueKey<String>('vertical_dir_pad_up'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => _onTapDown('<'),
              onTapUp: (_) => _onTapUp('<'),
              onTapCancel: _onTapCancel,
            ),
          ),
          Positioned(
            left: isHorizontal ? cellSize * 2 : 0,
            top: isHorizontal ? 0 : cellSize * 2,
            width: cellSize,
            height: cellSize,
            child: GestureDetector(
              key: const ValueKey<String>('vertical_dir_pad_down'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (_) => _onTapDown('>'),
              onTapUp: (_) => _onTapUp('>'),
              onTapCancel: _onTapCancel,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArrowVisual(String label, double angle) {
    final isPressed = _pressedKey == label;
    final baseColor = isPressed
        ? const Color(0xFF4E4E4E)
        : const Color(0xFF1E1E1E);
    return ClipPath(
      clipper: ArrowClipper(angle),
      child: CustomPaint(
        painter: ArrowPainter(
          angle: angle,
          borderColor: const Color(0xFF3E3E3E).withValues(alpha: widget.opacity),
          borderWidth: 3.0,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: baseColor.withValues(alpha: widget.opacity),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}


