import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:darthack/settings_page.dart';
import 'package:darthack/services/font_manager.dart';
import 'package:darthack/utils/app_prefs.dart';
import 'package:darthack/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late File defaultsFile;
  late AppPrefs mockPrefs;

  setUp(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('darthack/key_interceptor'),
      (call) async => null,
    );
    PackageInfo.setMockInitialValues(
      appName: 'DartHack',
      packageName: 'com.darthack',
      version: '1.0.0',
      buildNumber: '1',
      buildSignature: '',
    );
    FontManager.resetForTesting();
    tempDir = await Directory.systemTemp.createTemp('settings_cmd_panel_test_');
    defaultsFile = File('${tempDir.path}/defaults.nh');
    await defaultsFile.writeAsString('OPTIONS=symset:IBMGraphics_2,runmode:walk\n');

    mockPrefs = await AppPrefs.setMockInitialValues({
      'panel_count': 1,
      'pName_0': '標準',
      'pCmdString_0': 'i a',
    });

    await FontManager.instance.init(prefs: mockPrefs, customFontsDir: tempDir);
  });

  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('darthack/key_interceptor'),
      null,
    );
    try {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    } catch (_) {}
  });

  testWidgets('設定画面のパネル一括編集ダイアログで Ctrl (^) / Meta (M-) チップがスペース補完付きで入力されフォーカス維持されること',
      (tester) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('ja'),
        home: SettingsPage(
          defaultsFilePath: defaultsFile.path,
          dataDirString: tempDir.path,
        ),
      ),
    );
    for (int i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    // コマンドパネルセクションへスクロールして展開
    final cmdPanelSection = find.text('カスタムコマンドパネル編集');
    await tester.scrollUntilVisible(cmdPanelSection, 200);
    await tester.pumpAndSettle();
    await tester.tap(cmdPanelSection);
    await tester.pumpAndSettle();

    // 展開されたパネル項目（'i a'）が表示されること
    expect(find.text('i a'), findsOneWidget);

    // パネルの編集アイコンをタップ
    final editIconFinder = find.byIcon(Icons.edit);
    await tester.ensureVisible(editIconFinder.first);
    await tester.pumpAndSettle();
    await tester.tap(editIconFinder.first);
    await tester.pumpAndSettle();

    // コマンド一覧 TextField（2番目の TextField）を取得
    final textFields = find.byType(TextField);
    expect(textFields, findsNWidgets(2));
    final cmdsField = tester.widget<TextField>(textFields.at(1));
    expect(cmdsField.controller!.text, 'i a');

    // 未フォーカス状態で Ctrl (^) チップをタップ -> スペース補完付きで 'i a ^' になり未フォーカスのまま維持
    expect(cmdsField.focusNode!.hasFocus, isFalse);
    final ctrlChip = find.widgetWithText(ActionChip, 'Ctrl (^)');
    await tester.ensureVisible(ctrlChip);
    await tester.pumpAndSettle();
    await tester.tap(ctrlChip);
    await tester.pump();
    expect(cmdsField.controller!.text, 'i a ^');
    expect(cmdsField.controller!.selection, const TextSelection.collapsed(offset: 5));
    expect(cmdsField.focusNode!.hasFocus, isFalse);

    // 入力欄をタップしてフォーカスを当てた後に Meta (M-) をタップ -> スペース補完付きで 'i a ^ M-' になりフォーカス維持
    await tester.tap(textFields.at(1));
    await tester.pump();
    expect(cmdsField.focusNode!.hasFocus, isTrue);
    final metaChip = find.widgetWithText(ActionChip, 'Meta (M-)');
    await tester.tap(metaChip);
    await tester.pump();
    expect(cmdsField.controller!.text, 'i a ^ M-');
    expect(cmdsField.controller!.selection, const TextSelection.collapsed(offset: 8));
    expect(cmdsField.focusNode!.hasFocus, isTrue);

    await tester.tap(find.text('キャンセル'));
    await tester.pumpAndSettle();
  });
}
