// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'DartHack';

  @override
  String get selectLanguage => '言語選択';

  @override
  String get japanese => '日本語';

  @override
  String get english => 'English';

  @override
  String get startGame => 'ゲーム開始';

  @override
  String get settings => '設定';

  @override
  String get guidebookTooltip => 'ガイドブック';

  @override
  String get settingsTooltip => 'ゲーム設定';

  @override
  String get preparingAssets => 'アセットを準備中...';

  @override
  String get startAdventure => '冒険を始める';

  @override
  String get drawerTitle => 'DartHack メニュー';

  @override
  String get menuExtCmds => '拡張コマンド一覧';

  @override
  String get menuGuidebook => 'ガイドブック';

  @override
  String get menuSettings => 'ゲーム設定';

  @override
  String get menuFullMap => '全画面マップ表示';

  @override
  String get menuMsgHistory => 'メッセージ履歴';

  @override
  String get menuSaveQuit => 'セーブして終了';

  @override
  String get menuQuitWithoutSave => 'セーブせず終了 (放棄)';

  @override
  String get confirmQuitTitle => 'セーブせず終了';

  @override
  String get confirmQuitMsg => '現在の進行状況は保存されません。本当に終了しますか？';

  @override
  String get cancel => 'キャンセル';

  @override
  String get confirm => '決定';

  @override
  String get confirmTitle => '確認';

  @override
  String get history => '履歴';

  @override
  String get quit => '終了';

  @override
  String get scoreboard => 'スコアボード';

  @override
  String get readGuidebook => 'ガイドブックを読む';

  @override
  String get showHelp => 'ヘルプを表示 (?)';

  @override
  String get dbSearch => 'データベース検索(/?)';

  @override
  String get gameOptions => 'オプション設定(O)';

  @override
  String get showFullMap => '全体地図を表示 (M-z)';

  @override
  String get hideKeyboard => '操作ボタンを非表示';

  @override
  String get showKeyboard => '操作ボタンを表示';

  @override
  String get openSettings => 'ゲーム設定を開く';

  @override
  String get secStatusTitle => 'ステータス領域設定';

  @override
  String get secStatusSub => 'ゲーム画面のステータス領域の表示を切替えます';

  @override
  String get secScreenTitle => '画面表示設定';

  @override
  String get secScreenSub => '画面モードやカメラ追従方法を設定します';

  @override
  String get screenMode => '画面モード選択';

  @override
  String get screenModeNormal => '通常';

  @override
  String get screenModeImmersive => 'イマーシブ';

  @override
  String get statusDisplayMode => 'ステータス領域表示モード';

  @override
  String get statusModeAuto => '自動縮小フィット';

  @override
  String get statusModeVariable => '領域の可変高さ';

  @override
  String get secTilesetTitle => 'タイル／シンボル設定';

  @override
  String get useTiles => 'タイル表示を使用';

  @override
  String get useTilesSub => '無効時はアスキー（文字）マップになります';

  @override
  String get tilesetSelect => 'タイルセット選択';

  @override
  String get secControllerTitle => '操作コントローラ設定';

  @override
  String get controllerMode => '操作モード';

  @override
  String get modePad => '仮想パッド (D-Pad)';

  @override
  String get modeKeyboard => 'フルキーボード';

  @override
  String get layoutPattern => 'レイアウトパターン';

  @override
  String get layoutPattern1 => 'パターン1';

  @override
  String get layoutPattern2 => 'パターン2';

  @override
  String get swapPadSide => 'パッドの左右反転';

  @override
  String get swapPadSideSub => 'D-Padとショートカットパッドの配置を入れ替えます';

  @override
  String get dpadScale => 'D-Padの表示サイズ';

  @override
  String get shortcutPadScale => 'ショートカットパッドの表示サイズ';

  @override
  String get cmdPanelScale => 'コマンドパネルの表示サイズ';

  @override
  String get padOpacity => 'コントローラの透過度';

  @override
  String get dpadLongPressMode => 'D-Pad長押し動作';

  @override
  String get mapTapTravelMode => 'マップタップ移動';

  @override
  String get tapModeAlways => '常時有効 (1タップ移動)';

  @override
  String get tapModeDouble => 'ダブルタップのみ';

  @override
  String get tapModeOff => '無効';

  @override
  String get secMsgTitle => 'メッセージ領域設定';

  @override
  String get msgLineCount => '表示行数';

  @override
  String get msgOpacity => '背景透過度';

  @override
  String get msgFontSize => 'フォントサイズ';

  @override
  String get secKeyTitle => '物理キー割り当て';

  @override
  String get keyVolUp => '音量(+)キー';

  @override
  String get keyVolDown => '音量(-)キー';

  @override
  String get keyBack => '戻るキー/ジェスチャー';

  @override
  String get keyActionNone => 'なし';

  @override
  String get keyActionEsc => 'キャンセル (ESC)';

  @override
  String get keyActionSpace => '決定/次へ (Space)';

  @override
  String get keyActionMenu => 'メニュー表示';

  @override
  String get secShortcutTitle => 'ショートカット編集';

  @override
  String get secCmdPanelTitle => 'カスタムコマンドパネル編集';

  @override
  String get secDefaultsTitle => 'defaults.nh 直接編集';

  @override
  String get secDefaultsSub => 'NetHackの構成設定ファイルをテキストエディタで編集します';

  @override
  String get secGameOptTitle => 'ゲームオプション (defaults.nh)';

  @override
  String get optTutorial => 'チュートリアルモード';

  @override
  String get optAutopickup => '自動拾い (autopickup)';

  @override
  String get optPickupTypes => '自動拾い対象タイプ';

  @override
  String get optTime => '経過ターン表示 (time)';

  @override
  String get optShowexp => '経験値表示 (showexp)';

  @override
  String get optPriceQuotes => '鑑定価格表示 (price_quotes)';

  @override
  String get optHitpointbar => 'HPバー表示 (hitpointbar)';

  @override
  String get optHiliteStatus => 'ステータス強調 (hilite_status)';

  @override
  String get optMenucolor => 'メニューカラー (menucolor)';

  @override
  String get optCmdassist => '操作アシスト (cmdassist)';

  @override
  String get optSafeWait => '隣接敵がいる際の誤待機防止 (safe_wait)';

  @override
  String get optAutoquiver => '射撃時の矢弾自動装填 (autoquiver)';

  @override
  String get optName => 'プレイヤー名 (name)';

  @override
  String get optDogname => '犬の名前 (dogname)';

  @override
  String get optCatname => '猫の名前 (catname)';

  @override
  String get optHorsename => '馬の名前 (horsename)';

  @override
  String get optFruit => '果物の名前 (fruit)';

  @override
  String get resetDefaults => '設定を初期状態にリセット';

  @override
  String get resetDefaultsConfirm => 'すべての設定を初期値に戻しますか？';

  @override
  String get ok => 'OK';

  @override
  String get yes => 'はい';

  @override
  String get no => 'いいえ';

  @override
  String get close => '閉じる';

  @override
  String get search => '検索';

  @override
  String get clear => 'クリア';

  @override
  String get enterNamePrompt => 'プレイヤー名を入力してください';

  @override
  String get enterTextPrompt => 'テキストを入力してください';

  @override
  String get selectQuantity => '個数を指定';

  @override
  String get all => 'すべて';

  @override
  String get count => '個';

  @override
  String get guidebookTitle => 'NetHack ガイドブック';

  @override
  String get fullMapTitle => 'ダンジョン全体マップ';

  @override
  String get msgHistoryTitle => 'メッセージ履歴';

  @override
  String get tombstoneRIP => '冥福を祈る';

  @override
  String get keyboardTitle => 'NetHack キーボード';

  @override
  String get dpadNormal => '通常移動';

  @override
  String get dpadUpper => '走る (Shift)';

  @override
  String get dpadGLower => '指定移動 (g)';

  @override
  String get dpadGUpper => '走って指定移動 (G)';

  @override
  String get dpadCtrl => '制御入力 (Ctrl)';

  @override
  String get dpadMCmd => 'メタキー (Meta/Alt)';

  @override
  String get dpadFCmd => 'ファイト/攻撃 (F)';

  @override
  String get whoAreYou => 'お名前は？';

  @override
  String get savedGames => '既存のセーブデータ:';

  @override
  String get playMode => 'プレイモード:';

  @override
  String get playModeNormal => '通常';

  @override
  String get playModeExplore => '探索';

  @override
  String get playModeWizard => 'ウィザード';

  @override
  String get modeDescNormal =>
      '🏆 通常のスコアアタック・標準プレイ用。死亡するとゲームオーバーになります。初めての方や練習には「探索」モードがおすすめです。';

  @override
  String get modeDescExplore => '🔍 死亡時に復活を選択できる練習用モード。スコアはハイスコア一覧に記録されません。';

  @override
  String get modeDescWizard =>
      '🧙 デバッグ・検証用モード。任意のアイテム生成や無敵化コマンドなどのデバッグ機能が使用できます（名前は wizard に固定）。';

  @override
  String bytesCount(Object count, Object max) {
    return '$count / $max バイト';
  }

  @override
  String nameTooLong(Object max) {
    return '名前が長すぎます。$max バイト以内で入力してください。';
  }

  @override
  String get enterText => 'テキストを入力してください';

  @override
  String get selectExtCmd => '拡張コマンドの選択:';

  @override
  String get filterCmds => 'コマンドを絞り込み...';

  @override
  String get selectAll => '.:全選択';

  @override
  String get deselectAll => '-:選択解除';

  @override
  String get invertAll => '@:選択反転';

  @override
  String get howMany => '個数を選択してください';

  @override
  String get runHighlights => '【今回のハイライト】';

  @override
  String get recallingMemories => 'ダンジョンの記憶を辿っています...';

  @override
  String get none => 'なし';

  @override
  String entriesCount(Object count) {
    return '$count件';
  }

  @override
  String get noMsgHistory => 'メッセージ履歴はありません';

  @override
  String get fullLevelMap => '階層の全体地図';

  @override
  String get pinchToZoom => 'ピンチ操作でズームイン/ズームアウトが可能です';

  @override
  String get fullMapHint => 'ピンチで拡大縮小・長押しでその地点へカメラ移動';

  @override
  String editShortcutTitle(Object name) {
    return '$name を編集';
  }

  @override
  String get shortcutHint => '例: i, d, #terrain, #herecmdmenu 等';

  @override
  String get shortcutHelper => '#で始まるものは拡張コマンドとして入力送信されます';

  @override
  String get searchCmdOrDesc => 'コマンド名や説明で検索...';

  @override
  String get noCmdFound => '見つかりませんでした';

  @override
  String get detailedSettings => '詳細ゲーム設定';

  @override
  String get secUILayoutTitle => 'UI配置カスタマイズ';

  @override
  String get secUILayoutSub => '画面レイアウトのパターンを選択します';

  @override
  String get layoutPatternLabel => 'レイアウトパターン';

  @override
  String get layoutPatternDesc1 => 'ステータス・メッセージ: 上部 / 移動パッド・ショートカット: 下部';

  @override
  String get layoutPatternDesc2 => 'ステータス・メッセージ: 下部 / 移動パッド・ショートカット: 上部';

  @override
  String get swapPadSideTitle => '移動パッドとショートカットの左右を入れ替える';

  @override
  String get swapPadSideDesc => '移動パッドを右側、ショートカットボタンを左側に配置します';

  @override
  String get menuButtonPos => '半透明メニューボタンの配置位置';

  @override
  String get mapButtonPos => '半透明地図ボタンの配置位置';

  @override
  String get hideWithControlsGroupTitle => '操作ボタン非表示時の連動設定';

  @override
  String get hideWithControlsGroupDesc => '操作ボタンを非表示にした際、同時に非表示にするUI要素を選択します';

  @override
  String get hideMsgWithControlsTitle => 'メッセージ領域を合わせて非表示';

  @override
  String get hideMsgWithControlsDesc => '操作ボタン非表示時にメッセージ表示領域も非表示にします';

  @override
  String get hideMapBtnWithControlsTitle => '全体マップボタンを合わせて非表示';

  @override
  String get hideMapBtnWithControlsDesc => '操作ボタン非表示時に全体マップボタンも非表示にします';

  @override
  String get hideMenuBtnWithControlsTitle => 'メニューボタンを合わせて非表示';

  @override
  String get hideMenuBtnWithControlsDesc => '操作ボタン非表示時に半透明メニューボタンも非表示にします';

  @override
  String get hideMenuBtnNotice =>
      '注意: メニューボタンを非表示にしても、画面端からのスワイプ（または戻るボタン/ジェスチャー）でいつでもドロワーメニューを開くことができます。';

  @override
  String get hideMenuBtnConfirmTitle => 'メニューボタンの非表示について';

  @override
  String get hideMenuBtnConfirmMsg =>
      'メニューボタンを非表示にすると画面上からボタンが消えます。\nドロワーメニューを開くには、画面端からのスワイプ操作を行うか、端末の「戻る」ボタン（Backジェスチャー）を押したときに表示されるダイアログの「メニューを開く」を使用してください。\n\nこの設定を有効にしますか？';

  @override
  String get openMenu => 'メニューを開く';

  @override
  String get posTopLeft => '左上';

  @override
  String get posTopRight => '右上';

  @override
  String get posLeftEdge => '左端(中央)';

  @override
  String get posRightEdge => '右端(中央)';

  @override
  String get posBottomLeft => '左下';

  @override
  String get posBottomRight => '右下';

  @override
  String get posTop => '上部';

  @override
  String get posBottom => '下部';

  @override
  String get posLeft => '左側 (スワイプ可)';

  @override
  String get posRight => '右側 (スワイプ可)';

  @override
  String get padOpacityTitle => 'ボタン不透明度';

  @override
  String get dpadScaleTitle => '移動ボタンサイズ倍率';

  @override
  String get dpadScaleLabel => '移動';

  @override
  String get dpadLongPressTitle => '移動パッド長押し時の移動モード';

  @override
  String get dpadModeNormal => '標準: 1マス移動';

  @override
  String get dpadModeUpper => '大文字: 障害物までダッシュ';

  @override
  String get dpadModeGLower => 'g: 発見まで移動';

  @override
  String get dpadModeGUpper => 'G: 発見まで移動(分岐無視)';

  @override
  String get dpadModeCtrl => '^(Ctrl): 直進(分岐無視)';

  @override
  String get dpadModeMCmd => 'm: 拾わずに移動';

  @override
  String get dpadModeFCmd => 'F: 強制攻撃';

  @override
  String get mapTapTravelTitle => '離れたマスのタップ時動作';

  @override
  String get mapTapTravelSub => '左クリックも指タップと同じ設定で動作します';

  @override
  String get mapTapMenu => 'メニュー表示（移動・記号確認）';

  @override
  String get mapTapAlways => '即時移動（常に有効）';

  @override
  String get mapTapAfterScroll => '即時移動（スクロール・ズーム直後のみ）';

  @override
  String get mapTapDisabled => '無効';

  @override
  String get mouseSettingsHeader => 'マウス動作設定(マウス接続時)';

  @override
  String get mouseRightClickTitle => '右クリック時の動作';

  @override
  String get mouseMiddleClickTitle => '中ボタン（ホイールクリック）の動作';

  @override
  String get mouseWheelTitle => 'マウスホイールの動作';

  @override
  String get mouseBtnMenu => 'メニュー表示（全地点）';

  @override
  String get mouseBtnSmart => 'スマート移動（安全確認付き・タップ標準）';

  @override
  String get mouseBtnAction => '直接アクション（確認なしで即時実行）';

  @override
  String get mouseBtnDisabled => '無効';

  @override
  String get mouseWheelZoom => 'マップの拡大・縮小（ズーム）';

  @override
  String get mouseWheelScroll => 'マップのスクロール移動';

  @override
  String get mouseWheelDisabled => '無効';

  @override
  String get shortcutPadScaleTitle => 'ショートカットボタンサイズ倍率';

  @override
  String get shortcutPadScaleLabel => 'ショートカット';

  @override
  String get cmdPanelScaleTitle => 'コマンドパネルサイズ倍率';

  @override
  String get cmdPanelScaleLabel => 'コマンドパネル';

  @override
  String get drawerPosTitle => 'メニュー(ドロワー)の引き出し位置';

  @override
  String appliedScale(Object scale) {
    return '適用倍率: $scale';
  }

  @override
  String get autoAdjustedScreen => '⚠ 画面幅により自動調整';

  @override
  String get secMsgSub => 'メッセージ領域の行数・透過度・フォントサイズ';

  @override
  String msgLineCountLabel(Object count) {
    return '現在: $count 行（最新メッセージを$count行表示）';
  }

  @override
  String msgOpacityLabel(Object percent) {
    return '現在: $percent%（0% = 完全透明 / 100% = 不透明）';
  }

  @override
  String msgFontSizeLabel(Object size) {
    return '現在: $size pt';
  }

  @override
  String get preview => 'プレビュー';

  @override
  String get msgSampleText => 'メッセージのサンプルテキストです。\nWelcome to NetHackJP!';

  @override
  String get secKeySub => '音量ボタンや戻るキーにゲームコマンドを割り当てます';

  @override
  String get keyVolUpTitle => '音量アップキー';

  @override
  String get keyVolDownTitle => '音量ダウンキー';

  @override
  String get keyBackTitle => '戻るボタン';

  @override
  String get volActNone => '機能なし (通常音量変化)';

  @override
  String get volActEnter => '決定 (Enter)';

  @override
  String get volActSpace => 'スペース';

  @override
  String get volActEsc => 'エスケープ (Esc)';

  @override
  String get volActInv => 'インベントリ (i)';

  @override
  String get volActSearch => '周囲の探索 (s)';

  @override
  String get volActRedraw => '画面再描画 (^R)';

  @override
  String get backActNone => '機能なし (通常通りアプリを閉じる)';

  @override
  String get backActEsc => 'エスケープ (Esc/ダイアログ閉じ)';

  @override
  String get backActInv => 'インベントリ (i)';

  @override
  String get backActSearch => '周囲の探索 (s)';

  @override
  String get backActWait => '待機する (.)';

  @override
  String get backActSave => 'セーブして終了する (S)';

  @override
  String get secShortcutSub => '3x3ショートカットパッドに割り当てるキーを設定';

  @override
  String get shortcutNotSet => '(未設定)';

  @override
  String shortcutLabelFormat(Object index, Object position) {
    return '$position ボタン ($index)';
  }

  @override
  String get shortcutBtnTL => '左上';

  @override
  String get shortcutBtnTC => '上中央';

  @override
  String get shortcutBtnTR => '右上';

  @override
  String get shortcutBtnML => '中段左';

  @override
  String get shortcutBtnMC => '中段中央';

  @override
  String get shortcutBtnMR => '中段右';

  @override
  String get shortcutBtnBL => '下段左';

  @override
  String get shortcutBtnBC => '下段中央';

  @override
  String get shortcutBtnBR => '下段右';

  @override
  String get secCmdPanelSub => 'ゲーム下部スワイプ対応のボタン群を管理';

  @override
  String get showPanelNamesTitle => 'パネル名を表示';

  @override
  String get showPanelNamesSub => '各パネル行の左端に名前バッジを表示';

  @override
  String get noButtons => '(ボタンなし)';

  @override
  String get addNewPanel => '新しいコマンドパネルを追加';

  @override
  String editPanelTitle(Object index) {
    return 'パネル $index を編集';
  }

  @override
  String get panelNameLabel => 'パネル名';

  @override
  String get cmdListLabel => 'ボタンコマンド一覧';

  @override
  String get cmdListHelper => 'スペース区切りでコマンドを入力してください';

  @override
  String get defaultPanelName => '標準';

  @override
  String get panelNameDefault => '標準';

  @override
  String get panelNameCombat => '戦闘';

  @override
  String get panelNameItems => '道具';

  @override
  String get panelNameInfo => '情報';

  @override
  String panelNName(Object index) {
    return 'パネル $index';
  }

  @override
  String get buttonDisplayModeTitle => 'ボタン表示形式';

  @override
  String get buttonDisplayModeSub => 'コマンドパネルおよびショートカットの表示文字を設定します';

  @override
  String get btnDisplayModeLabel => 'ラベルを表示';

  @override
  String get btnDisplayModeCmd => 'コマンドをそのまま表示';

  @override
  String get maxPanelsReached => 'コマンドパネルは最大7つまで作成できます';

  @override
  String get resetAllPanels => 'パネル設定をデフォルトに戻す';

  @override
  String get resetAllPanelsConfirmTitle => 'パネル設定のリセット';

  @override
  String get resetAllPanelsConfirmMsg =>
      'すべてのコマンドパネルを初期設定（4種類の特化パネル）に戻しますか？現在のカスタマイズは失われます。';

  @override
  String get resetAllShortcuts => 'ショートカットをデフォルトに戻す';

  @override
  String get resetAllShortcutsConfirmTitle => 'ショートカットのリセット';

  @override
  String get resetAllShortcutsConfirmMsg =>
      'すべてのショートカットボタンを初期設定（9個の頻出ボタン）に戻しますか？現在のカスタマイズは失われます。';

  @override
  String get btnLabelHelperDefault => '空にすると既定のラベル（未定義時はコマンド名）が表示されます';

  @override
  String get btnLabelHelperCommand => '空にするとコマンド名がそのまま表示されます';

  @override
  String get secGameRulesTitle => 'ゲームルール・プレイ設定 (defaults.nh)';

  @override
  String get secGameRulesSub => 'ゲーム本体の動作オプションを設定します（※反映には新規ゲームの開始が必要です）';

  @override
  String get tutorialModeTitle => 'チュートリアル動作モード';

  @override
  String get tutorialModeSub => 'ゲーム開始時のチュートリアル問いかけ・開始動作を設定します';

  @override
  String get tutorialAsk => '毎回確認する\n (標準)';

  @override
  String get tutorialAlways => '常に開始する\n (OPTIONS=tutorial)';

  @override
  String get tutorialNever => '常に通常プレイ\n (OPTIONS=!tutorial)';

  @override
  String get numberPadTitle => 'テンキー移動 (number_pad)';

  @override
  String get numberPadSub => 'テンキー（1-9）での移動やレイアウトを設定します';

  @override
  String get numPadOff => 'OFF (!number_pad)';

  @override
  String get numPadStandard => '1: 標準テンキー';

  @override
  String get numPadPCHack => '2: PC Hack互換';

  @override
  String get numPadPhone => '3: 電話配列';

  @override
  String get numPadPhonePCHack => '4: 電話+PC Hack';

  @override
  String get numPadGerman => '-1: ドイツ語配列';

  @override
  String get runmodeTitle => '走行時マップ更新 (runmode)';

  @override
  String get runmodeSub => '長距離移動や走行時のマップ画面更新頻度を設定します';

  @override
  String get runmodeWalk => '歩く (walk: 毎歩更新)';

  @override
  String get runmodeRun => '走る (run: 7歩ごと)';

  @override
  String get runmodeCrawl => '這う (crawl: 低速)';

  @override
  String get runmodeTeleport => 'テレポート (teleport: 完了時のみ)';

  @override
  String get autopickupSub => '足元のアイテムを自動的に拾います';

  @override
  String get pickupTypesTitle => '自動拾い対象のアイテム種別 (pickup_types)';

  @override
  String get pickupTypesAll => 'すべて拾う';

  @override
  String pickupTypesSymbols(Object symbols) {
    return '対象記号: $symbols';
  }

  @override
  String get pickupTypesDisabledNote => '※自動拾いが有効な場合のみ設定できます';

  @override
  String get timeSub => 'ステータス表示に行動ターン数を表示します';

  @override
  String get showexpSub => 'ステータス表示に獲得経験値を表示します';

  @override
  String get priceQuotesSub => '未識別オブジェクトに記憶済み価格情報を表示します';

  @override
  String get hitpointbarSub => '名前と職業の背景に現在のHP残量ゲージを表示します';

  @override
  String get hiliteStatusSub => 'HPや各種状態変化を色付きでハイライト表示します';

  @override
  String get menucolorSub => 'インベントリやダイアログの各項目を色付き表示します';

  @override
  String get cmdassistSub => '方向入力ミスや無効操作時に操作ヒントを表示します';

  @override
  String get safeWaitSub => '敵が隣接しているとき、待機(.)や捜索(s)の誤操作を防ぎます';

  @override
  String get autoquiverSub => '矢筒が空で射撃(f)したとき、適切な飛び道具を自動で装填します';

  @override
  String get nameSub => '主人公のデフォルト名 (name)';

  @override
  String get dognameSub => '犬の名前 (dogname)';

  @override
  String get catnameSub => '猫の名前 (catname)';

  @override
  String get horsenameSub => '馬の名前 (horsename)';

  @override
  String get fruitSub => '果物の名前 (fruit)';

  @override
  String get defaultUnspecified => 'デフォルト (未指定)';

  @override
  String get defaultSlimeMold => 'デフォルト (slime mold)';

  @override
  String get pickupTypesDialogTitle => '自動拾い対象アイテム';

  @override
  String get directInputLabel => '直接入力 (記号の羅列)';

  @override
  String get directInputHint => '例: \$\"=/!?+';

  @override
  String get directInputHelper => '拾いたいアイテムの記号を入力してください';

  @override
  String get toggleFromOptions => 'または選択肢からトグル選択:';

  @override
  String get save => '保存';

  @override
  String nameTooLongMaxBytes(Object maxBytes) {
    return '名前が長すぎます。$maxBytesバイト以内で入力してください。';
  }

  @override
  String textTooLongMaxBytes(Object maxBytes) {
    return '文字数が多すぎます。$maxBytesバイト以内で入力してください。';
  }

  @override
  String get hintEmptyDefault => '未指定の場合は空欄';

  @override
  String get itemGold => '金貨 (\$)';

  @override
  String get itemAmulet => '首飾り/アミュレット (\")';

  @override
  String get itemArmor => '防具 ([)';

  @override
  String get itemFood => '食料 (%)';

  @override
  String get itemScroll => '巻物 (?)';

  @override
  String get itemSpellbook => '呪文の書 (+)';

  @override
  String get itemWand => '杖 (/)';

  @override
  String get itemRing => '指輪 (=)';

  @override
  String get itemPotion => '薬 (!)';

  @override
  String get itemTool => '道具 (()';

  @override
  String get itemGem => '宝石 (*)';

  @override
  String get itemBall => '弾薬/コンポーネント (0)';

  @override
  String get itemWeapon => '武器 ()';

  @override
  String get itemOther => 'その他 (_)';

  @override
  String get secAdvancedTitle => '高度な設定';

  @override
  String get secOtherTitle => 'その他の設定';

  @override
  String get tombstoneModeTitle => '死亡時の墓表示モード';

  @override
  String get tombstoneModeImage => '画像表示';

  @override
  String get tombstoneModeText => 'テキスト表示';

  @override
  String get manualEditDefaults => 'defaults.nh を手動で編集';

  @override
  String get manualEditDefaultsSub =>
      '詳細なゲームオプションファイルを直接記述します（※反映には新規ゲームの開始が必要です）';

  @override
  String get exportSettings => '設定をエクスポート';

  @override
  String get exportSettingsSub => '現在の設定をJSON文字列でクリップボードにコピー';

  @override
  String get importSettings => '設定をインポート';

  @override
  String get importSettingsSub => 'クリップボードの設定JSONを読み込んで適用します';

  @override
  String get copiedJsonSuccess => '設定JSONをクリップボードにコピーしました。';

  @override
  String get noTextInClipboard => 'クリップボードにテキストがありません。';

  @override
  String get importedSuccess => '設定をインポートしました。';

  @override
  String get importErrorTitle => 'インポートエラー';

  @override
  String importErrorMsg(Object error) {
    return 'インポートに失敗しました。無効なJSONフォーマットです。\n$error';
  }

  @override
  String get secCreditsTitle => 'クレジット';

  @override
  String get creditsBody1 =>
      'DartHack は、NetHack のユーザーインターフェースをFlutter/Dart によって実装し、モバイルデバイス向けに遊びやすくしたものです。本アプリはオリジナルの NetHack をゲームコアとして使用していますが、NetHack 開発チーム（The NetHack DevTeam）とは一切関係ありません。';

  @override
  String get creditsBody2 =>
      '本アプリは NetHack General Public License (NGPL) に基づき配布されています。';

  @override
  String get creditsSourceCode => 'ソースコード公開先:';

  @override
  String get creditsCopiedUrl => 'URLをクリップボードにコピーしました';

  @override
  String get creditsBody3 => 'UI デザインの一部は、gurrhack の ForkFront を参考にしています。';

  @override
  String get creditsContributors => 'Contributors:';

  @override
  String get creditsContributorList =>
      '• @satokiyon\n• assisted by Gemini via Google Antigravity';

  @override
  String get creditsSupport => '開発者を支援:';

  @override
  String get soundCreditsButton => 'BGM・効果音';

  @override
  String get soundCreditsDialogTitle => 'BGM・効果音 クレジット';

  @override
  String get soundCreditsDialogDesc =>
      'DartHack で使用されているBGM・効果音の提供元およびライセンス一覧です。';

  @override
  String soundCreditsAuthor(Object name) {
    return '作者: $name';
  }

  @override
  String soundCreditsItemsCount(Object count) {
    return '$count件';
  }

  @override
  String get soundCreditsCopiedUrl => 'URLをクリップボードにコピーしました';

  @override
  String soundCreditsBgmList(Object count) {
    return '使用BGM一覧 ($count曲)';
  }

  @override
  String get soundCreditsPlay => '再生';

  @override
  String get soundCreditsStop => '停止';

  @override
  String get fontCreditsButton => 'フォント';

  @override
  String get fontCreditsDialogTitle => 'フォント ライセンス・クレジット';

  @override
  String get fontCreditsDialogDesc => 'DartHack に同梱されているフォントの著作者およびライセンス一覧です。';

  @override
  String fontCreditsAuthor(String name) {
    return '作者 / 著作権: $name';
  }

  @override
  String fontCreditsLicense(String license) {
    return 'ライセンス: $license';
  }

  @override
  String get fontCreditsCopiedUrl => 'URLをクリップボードにコピーしました';

  @override
  String get editDefaultsTitle => 'defaults.nh を編集';

  @override
  String get saveTooltip => '保存';

  @override
  String get defaultsSaved => 'defaults.nh を保存しました。';

  @override
  String get saveErrorTitle => '保存エラー';

  @override
  String saveErrorMsg(Object error) {
    return 'ファイルを保存できませんでした。\n$error';
  }

  @override
  String get discardChangesTitle => '変更の破棄';

  @override
  String get discardChangesMsg => '編集内容が保存されていません。破棄して戻りますか？';

  @override
  String get discard => '破棄';

  @override
  String get defaultsNotFound => 'defaults.nh が見つかりませんでした。';

  @override
  String fileReadError(Object error) {
    return 'ファイルの読み込みエラー: $error';
  }

  @override
  String get defaultsEditNotice => '※ defaults.nh の編集内容を反映するには新規ゲームの開始が必要です';

  @override
  String get enterOptionHint => 'オプションを入力してください...';

  @override
  String selectedCountLabel(Object selectedCount, Object maxCount) {
    return ' ($selectedCount個選択中 / $maxCount)';
  }

  @override
  String get resetAppSettingsTitle => 'UI・操作設定を初期値に戻す';

  @override
  String get resetAppSettingsSub => 'UI配置、操作パッド、メッセージ行数などをデフォルトに戻します';

  @override
  String get resetAppSettingsConfirm => 'UI・操作設定をデフォルトの初期値に戻しますか？';

  @override
  String get resetDefaultsFileTitle => 'defaults.nhを初期ファイルに戻す';

  @override
  String get resetDefaultsFileSub => 'defaults.nhファイルを初期のアセットファイルで上書きします';

  @override
  String get resetDefaultsFileConfirm =>
      'defaults.nhファイルを初期状態に戻しますか？既存のカスタム設定は上書きされます。';

  @override
  String get resetAppSettingsSuccess => 'UI・操作設定を初期値に戻しました。';

  @override
  String get resetDefaultsFileSuccess => 'defaults.nhを初期ファイルに戻しました。';

  @override
  String get btnResetConfirm => '初期化';

  @override
  String get btnCancel => 'キャンセル';

  @override
  String get anyKeyPromptTitle => 'キー機能の確認';

  @override
  String get anyKeyPromptSubtitle => '調べたいキーを入力するか、下から選択してください:';

  @override
  String get anyKeyPlaceholder => 'キーを入力...';

  @override
  String get searchAnotherKey => '他のキーを調べる';

  @override
  String get secSoundTitle => 'サウンド設定';

  @override
  String get secSoundSub => 'BGM、効果音、環境音のON/OFFおよび音量を設定します';

  @override
  String get soundMaster => 'サウンド全体';

  @override
  String get soundMasterSub => 'すべての音声出力を有効または無効にします';

  @override
  String get soundBgm => 'BGM';

  @override
  String get soundBgmVolume => 'BGM音量';

  @override
  String get soundSe => '効果音 (SE)';

  @override
  String get soundSeVolume => '効果音量';

  @override
  String get soundAmbience => '環境音';

  @override
  String get soundAmbienceVolume => '環境音量';

  @override
  String get secHardModeTitle => 'ハードモード・縛りプレイ設定 (defaults.nh)';

  @override
  String get secHardModeSub => '各種制限を課した上級者向けの挑戦プレイ設定（※反映には新規ゲームの開始が必要です）';

  @override
  String get optBlindTitle => '全盲縛り (blind)';

  @override
  String get optBlindSub => '生まれつき目が見えない状態で開始します';

  @override
  String get optNudistTitle => '裸族縛り (nudist)';

  @override
  String get optNudistSub => '防具を持たずに開始し、防具を一切装備しません';

  @override
  String get optDeafTitle => '聾唖縛り (deaf)';

  @override
  String get optDeafSub => '生まれつき耳が聞こえない状態で開始します';

  @override
  String get optPauperTitle => '一文無し縛り (pauper)';

  @override
  String get optPauperSub => '初期アイテム・呪文・所持金一切なしで開始します（防具なしを含む）';

  @override
  String get optNoBonesTitle => '骨塚禁止 (自力攻略)';

  @override
  String get optNoBonesSub => '過去の冒険者の遺産・骨塚の生成を無効化し完全自力で攻略します';

  @override
  String get resetHardModeTitle => '縛り設定をすべて解除 (初期化)';

  @override
  String get resetHardModeConfirmTitle => '縛りプレイ設定のリセット';

  @override
  String get resetHardModeConfirmMsg =>
      'すべての縛りプレイ（ハードモード）設定を解除して通常状態（すべてOFF）に戻しますか？';

  @override
  String get resetHardModeSuccess => '縛りプレイ設定をすべて解除しました。';

  @override
  String get tilesetSelectionTitle => 'タイルセットの選択';

  @override
  String tilesetAuthorLabel(String author) {
    return '作者: $author';
  }

  @override
  String get tilesetUrlCopied => 'URLをクリップボードにコピーしました';

  @override
  String get tilesetCurrentSelected => '選択中';

  @override
  String get tilesetTapToCopy => 'タップしてURLをコピー';

  @override
  String get spoilersTooltip => 'スポイラー (攻略情報)';

  @override
  String get readSpoilers => 'スポイラーを読む';

  @override
  String get spoilersTitle => 'NetHack スポイラー';

  @override
  String get searchSpoilersHint => 'スポイラー内を検索...';

  @override
  String get dartHackHelpTooltip => 'マニュアル';

  @override
  String get readDartHackHelp => 'マニュアルを読む';

  @override
  String get dartHackHelpTitle => 'DartHack マニュアル';

  @override
  String get searchDartHackHelpHint => 'マニュアル内を検索...';

  @override
  String failedToLoadDartHackHelp(String error) {
    return 'マニュアルの読み込みに失敗しました: $error';
  }

  @override
  String get creditsSpoilersTitle =>
      'NetHack Spoilers: A Traveler\'s Companion to the Mazes of Menace';

  @override
  String get creditsSpoilersDesc =>
      '原著: David Bau / 日本語翻訳: Google Gemini / 監修: @satokiyon';

  @override
  String get creditsSpoilersLicense => 'CC BY-SA 4.0';

  @override
  String get creditsSpoilersEnLabel => '英語版:';

  @override
  String get creditsSpoilersJaLabel => '日本語版:';

  @override
  String get creditsSpoilersCopiedUrl => 'スポイラーのURLをクリップボードにコピーしました';

  @override
  String tocTitle(int count) {
    return '目次 ($count項目)';
  }

  @override
  String get tocFilterHint => '目次を絞り込み...';

  @override
  String get tocFilterAll => 'すべて';

  @override
  String get tocFilterChaptersOnly => '章のみ';

  @override
  String get tocCurrentLocation => '現在地';

  @override
  String failedToLoadSpoilers(String error) {
    return 'スポイラーの読み込みに失敗しました: $error';
  }

  @override
  String get secSymsetTitle => 'シンボルセット設定 (symset)';

  @override
  String get secSymsetSub => 'アスキーマップ描画時のシンボルセットを選択します';

  @override
  String get symsetLabel => '通常階層シンボルセット (symset)';

  @override
  String get roguesymsetLabel => 'ローグ階層シンボルセット (roguesymset)';

  @override
  String get secFontTitle => 'フォント設定';

  @override
  String get secFontSub => '画面各部およびアスキーマップのフォント・文字サイズを設定します';

  @override
  String get fontAllLabel => '一括フォント変更';

  @override
  String get fontSizePresetTitle => 'サイズ一括プリセット';

  @override
  String get fontSizePresetDesc => '画面サイズや好みに合わせて、全系統のサイズ・倍率を一括調整します';

  @override
  String get fontSizePresetStandard => '標準';

  @override
  String get fontSizePresetLarge => '大きめ';

  @override
  String get fontSizePresetExtraLarge => '特大';

  @override
  String get fontMapLabel => 'マップフォント';

  @override
  String get fontMapDesc => 'タイル表示をOFFにした際のアスキーマップ描画に使用されます';

  @override
  String get fontMsgLabel => 'メッセージフォント';

  @override
  String get msgFontSizeTitle => 'メッセージフォントサイズ';

  @override
  String get fontStatusLabel => 'ステータスフォント';

  @override
  String get statusFontSizeTitle => 'ステータスフォントサイズ';

  @override
  String get fontMenuLabel => 'メニュー＆テキストフォント';

  @override
  String get menuFontSizeTitle => 'メニュー＆テキストフォントサイズ';

  @override
  String get menuFontSizeDesc =>
      'インベントリ、メニュー、ヘルプ、データベース、ガイドブック、終了時ハイライト等に適用されます';

  @override
  String get fontUiLabel => 'UI＆コントローラフォント';

  @override
  String get uiFontScaleTitle => 'UI全体拡大倍率';

  @override
  String get uiFontScaleDesc => '設定画面、メニュー外のUI・確認ダイアログ等の文字倍率を変更します（仮想コントローラ除く）';

  @override
  String fontSizePtLabel(String size) {
    return '現在: $size pt';
  }

  @override
  String uiScaleLabel(String scale) {
    return '現在: ${scale}x';
  }

  @override
  String get fontAsciiScale => 'アスキーマップ表示倍率';

  @override
  String get fontAddCustom => '外部フォントを追加 (.ttf / .otf / .woff)';

  @override
  String get fontDeleteCustom => '外部フォントの管理・削除';

  @override
  String fontImportSuccess(String name) {
    return 'フォント「$name」をインポートしました';
  }

  @override
  String fontImportFailed(String error) {
    return 'フォントのインポートに失敗しました: $error';
  }

  @override
  String fontDeleteConfirm(String name) {
    return 'フォント「$name」を削除しますか？';
  }

  @override
  String get fontNoCustomFonts => '追加された外部フォントはありません';

  @override
  String get tilesetAddCustom => '外部タイルセットを追加 (.png / .webp / .bmp)';

  @override
  String get tilesetDeleteCustom => '外部タイルセットの管理・削除';

  @override
  String tilesetImportSuccess(String name, String size) {
    return 'タイルセット「$name」($size) をインポートしました';
  }

  @override
  String tilesetImportFailed(String error) {
    return 'タイルセットのインポートに失敗しました: $error';
  }

  @override
  String tilesetDeleteConfirm(String name) {
    return 'タイルセット「$name」を削除しますか？';
  }

  @override
  String get tilesetNoCustomTilesets => '追加された外部タイルセットはありません';

  @override
  String get tilesetCustomBadge => 'カスタム';

  @override
  String tilesetSizeLabel(int width, int height) {
    return 'サイズ: ${width}x$height';
  }

  @override
  String tilesetAspectLabel(String aspect) {
    return '比率: $aspect';
  }

  @override
  String tilesetLicenseLabel(String license) {
    return 'ライセンス: $license';
  }

  @override
  String get tilesetTransparencyModifiedBadge => '背景透過化済み';

  @override
  String get delete => '削除';

  @override
  String get cameraFollowMode => 'カメラ追従モード';

  @override
  String get cameraModeCenter => '常時センタリング (主人公追従)';

  @override
  String get cameraModeFixed => 'マップ固定 (PC版スタイル・端スクロール)';

  @override
  String get scrollMargin => 'スクロールマージン';

  @override
  String get scrollMarginDesc => '画面端からこのマス数に近づくとスクロール';

  @override
  String get scrollAmount => 'スクロール量';

  @override
  String get scrollAmountDesc => '端に達したときに追加でスクロールするマス数';

  @override
  String get cameraScrollOnlyFixed => '※マップ固定モード選択時のみ有効';

  @override
  String get msgInsetMode => 'メッセージ余白の確保';

  @override
  String get msgInsetModeDesc => 'メッセージ領域分の余白をマップ端から確保し、主人公の潜り込みを防ぎます';

  @override
  String get msgInsetModeAuto => '縦長画面でON (推奨)';

  @override
  String get msgInsetModeAlwaysOn => '常にON';

  @override
  String get msgInsetModeAlwaysOff => '常にOFF';

  @override
  String get msgAvoidFlip => 'メッセージ位置の自動反転';

  @override
  String get msgAvoidFlipDesc => '主人公と重なった際に反対側へ自動で退避します';

  @override
  String get optAdFeaturesTitle => '広告付き機能の利用';

  @override
  String get optAdFeaturesSub => '広告を含む追加機能の有効/無効を切り替えます';

  @override
  String get optAdFeatureNewLevelRestTitle => '新階層到達時のHP/Pw回復確認';

  @override
  String get optAdFeatureNewLevelRestSub => '新しい階層到達時に広告視聴で休息するか確認します';

  @override
  String get optAdFeatureExitHighlightTitle => 'ゲーム終了時のハイライト表示';

  @override
  String get optAdFeatureExitHighlightSub => 'ゲーム終了時に今回の冒険のハイライトを表示します';

  @override
  String get gameEndDialogTitle => 'ゲーム終了';

  @override
  String get usePhysicalKeyboardNotation => 'ボタンに割り当てキーを表示';

  @override
  String get usePhysicalKeyboardNotationSub =>
      '各種ボタンに割り当てキー（y:、n:、Esc:等）を表示します（操作ヘルプは設定に関わらずF1またはM-h (Alt-h)で表示可能）';

  @override
  String get statusFontSize => 'フォントサイズ';

  @override
  String statusFontSizeLabel(Object size) {
    return '現在: $size pt';
  }

  @override
  String get statusLineLayoutTitle => 'ステータス行数・構成';

  @override
  String get statusLineLayoutSub => '1行〜3行の表示構成を選択します（超コンパクトは最小項目のみ表示）';

  @override
  String get statusLineLayoutCompact1 => '1行（超コンパクト）';

  @override
  String get statusLineLayoutSingleAll => '1行（全項目を1行表示）';

  @override
  String get statusLineLayoutTwo => '2行（標準）';

  @override
  String get statusLineLayoutThree => '3行（拡張）';

  @override
  String get optWeaponstatus => '装備武器表示 (weaponstatus)';

  @override
  String get weaponstatusSub => '装備中の武器種別をステータス欄に表示します（タップまたは長押しで装備一覧）';

  @override
  String get optArmorstatus => '装備防具表示 (armorstatus)';

  @override
  String get armorstatusSub => '装備中の防具要約をステータス欄に表示します（タップまたは長押しで装備一覧）';

  @override
  String get optTerrainstatus => '足元地形表示 (terrainstatus)';

  @override
  String get terrainstatusSub => '現在立っている場所の地形名をステータス欄に表示します';

  @override
  String get statusSingleAllNote =>
      '※「1行（全項目を1行表示）」は項目が多いため、「可変高さ」表示または横長画面での利用を推奨します';

  @override
  String get statusCompactHiddenHint => '※「1行（超コンパクト）」選択中は表示されません';

  @override
  String get optPermInvent => '常時表示インベントリ (perm_invent)';

  @override
  String get permInventSub => '横長画面で持ち物一覧を画面端に分割表示します（縦長画面では自動非表示）';

  @override
  String get permInventPosition => '常時表示インベントリの配置';

  @override
  String get permInventPosRight => '右側';

  @override
  String get permInventPosLeft => '左側';

  @override
  String get permInventWidth => '常時表示インベントリの幅';

  @override
  String get permInventWidthSub => '横長画面に対する表示幅の割合（画面が狭い場合は自動で縮小・非表示になります）';

  @override
  String get permInventTitle => '持ち物';

  @override
  String get permInventScrollModeHint =>
      '操作中 (a-z:アイテム / ↑↓/PgUp/PgDn/Space/Enter/Esc)';

  @override
  String get permInventEmpty => '何も持っていない';

  @override
  String get fontPermInventLabel => '常時表示インベントリ';

  @override
  String get permInventFontSizeTitle => '常時表示インベントリフォントサイズ';

  @override
  String get permInventFontSizeDesc => '横長画面の常時表示インベントリパネルの文字サイズを調整します。';

  @override
  String get mapAnimationEnabled => 'アニメーション';

  @override
  String get mapAnimationEnabledDesc =>
      '主人公やモンスターの移動・戦闘・カメラ追従を滑らかに表示します（操作を待たずに即応します）';

  @override
  String get mapAnimationSpeed => 'アニメーション速度';

  @override
  String get mapAnimationSpeedDesc => '移動や戦闘アニメーションの再生速度を選択します';

  @override
  String get mapAnimationSpeedOnlyEnabled => '※「アニメーション」がONのときのみ設定可能です';

  @override
  String get mapAnimationSpeedFast => '速い';

  @override
  String get mapAnimationSpeedNormal => '標準';

  @override
  String get mapAnimationSpeedSlow => '遅い';

  @override
  String get floatingTextEnabled => 'フローティングテキスト';

  @override
  String get floatingTextEnabledDesc =>
      'ダメージ・ミス・回復・状態変化などをマップ上にポップアップ表示します（「アニメーション」設定とは独立して切替可能）';

  @override
  String get ageGateVerificationTitle => '年齢確認が必要です';

  @override
  String get ageGateVerificationBody =>
      'お住まいの地域の法令により、このアプリを利用するには Google Play ストアで年齢確認を完了する必要があります。Google Play ストアで設定を確認した後、アプリを再起動してください。';

  @override
  String get ageGateParentalTitle => '保護者の承認が必要です';

  @override
  String get ageGateParentalBody =>
      '保護者の承認が確認できないため、現在このアプリを利用できません。保護者の承認が完了した後、再度アプリを起動してください。';

  @override
  String get ageGateOpenPlayStore => 'Google Play を開く';

  @override
  String get ageGateExitApp => 'アプリを終了';

  @override
  String get screenGroupCamera => 'カメラ・スクロール';

  @override
  String get screenGroupPermInvent => '常時表示インベントリ';

  @override
  String get screenGroupAnimation => 'アニメーション・演出';
}
