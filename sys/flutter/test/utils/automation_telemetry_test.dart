import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/utils/automation_telemetry.dart';

void main() {
  group('AutomationTelemetry', () {
    test('デフォルトビルドではコンパイル時フラグが false で無効化される', () {
      expect(kEnableAutomationTelemetry, isFalse);
      expect(AutomationTelemetry.isActive, isFalse);
    });

    test('TelemetryRect.fromLogical は devicePixelRatio を正確に反映する', () {
      final rect = TelemetryRect.fromLogical(
        left: 100.4,
        top: 50.2,
        width: 300.0,
        height: 120.6,
        devicePixelRatio: 1.5,
      );
      expect(rect.toJson(), {
        'x': 151,
        'y': 75,
        'w': 450,
        'h': 181,
      });
    });

    test('devicePixelRatio が 0 以下の場合は 1.0 として安全にフォールバックする', () {
      final rect = TelemetryRect.fromLogical(
        left: 10.0,
        top: 20.0,
        width: 30.0,
        height: 40.0,
        devicePixelRatio: 0.0,
      );
      expect(rect.toJson(), {
        'x': 10,
        'y': 20,
        'w': 30,
        'h': 40,
      });
    });
  });
}
