import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/l10n/app_localizations.dart';
import 'package:darthack/models/age_signals_decision.dart';
import 'package:darthack/screens/age_gate_blocked_screen.dart';

void main() {
  Widget buildTestApp({
    required Locale locale,
    required AgeGateAction action,
    required Future<bool> Function() onOpenPlayStore,
    required Future<void> Function() onExitApp,
  }) {
    return MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: AgeGateBlockedScreen(
        action: action,
        onOpenPlayStore: onOpenPlayStore,
        onExitApp: onExitApp,
      ),
    );
  }

  group('AgeGateBlockedScreen', () {
    testWidgets('日本語で保護者承認ブロック画面を表示し、終了ボタンが動作する', (tester) async {
      var exitCalls = 0;
      var playStoreCalls = 0;

      await tester.pumpWidget(
        buildTestApp(
          locale: const Locale('ja'),
          action: AgeGateAction.blockParentalApprovalRequired,
          onOpenPlayStore: () async {
            playStoreCalls++;
            return true;
          },
          onExitApp: () async {
            exitCalls++;
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('保護者の承認が必要です'), findsOneWidget);
      expect(find.text('アプリを終了'), findsOneWidget);
      expect(find.text('Google Play を開く'), findsNothing);

      await tester.tap(find.text('アプリを終了'));
      await tester.pumpAndSettle();

      expect(exitCalls, 1);
      expect(playStoreCalls, 0);
    });

    testWidgets('英語で年齢確認ブロック画面を表示し、Playストアと終了ボタンが動作する', (tester) async {
      var exitCalls = 0;
      var playStoreCalls = 0;

      await tester.pumpWidget(
        buildTestApp(
          locale: const Locale('en'),
          action: AgeGateAction.blockVerificationRequired,
          onOpenPlayStore: () async {
            playStoreCalls++;
            return true;
          },
          onExitApp: () async {
            exitCalls++;
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Age Verification Required'), findsOneWidget);
      expect(find.text('Open Google Play'), findsOneWidget);
      expect(find.text('Exit App'), findsOneWidget);

      await tester.tap(find.text('Open Google Play'));
      await tester.pumpAndSettle();
      expect(playStoreCalls, 1);

      await tester.tap(find.text('Exit App'));
      await tester.pumpAndSettle();
      expect(exitCalls, 1);
    });

    testWidgets('物理キーボード操作（Enter / Tab / Esc）でボタンを実行できる', (tester) async {
      var exitCalls = 0;
      var playStoreCalls = 0;

      await tester.pumpWidget(
        buildTestApp(
          locale: const Locale('en'),
          action: AgeGateAction.blockVerificationRequired,
          onOpenPlayStore: () async {
            playStoreCalls++;
            return true;
          },
          onExitApp: () async {
            exitCalls++;
          },
        ),
      );
      await tester.pumpAndSettle();

      // 初期フォーカスは Open Google Play
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(playStoreCalls, 1);
      expect(exitCalls, 0);

      // Tab で Exit App へ移動し Space で決定
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(exitCalls, 1);

      // Esc で即終了
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(exitCalls, 2);
    });
  });
}
