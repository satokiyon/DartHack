import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/utils/tap_highlight_style.dart';

void main() {
  group('TapHighlightStyle 純関数境界値テスト', () {
    test('opacity = 1.0 で基準値（highlight: 0.25, splash: 0.15）を返すこと', () {
      expect(TapHighlightStyle.effectiveFactor(1.0), closeTo(1.0, 1e-6));
      final highlight = TapHighlightStyle.highlightColor(opacity: 1.0);
      final splash = TapHighlightStyle.splashColor(opacity: 1.0);
      expect(highlight.r, closeTo(1.0, 1e-6));
      expect(highlight.g, closeTo(1.0, 1e-6));
      expect(highlight.b, closeTo(1.0, 1e-6));
      expect(highlight.a, closeTo(0.25, 1e-6));
      expect(splash.a, closeTo(0.15, 1e-6));
    });

    test('opacity = 0.85 で緩やかに連動した値を返すこと', () {
      expect(TapHighlightStyle.effectiveFactor(0.85), closeTo(0.85, 1e-6));
      expect(
        TapHighlightStyle.highlightColor(opacity: 0.85).a,
        closeTo(0.25 * 0.85, 1e-6),
      );
      expect(
        TapHighlightStyle.splashColor(opacity: 0.85).a,
        closeTo(0.15 * 0.85, 1e-6),
      );
    });

    test('opacity = 0.6 の下限境界でちょうど 0.6 倍になること', () {
      expect(TapHighlightStyle.effectiveFactor(0.6), closeTo(0.6, 1e-6));
      expect(
        TapHighlightStyle.highlightColor(opacity: 0.6).a,
        closeTo(0.15, 1e-6),
      );
      expect(
        TapHighlightStyle.splashColor(opacity: 0.6).a,
        closeTo(0.09, 1e-6),
      );
    });

    test('半透明（0.3 / 0.0 / 負値）でも下限 0.6 が維持され視認性が確保されること', () {
      for (final op in [0.3, 0.0, -0.5]) {
        expect(TapHighlightStyle.effectiveFactor(op), closeTo(0.6, 1e-6));
        expect(
          TapHighlightStyle.highlightColor(opacity: op).a,
          closeTo(0.15, 1e-6),
        );
        expect(
          TapHighlightStyle.splashColor(opacity: op).a,
          closeTo(0.09, 1e-6),
        );
      }
    });

    test('opacity > 1.0 は 1.0 にクランプされること', () {
      expect(TapHighlightStyle.effectiveFactor(1.5), closeTo(1.0, 1e-6));
      expect(
        TapHighlightStyle.highlightColor(opacity: 1.5).a,
        closeTo(0.25, 1e-6),
      );
      expect(
        TapHighlightStyle.splashColor(opacity: 1.5).a,
        closeTo(0.15, 1e-6),
      );
    });

    test('引数省略時は opacity = 1.0 と等価であること', () {
      expect(
        TapHighlightStyle.highlightColor(),
        equals(TapHighlightStyle.highlightColor(opacity: 1.0)),
      );
      expect(
        TapHighlightStyle.splashColor(),
        equals(TapHighlightStyle.splashColor(opacity: 1.0)),
      );
    });
  });
}
