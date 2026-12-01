import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/utils/responsive_window_layout.dart';

void main() {
  group('ResponsiveWindowLayout.shouldConstrainWidth', () {
    test('縦長スマホ画面 (width <= height && width < 720) は false を返す', () {
      expect(ResponsiveWindowLayout.shouldConstrainWidth(const Size(390, 844)), isFalse);
      expect(ResponsiveWindowLayout.shouldConstrainWidth(const Size(412, 915)), isFalse);
      expect(ResponsiveWindowLayout.shouldConstrainWidth(const Size(719, 800)), isFalse);
      expect(ResponsiveWindowLayout.shouldConstrainWidth(const Size(600, 600)), isFalse);
    });

    test('横長画面 (width > height) は幅に関わらず true を返す', () {
      expect(ResponsiveWindowLayout.shouldConstrainWidth(const Size(844, 390)), isTrue);
      expect(ResponsiveWindowLayout.shouldConstrainWidth(const Size(640, 360)), isTrue);
      expect(ResponsiveWindowLayout.shouldConstrainWidth(const Size(1280, 720)), isTrue);
      expect(ResponsiveWindowLayout.shouldConstrainWidth(const Size(1920, 1080)), isTrue);
    });

    test('縦長でも幅 720px 以上の大画面（タブレット・幅広ウィンドウ）は true を返す', () {
      expect(ResponsiveWindowLayout.shouldConstrainWidth(const Size(720, 800)), isTrue);
      expect(ResponsiveWindowLayout.shouldConstrainWidth(const Size(768, 1024)), isTrue);
      expect(ResponsiveWindowLayout.shouldConstrainWidth(const Size(800, 1280)), isTrue);
    });
  });

  group('ResponsiveWindowLayout.scaleWidthForFont', () {
    test('標準倍率 1.0 では基準幅と一致する', () {
      expect(ResponsiveWindowLayout.scaleWidthForFont(600.0, 1.0), closeTo(600.0, 0.001));
    });

    test('フォント倍率に応じて線形スケーリングされる', () {
      expect(ResponsiveWindowLayout.scaleWidthForFont(600.0, 1.25), closeTo(750.0, 0.001));
      expect(ResponsiveWindowLayout.scaleWidthForFont(600.0, 0.85), closeTo(510.0, 0.001));
    });

    test('極端なフォント倍率は minScale..maxScale でクランプされる', () {
      expect(ResponsiveWindowLayout.scaleWidthForFont(600.0, 0.3), closeTo(450.0, 0.001));
      expect(ResponsiveWindowLayout.scaleWidthForFont(600.0, 3.0), closeTo(1080.0, 0.001));
      expect(ResponsiveWindowLayout.scaleWidthForFont(600.0, double.nan), closeTo(600.0, 0.001));
    });

    test('safetyMarginForFont は標準 48px を基準にフォント倍率へ連動する', () {
      expect(ResponsiveWindowLayout.safetyMarginForFont(1.0), closeTo(48.0, 0.001));
      expect(ResponsiveWindowLayout.safetyMarginForFont(1.5), closeTo(72.0, 0.001));
      expect(ResponsiveWindowLayout.safetyMarginForFont(0.5), closeTo(36.0, 0.001));
    });
  });

  group('ResponsiveWindowLayout.computeConstrainedWidth', () {
    test('縦長スマホ画面では preferredWidth に関わらず全幅 (width - margin) を返す', () {
      final w = ResponsiveWindowLayout.computeConstrainedWidth(
        screenSize: const Size(390, 844),
        preferredWidth: 200.0,
        minWidth: 380.0,
        maxWidth: 700.0,
        outerHorizontalMargin: 32.0,
      );
      expect(w, closeTo(358.0, 0.001));
    });

    test('横長画面では preferredWidth を minWidth..maxWidth にクランプする', () {
      expect(
        ResponsiveWindowLayout.computeConstrainedWidth(
          screenSize: const Size(1280, 720),
          preferredWidth: 250.0,
          minWidth: 380.0,
          maxWidth: 1000.0,
        ),
        closeTo(380.0, 0.001),
      );
      expect(
        ResponsiveWindowLayout.computeConstrainedWidth(
          screenSize: const Size(1280, 720),
          preferredWidth: 520.0,
          minWidth: 380.0,
          maxWidth: 1000.0,
        ),
        closeTo(520.0, 0.001),
      );
      expect(
        ResponsiveWindowLayout.computeConstrainedWidth(
          screenSize: const Size(1280, 720),
          preferredWidth: 1400.0,
          minWidth: 380.0,
          maxWidth: 1000.0,
        ),
        closeTo(1000.0, 0.001),
      );
    });

    test('画面幅が minWidth より小さい極小横長画面でもオーバーフローしない', () {
      final w = ResponsiveWindowLayout.computeConstrainedWidth(
        screenSize: const Size(360, 240),
        preferredWidth: 500.0,
        minWidth: 420.0,
        maxWidth: 900.0,
        outerHorizontalMargin: 32.0,
      );
      expect(w, closeTo(328.0, 0.001));
    });
  });

  group('ResponsiveWindowLayout.computeFixedMaxWidth', () {
    test('フォント倍率拡大時に最大幅も広がり、画面幅上限内に収まる', () {
      final wNormal = ResponsiveWindowLayout.computeFixedMaxWidth(
        screenSize: const Size(1280, 720),
        maxWidth: 640.0,
        fontScale: 1.0,
      );
      final wLarge = ResponsiveWindowLayout.computeFixedMaxWidth(
        screenSize: const Size(1280, 720),
        maxWidth: 640.0,
        fontScale: 1.4,
      );
      final wHuge = ResponsiveWindowLayout.computeFixedMaxWidth(
        screenSize: const Size(1280, 720),
        maxWidth: 640.0,
        fontScale: 2.5,
      );
      expect(wNormal, closeTo(640.0, 0.001));
      expect(wLarge, closeTo(896.0, 0.001));
      expect(wHuge, closeTo(1152.0, 0.001)); // 640 * 1.8 = 1152 <= 1248
    });
  });

  group('ResponsiveWindowLayout.computeCenteredListPadding', () {
    test('縦長スマホ画面ではベースパディングをそのまま返す', () {
      final p = ResponsiveWindowLayout.computeCenteredListPadding(
        screenSize: const Size(390, 844),
        maxContentWidth: 760.0,
        baseHorizontalPadding: 16.0,
        top: 12.0,
        bottom: 12.0,
      );
      expect(p, const EdgeInsets.fromLTRB(16.0, 12.0, 16.0, 12.0));
    });

    test('横長大画面ではコンテンツを中央配置する左右均等パディングを返す', () {
      final p = ResponsiveWindowLayout.computeCenteredListPadding(
        screenSize: const Size(1280, 720),
        maxContentWidth: 760.0,
        fontScale: 1.0,
      );
      expect(p.left, closeTo(260.0, 0.001));
      expect(p.right, closeTo(260.0, 0.001));
    });

    test('フォント拡大時は左右パディングが狭まりコンテンツ領域が広がる', () {
      final pNormal = ResponsiveWindowLayout.computeCenteredListPadding(
        screenSize: const Size(1280, 720),
        maxContentWidth: 760.0,
        fontScale: 1.0,
      );
      final pLarge = ResponsiveWindowLayout.computeCenteredListPadding(
        screenSize: const Size(1280, 720),
        maxContentWidth: 760.0,
        fontScale: 1.3,
      );
      expect(pLarge.left, lessThan(pNormal.left));
    });
  });
}
