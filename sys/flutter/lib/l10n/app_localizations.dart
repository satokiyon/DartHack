import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ja.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ja'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In ja, this message translates to:
  /// **'DartHack'**
  String get appTitle;

  /// No description provided for @selectLanguage.
  ///
  /// In ja, this message translates to:
  /// **'言語選択'**
  String get selectLanguage;

  /// No description provided for @japanese.
  ///
  /// In ja, this message translates to:
  /// **'日本語'**
  String get japanese;

  /// No description provided for @english.
  ///
  /// In ja, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @startGame.
  ///
  /// In ja, this message translates to:
  /// **'ゲーム開始'**
  String get startGame;

  /// No description provided for @settings.
  ///
  /// In ja, this message translates to:
  /// **'設定'**
  String get settings;

  /// No description provided for @guidebookTooltip.
  ///
  /// In ja, this message translates to:
  /// **'ガイドブック'**
  String get guidebookTooltip;

  /// No description provided for @settingsTooltip.
  ///
  /// In ja, this message translates to:
  /// **'ゲーム設定'**
  String get settingsTooltip;

  /// No description provided for @preparingAssets.
  ///
  /// In ja, this message translates to:
  /// **'アセットを準備中...'**
  String get preparingAssets;

  /// No description provided for @startAdventure.
  ///
  /// In ja, this message translates to:
  /// **'冒険を始める'**
  String get startAdventure;

  /// No description provided for @drawerTitle.
  ///
  /// In ja, this message translates to:
  /// **'DartHack メニュー'**
  String get drawerTitle;

  /// No description provided for @menuExtCmds.
  ///
  /// In ja, this message translates to:
  /// **'拡張コマンド一覧'**
  String get menuExtCmds;

  /// No description provided for @menuGuidebook.
  ///
  /// In ja, this message translates to:
  /// **'ガイドブック'**
  String get menuGuidebook;

  /// No description provided for @menuSettings.
  ///
  /// In ja, this message translates to:
  /// **'ゲーム設定'**
  String get menuSettings;

  /// No description provided for @menuFullMap.
  ///
  /// In ja, this message translates to:
  /// **'全画面マップ表示'**
  String get menuFullMap;

  /// No description provided for @menuMsgHistory.
  ///
  /// In ja, this message translates to:
  /// **'メッセージ履歴'**
  String get menuMsgHistory;

  /// No description provided for @menuSaveQuit.
  ///
  /// In ja, this message translates to:
  /// **'セーブして終了'**
  String get menuSaveQuit;

  /// No description provided for @menuQuitWithoutSave.
  ///
  /// In ja, this message translates to:
  /// **'セーブせず終了 (放棄)'**
  String get menuQuitWithoutSave;

  /// No description provided for @confirmQuitTitle.
  ///
  /// In ja, this message translates to:
  /// **'セーブせず終了'**
  String get confirmQuitTitle;

  /// No description provided for @confirmQuitMsg.
  ///
  /// In ja, this message translates to:
  /// **'現在の進行状況は保存されません。本当に終了しますか？'**
  String get confirmQuitMsg;

  /// No description provided for @cancel.
  ///
  /// In ja, this message translates to:
  /// **'キャンセル'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In ja, this message translates to:
  /// **'決定'**
  String get confirm;

  /// No description provided for @confirmTitle.
  ///
  /// In ja, this message translates to:
  /// **'確認'**
  String get confirmTitle;

  /// No description provided for @history.
  ///
  /// In ja, this message translates to:
  /// **'履歴'**
  String get history;

  /// No description provided for @quit.
  ///
  /// In ja, this message translates to:
  /// **'終了'**
  String get quit;

  /// No description provided for @scoreboard.
  ///
  /// In ja, this message translates to:
  /// **'スコアボード'**
  String get scoreboard;

  /// No description provided for @readGuidebook.
  ///
  /// In ja, this message translates to:
  /// **'ガイドブックを読む'**
  String get readGuidebook;

  /// No description provided for @showHelp.
  ///
  /// In ja, this message translates to:
  /// **'ヘルプを表示 (?)'**
  String get showHelp;

  /// No description provided for @dbSearch.
  ///
  /// In ja, this message translates to:
  /// **'データベース検索(/?)'**
  String get dbSearch;

  /// No description provided for @gameOptions.
  ///
  /// In ja, this message translates to:
  /// **'オプション設定(O)'**
  String get gameOptions;

  /// No description provided for @showFullMap.
  ///
  /// In ja, this message translates to:
  /// **'全体地図を表示 (M-z)'**
  String get showFullMap;

  /// No description provided for @hideKeyboard.
  ///
  /// In ja, this message translates to:
  /// **'操作ボタンを非表示'**
  String get hideKeyboard;

  /// No description provided for @showKeyboard.
  ///
  /// In ja, this message translates to:
  /// **'操作ボタンを表示'**
  String get showKeyboard;

  /// No description provided for @openSettings.
  ///
  /// In ja, this message translates to:
  /// **'ゲーム設定を開く'**
  String get openSettings;

  /// No description provided for @secStatusTitle.
  ///
  /// In ja, this message translates to:
  /// **'ステータス領域設定'**
  String get secStatusTitle;

  /// No description provided for @secStatusSub.
  ///
  /// In ja, this message translates to:
  /// **'ゲーム画面のステータス領域の表示を切替えます'**
  String get secStatusSub;

  /// No description provided for @secScreenTitle.
  ///
  /// In ja, this message translates to:
  /// **'画面表示設定'**
  String get secScreenTitle;

  /// No description provided for @secScreenSub.
  ///
  /// In ja, this message translates to:
  /// **'画面モードやカメラ追従方法を設定します'**
  String get secScreenSub;

  /// No description provided for @screenMode.
  ///
  /// In ja, this message translates to:
  /// **'画面モード選択'**
  String get screenMode;

  /// No description provided for @screenModeNormal.
  ///
  /// In ja, this message translates to:
  /// **'通常'**
  String get screenModeNormal;

  /// No description provided for @screenModeImmersive.
  ///
  /// In ja, this message translates to:
  /// **'イマーシブ'**
  String get screenModeImmersive;

  /// No description provided for @statusDisplayMode.
  ///
  /// In ja, this message translates to:
  /// **'ステータス領域表示モード'**
  String get statusDisplayMode;

  /// No description provided for @statusModeAuto.
  ///
  /// In ja, this message translates to:
  /// **'自動縮小フィット'**
  String get statusModeAuto;

  /// No description provided for @statusModeVariable.
  ///
  /// In ja, this message translates to:
  /// **'領域の可変高さ'**
  String get statusModeVariable;

  /// No description provided for @secTilesetTitle.
  ///
  /// In ja, this message translates to:
  /// **'タイル／シンボル設定'**
  String get secTilesetTitle;

  /// No description provided for @useTiles.
  ///
  /// In ja, this message translates to:
  /// **'タイル表示を使用'**
  String get useTiles;

  /// No description provided for @useTilesSub.
  ///
  /// In ja, this message translates to:
  /// **'無効時はアスキー（文字）マップになります'**
  String get useTilesSub;

  /// No description provided for @tilesetSelect.
  ///
  /// In ja, this message translates to:
  /// **'タイルセット選択'**
  String get tilesetSelect;

  /// No description provided for @secControllerTitle.
  ///
  /// In ja, this message translates to:
  /// **'操作コントローラ設定'**
  String get secControllerTitle;

  /// No description provided for @controllerMode.
  ///
  /// In ja, this message translates to:
  /// **'操作モード'**
  String get controllerMode;

  /// No description provided for @modePad.
  ///
  /// In ja, this message translates to:
  /// **'仮想パッド (D-Pad)'**
  String get modePad;

  /// No description provided for @modeKeyboard.
  ///
  /// In ja, this message translates to:
  /// **'フルキーボード'**
  String get modeKeyboard;

  /// No description provided for @layoutPattern.
  ///
  /// In ja, this message translates to:
  /// **'レイアウトパターン'**
  String get layoutPattern;

  /// No description provided for @layoutPattern1.
  ///
  /// In ja, this message translates to:
  /// **'パターン1'**
  String get layoutPattern1;

  /// No description provided for @layoutPattern2.
  ///
  /// In ja, this message translates to:
  /// **'パターン2'**
  String get layoutPattern2;

  /// No description provided for @swapPadSide.
  ///
  /// In ja, this message translates to:
  /// **'パッドの左右反転'**
  String get swapPadSide;

  /// No description provided for @swapPadSideSub.
  ///
  /// In ja, this message translates to:
  /// **'D-Padとショートカットパッドの配置を入れ替えます'**
  String get swapPadSideSub;

  /// No description provided for @dpadScale.
  ///
  /// In ja, this message translates to:
  /// **'D-Padの表示サイズ'**
  String get dpadScale;

  /// No description provided for @shortcutPadScale.
  ///
  /// In ja, this message translates to:
  /// **'ショートカットパッドの表示サイズ'**
  String get shortcutPadScale;

  /// No description provided for @cmdPanelScale.
  ///
  /// In ja, this message translates to:
  /// **'コマンドパネルの表示サイズ'**
  String get cmdPanelScale;

  /// No description provided for @padOpacity.
  ///
  /// In ja, this message translates to:
  /// **'コントローラの透過度'**
  String get padOpacity;

  /// No description provided for @dpadLongPressMode.
  ///
  /// In ja, this message translates to:
  /// **'D-Pad長押し動作'**
  String get dpadLongPressMode;

  /// No description provided for @mapTapTravelMode.
  ///
  /// In ja, this message translates to:
  /// **'マップタップ移動'**
  String get mapTapTravelMode;

  /// No description provided for @tapModeAlways.
  ///
  /// In ja, this message translates to:
  /// **'常時有効 (1タップ移動)'**
  String get tapModeAlways;

  /// No description provided for @tapModeDouble.
  ///
  /// In ja, this message translates to:
  /// **'ダブルタップのみ'**
  String get tapModeDouble;

  /// No description provided for @tapModeOff.
  ///
  /// In ja, this message translates to:
  /// **'無効'**
  String get tapModeOff;

  /// No description provided for @secMsgTitle.
  ///
  /// In ja, this message translates to:
  /// **'メッセージ領域設定'**
  String get secMsgTitle;

  /// No description provided for @msgLineCount.
  ///
  /// In ja, this message translates to:
  /// **'表示行数'**
  String get msgLineCount;

  /// No description provided for @msgOpacity.
  ///
  /// In ja, this message translates to:
  /// **'背景透過度'**
  String get msgOpacity;

  /// No description provided for @msgFontSize.
  ///
  /// In ja, this message translates to:
  /// **'フォントサイズ'**
  String get msgFontSize;

  /// No description provided for @secKeyTitle.
  ///
  /// In ja, this message translates to:
  /// **'物理キー割り当て'**
  String get secKeyTitle;

  /// No description provided for @keyVolUp.
  ///
  /// In ja, this message translates to:
  /// **'音量(+)キー'**
  String get keyVolUp;

  /// No description provided for @keyVolDown.
  ///
  /// In ja, this message translates to:
  /// **'音量(-)キー'**
  String get keyVolDown;

  /// No description provided for @keyBack.
  ///
  /// In ja, this message translates to:
  /// **'戻るキー/ジェスチャー'**
  String get keyBack;

  /// No description provided for @keyActionNone.
  ///
  /// In ja, this message translates to:
  /// **'なし'**
  String get keyActionNone;

  /// No description provided for @keyActionEsc.
  ///
  /// In ja, this message translates to:
  /// **'キャンセル (ESC)'**
  String get keyActionEsc;

  /// No description provided for @keyActionSpace.
  ///
  /// In ja, this message translates to:
  /// **'決定/次へ (Space)'**
  String get keyActionSpace;

  /// No description provided for @keyActionMenu.
  ///
  /// In ja, this message translates to:
  /// **'メニュー表示'**
  String get keyActionMenu;

  /// No description provided for @secShortcutTitle.
  ///
  /// In ja, this message translates to:
  /// **'ショートカット編集'**
  String get secShortcutTitle;

  /// No description provided for @secCmdPanelTitle.
  ///
  /// In ja, this message translates to:
  /// **'カスタムコマンドパネル編集'**
  String get secCmdPanelTitle;

  /// No description provided for @secDefaultsTitle.
  ///
  /// In ja, this message translates to:
  /// **'defaults.nh 直接編集'**
  String get secDefaultsTitle;

  /// No description provided for @secDefaultsSub.
  ///
  /// In ja, this message translates to:
  /// **'NetHackの構成設定ファイルをテキストエディタで編集します'**
  String get secDefaultsSub;

  /// No description provided for @secGameOptTitle.
  ///
  /// In ja, this message translates to:
  /// **'ゲームオプション (defaults.nh)'**
  String get secGameOptTitle;

  /// No description provided for @optTutorial.
  ///
  /// In ja, this message translates to:
  /// **'チュートリアルモード'**
  String get optTutorial;

  /// No description provided for @optAutopickup.
  ///
  /// In ja, this message translates to:
  /// **'自動拾い (autopickup)'**
  String get optAutopickup;

  /// No description provided for @optPickupTypes.
  ///
  /// In ja, this message translates to:
  /// **'自動拾い対象タイプ'**
  String get optPickupTypes;

  /// No description provided for @optTime.
  ///
  /// In ja, this message translates to:
  /// **'経過ターン表示 (time)'**
  String get optTime;

  /// No description provided for @optShowexp.
  ///
  /// In ja, this message translates to:
  /// **'経験値表示 (showexp)'**
  String get optShowexp;

  /// No description provided for @optPriceQuotes.
  ///
  /// In ja, this message translates to:
  /// **'鑑定価格表示 (price_quotes)'**
  String get optPriceQuotes;

  /// No description provided for @optHitpointbar.
  ///
  /// In ja, this message translates to:
  /// **'HPバー表示 (hitpointbar)'**
  String get optHitpointbar;

  /// No description provided for @optHiliteStatus.
  ///
  /// In ja, this message translates to:
  /// **'ステータス強調 (hilite_status)'**
  String get optHiliteStatus;

  /// No description provided for @optMenucolor.
  ///
  /// In ja, this message translates to:
  /// **'メニューカラー (menucolor)'**
  String get optMenucolor;

  /// No description provided for @optCmdassist.
  ///
  /// In ja, this message translates to:
  /// **'操作アシスト (cmdassist)'**
  String get optCmdassist;

  /// No description provided for @optSafeWait.
  ///
  /// In ja, this message translates to:
  /// **'隣接敵がいる際の誤待機防止 (safe_wait)'**
  String get optSafeWait;

  /// No description provided for @optAutoquiver.
  ///
  /// In ja, this message translates to:
  /// **'射撃時の矢弾自動装填 (autoquiver)'**
  String get optAutoquiver;

  /// No description provided for @optName.
  ///
  /// In ja, this message translates to:
  /// **'プレイヤー名 (name)'**
  String get optName;

  /// No description provided for @optDogname.
  ///
  /// In ja, this message translates to:
  /// **'犬の名前 (dogname)'**
  String get optDogname;

  /// No description provided for @optCatname.
  ///
  /// In ja, this message translates to:
  /// **'猫の名前 (catname)'**
  String get optCatname;

  /// No description provided for @optHorsename.
  ///
  /// In ja, this message translates to:
  /// **'馬の名前 (horsename)'**
  String get optHorsename;

  /// No description provided for @optFruit.
  ///
  /// In ja, this message translates to:
  /// **'果物の名前 (fruit)'**
  String get optFruit;

  /// No description provided for @resetDefaults.
  ///
  /// In ja, this message translates to:
  /// **'設定を初期状態にリセット'**
  String get resetDefaults;

  /// No description provided for @resetDefaultsConfirm.
  ///
  /// In ja, this message translates to:
  /// **'すべての設定を初期値に戻しますか？'**
  String get resetDefaultsConfirm;

  /// No description provided for @ok.
  ///
  /// In ja, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @yes.
  ///
  /// In ja, this message translates to:
  /// **'はい'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In ja, this message translates to:
  /// **'いいえ'**
  String get no;

  /// No description provided for @close.
  ///
  /// In ja, this message translates to:
  /// **'閉じる'**
  String get close;

  /// No description provided for @search.
  ///
  /// In ja, this message translates to:
  /// **'検索'**
  String get search;

  /// No description provided for @clear.
  ///
  /// In ja, this message translates to:
  /// **'クリア'**
  String get clear;

  /// No description provided for @enterNamePrompt.
  ///
  /// In ja, this message translates to:
  /// **'プレイヤー名を入力してください'**
  String get enterNamePrompt;

  /// No description provided for @enterTextPrompt.
  ///
  /// In ja, this message translates to:
  /// **'テキストを入力してください'**
  String get enterTextPrompt;

  /// No description provided for @selectQuantity.
  ///
  /// In ja, this message translates to:
  /// **'個数を指定'**
  String get selectQuantity;

  /// No description provided for @all.
  ///
  /// In ja, this message translates to:
  /// **'すべて'**
  String get all;

  /// No description provided for @count.
  ///
  /// In ja, this message translates to:
  /// **'個'**
  String get count;

  /// No description provided for @guidebookTitle.
  ///
  /// In ja, this message translates to:
  /// **'NetHack ガイドブック'**
  String get guidebookTitle;

  /// No description provided for @fullMapTitle.
  ///
  /// In ja, this message translates to:
  /// **'ダンジョン全体マップ'**
  String get fullMapTitle;

  /// No description provided for @msgHistoryTitle.
  ///
  /// In ja, this message translates to:
  /// **'メッセージ履歴'**
  String get msgHistoryTitle;

  /// No description provided for @tombstoneRIP.
  ///
  /// In ja, this message translates to:
  /// **'冥福を祈る'**
  String get tombstoneRIP;

  /// No description provided for @keyboardTitle.
  ///
  /// In ja, this message translates to:
  /// **'NetHack キーボード'**
  String get keyboardTitle;

  /// No description provided for @dpadNormal.
  ///
  /// In ja, this message translates to:
  /// **'通常移動'**
  String get dpadNormal;

  /// No description provided for @dpadUpper.
  ///
  /// In ja, this message translates to:
  /// **'走る (Shift)'**
  String get dpadUpper;

  /// No description provided for @dpadGLower.
  ///
  /// In ja, this message translates to:
  /// **'指定移動 (g)'**
  String get dpadGLower;

  /// No description provided for @dpadGUpper.
  ///
  /// In ja, this message translates to:
  /// **'走って指定移動 (G)'**
  String get dpadGUpper;

  /// No description provided for @dpadCtrl.
  ///
  /// In ja, this message translates to:
  /// **'制御入力 (Ctrl)'**
  String get dpadCtrl;

  /// No description provided for @dpadMCmd.
  ///
  /// In ja, this message translates to:
  /// **'メタキー (Meta/Alt)'**
  String get dpadMCmd;

  /// No description provided for @dpadFCmd.
  ///
  /// In ja, this message translates to:
  /// **'ファイト/攻撃 (F)'**
  String get dpadFCmd;

  /// No description provided for @whoAreYou.
  ///
  /// In ja, this message translates to:
  /// **'お名前は？'**
  String get whoAreYou;

  /// No description provided for @savedGames.
  ///
  /// In ja, this message translates to:
  /// **'既存のセーブデータ:'**
  String get savedGames;

  /// No description provided for @playMode.
  ///
  /// In ja, this message translates to:
  /// **'プレイモード:'**
  String get playMode;

  /// No description provided for @playModeNormal.
  ///
  /// In ja, this message translates to:
  /// **'通常'**
  String get playModeNormal;

  /// No description provided for @playModeExplore.
  ///
  /// In ja, this message translates to:
  /// **'探索'**
  String get playModeExplore;

  /// No description provided for @playModeWizard.
  ///
  /// In ja, this message translates to:
  /// **'ウィザード'**
  String get playModeWizard;

  /// No description provided for @modeDescNormal.
  ///
  /// In ja, this message translates to:
  /// **'🏆 通常のスコアアタック・標準プレイ用。死亡するとゲームオーバーになります。初めての方や練習には「探索」モードがおすすめです。'**
  String get modeDescNormal;

  /// No description provided for @modeDescExplore.
  ///
  /// In ja, this message translates to:
  /// **'🔍 死亡時に復活を選択できる練習用モード。スコアはハイスコア一覧に記録されません。'**
  String get modeDescExplore;

  /// No description provided for @modeDescWizard.
  ///
  /// In ja, this message translates to:
  /// **'🧙 デバッグ・検証用モード。任意のアイテム生成や無敵化コマンドなどのデバッグ機能が使用できます（名前は wizard に固定）。'**
  String get modeDescWizard;

  /// No description provided for @bytesCount.
  ///
  /// In ja, this message translates to:
  /// **'{count} / {max} バイト'**
  String bytesCount(Object count, Object max);

  /// No description provided for @nameTooLong.
  ///
  /// In ja, this message translates to:
  /// **'名前が長すぎます。{max} バイト以内で入力してください。'**
  String nameTooLong(Object max);

  /// No description provided for @enterText.
  ///
  /// In ja, this message translates to:
  /// **'テキストを入力してください'**
  String get enterText;

  /// No description provided for @selectExtCmd.
  ///
  /// In ja, this message translates to:
  /// **'拡張コマンドの選択:'**
  String get selectExtCmd;

  /// No description provided for @filterCmds.
  ///
  /// In ja, this message translates to:
  /// **'コマンドを絞り込み...'**
  String get filterCmds;

  /// No description provided for @selectAll.
  ///
  /// In ja, this message translates to:
  /// **'.:全選択'**
  String get selectAll;

  /// No description provided for @deselectAll.
  ///
  /// In ja, this message translates to:
  /// **'-:選択解除'**
  String get deselectAll;

  /// No description provided for @invertAll.
  ///
  /// In ja, this message translates to:
  /// **'@:選択反転'**
  String get invertAll;

  /// No description provided for @howMany.
  ///
  /// In ja, this message translates to:
  /// **'個数を選択してください'**
  String get howMany;

  /// No description provided for @runHighlights.
  ///
  /// In ja, this message translates to:
  /// **'【今回のハイライト】'**
  String get runHighlights;

  /// No description provided for @recallingMemories.
  ///
  /// In ja, this message translates to:
  /// **'ダンジョンの記憶を辿っています...'**
  String get recallingMemories;

  /// No description provided for @none.
  ///
  /// In ja, this message translates to:
  /// **'なし'**
  String get none;

  /// No description provided for @entriesCount.
  ///
  /// In ja, this message translates to:
  /// **'{count}件'**
  String entriesCount(Object count);

  /// No description provided for @noMsgHistory.
  ///
  /// In ja, this message translates to:
  /// **'メッセージ履歴はありません'**
  String get noMsgHistory;

  /// No description provided for @fullLevelMap.
  ///
  /// In ja, this message translates to:
  /// **'階層の全体地図'**
  String get fullLevelMap;

  /// No description provided for @pinchToZoom.
  ///
  /// In ja, this message translates to:
  /// **'ピンチ操作でズームイン/ズームアウトが可能です'**
  String get pinchToZoom;

  /// No description provided for @fullMapHint.
  ///
  /// In ja, this message translates to:
  /// **'ピンチで拡大縮小・長押しでその地点へカメラ移動'**
  String get fullMapHint;

  /// No description provided for @editShortcutTitle.
  ///
  /// In ja, this message translates to:
  /// **'{name} を編集'**
  String editShortcutTitle(Object name);

  /// No description provided for @shortcutHint.
  ///
  /// In ja, this message translates to:
  /// **'例: i, d, #terrain, #herecmdmenu 等'**
  String get shortcutHint;

  /// No description provided for @shortcutHelper.
  ///
  /// In ja, this message translates to:
  /// **'#で始まるものは拡張コマンドとして入力送信されます'**
  String get shortcutHelper;

  /// No description provided for @searchCmdOrDesc.
  ///
  /// In ja, this message translates to:
  /// **'コマンド名や説明で検索...'**
  String get searchCmdOrDesc;

  /// No description provided for @noCmdFound.
  ///
  /// In ja, this message translates to:
  /// **'見つかりませんでした'**
  String get noCmdFound;

  /// No description provided for @detailedSettings.
  ///
  /// In ja, this message translates to:
  /// **'詳細ゲーム設定'**
  String get detailedSettings;

  /// No description provided for @secUILayoutTitle.
  ///
  /// In ja, this message translates to:
  /// **'UI配置カスタマイズ'**
  String get secUILayoutTitle;

  /// No description provided for @secUILayoutSub.
  ///
  /// In ja, this message translates to:
  /// **'画面レイアウトのパターンを選択します'**
  String get secUILayoutSub;

  /// No description provided for @layoutPatternLabel.
  ///
  /// In ja, this message translates to:
  /// **'レイアウトパターン'**
  String get layoutPatternLabel;

  /// No description provided for @layoutPatternDesc1.
  ///
  /// In ja, this message translates to:
  /// **'ステータス・メッセージ: 上部 / 移動パッド・ショートカット: 下部'**
  String get layoutPatternDesc1;

  /// No description provided for @layoutPatternDesc2.
  ///
  /// In ja, this message translates to:
  /// **'ステータス・メッセージ: 下部 / 移動パッド・ショートカット: 上部'**
  String get layoutPatternDesc2;

  /// No description provided for @swapPadSideTitle.
  ///
  /// In ja, this message translates to:
  /// **'移動パッドとショートカットの左右を入れ替える'**
  String get swapPadSideTitle;

  /// No description provided for @swapPadSideDesc.
  ///
  /// In ja, this message translates to:
  /// **'移動パッドを右側、ショートカットボタンを左側に配置します'**
  String get swapPadSideDesc;

  /// No description provided for @menuButtonPos.
  ///
  /// In ja, this message translates to:
  /// **'半透明メニューボタンの配置位置'**
  String get menuButtonPos;

  /// No description provided for @mapButtonPos.
  ///
  /// In ja, this message translates to:
  /// **'半透明地図ボタンの配置位置'**
  String get mapButtonPos;

  /// No description provided for @hideWithControlsGroupTitle.
  ///
  /// In ja, this message translates to:
  /// **'操作ボタン非表示時の連動設定'**
  String get hideWithControlsGroupTitle;

  /// No description provided for @hideWithControlsGroupDesc.
  ///
  /// In ja, this message translates to:
  /// **'操作ボタンを非表示にした際、同時に非表示にするUI要素を選択します'**
  String get hideWithControlsGroupDesc;

  /// No description provided for @hideMsgWithControlsTitle.
  ///
  /// In ja, this message translates to:
  /// **'メッセージ領域を合わせて非表示'**
  String get hideMsgWithControlsTitle;

  /// No description provided for @hideMsgWithControlsDesc.
  ///
  /// In ja, this message translates to:
  /// **'操作ボタン非表示時にメッセージ表示領域も非表示にします'**
  String get hideMsgWithControlsDesc;

  /// No description provided for @hideMapBtnWithControlsTitle.
  ///
  /// In ja, this message translates to:
  /// **'全体マップボタンを合わせて非表示'**
  String get hideMapBtnWithControlsTitle;

  /// No description provided for @hideMapBtnWithControlsDesc.
  ///
  /// In ja, this message translates to:
  /// **'操作ボタン非表示時に全体マップボタンも非表示にします'**
  String get hideMapBtnWithControlsDesc;

  /// No description provided for @hideMenuBtnWithControlsTitle.
  ///
  /// In ja, this message translates to:
  /// **'メニューボタンを合わせて非表示'**
  String get hideMenuBtnWithControlsTitle;

  /// No description provided for @hideMenuBtnWithControlsDesc.
  ///
  /// In ja, this message translates to:
  /// **'操作ボタン非表示時に半透明メニューボタンも非表示にします'**
  String get hideMenuBtnWithControlsDesc;

  /// No description provided for @hideMenuBtnNotice.
  ///
  /// In ja, this message translates to:
  /// **'注意: メニューボタンを非表示にしても、画面端からのスワイプ（または戻るボタン/ジェスチャー）でいつでもドロワーメニューを開くことができます。'**
  String get hideMenuBtnNotice;

  /// No description provided for @hideMenuBtnConfirmTitle.
  ///
  /// In ja, this message translates to:
  /// **'メニューボタンの非表示について'**
  String get hideMenuBtnConfirmTitle;

  /// No description provided for @hideMenuBtnConfirmMsg.
  ///
  /// In ja, this message translates to:
  /// **'メニューボタンを非表示にすると画面上からボタンが消えます。\nドロワーメニューを開くには、画面端からのスワイプ操作を行うか、端末の「戻る」ボタン（Backジェスチャー）を押したときに表示されるダイアログの「メニューを開く」を使用してください。\n\nこの設定を有効にしますか？'**
  String get hideMenuBtnConfirmMsg;

  /// No description provided for @openMenu.
  ///
  /// In ja, this message translates to:
  /// **'メニューを開く'**
  String get openMenu;

  /// No description provided for @posTopLeft.
  ///
  /// In ja, this message translates to:
  /// **'左上'**
  String get posTopLeft;

  /// No description provided for @posTopRight.
  ///
  /// In ja, this message translates to:
  /// **'右上'**
  String get posTopRight;

  /// No description provided for @posLeftEdge.
  ///
  /// In ja, this message translates to:
  /// **'左端(中央)'**
  String get posLeftEdge;

  /// No description provided for @posRightEdge.
  ///
  /// In ja, this message translates to:
  /// **'右端(中央)'**
  String get posRightEdge;

  /// No description provided for @posBottomLeft.
  ///
  /// In ja, this message translates to:
  /// **'左下'**
  String get posBottomLeft;

  /// No description provided for @posBottomRight.
  ///
  /// In ja, this message translates to:
  /// **'右下'**
  String get posBottomRight;

  /// No description provided for @posTop.
  ///
  /// In ja, this message translates to:
  /// **'上部'**
  String get posTop;

  /// No description provided for @posBottom.
  ///
  /// In ja, this message translates to:
  /// **'下部'**
  String get posBottom;

  /// No description provided for @posLeft.
  ///
  /// In ja, this message translates to:
  /// **'左側 (スワイプ可)'**
  String get posLeft;

  /// No description provided for @posRight.
  ///
  /// In ja, this message translates to:
  /// **'右側 (スワイプ可)'**
  String get posRight;

  /// No description provided for @padOpacityTitle.
  ///
  /// In ja, this message translates to:
  /// **'ボタン不透明度'**
  String get padOpacityTitle;

  /// No description provided for @dpadScaleTitle.
  ///
  /// In ja, this message translates to:
  /// **'移動ボタンサイズ倍率'**
  String get dpadScaleTitle;

  /// No description provided for @dpadScaleLabel.
  ///
  /// In ja, this message translates to:
  /// **'移動'**
  String get dpadScaleLabel;

  /// No description provided for @dpadLongPressTitle.
  ///
  /// In ja, this message translates to:
  /// **'移動パッド長押し時の移動モード'**
  String get dpadLongPressTitle;

  /// No description provided for @dpadModeNormal.
  ///
  /// In ja, this message translates to:
  /// **'標準: 1マス移動'**
  String get dpadModeNormal;

  /// No description provided for @dpadModeUpper.
  ///
  /// In ja, this message translates to:
  /// **'大文字: 障害物までダッシュ'**
  String get dpadModeUpper;

  /// No description provided for @dpadModeGLower.
  ///
  /// In ja, this message translates to:
  /// **'g: 発見まで移動'**
  String get dpadModeGLower;

  /// No description provided for @dpadModeGUpper.
  ///
  /// In ja, this message translates to:
  /// **'G: 発見まで移動(分岐無視)'**
  String get dpadModeGUpper;

  /// No description provided for @dpadModeCtrl.
  ///
  /// In ja, this message translates to:
  /// **'^(Ctrl): 直進(分岐無視)'**
  String get dpadModeCtrl;

  /// No description provided for @dpadModeMCmd.
  ///
  /// In ja, this message translates to:
  /// **'m: 拾わずに移動'**
  String get dpadModeMCmd;

  /// No description provided for @dpadModeFCmd.
  ///
  /// In ja, this message translates to:
  /// **'F: 強制攻撃'**
  String get dpadModeFCmd;

  /// No description provided for @mapTapTravelTitle.
  ///
  /// In ja, this message translates to:
  /// **'離れたマスのタップ時動作'**
  String get mapTapTravelTitle;

  /// No description provided for @mapTapTravelSub.
  ///
  /// In ja, this message translates to:
  /// **'左クリックも指タップと同じ設定で動作します'**
  String get mapTapTravelSub;

  /// No description provided for @mapTapMenu.
  ///
  /// In ja, this message translates to:
  /// **'メニュー表示（移動・記号確認）'**
  String get mapTapMenu;

  /// No description provided for @mapTapAlways.
  ///
  /// In ja, this message translates to:
  /// **'即時移動（常に有効）'**
  String get mapTapAlways;

  /// No description provided for @mapTapAfterScroll.
  ///
  /// In ja, this message translates to:
  /// **'即時移動（スクロール・ズーム直後のみ）'**
  String get mapTapAfterScroll;

  /// No description provided for @mapTapDisabled.
  ///
  /// In ja, this message translates to:
  /// **'無効'**
  String get mapTapDisabled;

  /// No description provided for @mouseSettingsHeader.
  ///
  /// In ja, this message translates to:
  /// **'マウス動作設定(マウス接続時)'**
  String get mouseSettingsHeader;

  /// No description provided for @mouseRightClickTitle.
  ///
  /// In ja, this message translates to:
  /// **'右クリック時の動作'**
  String get mouseRightClickTitle;

  /// No description provided for @mouseMiddleClickTitle.
  ///
  /// In ja, this message translates to:
  /// **'中ボタン（ホイールクリック）の動作'**
  String get mouseMiddleClickTitle;

  /// No description provided for @mouseWheelTitle.
  ///
  /// In ja, this message translates to:
  /// **'マウスホイールの動作'**
  String get mouseWheelTitle;

  /// No description provided for @mouseBtnMenu.
  ///
  /// In ja, this message translates to:
  /// **'メニュー表示（全地点）'**
  String get mouseBtnMenu;

  /// No description provided for @mouseBtnSmart.
  ///
  /// In ja, this message translates to:
  /// **'スマート移動（安全確認付き・タップ標準）'**
  String get mouseBtnSmart;

  /// No description provided for @mouseBtnAction.
  ///
  /// In ja, this message translates to:
  /// **'直接アクション（確認なしで即時実行）'**
  String get mouseBtnAction;

  /// No description provided for @mouseBtnDisabled.
  ///
  /// In ja, this message translates to:
  /// **'無効'**
  String get mouseBtnDisabled;

  /// No description provided for @mouseWheelZoom.
  ///
  /// In ja, this message translates to:
  /// **'マップの拡大・縮小（ズーム）'**
  String get mouseWheelZoom;

  /// No description provided for @mouseWheelScroll.
  ///
  /// In ja, this message translates to:
  /// **'マップのスクロール移動'**
  String get mouseWheelScroll;

  /// No description provided for @mouseWheelDisabled.
  ///
  /// In ja, this message translates to:
  /// **'無効'**
  String get mouseWheelDisabled;

  /// No description provided for @shortcutPadScaleTitle.
  ///
  /// In ja, this message translates to:
  /// **'ショートカットボタンサイズ倍率'**
  String get shortcutPadScaleTitle;

  /// No description provided for @shortcutPadScaleLabel.
  ///
  /// In ja, this message translates to:
  /// **'ショートカット'**
  String get shortcutPadScaleLabel;

  /// No description provided for @cmdPanelScaleTitle.
  ///
  /// In ja, this message translates to:
  /// **'コマンドパネルサイズ倍率'**
  String get cmdPanelScaleTitle;

  /// No description provided for @cmdPanelScaleLabel.
  ///
  /// In ja, this message translates to:
  /// **'コマンドパネル'**
  String get cmdPanelScaleLabel;

  /// No description provided for @drawerPosTitle.
  ///
  /// In ja, this message translates to:
  /// **'メニュー(ドロワー)の引き出し位置'**
  String get drawerPosTitle;

  /// No description provided for @appliedScale.
  ///
  /// In ja, this message translates to:
  /// **'適用倍率: {scale}'**
  String appliedScale(Object scale);

  /// No description provided for @autoAdjustedScreen.
  ///
  /// In ja, this message translates to:
  /// **'⚠ 画面幅により自動調整'**
  String get autoAdjustedScreen;

  /// No description provided for @secMsgSub.
  ///
  /// In ja, this message translates to:
  /// **'メッセージ領域の行数・透過度・フォントサイズ'**
  String get secMsgSub;

  /// No description provided for @msgLineCountLabel.
  ///
  /// In ja, this message translates to:
  /// **'現在: {count} 行（最新メッセージを{count}行表示）'**
  String msgLineCountLabel(Object count);

  /// No description provided for @msgOpacityLabel.
  ///
  /// In ja, this message translates to:
  /// **'現在: {percent}%（0% = 完全透明 / 100% = 不透明）'**
  String msgOpacityLabel(Object percent);

  /// No description provided for @msgFontSizeLabel.
  ///
  /// In ja, this message translates to:
  /// **'現在: {size} pt'**
  String msgFontSizeLabel(Object size);

  /// No description provided for @preview.
  ///
  /// In ja, this message translates to:
  /// **'プレビュー'**
  String get preview;

  /// No description provided for @msgSampleText.
  ///
  /// In ja, this message translates to:
  /// **'メッセージのサンプルテキストです。\nWelcome to NetHackJP!'**
  String get msgSampleText;

  /// No description provided for @secKeySub.
  ///
  /// In ja, this message translates to:
  /// **'音量ボタンや戻るキーにゲームコマンドを割り当てます'**
  String get secKeySub;

  /// No description provided for @keyVolUpTitle.
  ///
  /// In ja, this message translates to:
  /// **'音量アップキー'**
  String get keyVolUpTitle;

  /// No description provided for @keyVolDownTitle.
  ///
  /// In ja, this message translates to:
  /// **'音量ダウンキー'**
  String get keyVolDownTitle;

  /// No description provided for @keyBackTitle.
  ///
  /// In ja, this message translates to:
  /// **'戻るボタン'**
  String get keyBackTitle;

  /// No description provided for @volActNone.
  ///
  /// In ja, this message translates to:
  /// **'機能なし (通常音量変化)'**
  String get volActNone;

  /// No description provided for @volActEnter.
  ///
  /// In ja, this message translates to:
  /// **'決定 (Enter)'**
  String get volActEnter;

  /// No description provided for @volActSpace.
  ///
  /// In ja, this message translates to:
  /// **'スペース'**
  String get volActSpace;

  /// No description provided for @volActEsc.
  ///
  /// In ja, this message translates to:
  /// **'エスケープ (Esc)'**
  String get volActEsc;

  /// No description provided for @volActInv.
  ///
  /// In ja, this message translates to:
  /// **'インベントリ (i)'**
  String get volActInv;

  /// No description provided for @volActSearch.
  ///
  /// In ja, this message translates to:
  /// **'周囲の探索 (s)'**
  String get volActSearch;

  /// No description provided for @volActRedraw.
  ///
  /// In ja, this message translates to:
  /// **'画面再描画 (^R)'**
  String get volActRedraw;

  /// No description provided for @backActNone.
  ///
  /// In ja, this message translates to:
  /// **'機能なし (通常通りアプリを閉じる)'**
  String get backActNone;

  /// No description provided for @backActEsc.
  ///
  /// In ja, this message translates to:
  /// **'エスケープ (Esc/ダイアログ閉じ)'**
  String get backActEsc;

  /// No description provided for @backActInv.
  ///
  /// In ja, this message translates to:
  /// **'インベントリ (i)'**
  String get backActInv;

  /// No description provided for @backActSearch.
  ///
  /// In ja, this message translates to:
  /// **'周囲の探索 (s)'**
  String get backActSearch;

  /// No description provided for @backActWait.
  ///
  /// In ja, this message translates to:
  /// **'待機する (.)'**
  String get backActWait;

  /// No description provided for @backActSave.
  ///
  /// In ja, this message translates to:
  /// **'セーブして終了する (S)'**
  String get backActSave;

  /// No description provided for @secShortcutSub.
  ///
  /// In ja, this message translates to:
  /// **'3x3ショートカットパッドに割り当てるキーを設定'**
  String get secShortcutSub;

  /// No description provided for @shortcutNotSet.
  ///
  /// In ja, this message translates to:
  /// **'(未設定)'**
  String get shortcutNotSet;

  /// No description provided for @shortcutLabelFormat.
  ///
  /// In ja, this message translates to:
  /// **'{position} ボタン ({index})'**
  String shortcutLabelFormat(Object index, Object position);

  /// No description provided for @shortcutBtnTL.
  ///
  /// In ja, this message translates to:
  /// **'左上'**
  String get shortcutBtnTL;

  /// No description provided for @shortcutBtnTC.
  ///
  /// In ja, this message translates to:
  /// **'上中央'**
  String get shortcutBtnTC;

  /// No description provided for @shortcutBtnTR.
  ///
  /// In ja, this message translates to:
  /// **'右上'**
  String get shortcutBtnTR;

  /// No description provided for @shortcutBtnML.
  ///
  /// In ja, this message translates to:
  /// **'中段左'**
  String get shortcutBtnML;

  /// No description provided for @shortcutBtnMC.
  ///
  /// In ja, this message translates to:
  /// **'中段中央'**
  String get shortcutBtnMC;

  /// No description provided for @shortcutBtnMR.
  ///
  /// In ja, this message translates to:
  /// **'中段右'**
  String get shortcutBtnMR;

  /// No description provided for @shortcutBtnBL.
  ///
  /// In ja, this message translates to:
  /// **'下段左'**
  String get shortcutBtnBL;

  /// No description provided for @shortcutBtnBC.
  ///
  /// In ja, this message translates to:
  /// **'下段中央'**
  String get shortcutBtnBC;

  /// No description provided for @shortcutBtnBR.
  ///
  /// In ja, this message translates to:
  /// **'下段右'**
  String get shortcutBtnBR;

  /// No description provided for @secCmdPanelSub.
  ///
  /// In ja, this message translates to:
  /// **'ゲーム下部スワイプ対応のボタン群を管理'**
  String get secCmdPanelSub;

  /// No description provided for @showPanelNamesTitle.
  ///
  /// In ja, this message translates to:
  /// **'パネル名を表示'**
  String get showPanelNamesTitle;

  /// No description provided for @showPanelNamesSub.
  ///
  /// In ja, this message translates to:
  /// **'各パネル行の左端に名前バッジを表示'**
  String get showPanelNamesSub;

  /// No description provided for @noButtons.
  ///
  /// In ja, this message translates to:
  /// **'(ボタンなし)'**
  String get noButtons;

  /// No description provided for @addNewPanel.
  ///
  /// In ja, this message translates to:
  /// **'新しいコマンドパネルを追加'**
  String get addNewPanel;

  /// No description provided for @editPanelTitle.
  ///
  /// In ja, this message translates to:
  /// **'パネル {index} を編集'**
  String editPanelTitle(Object index);

  /// No description provided for @panelNameLabel.
  ///
  /// In ja, this message translates to:
  /// **'パネル名'**
  String get panelNameLabel;

  /// No description provided for @cmdListLabel.
  ///
  /// In ja, this message translates to:
  /// **'ボタンコマンド一覧'**
  String get cmdListLabel;

  /// No description provided for @cmdListHelper.
  ///
  /// In ja, this message translates to:
  /// **'スペース区切りでコマンドを入力してください'**
  String get cmdListHelper;

  /// No description provided for @defaultPanelName.
  ///
  /// In ja, this message translates to:
  /// **'標準'**
  String get defaultPanelName;

  /// No description provided for @panelNameDefault.
  ///
  /// In ja, this message translates to:
  /// **'標準'**
  String get panelNameDefault;

  /// No description provided for @panelNameCombat.
  ///
  /// In ja, this message translates to:
  /// **'戦闘'**
  String get panelNameCombat;

  /// No description provided for @panelNameItems.
  ///
  /// In ja, this message translates to:
  /// **'道具'**
  String get panelNameItems;

  /// No description provided for @panelNameInfo.
  ///
  /// In ja, this message translates to:
  /// **'情報'**
  String get panelNameInfo;

  /// No description provided for @panelNName.
  ///
  /// In ja, this message translates to:
  /// **'パネル {index}'**
  String panelNName(Object index);

  /// No description provided for @buttonDisplayModeTitle.
  ///
  /// In ja, this message translates to:
  /// **'ボタン表示形式'**
  String get buttonDisplayModeTitle;

  /// No description provided for @buttonDisplayModeSub.
  ///
  /// In ja, this message translates to:
  /// **'コマンドパネルおよびショートカットの表示文字を設定します'**
  String get buttonDisplayModeSub;

  /// No description provided for @btnDisplayModeLabel.
  ///
  /// In ja, this message translates to:
  /// **'ラベルを表示'**
  String get btnDisplayModeLabel;

  /// No description provided for @btnDisplayModeCmd.
  ///
  /// In ja, this message translates to:
  /// **'コマンドをそのまま表示'**
  String get btnDisplayModeCmd;

  /// No description provided for @maxPanelsReached.
  ///
  /// In ja, this message translates to:
  /// **'コマンドパネルは最大7つまで作成できます'**
  String get maxPanelsReached;

  /// No description provided for @resetAllPanels.
  ///
  /// In ja, this message translates to:
  /// **'パネル設定をデフォルトに戻す'**
  String get resetAllPanels;

  /// No description provided for @resetAllPanelsConfirmTitle.
  ///
  /// In ja, this message translates to:
  /// **'パネル設定のリセット'**
  String get resetAllPanelsConfirmTitle;

  /// No description provided for @resetAllPanelsConfirmMsg.
  ///
  /// In ja, this message translates to:
  /// **'すべてのコマンドパネルを初期設定（4種類の特化パネル）に戻しますか？現在のカスタマイズは失われます。'**
  String get resetAllPanelsConfirmMsg;

  /// No description provided for @resetAllShortcuts.
  ///
  /// In ja, this message translates to:
  /// **'ショートカットをデフォルトに戻す'**
  String get resetAllShortcuts;

  /// No description provided for @resetAllShortcutsConfirmTitle.
  ///
  /// In ja, this message translates to:
  /// **'ショートカットのリセット'**
  String get resetAllShortcutsConfirmTitle;

  /// No description provided for @resetAllShortcutsConfirmMsg.
  ///
  /// In ja, this message translates to:
  /// **'すべてのショートカットボタンを初期設定（9個の頻出ボタン）に戻しますか？現在のカスタマイズは失われます。'**
  String get resetAllShortcutsConfirmMsg;

  /// No description provided for @btnLabelHelperDefault.
  ///
  /// In ja, this message translates to:
  /// **'空にすると既定のラベル（未定義時はコマンド名）が表示されます'**
  String get btnLabelHelperDefault;

  /// No description provided for @btnLabelHelperCommand.
  ///
  /// In ja, this message translates to:
  /// **'空にするとコマンド名がそのまま表示されます'**
  String get btnLabelHelperCommand;

  /// No description provided for @secGameRulesTitle.
  ///
  /// In ja, this message translates to:
  /// **'ゲームルール・プレイ設定 (defaults.nh)'**
  String get secGameRulesTitle;

  /// No description provided for @secGameRulesSub.
  ///
  /// In ja, this message translates to:
  /// **'ゲーム本体の動作オプションを設定します（※反映には新規ゲームの開始が必要です）'**
  String get secGameRulesSub;

  /// No description provided for @tutorialModeTitle.
  ///
  /// In ja, this message translates to:
  /// **'チュートリアル動作モード'**
  String get tutorialModeTitle;

  /// No description provided for @tutorialModeSub.
  ///
  /// In ja, this message translates to:
  /// **'ゲーム開始時のチュートリアル問いかけ・開始動作を設定します'**
  String get tutorialModeSub;

  /// No description provided for @tutorialAsk.
  ///
  /// In ja, this message translates to:
  /// **'毎回確認する\n (標準)'**
  String get tutorialAsk;

  /// No description provided for @tutorialAlways.
  ///
  /// In ja, this message translates to:
  /// **'常に開始する\n (OPTIONS=tutorial)'**
  String get tutorialAlways;

  /// No description provided for @tutorialNever.
  ///
  /// In ja, this message translates to:
  /// **'常に通常プレイ\n (OPTIONS=!tutorial)'**
  String get tutorialNever;

  /// No description provided for @numberPadTitle.
  ///
  /// In ja, this message translates to:
  /// **'テンキー移動 (number_pad)'**
  String get numberPadTitle;

  /// No description provided for @numberPadSub.
  ///
  /// In ja, this message translates to:
  /// **'テンキー（1-9）での移動やレイアウトを設定します'**
  String get numberPadSub;

  /// No description provided for @numPadOff.
  ///
  /// In ja, this message translates to:
  /// **'OFF (!number_pad)'**
  String get numPadOff;

  /// No description provided for @numPadStandard.
  ///
  /// In ja, this message translates to:
  /// **'1: 標準テンキー'**
  String get numPadStandard;

  /// No description provided for @numPadPCHack.
  ///
  /// In ja, this message translates to:
  /// **'2: PC Hack互換'**
  String get numPadPCHack;

  /// No description provided for @numPadPhone.
  ///
  /// In ja, this message translates to:
  /// **'3: 電話配列'**
  String get numPadPhone;

  /// No description provided for @numPadPhonePCHack.
  ///
  /// In ja, this message translates to:
  /// **'4: 電話+PC Hack'**
  String get numPadPhonePCHack;

  /// No description provided for @numPadGerman.
  ///
  /// In ja, this message translates to:
  /// **'-1: ドイツ語配列'**
  String get numPadGerman;

  /// No description provided for @runmodeTitle.
  ///
  /// In ja, this message translates to:
  /// **'走行時マップ更新 (runmode)'**
  String get runmodeTitle;

  /// No description provided for @runmodeSub.
  ///
  /// In ja, this message translates to:
  /// **'長距離移動や走行時のマップ画面更新頻度を設定します'**
  String get runmodeSub;

  /// No description provided for @runmodeWalk.
  ///
  /// In ja, this message translates to:
  /// **'歩く (walk: 毎歩更新)'**
  String get runmodeWalk;

  /// No description provided for @runmodeRun.
  ///
  /// In ja, this message translates to:
  /// **'走る (run: 7歩ごと)'**
  String get runmodeRun;

  /// No description provided for @runmodeCrawl.
  ///
  /// In ja, this message translates to:
  /// **'這う (crawl: 低速)'**
  String get runmodeCrawl;

  /// No description provided for @runmodeTeleport.
  ///
  /// In ja, this message translates to:
  /// **'テレポート (teleport: 完了時のみ)'**
  String get runmodeTeleport;

  /// No description provided for @autopickupSub.
  ///
  /// In ja, this message translates to:
  /// **'足元のアイテムを自動的に拾います'**
  String get autopickupSub;

  /// No description provided for @pickupTypesTitle.
  ///
  /// In ja, this message translates to:
  /// **'自動拾い対象のアイテム種別 (pickup_types)'**
  String get pickupTypesTitle;

  /// No description provided for @pickupTypesAll.
  ///
  /// In ja, this message translates to:
  /// **'すべて拾う'**
  String get pickupTypesAll;

  /// No description provided for @pickupTypesSymbols.
  ///
  /// In ja, this message translates to:
  /// **'対象記号: {symbols}'**
  String pickupTypesSymbols(Object symbols);

  /// No description provided for @pickupTypesDisabledNote.
  ///
  /// In ja, this message translates to:
  /// **'※自動拾いが有効な場合のみ設定できます'**
  String get pickupTypesDisabledNote;

  /// No description provided for @timeSub.
  ///
  /// In ja, this message translates to:
  /// **'ステータス表示に行動ターン数を表示します'**
  String get timeSub;

  /// No description provided for @showexpSub.
  ///
  /// In ja, this message translates to:
  /// **'ステータス表示に獲得経験値を表示します'**
  String get showexpSub;

  /// No description provided for @priceQuotesSub.
  ///
  /// In ja, this message translates to:
  /// **'未識別オブジェクトに記憶済み価格情報を表示します'**
  String get priceQuotesSub;

  /// No description provided for @hitpointbarSub.
  ///
  /// In ja, this message translates to:
  /// **'名前と職業の背景に現在のHP残量ゲージを表示します'**
  String get hitpointbarSub;

  /// No description provided for @hiliteStatusSub.
  ///
  /// In ja, this message translates to:
  /// **'HPや各種状態変化を色付きでハイライト表示します'**
  String get hiliteStatusSub;

  /// No description provided for @menucolorSub.
  ///
  /// In ja, this message translates to:
  /// **'インベントリやダイアログの各項目を色付き表示します'**
  String get menucolorSub;

  /// No description provided for @cmdassistSub.
  ///
  /// In ja, this message translates to:
  /// **'方向入力ミスや無効操作時に操作ヒントを表示します'**
  String get cmdassistSub;

  /// No description provided for @safeWaitSub.
  ///
  /// In ja, this message translates to:
  /// **'敵が隣接しているとき、待機(.)や捜索(s)の誤操作を防ぎます'**
  String get safeWaitSub;

  /// No description provided for @autoquiverSub.
  ///
  /// In ja, this message translates to:
  /// **'矢筒が空で射撃(f)したとき、適切な飛び道具を自動で装填します'**
  String get autoquiverSub;

  /// No description provided for @nameSub.
  ///
  /// In ja, this message translates to:
  /// **'主人公のデフォルト名 (name)'**
  String get nameSub;

  /// No description provided for @dognameSub.
  ///
  /// In ja, this message translates to:
  /// **'犬の名前 (dogname)'**
  String get dognameSub;

  /// No description provided for @catnameSub.
  ///
  /// In ja, this message translates to:
  /// **'猫の名前 (catname)'**
  String get catnameSub;

  /// No description provided for @horsenameSub.
  ///
  /// In ja, this message translates to:
  /// **'馬の名前 (horsename)'**
  String get horsenameSub;

  /// No description provided for @fruitSub.
  ///
  /// In ja, this message translates to:
  /// **'果物の名前 (fruit)'**
  String get fruitSub;

  /// No description provided for @defaultUnspecified.
  ///
  /// In ja, this message translates to:
  /// **'デフォルト (未指定)'**
  String get defaultUnspecified;

  /// No description provided for @defaultSlimeMold.
  ///
  /// In ja, this message translates to:
  /// **'デフォルト (slime mold)'**
  String get defaultSlimeMold;

  /// No description provided for @pickupTypesDialogTitle.
  ///
  /// In ja, this message translates to:
  /// **'自動拾い対象アイテム'**
  String get pickupTypesDialogTitle;

  /// No description provided for @directInputLabel.
  ///
  /// In ja, this message translates to:
  /// **'直接入力 (記号の羅列)'**
  String get directInputLabel;

  /// No description provided for @directInputHint.
  ///
  /// In ja, this message translates to:
  /// **'例: \$\"=/!?+'**
  String get directInputHint;

  /// No description provided for @directInputHelper.
  ///
  /// In ja, this message translates to:
  /// **'拾いたいアイテムの記号を入力してください'**
  String get directInputHelper;

  /// No description provided for @toggleFromOptions.
  ///
  /// In ja, this message translates to:
  /// **'または選択肢からトグル選択:'**
  String get toggleFromOptions;

  /// No description provided for @save.
  ///
  /// In ja, this message translates to:
  /// **'保存'**
  String get save;

  /// No description provided for @nameTooLongMaxBytes.
  ///
  /// In ja, this message translates to:
  /// **'名前が長すぎます。{maxBytes}バイト以内で入力してください。'**
  String nameTooLongMaxBytes(Object maxBytes);

  /// No description provided for @textTooLongMaxBytes.
  ///
  /// In ja, this message translates to:
  /// **'文字数が多すぎます。{maxBytes}バイト以内で入力してください。'**
  String textTooLongMaxBytes(Object maxBytes);

  /// No description provided for @hintEmptyDefault.
  ///
  /// In ja, this message translates to:
  /// **'未指定の場合は空欄'**
  String get hintEmptyDefault;

  /// No description provided for @itemGold.
  ///
  /// In ja, this message translates to:
  /// **'金貨 (\$)'**
  String get itemGold;

  /// No description provided for @itemAmulet.
  ///
  /// In ja, this message translates to:
  /// **'首飾り/アミュレット (\")'**
  String get itemAmulet;

  /// No description provided for @itemArmor.
  ///
  /// In ja, this message translates to:
  /// **'防具 ([)'**
  String get itemArmor;

  /// No description provided for @itemFood.
  ///
  /// In ja, this message translates to:
  /// **'食料 (%)'**
  String get itemFood;

  /// No description provided for @itemScroll.
  ///
  /// In ja, this message translates to:
  /// **'巻物 (?)'**
  String get itemScroll;

  /// No description provided for @itemSpellbook.
  ///
  /// In ja, this message translates to:
  /// **'呪文の書 (+)'**
  String get itemSpellbook;

  /// No description provided for @itemWand.
  ///
  /// In ja, this message translates to:
  /// **'杖 (/)'**
  String get itemWand;

  /// No description provided for @itemRing.
  ///
  /// In ja, this message translates to:
  /// **'指輪 (=)'**
  String get itemRing;

  /// No description provided for @itemPotion.
  ///
  /// In ja, this message translates to:
  /// **'薬 (!)'**
  String get itemPotion;

  /// No description provided for @itemTool.
  ///
  /// In ja, this message translates to:
  /// **'道具 (()'**
  String get itemTool;

  /// No description provided for @itemGem.
  ///
  /// In ja, this message translates to:
  /// **'宝石 (*)'**
  String get itemGem;

  /// No description provided for @itemBall.
  ///
  /// In ja, this message translates to:
  /// **'弾薬/コンポーネント (0)'**
  String get itemBall;

  /// No description provided for @itemWeapon.
  ///
  /// In ja, this message translates to:
  /// **'武器 ()'**
  String get itemWeapon;

  /// No description provided for @itemOther.
  ///
  /// In ja, this message translates to:
  /// **'その他 (_)'**
  String get itemOther;

  /// No description provided for @secAdvancedTitle.
  ///
  /// In ja, this message translates to:
  /// **'高度な設定'**
  String get secAdvancedTitle;

  /// No description provided for @secOtherTitle.
  ///
  /// In ja, this message translates to:
  /// **'その他の設定'**
  String get secOtherTitle;

  /// No description provided for @tombstoneModeTitle.
  ///
  /// In ja, this message translates to:
  /// **'死亡時の墓表示モード'**
  String get tombstoneModeTitle;

  /// No description provided for @tombstoneModeImage.
  ///
  /// In ja, this message translates to:
  /// **'画像表示'**
  String get tombstoneModeImage;

  /// No description provided for @tombstoneModeText.
  ///
  /// In ja, this message translates to:
  /// **'テキスト表示'**
  String get tombstoneModeText;

  /// No description provided for @manualEditDefaults.
  ///
  /// In ja, this message translates to:
  /// **'defaults.nh を手動で編集'**
  String get manualEditDefaults;

  /// No description provided for @manualEditDefaultsSub.
  ///
  /// In ja, this message translates to:
  /// **'詳細なゲームオプションファイルを直接記述します（※反映には新規ゲームの開始が必要です）'**
  String get manualEditDefaultsSub;

  /// No description provided for @exportSettings.
  ///
  /// In ja, this message translates to:
  /// **'設定をエクスポート'**
  String get exportSettings;

  /// No description provided for @exportSettingsSub.
  ///
  /// In ja, this message translates to:
  /// **'現在の設定をJSON文字列でクリップボードにコピー'**
  String get exportSettingsSub;

  /// No description provided for @importSettings.
  ///
  /// In ja, this message translates to:
  /// **'設定をインポート'**
  String get importSettings;

  /// No description provided for @importSettingsSub.
  ///
  /// In ja, this message translates to:
  /// **'クリップボードの設定JSONを読み込んで適用します'**
  String get importSettingsSub;

  /// No description provided for @copiedJsonSuccess.
  ///
  /// In ja, this message translates to:
  /// **'設定JSONをクリップボードにコピーしました。'**
  String get copiedJsonSuccess;

  /// No description provided for @noTextInClipboard.
  ///
  /// In ja, this message translates to:
  /// **'クリップボードにテキストがありません。'**
  String get noTextInClipboard;

  /// No description provided for @importedSuccess.
  ///
  /// In ja, this message translates to:
  /// **'設定をインポートしました。'**
  String get importedSuccess;

  /// No description provided for @importErrorTitle.
  ///
  /// In ja, this message translates to:
  /// **'インポートエラー'**
  String get importErrorTitle;

  /// No description provided for @importErrorMsg.
  ///
  /// In ja, this message translates to:
  /// **'インポートに失敗しました。無効なJSONフォーマットです。\n{error}'**
  String importErrorMsg(Object error);

  /// No description provided for @secCreditsTitle.
  ///
  /// In ja, this message translates to:
  /// **'クレジット'**
  String get secCreditsTitle;

  /// No description provided for @creditsBody1.
  ///
  /// In ja, this message translates to:
  /// **'DartHack は、NetHack のユーザーインターフェースをFlutter/Dart によって実装し、モバイルデバイス向けに遊びやすくしたものです。本アプリはオリジナルの NetHack をゲームコアとして使用していますが、NetHack 開発チーム（The NetHack DevTeam）とは一切関係ありません。'**
  String get creditsBody1;

  /// No description provided for @creditsBody2.
  ///
  /// In ja, this message translates to:
  /// **'本アプリは NetHack General Public License (NGPL) に基づき配布されています。'**
  String get creditsBody2;

  /// No description provided for @creditsSourceCode.
  ///
  /// In ja, this message translates to:
  /// **'ソースコード公開先:'**
  String get creditsSourceCode;

  /// No description provided for @creditsCopiedUrl.
  ///
  /// In ja, this message translates to:
  /// **'URLをクリップボードにコピーしました'**
  String get creditsCopiedUrl;

  /// No description provided for @creditsBody3.
  ///
  /// In ja, this message translates to:
  /// **'UI デザインの一部は、gurrhack の ForkFront を参考にしています。'**
  String get creditsBody3;

  /// No description provided for @creditsContributors.
  ///
  /// In ja, this message translates to:
  /// **'Contributors:'**
  String get creditsContributors;

  /// No description provided for @creditsContributorList.
  ///
  /// In ja, this message translates to:
  /// **'• @satokiyon\n• assisted by Gemini via Google Antigravity'**
  String get creditsContributorList;

  /// No description provided for @creditsSupport.
  ///
  /// In ja, this message translates to:
  /// **'開発者を支援:'**
  String get creditsSupport;

  /// No description provided for @soundCreditsButton.
  ///
  /// In ja, this message translates to:
  /// **'BGM・効果音'**
  String get soundCreditsButton;

  /// No description provided for @soundCreditsDialogTitle.
  ///
  /// In ja, this message translates to:
  /// **'BGM・効果音 クレジット'**
  String get soundCreditsDialogTitle;

  /// No description provided for @soundCreditsDialogDesc.
  ///
  /// In ja, this message translates to:
  /// **'DartHack で使用されているBGM・効果音の提供元およびライセンス一覧です。'**
  String get soundCreditsDialogDesc;

  /// No description provided for @soundCreditsAuthor.
  ///
  /// In ja, this message translates to:
  /// **'作者: {name}'**
  String soundCreditsAuthor(Object name);

  /// No description provided for @soundCreditsItemsCount.
  ///
  /// In ja, this message translates to:
  /// **'{count}件'**
  String soundCreditsItemsCount(Object count);

  /// No description provided for @soundCreditsCopiedUrl.
  ///
  /// In ja, this message translates to:
  /// **'URLをクリップボードにコピーしました'**
  String get soundCreditsCopiedUrl;

  /// No description provided for @soundCreditsBgmList.
  ///
  /// In ja, this message translates to:
  /// **'使用BGM一覧 ({count}曲)'**
  String soundCreditsBgmList(Object count);

  /// No description provided for @soundCreditsPlay.
  ///
  /// In ja, this message translates to:
  /// **'再生'**
  String get soundCreditsPlay;

  /// No description provided for @soundCreditsStop.
  ///
  /// In ja, this message translates to:
  /// **'停止'**
  String get soundCreditsStop;

  /// No description provided for @fontCreditsButton.
  ///
  /// In ja, this message translates to:
  /// **'フォント'**
  String get fontCreditsButton;

  /// No description provided for @fontCreditsDialogTitle.
  ///
  /// In ja, this message translates to:
  /// **'フォント ライセンス・クレジット'**
  String get fontCreditsDialogTitle;

  /// No description provided for @fontCreditsDialogDesc.
  ///
  /// In ja, this message translates to:
  /// **'DartHack に同梱されているフォントの著作者およびライセンス一覧です。'**
  String get fontCreditsDialogDesc;

  /// No description provided for @fontCreditsAuthor.
  ///
  /// In ja, this message translates to:
  /// **'作者 / 著作権: {name}'**
  String fontCreditsAuthor(String name);

  /// No description provided for @fontCreditsLicense.
  ///
  /// In ja, this message translates to:
  /// **'ライセンス: {license}'**
  String fontCreditsLicense(String license);

  /// No description provided for @fontCreditsCopiedUrl.
  ///
  /// In ja, this message translates to:
  /// **'URLをクリップボードにコピーしました'**
  String get fontCreditsCopiedUrl;

  /// No description provided for @editDefaultsTitle.
  ///
  /// In ja, this message translates to:
  /// **'defaults.nh を編集'**
  String get editDefaultsTitle;

  /// No description provided for @saveTooltip.
  ///
  /// In ja, this message translates to:
  /// **'保存'**
  String get saveTooltip;

  /// No description provided for @defaultsSaved.
  ///
  /// In ja, this message translates to:
  /// **'defaults.nh を保存しました。'**
  String get defaultsSaved;

  /// No description provided for @saveErrorTitle.
  ///
  /// In ja, this message translates to:
  /// **'保存エラー'**
  String get saveErrorTitle;

  /// No description provided for @saveErrorMsg.
  ///
  /// In ja, this message translates to:
  /// **'ファイルを保存できませんでした。\n{error}'**
  String saveErrorMsg(Object error);

  /// No description provided for @discardChangesTitle.
  ///
  /// In ja, this message translates to:
  /// **'変更の破棄'**
  String get discardChangesTitle;

  /// No description provided for @discardChangesMsg.
  ///
  /// In ja, this message translates to:
  /// **'編集内容が保存されていません。破棄して戻りますか？'**
  String get discardChangesMsg;

  /// No description provided for @discard.
  ///
  /// In ja, this message translates to:
  /// **'破棄'**
  String get discard;

  /// No description provided for @defaultsNotFound.
  ///
  /// In ja, this message translates to:
  /// **'defaults.nh が見つかりませんでした。'**
  String get defaultsNotFound;

  /// No description provided for @fileReadError.
  ///
  /// In ja, this message translates to:
  /// **'ファイルの読み込みエラー: {error}'**
  String fileReadError(Object error);

  /// No description provided for @defaultsEditNotice.
  ///
  /// In ja, this message translates to:
  /// **'※ defaults.nh の編集内容を反映するには新規ゲームの開始が必要です'**
  String get defaultsEditNotice;

  /// No description provided for @enterOptionHint.
  ///
  /// In ja, this message translates to:
  /// **'オプションを入力してください...'**
  String get enterOptionHint;

  /// No description provided for @selectedCountLabel.
  ///
  /// In ja, this message translates to:
  /// **' ({selectedCount}個選択中 / {maxCount})'**
  String selectedCountLabel(Object selectedCount, Object maxCount);

  /// No description provided for @resetAppSettingsTitle.
  ///
  /// In ja, this message translates to:
  /// **'UI・操作設定を初期値に戻す'**
  String get resetAppSettingsTitle;

  /// No description provided for @resetAppSettingsSub.
  ///
  /// In ja, this message translates to:
  /// **'UI配置、操作パッド、メッセージ行数などをデフォルトに戻します'**
  String get resetAppSettingsSub;

  /// No description provided for @resetAppSettingsConfirm.
  ///
  /// In ja, this message translates to:
  /// **'UI・操作設定をデフォルトの初期値に戻しますか？'**
  String get resetAppSettingsConfirm;

  /// No description provided for @resetDefaultsFileTitle.
  ///
  /// In ja, this message translates to:
  /// **'defaults.nhを初期ファイルに戻す'**
  String get resetDefaultsFileTitle;

  /// No description provided for @resetDefaultsFileSub.
  ///
  /// In ja, this message translates to:
  /// **'defaults.nhファイルを初期のアセットファイルで上書きします'**
  String get resetDefaultsFileSub;

  /// No description provided for @resetDefaultsFileConfirm.
  ///
  /// In ja, this message translates to:
  /// **'defaults.nhファイルを初期状態に戻しますか？既存のカスタム設定は上書きされます。'**
  String get resetDefaultsFileConfirm;

  /// No description provided for @resetAppSettingsSuccess.
  ///
  /// In ja, this message translates to:
  /// **'UI・操作設定を初期値に戻しました。'**
  String get resetAppSettingsSuccess;

  /// No description provided for @resetDefaultsFileSuccess.
  ///
  /// In ja, this message translates to:
  /// **'defaults.nhを初期ファイルに戻しました。'**
  String get resetDefaultsFileSuccess;

  /// No description provided for @btnResetConfirm.
  ///
  /// In ja, this message translates to:
  /// **'初期化'**
  String get btnResetConfirm;

  /// No description provided for @btnCancel.
  ///
  /// In ja, this message translates to:
  /// **'キャンセル'**
  String get btnCancel;

  /// No description provided for @anyKeyPromptTitle.
  ///
  /// In ja, this message translates to:
  /// **'キー機能の確認'**
  String get anyKeyPromptTitle;

  /// No description provided for @anyKeyPromptSubtitle.
  ///
  /// In ja, this message translates to:
  /// **'調べたいキーを入力するか、下から選択してください:'**
  String get anyKeyPromptSubtitle;

  /// No description provided for @anyKeyPlaceholder.
  ///
  /// In ja, this message translates to:
  /// **'キーを入力...'**
  String get anyKeyPlaceholder;

  /// No description provided for @searchAnotherKey.
  ///
  /// In ja, this message translates to:
  /// **'他のキーを調べる'**
  String get searchAnotherKey;

  /// No description provided for @secSoundTitle.
  ///
  /// In ja, this message translates to:
  /// **'サウンド設定'**
  String get secSoundTitle;

  /// No description provided for @secSoundSub.
  ///
  /// In ja, this message translates to:
  /// **'BGM、効果音、環境音のON/OFFおよび音量を設定します'**
  String get secSoundSub;

  /// No description provided for @soundMaster.
  ///
  /// In ja, this message translates to:
  /// **'サウンド全体'**
  String get soundMaster;

  /// No description provided for @soundMasterSub.
  ///
  /// In ja, this message translates to:
  /// **'すべての音声出力を有効または無効にします'**
  String get soundMasterSub;

  /// No description provided for @soundBgm.
  ///
  /// In ja, this message translates to:
  /// **'BGM'**
  String get soundBgm;

  /// No description provided for @soundBgmVolume.
  ///
  /// In ja, this message translates to:
  /// **'BGM音量'**
  String get soundBgmVolume;

  /// No description provided for @soundSe.
  ///
  /// In ja, this message translates to:
  /// **'効果音 (SE)'**
  String get soundSe;

  /// No description provided for @soundSeVolume.
  ///
  /// In ja, this message translates to:
  /// **'効果音量'**
  String get soundSeVolume;

  /// No description provided for @soundAmbience.
  ///
  /// In ja, this message translates to:
  /// **'環境音'**
  String get soundAmbience;

  /// No description provided for @soundAmbienceVolume.
  ///
  /// In ja, this message translates to:
  /// **'環境音量'**
  String get soundAmbienceVolume;

  /// No description provided for @secHardModeTitle.
  ///
  /// In ja, this message translates to:
  /// **'ハードモード・縛りプレイ設定 (defaults.nh)'**
  String get secHardModeTitle;

  /// No description provided for @secHardModeSub.
  ///
  /// In ja, this message translates to:
  /// **'各種制限を課した上級者向けの挑戦プレイ設定（※反映には新規ゲームの開始が必要です）'**
  String get secHardModeSub;

  /// No description provided for @optBlindTitle.
  ///
  /// In ja, this message translates to:
  /// **'全盲縛り (blind)'**
  String get optBlindTitle;

  /// No description provided for @optBlindSub.
  ///
  /// In ja, this message translates to:
  /// **'生まれつき目が見えない状態で開始します'**
  String get optBlindSub;

  /// No description provided for @optNudistTitle.
  ///
  /// In ja, this message translates to:
  /// **'裸族縛り (nudist)'**
  String get optNudistTitle;

  /// No description provided for @optNudistSub.
  ///
  /// In ja, this message translates to:
  /// **'防具を持たずに開始し、防具を一切装備しません'**
  String get optNudistSub;

  /// No description provided for @optDeafTitle.
  ///
  /// In ja, this message translates to:
  /// **'聾唖縛り (deaf)'**
  String get optDeafTitle;

  /// No description provided for @optDeafSub.
  ///
  /// In ja, this message translates to:
  /// **'生まれつき耳が聞こえない状態で開始します'**
  String get optDeafSub;

  /// No description provided for @optPauperTitle.
  ///
  /// In ja, this message translates to:
  /// **'一文無し縛り (pauper)'**
  String get optPauperTitle;

  /// No description provided for @optPauperSub.
  ///
  /// In ja, this message translates to:
  /// **'初期アイテム・呪文・所持金一切なしで開始します（防具なしを含む）'**
  String get optPauperSub;

  /// No description provided for @optNoBonesTitle.
  ///
  /// In ja, this message translates to:
  /// **'骨塚禁止 (自力攻略)'**
  String get optNoBonesTitle;

  /// No description provided for @optNoBonesSub.
  ///
  /// In ja, this message translates to:
  /// **'過去の冒険者の遺産・骨塚の生成を無効化し完全自力で攻略します'**
  String get optNoBonesSub;

  /// No description provided for @resetHardModeTitle.
  ///
  /// In ja, this message translates to:
  /// **'縛り設定をすべて解除 (初期化)'**
  String get resetHardModeTitle;

  /// No description provided for @resetHardModeConfirmTitle.
  ///
  /// In ja, this message translates to:
  /// **'縛りプレイ設定のリセット'**
  String get resetHardModeConfirmTitle;

  /// No description provided for @resetHardModeConfirmMsg.
  ///
  /// In ja, this message translates to:
  /// **'すべての縛りプレイ（ハードモード）設定を解除して通常状態（すべてOFF）に戻しますか？'**
  String get resetHardModeConfirmMsg;

  /// No description provided for @resetHardModeSuccess.
  ///
  /// In ja, this message translates to:
  /// **'縛りプレイ設定をすべて解除しました。'**
  String get resetHardModeSuccess;

  /// No description provided for @tilesetSelectionTitle.
  ///
  /// In ja, this message translates to:
  /// **'タイルセットの選択'**
  String get tilesetSelectionTitle;

  /// No description provided for @tilesetAuthorLabel.
  ///
  /// In ja, this message translates to:
  /// **'作者: {author}'**
  String tilesetAuthorLabel(String author);

  /// No description provided for @tilesetUrlCopied.
  ///
  /// In ja, this message translates to:
  /// **'URLをクリップボードにコピーしました'**
  String get tilesetUrlCopied;

  /// No description provided for @tilesetCurrentSelected.
  ///
  /// In ja, this message translates to:
  /// **'選択中'**
  String get tilesetCurrentSelected;

  /// No description provided for @tilesetTapToCopy.
  ///
  /// In ja, this message translates to:
  /// **'タップしてURLをコピー'**
  String get tilesetTapToCopy;

  /// No description provided for @spoilersTooltip.
  ///
  /// In ja, this message translates to:
  /// **'スポイラー (攻略情報)'**
  String get spoilersTooltip;

  /// No description provided for @readSpoilers.
  ///
  /// In ja, this message translates to:
  /// **'スポイラーを読む'**
  String get readSpoilers;

  /// No description provided for @spoilersTitle.
  ///
  /// In ja, this message translates to:
  /// **'NetHack スポイラー'**
  String get spoilersTitle;

  /// No description provided for @searchSpoilersHint.
  ///
  /// In ja, this message translates to:
  /// **'スポイラー内を検索...'**
  String get searchSpoilersHint;

  /// No description provided for @dartHackHelpTooltip.
  ///
  /// In ja, this message translates to:
  /// **'マニュアル'**
  String get dartHackHelpTooltip;

  /// No description provided for @readDartHackHelp.
  ///
  /// In ja, this message translates to:
  /// **'マニュアルを読む'**
  String get readDartHackHelp;

  /// No description provided for @dartHackHelpTitle.
  ///
  /// In ja, this message translates to:
  /// **'DartHack マニュアル'**
  String get dartHackHelpTitle;

  /// No description provided for @searchDartHackHelpHint.
  ///
  /// In ja, this message translates to:
  /// **'マニュアル内を検索...'**
  String get searchDartHackHelpHint;

  /// No description provided for @failedToLoadDartHackHelp.
  ///
  /// In ja, this message translates to:
  /// **'マニュアルの読み込みに失敗しました: {error}'**
  String failedToLoadDartHackHelp(String error);

  /// No description provided for @creditsSpoilersTitle.
  ///
  /// In ja, this message translates to:
  /// **'NetHack Spoilers: A Traveler\'s Companion to the Mazes of Menace'**
  String get creditsSpoilersTitle;

  /// No description provided for @creditsSpoilersDesc.
  ///
  /// In ja, this message translates to:
  /// **'原著: David Bau / 日本語翻訳: Google Gemini / 監修: @satokiyon'**
  String get creditsSpoilersDesc;

  /// No description provided for @creditsSpoilersLicense.
  ///
  /// In ja, this message translates to:
  /// **'CC BY-SA 4.0'**
  String get creditsSpoilersLicense;

  /// No description provided for @creditsSpoilersEnLabel.
  ///
  /// In ja, this message translates to:
  /// **'英語版:'**
  String get creditsSpoilersEnLabel;

  /// No description provided for @creditsSpoilersJaLabel.
  ///
  /// In ja, this message translates to:
  /// **'日本語版:'**
  String get creditsSpoilersJaLabel;

  /// No description provided for @creditsSpoilersCopiedUrl.
  ///
  /// In ja, this message translates to:
  /// **'スポイラーのURLをクリップボードにコピーしました'**
  String get creditsSpoilersCopiedUrl;

  /// No description provided for @tocTitle.
  ///
  /// In ja, this message translates to:
  /// **'目次 ({count}項目)'**
  String tocTitle(int count);

  /// No description provided for @tocFilterHint.
  ///
  /// In ja, this message translates to:
  /// **'目次を絞り込み...'**
  String get tocFilterHint;

  /// No description provided for @tocFilterAll.
  ///
  /// In ja, this message translates to:
  /// **'すべて'**
  String get tocFilterAll;

  /// No description provided for @tocFilterChaptersOnly.
  ///
  /// In ja, this message translates to:
  /// **'章のみ'**
  String get tocFilterChaptersOnly;

  /// No description provided for @tocCurrentLocation.
  ///
  /// In ja, this message translates to:
  /// **'現在地'**
  String get tocCurrentLocation;

  /// No description provided for @failedToLoadSpoilers.
  ///
  /// In ja, this message translates to:
  /// **'スポイラーの読み込みに失敗しました: {error}'**
  String failedToLoadSpoilers(String error);

  /// No description provided for @secSymsetTitle.
  ///
  /// In ja, this message translates to:
  /// **'シンボルセット設定 (symset)'**
  String get secSymsetTitle;

  /// No description provided for @secSymsetSub.
  ///
  /// In ja, this message translates to:
  /// **'アスキーマップ描画時のシンボルセットを選択します'**
  String get secSymsetSub;

  /// No description provided for @symsetLabel.
  ///
  /// In ja, this message translates to:
  /// **'通常階層シンボルセット (symset)'**
  String get symsetLabel;

  /// No description provided for @roguesymsetLabel.
  ///
  /// In ja, this message translates to:
  /// **'ローグ階層シンボルセット (roguesymset)'**
  String get roguesymsetLabel;

  /// No description provided for @secFontTitle.
  ///
  /// In ja, this message translates to:
  /// **'フォント設定'**
  String get secFontTitle;

  /// No description provided for @secFontSub.
  ///
  /// In ja, this message translates to:
  /// **'画面各部およびアスキーマップのフォント・文字サイズを設定します'**
  String get secFontSub;

  /// No description provided for @fontAllLabel.
  ///
  /// In ja, this message translates to:
  /// **'一括フォント変更'**
  String get fontAllLabel;

  /// No description provided for @fontSizePresetTitle.
  ///
  /// In ja, this message translates to:
  /// **'サイズ一括プリセット'**
  String get fontSizePresetTitle;

  /// No description provided for @fontSizePresetDesc.
  ///
  /// In ja, this message translates to:
  /// **'画面サイズや好みに合わせて、全系統のサイズ・倍率を一括調整します'**
  String get fontSizePresetDesc;

  /// No description provided for @fontSizePresetStandard.
  ///
  /// In ja, this message translates to:
  /// **'標準'**
  String get fontSizePresetStandard;

  /// No description provided for @fontSizePresetLarge.
  ///
  /// In ja, this message translates to:
  /// **'大きめ'**
  String get fontSizePresetLarge;

  /// No description provided for @fontSizePresetExtraLarge.
  ///
  /// In ja, this message translates to:
  /// **'特大'**
  String get fontSizePresetExtraLarge;

  /// No description provided for @fontMapLabel.
  ///
  /// In ja, this message translates to:
  /// **'マップフォント'**
  String get fontMapLabel;

  /// No description provided for @fontMapDesc.
  ///
  /// In ja, this message translates to:
  /// **'タイル表示をOFFにした際のアスキーマップ描画に使用されます'**
  String get fontMapDesc;

  /// No description provided for @fontMsgLabel.
  ///
  /// In ja, this message translates to:
  /// **'メッセージフォント'**
  String get fontMsgLabel;

  /// No description provided for @msgFontSizeTitle.
  ///
  /// In ja, this message translates to:
  /// **'メッセージフォントサイズ'**
  String get msgFontSizeTitle;

  /// No description provided for @fontStatusLabel.
  ///
  /// In ja, this message translates to:
  /// **'ステータスフォント'**
  String get fontStatusLabel;

  /// No description provided for @statusFontSizeTitle.
  ///
  /// In ja, this message translates to:
  /// **'ステータスフォントサイズ'**
  String get statusFontSizeTitle;

  /// No description provided for @fontMenuLabel.
  ///
  /// In ja, this message translates to:
  /// **'メニュー＆テキストフォント'**
  String get fontMenuLabel;

  /// No description provided for @menuFontSizeTitle.
  ///
  /// In ja, this message translates to:
  /// **'メニュー＆テキストフォントサイズ'**
  String get menuFontSizeTitle;

  /// No description provided for @menuFontSizeDesc.
  ///
  /// In ja, this message translates to:
  /// **'インベントリ、メニュー、ヘルプ、データベース、ガイドブック、終了時ハイライト等に適用されます'**
  String get menuFontSizeDesc;

  /// No description provided for @fontUiLabel.
  ///
  /// In ja, this message translates to:
  /// **'UI＆コントローラフォント'**
  String get fontUiLabel;

  /// No description provided for @uiFontScaleTitle.
  ///
  /// In ja, this message translates to:
  /// **'UI全体拡大倍率'**
  String get uiFontScaleTitle;

  /// No description provided for @uiFontScaleDesc.
  ///
  /// In ja, this message translates to:
  /// **'設定画面、メニュー外のUI・確認ダイアログ等の文字倍率を変更します（仮想コントローラ除く）'**
  String get uiFontScaleDesc;

  /// No description provided for @fontSizePtLabel.
  ///
  /// In ja, this message translates to:
  /// **'現在: {size} pt'**
  String fontSizePtLabel(String size);

  /// No description provided for @uiScaleLabel.
  ///
  /// In ja, this message translates to:
  /// **'現在: {scale}x'**
  String uiScaleLabel(String scale);

  /// No description provided for @fontAsciiScale.
  ///
  /// In ja, this message translates to:
  /// **'アスキーマップ表示倍率'**
  String get fontAsciiScale;

  /// No description provided for @fontAddCustom.
  ///
  /// In ja, this message translates to:
  /// **'外部フォントを追加 (.ttf / .otf / .woff)'**
  String get fontAddCustom;

  /// No description provided for @fontDeleteCustom.
  ///
  /// In ja, this message translates to:
  /// **'外部フォントの管理・削除'**
  String get fontDeleteCustom;

  /// No description provided for @fontImportSuccess.
  ///
  /// In ja, this message translates to:
  /// **'フォント「{name}」をインポートしました'**
  String fontImportSuccess(String name);

  /// No description provided for @fontImportFailed.
  ///
  /// In ja, this message translates to:
  /// **'フォントのインポートに失敗しました: {error}'**
  String fontImportFailed(String error);

  /// No description provided for @fontDeleteConfirm.
  ///
  /// In ja, this message translates to:
  /// **'フォント「{name}」を削除しますか？'**
  String fontDeleteConfirm(String name);

  /// No description provided for @fontNoCustomFonts.
  ///
  /// In ja, this message translates to:
  /// **'追加された外部フォントはありません'**
  String get fontNoCustomFonts;

  /// No description provided for @tilesetAddCustom.
  ///
  /// In ja, this message translates to:
  /// **'外部タイルセットを追加 (.png / .webp / .bmp)'**
  String get tilesetAddCustom;

  /// No description provided for @tilesetDeleteCustom.
  ///
  /// In ja, this message translates to:
  /// **'外部タイルセットの管理・削除'**
  String get tilesetDeleteCustom;

  /// No description provided for @tilesetImportSuccess.
  ///
  /// In ja, this message translates to:
  /// **'タイルセット「{name}」({size}) をインポートしました'**
  String tilesetImportSuccess(String name, String size);

  /// No description provided for @tilesetImportFailed.
  ///
  /// In ja, this message translates to:
  /// **'タイルセットのインポートに失敗しました: {error}'**
  String tilesetImportFailed(String error);

  /// No description provided for @tilesetDeleteConfirm.
  ///
  /// In ja, this message translates to:
  /// **'タイルセット「{name}」を削除しますか？'**
  String tilesetDeleteConfirm(String name);

  /// No description provided for @tilesetNoCustomTilesets.
  ///
  /// In ja, this message translates to:
  /// **'追加された外部タイルセットはありません'**
  String get tilesetNoCustomTilesets;

  /// No description provided for @tilesetCustomBadge.
  ///
  /// In ja, this message translates to:
  /// **'カスタム'**
  String get tilesetCustomBadge;

  /// No description provided for @tilesetSizeLabel.
  ///
  /// In ja, this message translates to:
  /// **'サイズ: {width}x{height}'**
  String tilesetSizeLabel(int width, int height);

  /// No description provided for @tilesetAspectLabel.
  ///
  /// In ja, this message translates to:
  /// **'比率: {aspect}'**
  String tilesetAspectLabel(String aspect);

  /// No description provided for @tilesetLicenseLabel.
  ///
  /// In ja, this message translates to:
  /// **'ライセンス: {license}'**
  String tilesetLicenseLabel(String license);

  /// No description provided for @tilesetTransparencyModifiedBadge.
  ///
  /// In ja, this message translates to:
  /// **'背景透過化済み'**
  String get tilesetTransparencyModifiedBadge;

  /// No description provided for @delete.
  ///
  /// In ja, this message translates to:
  /// **'削除'**
  String get delete;

  /// No description provided for @cameraFollowMode.
  ///
  /// In ja, this message translates to:
  /// **'カメラ追従モード'**
  String get cameraFollowMode;

  /// No description provided for @cameraModeCenter.
  ///
  /// In ja, this message translates to:
  /// **'常時センタリング (主人公追従)'**
  String get cameraModeCenter;

  /// No description provided for @cameraModeFixed.
  ///
  /// In ja, this message translates to:
  /// **'マップ固定 (PC版スタイル・端スクロール)'**
  String get cameraModeFixed;

  /// No description provided for @scrollMargin.
  ///
  /// In ja, this message translates to:
  /// **'スクロールマージン'**
  String get scrollMargin;

  /// No description provided for @scrollMarginDesc.
  ///
  /// In ja, this message translates to:
  /// **'画面端からこのマス数に近づくとスクロール'**
  String get scrollMarginDesc;

  /// No description provided for @scrollAmount.
  ///
  /// In ja, this message translates to:
  /// **'スクロール量'**
  String get scrollAmount;

  /// No description provided for @scrollAmountDesc.
  ///
  /// In ja, this message translates to:
  /// **'端に達したときに追加でスクロールするマス数'**
  String get scrollAmountDesc;

  /// No description provided for @cameraScrollOnlyFixed.
  ///
  /// In ja, this message translates to:
  /// **'※マップ固定モード選択時のみ有効'**
  String get cameraScrollOnlyFixed;

  /// No description provided for @msgInsetMode.
  ///
  /// In ja, this message translates to:
  /// **'メッセージ余白の確保'**
  String get msgInsetMode;

  /// No description provided for @msgInsetModeDesc.
  ///
  /// In ja, this message translates to:
  /// **'メッセージ領域分の余白をマップ端から確保し、主人公の潜り込みを防ぎます'**
  String get msgInsetModeDesc;

  /// No description provided for @msgInsetModeAuto.
  ///
  /// In ja, this message translates to:
  /// **'縦長画面でON (推奨)'**
  String get msgInsetModeAuto;

  /// No description provided for @msgInsetModeAlwaysOn.
  ///
  /// In ja, this message translates to:
  /// **'常にON'**
  String get msgInsetModeAlwaysOn;

  /// No description provided for @msgInsetModeAlwaysOff.
  ///
  /// In ja, this message translates to:
  /// **'常にOFF'**
  String get msgInsetModeAlwaysOff;

  /// No description provided for @msgAvoidFlip.
  ///
  /// In ja, this message translates to:
  /// **'メッセージ位置の自動反転'**
  String get msgAvoidFlip;

  /// No description provided for @msgAvoidFlipDesc.
  ///
  /// In ja, this message translates to:
  /// **'主人公と重なった際に反対側へ自動で退避します'**
  String get msgAvoidFlipDesc;

  /// No description provided for @optAdFeaturesTitle.
  ///
  /// In ja, this message translates to:
  /// **'広告付き機能の利用'**
  String get optAdFeaturesTitle;

  /// No description provided for @optAdFeaturesSub.
  ///
  /// In ja, this message translates to:
  /// **'広告を含む追加機能の有効/無効を切り替えます'**
  String get optAdFeaturesSub;

  /// No description provided for @optAdFeatureNewLevelRestTitle.
  ///
  /// In ja, this message translates to:
  /// **'新階層到達時のHP/Pw回復確認'**
  String get optAdFeatureNewLevelRestTitle;

  /// No description provided for @optAdFeatureNewLevelRestSub.
  ///
  /// In ja, this message translates to:
  /// **'新しい階層到達時に広告視聴で休息するか確認します'**
  String get optAdFeatureNewLevelRestSub;

  /// No description provided for @optAdFeatureExitHighlightTitle.
  ///
  /// In ja, this message translates to:
  /// **'ゲーム終了時のハイライト表示'**
  String get optAdFeatureExitHighlightTitle;

  /// No description provided for @optAdFeatureExitHighlightSub.
  ///
  /// In ja, this message translates to:
  /// **'ゲーム終了時に今回の冒険のハイライトを表示します'**
  String get optAdFeatureExitHighlightSub;

  /// No description provided for @gameEndDialogTitle.
  ///
  /// In ja, this message translates to:
  /// **'ゲーム終了'**
  String get gameEndDialogTitle;

  /// No description provided for @usePhysicalKeyboardNotation.
  ///
  /// In ja, this message translates to:
  /// **'ボタンに割り当てキーを表示'**
  String get usePhysicalKeyboardNotation;

  /// No description provided for @usePhysicalKeyboardNotationSub.
  ///
  /// In ja, this message translates to:
  /// **'各種ボタンに割り当てキー（y:、n:、Esc:等）を表示します（操作ヘルプは設定に関わらずF1またはM-h (Alt-h)で表示可能）'**
  String get usePhysicalKeyboardNotationSub;

  /// No description provided for @statusFontSize.
  ///
  /// In ja, this message translates to:
  /// **'フォントサイズ'**
  String get statusFontSize;

  /// No description provided for @statusFontSizeLabel.
  ///
  /// In ja, this message translates to:
  /// **'現在: {size} pt'**
  String statusFontSizeLabel(Object size);

  /// No description provided for @statusLineLayoutTitle.
  ///
  /// In ja, this message translates to:
  /// **'ステータス行数・構成'**
  String get statusLineLayoutTitle;

  /// No description provided for @statusLineLayoutSub.
  ///
  /// In ja, this message translates to:
  /// **'1行〜3行の表示構成を選択します（超コンパクトは最小項目のみ表示）'**
  String get statusLineLayoutSub;

  /// No description provided for @statusLineLayoutCompact1.
  ///
  /// In ja, this message translates to:
  /// **'1行（超コンパクト）'**
  String get statusLineLayoutCompact1;

  /// No description provided for @statusLineLayoutSingleAll.
  ///
  /// In ja, this message translates to:
  /// **'1行（全項目を1行表示）'**
  String get statusLineLayoutSingleAll;

  /// No description provided for @statusLineLayoutTwo.
  ///
  /// In ja, this message translates to:
  /// **'2行（標準）'**
  String get statusLineLayoutTwo;

  /// No description provided for @statusLineLayoutThree.
  ///
  /// In ja, this message translates to:
  /// **'3行（拡張）'**
  String get statusLineLayoutThree;

  /// No description provided for @optWeaponstatus.
  ///
  /// In ja, this message translates to:
  /// **'装備武器表示 (weaponstatus)'**
  String get optWeaponstatus;

  /// No description provided for @weaponstatusSub.
  ///
  /// In ja, this message translates to:
  /// **'装備中の武器種別をステータス欄に表示します（タップまたは長押しで装備一覧）'**
  String get weaponstatusSub;

  /// No description provided for @optArmorstatus.
  ///
  /// In ja, this message translates to:
  /// **'装備防具表示 (armorstatus)'**
  String get optArmorstatus;

  /// No description provided for @armorstatusSub.
  ///
  /// In ja, this message translates to:
  /// **'装備中の防具要約をステータス欄に表示します（タップまたは長押しで装備一覧）'**
  String get armorstatusSub;

  /// No description provided for @optTerrainstatus.
  ///
  /// In ja, this message translates to:
  /// **'足元地形表示 (terrainstatus)'**
  String get optTerrainstatus;

  /// No description provided for @terrainstatusSub.
  ///
  /// In ja, this message translates to:
  /// **'現在立っている場所の地形名をステータス欄に表示します'**
  String get terrainstatusSub;

  /// No description provided for @statusSingleAllNote.
  ///
  /// In ja, this message translates to:
  /// **'※「1行（全項目を1行表示）」は項目が多いため、「可変高さ」表示または横長画面での利用を推奨します'**
  String get statusSingleAllNote;

  /// No description provided for @statusCompactHiddenHint.
  ///
  /// In ja, this message translates to:
  /// **'※「1行（超コンパクト）」選択中は表示されません'**
  String get statusCompactHiddenHint;

  /// No description provided for @optPermInvent.
  ///
  /// In ja, this message translates to:
  /// **'常時表示インベントリ (perm_invent)'**
  String get optPermInvent;

  /// No description provided for @permInventSub.
  ///
  /// In ja, this message translates to:
  /// **'横長画面で持ち物一覧を画面端に分割表示します（縦長画面では自動非表示）'**
  String get permInventSub;

  /// No description provided for @permInventPosition.
  ///
  /// In ja, this message translates to:
  /// **'常時表示インベントリの配置'**
  String get permInventPosition;

  /// No description provided for @permInventPosRight.
  ///
  /// In ja, this message translates to:
  /// **'右側'**
  String get permInventPosRight;

  /// No description provided for @permInventPosLeft.
  ///
  /// In ja, this message translates to:
  /// **'左側'**
  String get permInventPosLeft;

  /// No description provided for @permInventWidth.
  ///
  /// In ja, this message translates to:
  /// **'常時表示インベントリの幅'**
  String get permInventWidth;

  /// No description provided for @permInventWidthSub.
  ///
  /// In ja, this message translates to:
  /// **'横長画面に対する表示幅の割合（画面が狭い場合は自動で縮小・非表示になります）'**
  String get permInventWidthSub;

  /// No description provided for @permInventTitle.
  ///
  /// In ja, this message translates to:
  /// **'持ち物'**
  String get permInventTitle;

  /// No description provided for @permInventScrollModeHint.
  ///
  /// In ja, this message translates to:
  /// **'操作中 (a-z:アイテム / ↑↓/PgUp/PgDn/Space/Enter/Esc)'**
  String get permInventScrollModeHint;

  /// No description provided for @permInventEmpty.
  ///
  /// In ja, this message translates to:
  /// **'何も持っていない'**
  String get permInventEmpty;

  /// No description provided for @fontPermInventLabel.
  ///
  /// In ja, this message translates to:
  /// **'常時表示インベントリ'**
  String get fontPermInventLabel;

  /// No description provided for @permInventFontSizeTitle.
  ///
  /// In ja, this message translates to:
  /// **'常時表示インベントリフォントサイズ'**
  String get permInventFontSizeTitle;

  /// No description provided for @permInventFontSizeDesc.
  ///
  /// In ja, this message translates to:
  /// **'横長画面の常時表示インベントリパネルの文字サイズを調整します。'**
  String get permInventFontSizeDesc;

  /// No description provided for @mapAnimationEnabled.
  ///
  /// In ja, this message translates to:
  /// **'アニメーション'**
  String get mapAnimationEnabled;

  /// No description provided for @mapAnimationEnabledDesc.
  ///
  /// In ja, this message translates to:
  /// **'主人公やモンスターの移動・戦闘・カメラ追従を滑らかに表示します（操作を待たずに即応します）'**
  String get mapAnimationEnabledDesc;

  /// No description provided for @mapAnimationSpeed.
  ///
  /// In ja, this message translates to:
  /// **'アニメーション速度'**
  String get mapAnimationSpeed;

  /// No description provided for @mapAnimationSpeedDesc.
  ///
  /// In ja, this message translates to:
  /// **'移動や戦闘アニメーションの再生速度を選択します'**
  String get mapAnimationSpeedDesc;

  /// No description provided for @mapAnimationSpeedOnlyEnabled.
  ///
  /// In ja, this message translates to:
  /// **'※「アニメーション」がONのときのみ設定可能です'**
  String get mapAnimationSpeedOnlyEnabled;

  /// No description provided for @mapAnimationSpeedFast.
  ///
  /// In ja, this message translates to:
  /// **'速い'**
  String get mapAnimationSpeedFast;

  /// No description provided for @mapAnimationSpeedNormal.
  ///
  /// In ja, this message translates to:
  /// **'標準'**
  String get mapAnimationSpeedNormal;

  /// No description provided for @mapAnimationSpeedSlow.
  ///
  /// In ja, this message translates to:
  /// **'遅い'**
  String get mapAnimationSpeedSlow;

  /// No description provided for @floatingTextEnabled.
  ///
  /// In ja, this message translates to:
  /// **'フローティングテキスト'**
  String get floatingTextEnabled;

  /// No description provided for @floatingTextEnabledDesc.
  ///
  /// In ja, this message translates to:
  /// **'ダメージ・ミス・回復・状態変化などをマップ上にポップアップ表示します（「アニメーション」設定とは独立して切替可能）'**
  String get floatingTextEnabledDesc;

  /// No description provided for @ageGateVerificationTitle.
  ///
  /// In ja, this message translates to:
  /// **'年齢確認が必要です'**
  String get ageGateVerificationTitle;

  /// No description provided for @ageGateVerificationBody.
  ///
  /// In ja, this message translates to:
  /// **'お住まいの地域の法令により、このアプリを利用するには Google Play ストアで年齢確認を完了する必要があります。Google Play ストアで設定を確認した後、アプリを再起動してください。'**
  String get ageGateVerificationBody;

  /// No description provided for @ageGateParentalTitle.
  ///
  /// In ja, this message translates to:
  /// **'保護者の承認が必要です'**
  String get ageGateParentalTitle;

  /// No description provided for @ageGateParentalBody.
  ///
  /// In ja, this message translates to:
  /// **'保護者の承認が確認できないため、現在このアプリを利用できません。保護者の承認が完了した後、再度アプリを起動してください。'**
  String get ageGateParentalBody;

  /// No description provided for @ageGateOpenPlayStore.
  ///
  /// In ja, this message translates to:
  /// **'Google Play を開く'**
  String get ageGateOpenPlayStore;

  /// No description provided for @ageGateExitApp.
  ///
  /// In ja, this message translates to:
  /// **'アプリを終了'**
  String get ageGateExitApp;

  /// No description provided for @screenGroupCamera.
  ///
  /// In ja, this message translates to:
  /// **'カメラ・スクロール'**
  String get screenGroupCamera;

  /// No description provided for @screenGroupPermInvent.
  ///
  /// In ja, this message translates to:
  /// **'常時表示インベントリ'**
  String get screenGroupPermInvent;

  /// No description provided for @screenGroupAnimation.
  ///
  /// In ja, this message translates to:
  /// **'アニメーション・演出'**
  String get screenGroupAnimation;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ja'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ja':
      return AppLocalizationsJa();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
