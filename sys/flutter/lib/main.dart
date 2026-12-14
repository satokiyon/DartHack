import 'config/ad_config.dart';
import 'dart:async';
import 'dart:isolate';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show kDebugMode, visibleForTesting;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'nethack_assets.dart';
import 'nethack_screen.dart';
import 'nethack_worker.dart';
import 'nethack_map_painter.dart';
import 'nethack_dpad.dart';
import 'nethack_cmd_panel.dart';
import 'nethack_keyboard.dart';
import 'nethack_shortcut_pad.dart';
import 'nethack_ffi.dart';
import 'nethack_core_loader.dart';
import 'settings_page.dart';
import 'utils/defaults_helper.dart';
import 'utils/app_prefs.dart';
import 'utils/map_camera.dart';
import 'utils/map_animation_controller.dart';
import 'models/map_animation_event.dart';
import 'models/vfx_tuning_config.dart';
import 'widgets/nethack_animation_overlay_painter.dart';
import 'amount_selector_dialog.dart';
import 'utils/scale_clamp.dart';
import 'utils/direction_prompt_helper.dart';
import 'utils/item_count_parser.dart';
import 'dart:ffi' hide Size;
import 'dart:convert';
import 'package:ffi/ffi.dart';
import 'widgets/exit_highlight_dialog.dart';
import 'widgets/standard_exit_dialog.dart';
import 'widgets/new_level_rest_dialog.dart';
import 'utils/rewarded_ad_manager.dart';
import 'utils/yn_choice_parser.dart';
import 'utils/map_tap_resolver.dart';
import 'utils/more_prompt_helper.dart';
import 'utils/automation_telemetry.dart';

import 'models/game_enums.dart';
import 'models/ext_cmd_entry.dart';
import 'models/topten_entry.dart';
import 'widgets/topten_widget.dart';
import 'widgets/full_map_dialog.dart';
import 'widgets/msg_history_dialog.dart';
import 'widgets/shortcut_edit_dialog.dart';
import 'widgets/game_drawer.dart';
import 'widgets/guidebook_dialog.dart';
import 'widgets/spoiler_dialog.dart';
import 'widgets/darthack_help_dialog.dart';
import 'widgets/keyboard_help_dialog.dart';
import 'widgets/overlays/menu_overlay.dart';
import 'widgets/overlays/yn_overlay.dart';
import 'widgets/overlays/any_key_overlay.dart';
import 'widgets/overlays/getline_overlay.dart';
import 'widgets/overlays/askname_overlay.dart';
import 'widgets/overlays/text_overlay.dart';
import 'widgets/status_bar_view.dart';
import 'widgets/permanent_inventory_panel.dart';
import 'utils/tap_highlight_style.dart';

export 'widgets/status_bar_view.dart'
    show
        StatusBarInteractiveView,
        VerticalStatusPanelView,
        HpBarClipper,
        splitVerticalStatusFields,
        parseStatusLine;
import 'l10n/app_localizations.dart';
import 'models/age_signals_decision.dart';
import 'screens/age_gate_blocked_screen.dart';
import 'screens/start_screen.dart';
import 'screens/end_screen.dart';
import 'services/age_signals_service.dart';
import 'services/sound_manager.dart';
import 'services/font_manager.dart';
import 'services/tileset_manager.dart';
import 'input/hardware_key_router.dart';

/// 本編開始前のキャンセル終了（空文字 / "bye"）で終了ダイアログを省略すべきか判定する
@visibleForTesting
bool shouldSkipExitDialogBeforeMainGame({
  required bool isMainGameStarted,
  required String exitMessage,
}) {
  if (isMainGameStarted) return false;
  final trimmed = exitMessage.trim();
  return trimmed.isEmpty || trimmed == 'bye';
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppPrefs.getInstance();
  await SoundManager.instance.initialize();
  await FontManager.instance.init();
  await TilesetManager.instance.init();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  static MyAppState? of(BuildContext context) =>
      context.findAncestorStateOfType<MyAppState>();

  @override
  State<MyApp> createState() => MyAppState();
}

class MyAppState extends State<MyApp> {
  String _localeStr = 'ja';

  @override
  void initState() {
    super.initState();
    _loadLocale();
  }

  Future<void> _loadLocale() async {
    final prefs = await AppPrefs.getInstance();
    setState(() {
      _localeStr = prefs.getString('selected_language') ?? 'ja';
    });
  }

  void setLocale(String lang) {
    if (_localeStr != lang) {
      setState(() {
        _localeStr = lang;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: FontManager.instance,
      builder: (context, _) {
        final uiFont = FontManager.instance.getSelectedFont(FontTarget.ui);
        final uiScale = FontManager.instance.uiFontScale;
        return MaterialApp(
          title: 'DartHack',
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(uiScale),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(_localeStr),
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            fontFamily: uiFont.fontFamily,
            colorScheme: const ColorScheme.dark(
          primary: Color(0xFFCE93D8), // ラベンダーパープル: 黒背景で極めて高い視認性 (コントラスト比 約 8.1:1)
          secondary: Colors.amber,
        ),
        highlightColor: Colors.white.withValues(alpha: 0.25),
        splashColor: Colors.white.withValues(alpha: 0.15),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom().copyWith(
            overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
              if (states.contains(WidgetState.pressed)) {
                return Colors.white.withValues(alpha: 0.25);
              }
              return null;
            }),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFFCE93D8),
          ).copyWith(
            overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
              if (states.contains(WidgetState.pressed)) {
                return Colors.white.withValues(alpha: 0.25);
              }
              return null;
            }),
          ),
        ),
      ),
      home: const MyHomePage(),
        );
      },
    );
  }
}


class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key});

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  static const List<DPadMoveMode> _allDPadMoveModes = [
    DPadMoveMode.normal,
    DPadMoveMode.upper,
    DPadMoveMode.gLower,
    DPadMoveMode.gUpper,
    DPadMoveMode.ctrl,
    DPadMoveMode.mCmd,
    DPadMoveMode.fCmd,
  ];

  ControllerMode _controllerMode = ControllerMode.pad; // デフォルトはボタンモード

  final List<String> _logs = [];
  final FocusNode _focusNode = FocusNode();
  final FocusNode _drawerFocusNode = FocusNode();
  final NetHackScreen _screen = NetHackScreen();
  
  SendPort? _workerSendPort;
  Isolate? _workerIsolate;
  bool _isGameRunning = false;
  bool _isGameFinished = false;
  bool _waitingForInput = false;
  bool _assetsReady = false;
  bool _ageGateChecked = false;
  AgeGateAction _ageGateAction = AgeGateAction.allow;
  bool _hasExplicitLanguagePref = false;
  String _assetsPath = '';
  bool _exitDialogShown = false;

  bool get _canStartGame =>
      _assetsReady && _ageGateChecked && !_ageGateAction.isBlocked;

  // タイルセット用変数
  ui.Image? _tileImage;
  bool _useTiles = true; // デフォルトでタイル表示を有効化
  bool _usePhysicalKeyboardNotation = Platform.isWindows; // Windows初回は物理キーボード表記をデフォルト有効化
  int _tileWidth = 32;
  int _tileHeight = 32;
  String _selectedTileset = 'pixelhack_32x32';
  bool _isKeyboardVisible = !Platform.isWindows; // Windows初回はタッチ用仮想コントローラをデフォルト非表示

  // 主人公追従・スクロール用変数
  final GlobalKey _mapViewportKey = GlobalKey();
  final GlobalKey _telemetryMapPaintKey = GlobalKey();
  final GlobalKey _telemetryStatusKey = GlobalKey();
  final GlobalKey _telemetryMessageKey = GlobalKey();
  final GlobalKey _telemetryDpadKey = GlobalKey();
  final GlobalKey _telemetryShortcutKey = GlobalKey();
  Timer? _telemetryTimer;
  late TransformationController _transformationController;
  double _currentScale = 1.0; // ピンチズームで設定された現在のズーム率を保持する状態変数
  TapDownDetails? _lastMapTapDownDetails; // マップタップ時の座標一時保持用
  final Map<int, ({Offset localPosition, int buttons})> _activeMouseButtonDowns = {}; // 右クリック・中ボタン押下状態管理用
  String _cameraFollowMode = MapCamera.defaultFollowMode(); // 'center': 常時センタリング, 'fixed': マップ固定・端スクロール
  int _scrollMargin = MapCamera.defaultScrollMargin();
  int _scrollAmount = MapCamera.defaultScrollAmount();
  int _cameraFocusX = -1; // フォーカスセル座標 (0..79)
  int _cameraFocusY = -1; // フォーカスセル座標 (0..20)
  bool _forceCameraReposition = true; // 強制再配置フラグ
  Size _lastMapViewportSize = Size.zero;
  String _mapFixedMsgInsetMode = 'auto'; // 'auto' | 'always_on' | 'always_off'
  bool _mapFixedMsgAvoidFlip = true; // メッセージ位置の自動反転
  String? _dynamicMsgPositionOverride; // 動的反転による一時的な配置オーバーライド
  String _permInventPosition = 'right'; // 'right' | 'left'
  double _permInventWidthRatio = 0.28; // 0.20 .. 0.45
  bool _isPermInventScrollMode = false; // #perminv ('|') スクロール専用モード
  final ScrollController _permInventScrollController = ScrollController();

  // --- 新規同期ダイアログ用状態変数 ---
  bool _isYnVisible = false;
  bool _isAnyKeyVisible = false;
  String? _anyKeyDescription;
  int? _anyKeyPendingCode;
  String _ynQuestion = "";
  String _ynChoices = "";
  int _ynDefault = 0;

  bool _isGetLineVisible = false;
  String _getlinePrompt = "";
  final TextEditingController _getlineController = TextEditingController();

  bool _isAskNameVisible = false;
  List<String> _askNameSaves = [];
  int _askNameMaxChars = 0;
  final TextEditingController _askNameController = TextEditingController();
  PlayMode _selectedPlayMode = PlayMode.normal;
  int _numberPadMode = 0;

  // 拡張コマンドサジェスト用
  List<ExtCmdEntry> _extCmdList = [];
  final TextEditingController _extCmdFilterController = TextEditingController();
  final TextEditingController _extCmdMenuFilterController = TextEditingController();
  String _extCmdMenuFilter = "";
  Map<int, int> _menuSelectedCounts = <int, int>{};
  int? _menuPendingCount;
  final GlobalKey<TextOverlayState> _textOverlayKey = GlobalKey<TextOverlayState>();
  final GlobalKey<MenuOverlayState> _menuOverlayKey = GlobalKey<MenuOverlayState>();
  final GlobalKey<YnOverlayState> _ynOverlayKey = GlobalKey<YnOverlayState>();
  final GlobalKey<GetLineOverlayState> _getLineOverlayKey = GlobalKey<GetLineOverlayState>();
  final GlobalKey<AnyKeyOverlayState> _anyKeyOverlayKey = GlobalKey<AnyKeyOverlayState>();
  final GlobalKey<AskNameOverlayState> _askNameOverlayKey = GlobalKey<AskNameOverlayState>();

  // 詳細な操作設定（shared_preferences用）
  double _padOpacity = 0.8;
  double _dpadScale = 1.0;
  double _shortcutPadScale = 1.0;
  double _cmdPanelScale = 1.0;
  // 実効 scale（クランプ適用後、build 内で更新）
  double _dpadEffectiveScale = 1.0;
  double _shortcutPadEffectiveScale = 1.0;
  double _cmdPanelEffectiveScale = 1.0;
  int _statusDisplayMode = 0; // 0: 領域に合わせて文字サイズ縮小(Fit), 1: 領域の可変高さ(Wrap)
  double get _statusFontSize => FontManager.instance.statusFontSize;
  String _statusLineLayout = 'standard'; // 'standard', 'single_all', 'single_compact'
  int _tombstoneDisplayMode = 0; // 0: 画像+文字オーバーレイ, 1: Cコア出力そのまま(テキスト)
  bool _showCommandLabels = true; // button_display_mode == 'label' 時のみヘルプ等にラベル表示
  ScreenMode _screenMode = ScreenMode.normal; // 0: 通常, 1: イマーシブ
  String _drawerPosition = 'left';
  String _menuButtonPosition = 'top_left';
  bool _showMapButton = true;
  String _mapButtonPosition = 'bottom_right';
  bool _hideMsgWithControls = false;
  bool _hideMapBtnWithControls = false;
  bool _hideMenuBtnWithControls = false;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  String _dpadPosition = 'bottom_left';
  String _shortcutPosition = 'bottom_right';
  String _msgPosition = 'top';
  String _statusPosition = 'top';
  String _cmdPanelPosition = 'bottom';
  int _layoutPattern = 1; // UIレイアウトパターン (1 or 2)
  String _selectedLanguage = 'ja'; // 'ja' または 'en'
  bool _isTopDrawerOpen = false;
  bool _isBottomDrawerOpen = false;
  MapButtonFocus _mapButtonFocus = MapButtonFocus.none;
  TitleScreenFocusTarget _titleFocus = TitleScreenFocusTarget.none;
  bool _isMainGameStarted = false;
  int? _mapWinId;

  // メッセージ領域設定
  int _msgLineCount = 5;         // 表示行数 (1〜15)
  double _msgOpacity = 0.70;     // 背景透過度 (0.0〜1.0)
  double get _msgFontSize => FontManager.instance.messageFontSize;

  // 物理キー割り当て設定
  int _volupAction = 0;
  int _voldownAction = 0;
  int _backAction = 0;

  // 設定変更の即時反映用バージョンカウンター
  int _controlsVersion = 0;
  double _cmdPanelHeight = 58.0;
  bool _isCmdPanelExpanded = false;
  double _statusHeight = 38.0;
  double _statusWidth = 70.0;
  bool _showPanelNames = true;
  DPadMoveMode _dPadMoveMode = DPadMoveMode.normal;
  DPadMoveMode _dPadLongPressMoveMode = DPadMoveMode.gUpper;
  List<DPadMoveMode> _enabledDPadMoveModes = [
    DPadMoveMode.normal,
    DPadMoveMode.fCmd,
  ];
  bool get _isDirectionPromptActive =>
      DirectionPromptHelper.isDirectionInputState(_currentInputState) &&
      !_isYnVisible &&
      !_isAnyKeyVisible &&
      !_isGetLineVisible &&
      !_isAskNameVisible &&
      !_screen.isMenuWindowVisible &&
      !_screen.isTextWindowVisible;
  String _mapTapTravelMode = 'always';
  String _mouseRightClickAction = 'menu';
  String _mouseWheelAction = 'zoom';
  String _mouseMiddleClickAction = 'disabled';
  bool _isMapScrolledOrZoomed = false;
  int _currentInputState = 0; // Cコア program_state.input_state (0: otherInp, 1: commandInp, 2: getposInp, 3: getdirInp)

  // マップ・カメラアニメーション用状態
  late final MapAnimationController _mapAnimController;
  late final AnimationController _cameraAnimController;
  final DebugVfxTuningReloader _debugVfxReloader = DebugVfxTuningReloader();
  bool _mapAnimationEnabled = true;
  MapAnimationSpeed _mapAnimationSpeed = MapAnimationSpeed.normal;
  bool _floatingTextEnabled = true;
  int _lastInputRequestId = 0;
  int _prevPlayerXForCam = -1;
  int _prevPlayerYForCam = -1;
  double _cameraStartTx = 0.0;
  double _cameraStartTy = 0.0;
  double _cameraTargetTx = 0.0;
  double _cameraTargetTy = 0.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _transformationController = TransformationController();
    _mapAnimController = MapAnimationController(
      vsync: this,
      enabled: _mapAnimationEnabled,
      floatingTextEnabled: _floatingTextEnabled,
      isJapanese: _selectedLanguage == 'ja',
      speed: _mapAnimationSpeed,
    );
    _cameraAnimController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: MapAnimDurations.cameraFollowMs),
    )..addListener(_onCameraAnimTick);
    const MethodChannel('jp.satokiyo.darthack/key_interceptor')
        .setMethodCallHandler((call) async {
      if (call.method == 'onKeyEvent') {
        final String? key = call.arguments['key'];
        if (key != null) {
          _handleNativeKeyEvent(key);
        }
      }
    });
    _focusNode.addListener(() {
      if (!_focusNode.hasFocus) {
        _ensureGameFocus();
      }
    });
    if (AutomationTelemetry.isActive) {
      _telemetryTimer = Timer.periodic(
        const Duration(milliseconds: 100),
        (_) => _dumpAutomationTelemetry(),
      );
    }
    _loadPreferences().then((_) {
      _applyScreenMode(_screenMode);
      _initAssets();
      unawaited(_checkAgeSignals());
    });
  }

  /// Play Age Signals API による起動時年齢チェック（アセット初期化と並列実行）
  Future<void> _checkAgeSignals() async {
    final decision = await AgeSignalsService.checkOnStartup();
    if (!decision.isBlocked) {
      // 全広告リクエスト（リワード・バナー）より前に TFAT 設定を確実に完了させる
      final applied =
          await RewardedAdManager.applyAgeTreatment(decision.adAgeTreatment);
      if (applied) {
        unawaited(RewardedAdManager.initializeAndPreload());
      }
    }
    if (!mounted) return;
    setState(() {
      _ageGateChecked = true;
      _ageGateAction = decision.gateAction;
    });
  }

  /// ブロック画面で使用する言語ロケールを決定する
  ///
  /// ユーザーが明示的に言語を保存済みの場合はその言語を使用し、
  /// 未保存（米国・ブラジルからの新規インストール直後等）の場合は
  /// 端末のシステムロケール（日本語以外は英語）を使用する。
  Locale _resolveBlockedScreenLocale() {
    if (_hasExplicitLanguagePref) {
      return Locale(_selectedLanguage);
    }
    final systemLang =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode;
    return Locale(systemLang == 'ja' ? 'ja' : 'en');
  }

  /// いずれかのドロワーメニュー（左右・上下）が開いているかどうか
  bool get _isDrawerOpen {
    if (_isTopDrawerOpen || _isBottomDrawerOpen) return true;
    final scaffold = _scaffoldKey.currentState;
    if (scaffold != null && (scaffold.isDrawerOpen || scaffold.isEndDrawerOpen)) {
      return true;
    }
    return false;
  }

  /// 物理キーボード用のゲーム画面フォーカスを安全に確保・復帰する
  void _ensureGameFocus() {
    // ドロワーメニュー表示中はフォーカスを奪わない（ドロワー自体のキーボード操作を保護）
    if (_isDrawerOpen) return;
    // ユーザが入力欄を明示的にタップして EditableText にフォーカスがある場合はフォーカスを奪わない
    if (FocusManager.instance.primaryFocus?.context?.widget is EditableText) {
      return;
    }
    // 最前面のルートでない場合（設定画面やモーダルダイアログ表示中）は奪わない
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
      if (!_focusNode.hasPrimaryFocus) {
        _focusNode.requestFocus();
      }
    }
  }

  Future<void> _loadPreferences() async {
    final prefs = await AppPrefs.getInstance();
    final newTileset = prefs.getString('selected_tileset') ?? 'pixelhack_32x32';
    final tilesetChanged = newTileset != _selectedTileset;
    setState(() {
      _useTiles = prefs.getBool('use_tiles') ?? true;
      _usePhysicalKeyboardNotation =
          prefs.getBool('use_physical_keyboard_notation') ?? Platform.isWindows;
      _selectedTileset = newTileset;
      _isKeyboardVisible =
          prefs.getBool('keyboard_visible') ?? !Platform.isWindows;
      final controllerModeStr = prefs.getString('controller_mode') ?? 'pad';
      _controllerMode = controllerModeStr == 'keyboard' ? ControllerMode.keyboard : ControllerMode.pad;
      _padOpacity = prefs.getDouble('pad_opacity') ?? 0.8;
      _dpadScale = prefs.getDouble('dpad_scale') ?? 1.0;
      _shortcutPadScale = prefs.getDouble('shortcut_pad_scale') ?? 1.0;
      _cmdPanelScale = prefs.getDouble('cmd_panel_scale') ?? 1.0;
      _statusDisplayMode = prefs.getInt('status_display_mode') ?? 0;
      final rawStatusLayout = prefs.getString('status_line_layout') ?? 'standard';
      _statusLineLayout =
          const ['standard', 'single_all', 'single_compact'].contains(rawStatusLayout)
              ? rawStatusLayout
              : 'standard';
      _tombstoneDisplayMode = _loadTombstoneDisplayMode(prefs.getInt('tombstone_display_mode'));
      _showCommandLabels = (prefs.getString('button_display_mode') ?? 'label') == 'label';
      _screenMode = _loadScreenMode(prefs.getInt('screen_mode'));
      _showPanelNames = prefs.getBool('show_panel_names') ?? true;
      _drawerPosition = prefs.getString('drawer_position') ?? 'left';
      _menuButtonPosition = prefs.getString('menu_button_position') ?? 'bottom_left';
      _showMapButton = prefs.getBool('show_map_button') ?? true;
      _mapButtonPosition = prefs.getString('map_button_position') ?? 'bottom_right';
      _hideMsgWithControls = prefs.getBool('hide_msg_with_controls') ?? false;
      _hideMapBtnWithControls = prefs.getBool('hide_map_btn_with_controls') ?? false;
      _hideMenuBtnWithControls = prefs.getBool('hide_menu_btn_with_controls') ?? false;
      _dpadPosition = prefs.getString('dpad_position') ?? 'bottom_left';
      _shortcutPosition = prefs.getString('shortcut_position') ?? 'bottom_right';
      _msgPosition = prefs.getString('msg_position') ?? 'top';
      _statusPosition = prefs.getString('status_position') ?? 'top';
      _cmdPanelPosition = prefs.getString('cmd_panel_position') ?? 'bottom';
      _isCmdPanelExpanded = prefs.getBool('cmd_panel_expanded') ?? false;
      _layoutPattern = prefs.getInt('layout_pattern') ?? 1;
      _enabledDPadMoveModes = _parseEnabledMoveModes(
        prefs.getString('dpad_enabled_move_modes') ?? 'NORMAL,F_CMD',
      );
      final savedMoveModeName = prefs.getString('dpad_move_mode') ?? 'NORMAL';
      _dPadMoveMode = _parseMoveMode(savedMoveModeName);
      if (!_enabledDPadMoveModes.contains(_dPadMoveMode)) {
        _dPadMoveMode = _enabledDPadMoveModes.first;
      }
      final savedLongPressMoveModeName = prefs.getString('dpad_long_press_move_mode') ?? 'G_UPPER';
      _dPadLongPressMoveMode = _parseMoveMode(savedLongPressMoveModeName);
      _mapTapTravelMode = prefs.getString('map_tap_travel_mode') ?? 'always';
      if (!const ['menu', 'always', 'after_scroll', 'disabled'].contains(_mapTapTravelMode)) {
        _mapTapTravelMode = 'always';
      }
      _mouseRightClickAction = prefs.getString('mouse_right_click_action') ?? 'menu';
      if (!const ['menu', 'smart', 'action', 'disabled'].contains(_mouseRightClickAction)) {
        _mouseRightClickAction = 'menu';
      }
      _mouseWheelAction = prefs.getString('mouse_wheel_action') ?? 'zoom';
      if (!const ['zoom', 'scroll', 'disabled'].contains(_mouseWheelAction)) {
        _mouseWheelAction = 'zoom';
      }
      _mouseMiddleClickAction = prefs.getString('mouse_middle_click_action') ?? 'disabled';
      if (!const ['menu', 'smart', 'action', 'disabled'].contains(_mouseMiddleClickAction)) {
        _mouseMiddleClickAction = 'disabled';
      }
      _cameraFollowMode = prefs.getString('camera_follow_mode') ?? MapCamera.defaultFollowMode();
      _scrollMargin = prefs.getInt('scroll_margin') ?? MapCamera.defaultScrollMargin();
      _scrollAmount = prefs.getInt('scroll_amount') ?? MapCamera.defaultScrollAmount();
      _mapFixedMsgInsetMode = prefs.getString('map_fixed_msg_inset_mode') ?? 'auto';
      _mapFixedMsgAvoidFlip = prefs.getBool('map_fixed_msg_avoid_flip') ?? true;
      _mapAnimationEnabled = prefs.getBool('map_animation_enabled') ?? true;
      _mapAnimationSpeed =
          MapAnimationSpeed.fromPref(prefs.getString('map_animation_speed'));
      _floatingTextEnabled = prefs.getBool('floating_text_enabled') ?? true;
      _mapAnimController.enabled = _mapAnimationEnabled;
      _mapAnimController.speed = _mapAnimationSpeed;
      _mapAnimController.floatingTextEnabled = _floatingTextEnabled;
      final rawPermPos = prefs.getString('perm_invent_position') ?? 'right';
      _permInventPosition = (rawPermPos == 'left') ? 'left' : 'right';
      _permInventWidthRatio =
          (prefs.getDouble('perm_invent_width_ratio') ?? 0.28).clamp(0.20, 0.45);
      if (_cameraFollowMode == 'center' && _currentScale < 0.5) {
        _currentScale = 0.5;
      }
      _forceCameraReposition = true;

      // 物理キーのロード
      _volupAction = prefs.getInt('key_volup_action') ?? 0;
      _voldownAction = prefs.getInt('key_voldown_action') ?? 0;
      _backAction = prefs.getInt('key_back_action') ?? 0;

      // メッセージ領域設定のロード
      _msgLineCount = prefs.getInt('msg_line_count') ?? 5;
      _msgOpacity = prefs.getDouble('msg_opacity') ?? 0.70;

      // 言語設定のロード
      final savedLanguage = prefs.getString('selected_language');
      _hasExplicitLanguagePref = savedLanguage != null;
      _selectedLanguage = savedLanguage ?? 'ja';
      _mapAnimController.isJapanese = (_selectedLanguage == 'ja');
      _mapAnimController.canLiftFloatingGlyph = true;

      // コントロールのバージョンを更新
      _controlsVersion++;
    });
    unawaited(FontManager.instance.syncFromPrefs());
    if (tilesetChanged && _assetsReady) {
      unawaited(_loadTileset(newTileset));
    }
    _syncNativeKeySettings();
    _sendAnimationSettingsToWorker();
    unawaited(_reloadDebugVfxTuning());
    _triggerCenterOnPlayer();
  }

  Future<void> _reloadDebugVfxTuning() async {
    if (!kDebugMode) return;
    final updated = await _debugVfxReloader.reloadIfChanged();
    if (updated != null && mounted) {
      _mapAnimController.tuning = updated;
    }
  }

  Future<void> _changeLanguage(String lang) async {
    if (lang != 'ja' && lang != 'en') return;
    final prefs = await AppPrefs.getInstance();
    await prefs.setString('selected_language', lang);
    setState(() {
      _selectedLanguage = lang;
    });
    if (mounted) {
      MyApp.of(context)?.setLocale(lang);
    }
  }

  DPadMoveMode _parseMoveMode(String name) {
    switch (name.trim()) {
      case 'UPPER':
        return DPadMoveMode.upper;
      case 'G_LOWER':
        return DPadMoveMode.gLower;
      case 'G_UPPER':
        return DPadMoveMode.gUpper;
      case 'CTRL':
        return DPadMoveMode.ctrl;
      case 'M_CMD':
        return DPadMoveMode.mCmd;
      case 'F_CMD':
        return DPadMoveMode.fCmd;
      case 'NORMAL':
      default:
        return DPadMoveMode.normal;
    }
  }

  int _loadTombstoneDisplayMode(int? raw) {
    if (raw == 0) return 0;
    if (raw == 1) return 1;
    return 0;
  }

  ScreenMode _loadScreenMode(int? raw) {
    if (raw == 0) return ScreenMode.normal;
    if (raw == 1) return ScreenMode.immersive;
    return ScreenMode.normal;
  }

  void _applyScreenMode(ScreenMode mode) {
    if (Platform.isAndroid || Platform.isWindows) {
      const MethodChannel('jp.satokiyo.darthack/screen_mode')
          .invokeMethod('setScreenMode', <String, int>{'mode': mode.index});
    } else {
      final overlays = (mode == ScreenMode.normal)
          ? <SystemUiOverlay>[SystemUiOverlay.top, SystemUiOverlay.bottom]
          : <SystemUiOverlay>[SystemUiOverlay.bottom];
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: overlays);
    }
  }

  /// Windows デスクトップ向け：通常表示とボーダレスフルスクリーンを切り替え設定を永続化する
  Future<void> _toggleFullscreen() async {
    if (!Platform.isWindows) return;
    final nextMode = (_screenMode == ScreenMode.immersive)
        ? ScreenMode.normal
        : ScreenMode.immersive;
    if (mounted) {
      setState(() {
        _screenMode = nextMode;
      });
    } else {
      _screenMode = nextMode;
    }
    _applyScreenMode(nextMode);
    final prefs = await AppPrefs.getInstance();
    await prefs.setInt('screen_mode', nextMode.index);
  }

  String _moveModeName(DPadMoveMode mode) {
    switch (mode) {
      case DPadMoveMode.normal:
        return 'NORMAL';
      case DPadMoveMode.upper:
        return 'UPPER';
      case DPadMoveMode.gLower:
        return 'G_LOWER';
      case DPadMoveMode.gUpper:
        return 'G_UPPER';
      case DPadMoveMode.ctrl:
        return 'CTRL';
      case DPadMoveMode.mCmd:
        return 'M_CMD';
      case DPadMoveMode.fCmd:
        return 'F_CMD';
    }
  }

  List<DPadMoveMode> _parseEnabledMoveModes(String raw) {
    final modes = raw
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .map(_parseMoveMode)
        .toSet()
        .toList();

    if (modes.isEmpty) {
      return <DPadMoveMode>[DPadMoveMode.normal];
    }
    return modes;
  }

  Future<void> _syncNativeKeySettings() async {
    try {
      await const MethodChannel('jp.satokiyo.darthack/key_interceptor')
          .invokeMethod('updateInterceptorSettings', {
        'volumeUp': _volupAction != 0,
        'volumeDown': _voldownAction != 0,
        'back': _backAction != 0,
      });
    } catch (e) {
      debugPrint("Native key settings sync failed: $e");
    }
  }

  void _openMenu([BuildContext? context]) {
    _mapButtonFocus = MapButtonFocus.none;
    if (_drawerPosition == 'left') {
      if (_scaffoldKey.currentState != null) {
        _scaffoldKey.currentState!.openDrawer();
      } else if (context != null) {
        Scaffold.of(context).openDrawer();
      }
    } else if (_drawerPosition == 'right') {
      if (_scaffoldKey.currentState != null) {
        _scaffoldKey.currentState!.openEndDrawer();
      } else if (context != null) {
        Scaffold.of(context).openEndDrawer();
      }
    } else if (_drawerPosition == 'top') {
      setState(() {
        _isTopDrawerOpen = true;
      });
    } else if (_drawerPosition == 'bottom') {
      setState(() {
        _isBottomDrawerOpen = true;
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_isDrawerOpen) {
        _drawerFocusNode.requestFocus();
      }
    });
  }

  void _closeDrawer() {
    _mapButtonFocus = MapButtonFocus.none;
    _drawerFocusNode.unfocus();
    if (_drawerPosition == 'left' || _drawerPosition == 'right') {
      final scaffold = _scaffoldKey.currentState;
      if (scaffold != null && (scaffold.isDrawerOpen || scaffold.isEndDrawerOpen)) {
        Navigator.of(context).pop();
      }
    } else {
      setState(() {
        _isTopDrawerOpen = false;
        _isBottomDrawerOpen = false;
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureGameFocus());
  }

  Widget _buildDrawerContent() {
    return GameDrawerContent(
      focusNode: _drawerFocusNode,
      isGameRunning: _isGameRunning,
      isKeyboardVisible: _isKeyboardVisible,
      onClose: _closeDrawer,
      onSaveAndExit: () => _sendFfiKey(83, "S"),
      onQuit: () => _sendShortcutToC("#quit\n"),
      onShowScoreboard: _showScoreboardDialog,
      onShowGuidebook: () => GuidebookDialog.show(context).then((_) => _ensureGameFocus()),
      onShowSpoilers: () => SpoilerDialog.show(context).then((_) => _ensureGameFocus()),
      onShowDartHackHelp: () => DartHackHelpDialog.show(context).then((_) => _ensureGameFocus()),
      onShowHelp: () => _sendFfiKey('?'.codeUnitAt(0), "?"),
      onDatabaseSearch: _triggerDatabaseSearch,
      onOpenOptions: () => _sendFfiKey('O'.codeUnitAt(0), "O"),
      onShowFullMap: _showFullMapDialog,
      onToggleKeyboard: () {
        final newVisible = !_isKeyboardVisible;
        setState(() {
          _isKeyboardVisible = newVisible;
        });
        unawaited(() async {
          final prefs = await AppPrefs.getInstance();
          await prefs.setBool('keyboard_visible', newVisible);
        }());
        if (!newVisible) {
          _focusNode.requestFocus();
        }
        _triggerCameraUpdate(force: true);
      },
      onShowSettings: _showSettingsDialog,
    );
  }

  Widget _buildTopDrawer() {
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      top: _isTopDrawerOpen ? 0 : -MediaQuery.of(context).size.height,
      left: 0,
      right: 0,
      height: MediaQuery.of(context).size.height * 0.75,
      child: ExcludeFocus(
        excluding: !_isTopDrawerOpen || _hasAnyActiveOverlay,
        child: Material(
          color: Colors.grey[950],
          elevation: 16,
          child: Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.white12)),
            ),
            child: _buildDrawerContent(),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomDrawer() {
    return AnimatedPositioned(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
      bottom: _isBottomDrawerOpen ? 0 : -MediaQuery.of(context).size.height,
      left: 0,
      right: 0,
      height: MediaQuery.of(context).size.height * 0.75,
      child: ExcludeFocus(
        excluding: !_isBottomDrawerOpen || _hasAnyActiveOverlay,
        child: Material(
          color: Colors.grey[950],
          elevation: 16,
          child: Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: Colors.white12)),
            ),
            child: _buildDrawerContent(),
          ),
        ),
      ),
    );
  }

  Widget _buildDrawerBarrier(bool isOpen, VoidCallback onClose) {
    return buildDrawerBarrier(isOpen: isOpen, onClose: onClose);
  }


  bool get _isMenuButtonVisible {
    if (!_isMainGameStarted || !_isGameRunning) return false;
    if (!_isKeyboardVisible && _hideMenuBtnWithControls) return false;
    return true;
  }

  bool get _isMapButtonVisible {
    if (!_showMapButton || !_isMainGameStarted || !_isGameRunning) return false;
    if (!_isKeyboardVisible && _hideMapBtnWithControls) return false;
    return true;
  }

  Widget _buildMenuButton() {
    if (!_isMenuButtonVisible) {
      return const SizedBox.shrink();
    }

    double? top;
    double? bottom;
    double? left;
    double? right;

    final mediaQuery = MediaQuery.of(context);
    final permLayout = _computePermInventLayout(mediaQuery.size);
    final statusTopShift = (_statusPosition == 'top') ? _statusHeight : 0.0;
    final statusBottomShift = (_statusPosition == 'bottom') ? _statusHeight : 0.0;
    final statusLeftShift =
        ((_statusPosition == 'left') ? _statusWidth : 0.0) + permLayout.leftInset;
    final statusRightShift =
        ((_statusPosition == 'right') ? _statusWidth : 0.0) + permLayout.rightInset;

    final isControllerVisible = _shouldShowController;

    final cmdTopShift = (isControllerVisible && _cmdPanelPosition == 'top') ? (_cmdPanelHeight * _cmdPanelEffectiveScale) : 0.0;
    final cmdBottomShift = (isControllerVisible && _cmdPanelPosition == 'bottom') ? (_cmdPanelHeight * _cmdPanelEffectiveScale) : 0.0;
    final cmdLeftShift = (isControllerVisible && _cmdPanelPosition == 'left') ? (130.0 * _cmdPanelEffectiveScale) : 0.0;
    final cmdRightShift = (isControllerVisible && _cmdPanelPosition == 'right') ? (130.0 * _cmdPanelEffectiveScale) : 0.0;

    // SafeAreaのbottom（ナビゲーションバー等）
    final safeBottom = mediaQuery.padding.bottom;

    const keyboardHeight = 176.0;
    final isKeyboardMode = isControllerVisible && _controllerMode == ControllerMode.keyboard;
    final isKeyboardAtBottom = isKeyboardMode && (_layoutPattern == 1 || _cmdPanelPosition != 'top');
    final isKeyboardAtTop = isKeyboardMode && (_layoutPattern == 2 || _cmdPanelPosition == 'top');
    final keyboardBottomShift = isKeyboardAtBottom ? (keyboardHeight + 8.0) : 0.0;
    final keyboardTopShift = isKeyboardAtTop ? (keyboardHeight + 8.0) : 0.0;

    double dpadShift(String pos) => (isControllerVisible && _controllerMode != ControllerMode.keyboard && _dpadPosition == pos) ? (150.0 * _dpadEffectiveScale + 8.0) : 0.0;
    double scShift(String pos) => (isControllerVisible && _controllerMode != ControllerMode.keyboard && _shortcutPosition == pos) ? (150.0 * _shortcutPadEffectiveScale + 8.0) : 0.0;

    // メッセージ領域の高さ見積もり（フォントサイズ・行数+1行分・コンテナPadding・マージンから正確に算出）
    final estimatedMsgHeight = (_msgFontSize * 1.35 + 2.0) * (_msgLineCount + 1) + 14.0;

    // メッセージ領域が上部に配置されている場合のシフト量 (padTopPadding 6.0px を含む)
    double msgTopShift(String buttonCorner) {
      if (_msgPosition == 'top' || _msgPosition == buttonCorner) {
        return estimatedMsgHeight + 6.0;
      }
      return 0.0;
    }

    // メッセージ領域が下部に配置されている場合のシフト量 (メッセージ領域オフセット 12.0px を含む)
    double msgBottomShift(String buttonCorner) {
      if ((buttonCorner.startsWith('bottom') && _msgPosition == 'bottom') || _msgPosition == buttonCorner) {
        return estimatedMsgHeight + 12.0;
      }
      return 0.0;
    }

    switch (_menuButtonPosition) {
      case 'top_left':
        top = 8.0 + statusTopShift + cmdTopShift + keyboardTopShift + dpadShift('top_left') + scShift('top_left')
            + msgTopShift('top_left');
        left = 8.0 + statusLeftShift + cmdLeftShift;
        break;
      case 'top_right':
        top = 8.0 + statusTopShift + cmdTopShift + keyboardTopShift + dpadShift('top_right') + scShift('top_right')
            + msgTopShift('top_right');
        right = 8.0 + statusRightShift + cmdRightShift;
        break;
      case 'left_edge':
        final baseTop = mediaQuery.size.height * 0.4;
        top = isKeyboardAtTop ? math.max(baseTop, statusTopShift + cmdTopShift + keyboardTopShift) : baseTop;
        left = 8.0 + statusLeftShift + cmdLeftShift;
        break;
      case 'right_edge':
        final baseTop = mediaQuery.size.height * 0.4;
        top = isKeyboardAtTop ? math.max(baseTop, statusTopShift + cmdTopShift + keyboardTopShift) : baseTop;
        right = 8.0 + statusRightShift + cmdRightShift;
        break;
      case 'bottom_left':
        // _dialogBottomInset は使用しない（二重加算バグを防ぐため）
        // safeBottom + ステータス + コマンドパネル + キーボード + 同コーナーのDPad/Shortcut + メッセージを積む
        bottom = 8.0 + safeBottom + statusBottomShift + cmdBottomShift + keyboardBottomShift
               + dpadShift('bottom_left') + scShift('bottom_left')
               + msgBottomShift('bottom_left');
        left = 8.0 + statusLeftShift + cmdLeftShift;
        break;
      case 'bottom_right':
        bottom = 8.0 + safeBottom + statusBottomShift + cmdBottomShift + keyboardBottomShift
               + dpadShift('bottom_right') + scShift('bottom_right')
               + msgBottomShift('bottom_right');
        right = 8.0 + statusRightShift + cmdRightShift;
        break;
    }

    final isFocused = _mapButtonFocus == MapButtonFocus.menu;

    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: ExcludeFocus(
        excluding: true,
        child: Builder(
          builder: (context) {
            return Opacity(
              opacity: isFocused ? 1.0 : 0.6,
              child: _buildFloatingCircleButton(
                isFocused: isFocused,
                icon: Icons.menu,
                onPressed: () => _openMenu(context),
              ),
            );
          }
        ),
      ),
    );
  }

  Widget _buildMapButton() {
    if (!_isMapButtonVisible) {
      return const SizedBox.shrink();
    }

    double? top;
    double? bottom;
    double? left;
    double? right;

    final mediaQuery = MediaQuery.of(context);
    final permLayout = _computePermInventLayout(mediaQuery.size);
    final statusTopShift = (_statusPosition == 'top') ? _statusHeight : 0.0;
    final statusBottomShift = (_statusPosition == 'bottom') ? _statusHeight : 0.0;
    final statusLeftShift =
        ((_statusPosition == 'left') ? _statusWidth : 0.0) + permLayout.leftInset;
    final statusRightShift =
        ((_statusPosition == 'right') ? _statusWidth : 0.0) + permLayout.rightInset;

    final isControllerVisible = _shouldShowController;

    final cmdTopShift = (isControllerVisible && _cmdPanelPosition == 'top') ? (_cmdPanelHeight * _cmdPanelEffectiveScale) : 0.0;
    final cmdBottomShift = (isControllerVisible && _cmdPanelPosition == 'bottom') ? (_cmdPanelHeight * _cmdPanelEffectiveScale) : 0.0;
    final cmdLeftShift = (isControllerVisible && _cmdPanelPosition == 'left') ? (130.0 * _cmdPanelEffectiveScale) : 0.0;
    final cmdRightShift = (isControllerVisible && _cmdPanelPosition == 'right') ? (130.0 * _cmdPanelEffectiveScale) : 0.0;

    // SafeAreaのbottom（ナビゲーションバー等）
    final safeBottom = mediaQuery.padding.bottom;

    const keyboardHeight = 176.0;
    final isKeyboardMode = isControllerVisible && _controllerMode == ControllerMode.keyboard;
    final isKeyboardAtBottom = isKeyboardMode && (_layoutPattern == 1 || _cmdPanelPosition != 'top');
    final isKeyboardAtTop = isKeyboardMode && (_layoutPattern == 2 || _cmdPanelPosition == 'top');
    final keyboardBottomShift = isKeyboardAtBottom ? (keyboardHeight + 8.0) : 0.0;
    final keyboardTopShift = isKeyboardAtTop ? (keyboardHeight + 8.0) : 0.0;

    double dpadShift(String pos) => (isControllerVisible && _controllerMode != ControllerMode.keyboard && _dpadPosition == pos) ? (150.0 * _dpadEffectiveScale + 8.0) : 0.0;
    double scShift(String pos) => (isControllerVisible && _controllerMode != ControllerMode.keyboard && _shortcutPosition == pos) ? (150.0 * _shortcutPadEffectiveScale + 8.0) : 0.0;
    // メニューボタンが同じコーナーにある場合のみシフト
    double menuShift(String pos) => (_menuButtonPosition == pos) ? 48.0 : 0.0;

    // メッセージ領域の高さ見積もり（フォントサイズ・行数+1行分・コンテナPadding・マージンから正確に算出）
    final estimatedMsgHeight = (_msgFontSize * 1.35 + 2.0) * (_msgLineCount + 1) + 14.0;

    // メッセージ領域が上部に配置されている場合のシフト量 (padTopPadding 6.0px を含む)
    double msgTopShift(String buttonCorner) {
      if (_msgPosition == 'top' || _msgPosition == buttonCorner) {
        return estimatedMsgHeight + 6.0;
      }
      return 0.0;
    }

    // メッセージ領域が下部に配置されている場合のシフト量 (メッセージ領域オフセット 12.0px を含む)
    double msgBottomShift(String buttonCorner) {
      if ((buttonCorner.startsWith('bottom') && _msgPosition == 'bottom') || _msgPosition == buttonCorner) {
        return estimatedMsgHeight + 12.0;
      }
      return 0.0;
    }

    switch (_mapButtonPosition) {
      case 'top_left':
        top = 8.0 + statusTopShift + cmdTopShift + keyboardTopShift + dpadShift('top_left') + scShift('top_left')
            + msgTopShift('top_left') + menuShift('top_left');
        left = 8.0 + statusLeftShift + cmdLeftShift;
        break;
      case 'top_right':
        top = 8.0 + statusTopShift + cmdTopShift + keyboardTopShift + dpadShift('top_right') + scShift('top_right')
            + msgTopShift('top_right') + menuShift('top_right');
        right = 8.0 + statusRightShift + cmdRightShift;
        break;
      case 'left_edge':
        final baseTop = mediaQuery.size.height * 0.4 + menuShift('left_edge');
        top = isKeyboardAtTop
            ? math.max(baseTop, statusTopShift + cmdTopShift + keyboardTopShift + menuShift('left_edge'))
            : baseTop;
        left = 8.0 + statusLeftShift + cmdLeftShift;
        break;
      case 'right_edge':
        final baseTop = mediaQuery.size.height * 0.4 + menuShift('right_edge');
        top = isKeyboardAtTop
            ? math.max(baseTop, statusTopShift + cmdTopShift + keyboardTopShift + menuShift('right_edge'))
            : baseTop;
        right = 8.0 + statusRightShift + cmdRightShift;
        break;
      case 'bottom_left':
        // _dialogBottomInset は使用しない（二重加算バグを防ぐため）
        bottom = 8.0 + safeBottom + statusBottomShift + cmdBottomShift + keyboardBottomShift
               + dpadShift('bottom_left') + scShift('bottom_left')
               + msgBottomShift('bottom_left') + menuShift('bottom_left');
        left = 8.0 + statusLeftShift + cmdLeftShift;
        break;
      case 'bottom_right':
        bottom = 8.0 + safeBottom + statusBottomShift + cmdBottomShift + keyboardBottomShift
               + dpadShift('bottom_right') + scShift('bottom_right')
               + msgBottomShift('bottom_right') + menuShift('bottom_right');
        right = 8.0 + statusRightShift + cmdRightShift;
        break;
    }

    final isFocused = _mapButtonFocus == MapButtonFocus.fullMap;

    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: ExcludeFocus(
        excluding: true,
        child: Builder(
          builder: (context) {
            return Opacity(
              opacity: isFocused ? 1.0 : 0.6,
              child: _buildFloatingCircleButton(
                isFocused: isFocused,
                icon: Icons.map,
                tooltip: '階層全体地図',
                onPressed: _showFullMapDialog,
              ),
            );
          },
        ),
      ),
    );
  }

  /// メニュー・全体地図のフローティング円形ボタン共通ビルダー（Material + InkWell で白ハイライト統一）
  Widget _buildFloatingCircleButton({
    required bool isFocused,
    required IconData icon,
    required VoidCallback onPressed,
    String? tooltip,
  }) {
    final button = Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: isFocused ? Colors.amberAccent : Colors.transparent,
          width: 2.0,
        ),
        boxShadow: isFocused
            ? [
                BoxShadow(
                  color: Colors.amberAccent.withValues(alpha: 0.6),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ]
            : null,
      ),
      child: Material(
        color: isFocused ? const Color(0xFF2E2612) : Colors.black87,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          customBorder: const CircleBorder(),
          highlightColor: TapHighlightStyle.highlightColor(),
          splashColor: TapHighlightStyle.splashColor(),
          onTap: onPressed,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Center(
              child: Icon(
                icon,
                color: isFocused ? Colors.amberAccent : Colors.white,
                size: 20,
              ),
            ),
          ),
        ),
      ),
    );
    if (tooltip != null) {
      return Tooltip(message: tooltip, child: button);
    }
    return button;
  }

  Size _resolveCurrentMapViewportSize() {
    if (_lastMapViewportSize.width > 0 && _lastMapViewportSize.height > 0) {
      return _lastMapViewportSize;
    }
    final box = _mapViewportKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      return box.size;
    }
    return Size.zero;
  }

  void _jumpCameraToMapCell(Offset targetCell) {
    final viewportSize = _resolveCurrentMapViewportSize();
    if (viewportSize.width <= 0 || viewportSize.height <= 0) return;

    final cellSize = FontManager.instance.getMapCellSize(
      useTiles: _useTiles,
      tileWidth: _tileWidth,
      tileHeight: _tileHeight,
    );
    final mapWidth = NetHackScreen.mapCols * cellSize.width;
    final mapHeight = NetHackScreen.mapRows * cellSize.height;
    final mapOffsetX = (4000.0 - mapWidth) / 2.0;
    final mapOffsetY = (3000.0 - mapHeight) / 2.0;

    final activeScale = MapCamera.extractScale(_transformationController.value);
    final effectiveScale = activeScale > 0 ? activeScale : _currentScale;
    if (effectiveScale <= 0) return;
    _currentScale = effectiveScale;

    final targetOffset = MapCamera.computeJumpTranslation(
      viewportSize: viewportSize,
      scale: effectiveScale,
      mapOffsetX: mapOffsetX,
      mapOffsetY: mapOffsetY,
      cellWidth: cellSize.width,
      cellHeight: cellSize.height,
      targetCell: targetCell,
    );

    _applyCameraTranslation(targetOffset.dx, targetOffset.dy, animate: true);
    if (!_isMapScrolledOrZoomed) {
      setState(() {
        _isMapScrolledOrZoomed = true;
      });
    }
  }

  void _showFullMapDialog() {
    final viewportSize = _resolveCurrentMapViewportSize();
    final cellSize = FontManager.instance.getMapCellSize(
      useTiles: _useTiles,
      tileWidth: _tileWidth,
      tileHeight: _tileHeight,
    );
    final mapWidth = NetHackScreen.mapCols * cellSize.width;
    final mapHeight = NetHackScreen.mapRows * cellSize.height;
    final mapOffsetX = (4000.0 - mapWidth) / 2.0;
    final mapOffsetY = (3000.0 - mapHeight) / 2.0;

    final visibleMapCellsRect = MapCamera.computeVisibleMapCellsRect(
      viewportSize: viewportSize,
      matrix: _transformationController.value,
      mapOffsetX: mapOffsetX,
      mapOffsetY: mapOffsetY,
      cellWidth: cellSize.width,
      cellHeight: cellSize.height,
      mapCols: NetHackScreen.mapCols,
      mapRows: NetHackScreen.mapRows,
    );

    showFullMapDialog(
      context: context,
      screen: _screen,
      useTiles: _useTiles,
      tileImage: _tileImage,
      tileWidth: _tileWidth,
      tileHeight: _tileHeight,
      isTransparentTileset: TilesetManager.instance.getTilesetById(_selectedTileset).isTransparent,
      visibleMapCellsRect: visibleMapCellsRect,
    ).then((targetCell) {
      if (targetCell != null && mounted && _isGameRunning) {
        _jumpCameraToMapCell(targetCell);
      }
      _ensureGameFocus();
    });
  }

  bool get _hasAnyActiveOverlay {
    return _screen.isMenuWindowVisible ||
        _screen.isTextWindowVisible ||
        _isYnVisible ||
        _isAnyKeyVisible ||
        _isGetLineVisible ||
        _isAskNameVisible;
  }

  /// 現在のUI状態に応じたキー入力コンテキスト
  KeyInputContext get _currentKeyInputContext {
    if (!_isGameRunning) {
      if (!_isGameFinished) {
        return KeyInputContext.titleScreen;
      }
      return KeyInputContext.inactive;
    }
    if (_isAnyKeyVisible) return KeyInputContext.anyKeyOverlay;
    if (_isGetLineVisible || _isAskNameVisible) {
      return KeyInputContext.textInputOverlay;
    }
    if (_isYnVisible) return KeyInputContext.yn;
    if (_screen.isTextWindowVisible) return KeyInputContext.textWindow;
    if (_screen.isMenuWindowVisible) {
      if (isExtCmdMenuPrompt(_screen.menuPrompt)) {
        return KeyInputContext.extCmdMenu;
      }
      return KeyInputContext.menu;
    }
    if (_isPermInventScrollMode && _isPermInventVisibleForContext(context)) {
      return KeyInputContext.permInvent;
    }
    if (_waitingForInput) return KeyInputContext.game;
    return KeyInputContext.inactive;
  }

  PermInventLayoutResult _computePermInventLayout(Size screenSize) {
    final bool enabled = _isGameRunning &&
        _isMainGameStarted &&
        _screen.permInventState.enabledByCore;
    final statusLeft = (_statusPosition == 'left') ? _statusWidth : 0.0;
    final statusRight = (_statusPosition == 'right') ? _statusWidth : 0.0;
    final bool isVerticalCmdVisible = _shouldShowController &&
        (_cmdPanelPosition == 'left' || _cmdPanelPosition == 'right');
    final verticalCmdWidth =
        isVerticalCmdVisible ? (130.0 * _cmdPanelEffectiveScale) : 0.0;
    return calculatePermInventLayout(
      enabled: enabled,
      screenWidth: screenSize.width,
      screenHeight: screenSize.height,
      position: _permInventPosition,
      widthRatio: _permInventWidthRatio,
      statusLeftWidth: statusLeft,
      statusRightWidth: statusRight,
      verticalCmdPanelWidth: verticalCmdWidth,
    );
  }

  bool _isPermInventVisibleForContext(BuildContext ctx) {
    return _computePermInventLayout(MediaQuery.of(ctx).size).isVisible;
  }

  void _scrollPermInventByLines(int direction) {
    if (!_permInventScrollController.hasClients) return;
    final pos = _permInventScrollController.position;
    final next = (pos.pixels + direction * 26.0).clamp(0.0, pos.maxScrollExtent);
    _permInventScrollController.animateTo(
      next,
      duration: const Duration(milliseconds: 90),
      curve: Curves.easeOut,
    );
  }

  void _scrollPermInventByPage(int direction) {
    if (!_permInventScrollController.hasClients) return;
    final pos = _permInventScrollController.position;
    final step = pos.viewportDimension > 0 ? pos.viewportDimension * 0.85 : 220.0;
    final next = (pos.pixels + direction * step).clamp(0.0, pos.maxScrollExtent);
    _permInventScrollController.animateTo(
      next,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
    );
  }

  void _jumpPermInventEdge(bool toTop) {
    if (!_permInventScrollController.hasClients) return;
    final pos = _permInventScrollController.position;
    final target = toTop ? 0.0 : pos.maxScrollExtent;
    _permInventScrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
    );
  }

  void _handlePermInventSpace() {
    if (_permInventScrollController.hasClients) {
      final pos = _permInventScrollController.position;
      if (pos.maxScrollExtent > 8.0 && pos.pixels < pos.maxScrollExtent - 4.0) {
        _scrollPermInventByPage(1);
        return;
      }
      _jumpPermInventEdge(true);
    }
    if (_isPermInventScrollMode) {
      setState(() => _isPermInventScrollMode = false);
    }
  }

  void _exitPermInventScrollMode({required bool resetScroll}) {
    if (resetScroll) {
      _jumpPermInventEdge(true);
    }
    if (_isPermInventScrollMode) {
      setState(() => _isPermInventScrollMode = false);
    }
  }

  void _triggerPermInventItemAction(MenuItemData item) {
    if (item.accelerator <= 0) return;
    if (_isPermInventScrollMode) {
      setState(() => _isPermInventScrollMode = false);
    }
    _ensureGameFocus();
    _workerSendPort?.send({
      'type': 'trigger_item_action',
      'invlet': item.accelerator,
    });
  }

  void _handlePermInventItemTap(MenuItemData item) {
    if (!_isGameRunning ||
        !_isMainGameStarted ||
        !_waitingForInput ||
        _hasAnyActiveOverlay) {
      return;
    }
    _triggerPermInventItemAction(item);
  }

  void _handlePermInventKeySelect(int charCode) {
    if (!_isGameRunning ||
        !_isMainGameStarted ||
        !_waitingForInput ||
        _hasAnyActiveOverlay ||
        !_isPermInventScrollMode) {
      return;
    }
    for (final item in _screen.permInventState.items) {
      if (item.ident != 0 && item.accelerator == charCode) {
        _triggerPermInventItemAction(item);
        return;
      }
    }
  }

  /// ルートの Focus ウィジェットから呼び出される物理キーイベントハンドラ
  KeyEventResult _onHardwareKey(FocusNode node, KeyEvent event) {
    // マップ画面のフローティングボタン（メニュー／全体地図）にフォーカスがある時の事前判定
    // ※各種オーバーレイやダイアログ表示中はマップボタンフォーカス判定を行わない
    if (_mapButtonFocus != MapButtonFocus.none &&
        !_isYnVisible &&
        !_isGetLineVisible &&
        !_isAskNameVisible &&
        !_isAnyKeyVisible &&
        !_screen.isTextWindowVisible &&
        !_screen.isMenuWindowVisible) {
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        setState(() => _mapButtonFocus = MapButtonFocus.none);
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.enter ||
          event.logicalKey == LogicalKeyboardKey.numpadEnter ||
          event.logicalKey == LogicalKeyboardKey.space) {
        final focused = _mapButtonFocus;
        setState(() => _mapButtonFocus = MapButtonFocus.none);
        if (focused == MapButtonFocus.menu) {
          _openMenu(context);
        } else if (focused == MapButtonFocus.fullMap) {
          _showFullMapDialog();
        }
        return KeyEventResult.handled;
      }
      // Tab 以外のキー（移動キーやコマンドキー等）が押された場合は、ボタンフォーカスを解除してそのまま通常処理へ流す
      if (event.logicalKey != LogicalKeyboardKey.tab) {
        setState(() => _mapButtonFocus = MapButtonFocus.none);
      }
    }

    final keyInputContext = _currentKeyInputContext;
    final isShift = HardwareKeyboard.instance.isShiftPressed;
    final isCtrl = HardwareKeyboard.instance.isControlPressed;
    final isAlt = HardwareKeyboard.instance.isAltPressed;
    final isTextFieldFocused =
        FocusManager.instance.primaryFocus?.context?.widget is EditableText;
    final isAnyKeyButtonFocused = _isAnyKeyVisible &&
        _anyKeyOverlayKey.currentState != null &&
        _anyKeyOverlayKey.currentState!.focusTarget != AnyKeyFocusTarget.none;

    final action = HardwareKeyRouter.route(
      event: event,
      context: keyInputContext,
      numberPadMode: _numberPadMode,
      ynChoices: _ynChoices,
      ynQuestion: _ynQuestion,
      ynDefault: _ynDefault,
      isShiftPressed: isShift,
      isControlPressed: isCtrl,
      isAltPressed: isAlt,
      isTextFieldFocused: isTextFieldFocused,
      isAnyKeyButtonFocused: isAnyKeyButtonFocused,
      hasPermInvent: _isPermInventVisibleForContext(context),
    );

    switch (action) {
      case TitleTab(:final forward):
        const targets = [
          TitleScreenFocusTarget.language,
          TitleScreenFocusTarget.startGame,
          TitleScreenFocusTarget.settings,
          TitleScreenFocusTarget.guidebook,
          TitleScreenFocusTarget.spoilers,
          TitleScreenFocusTarget.darthackHelp,
        ];
        setState(() {
          if (_titleFocus == TitleScreenFocusTarget.none) {
            _titleFocus = forward ? targets.first : targets.last;
          } else {
            final currentIndex = targets.indexOf(_titleFocus);
            if (currentIndex == -1) {
              _titleFocus = targets.first;
            } else if (forward) {
              _titleFocus = (currentIndex + 1 < targets.length)
                  ? targets[currentIndex + 1]
                  : targets.first;
            } else {
              _titleFocus = (currentIndex > 0)
                  ? targets[currentIndex - 1]
                  : targets.last;
            }
          }
        });
        return KeyEventResult.handled;

      case TitleSubmit():
        if (!_canStartGame) return KeyEventResult.handled;
        switch (_titleFocus) {
          case TitleScreenFocusTarget.none:
          case TitleScreenFocusTarget.startGame:
            _startGame();
            break;
          case TitleScreenFocusTarget.language:
            _changeLanguage(_selectedLanguage == 'ja' ? 'en' : 'ja');
            break;
          case TitleScreenFocusTarget.settings:
            _showSettingsDialog();
            break;
          case TitleScreenFocusTarget.guidebook:
            GuidebookDialog.show(context).then((_) => _ensureGameFocus());
            break;
          case TitleScreenFocusTarget.spoilers:
            SpoilerDialog.show(context).then((_) => _ensureGameFocus());
            break;
          case TitleScreenFocusTarget.darthackHelp:
            DartHackHelpDialog.show(context).then((_) => _ensureGameFocus());
            break;
        }
        return KeyEventResult.handled;

      case TitleSpaceAction():
        if (!_canStartGame) return KeyEventResult.handled;
        switch (_titleFocus) {
          case TitleScreenFocusTarget.language:
            _changeLanguage(_selectedLanguage == 'ja' ? 'en' : 'ja');
            break;
          case TitleScreenFocusTarget.startGame:
            _startGame();
            break;
          case TitleScreenFocusTarget.settings:
            _showSettingsDialog();
            break;
          case TitleScreenFocusTarget.guidebook:
            GuidebookDialog.show(context).then((_) => _ensureGameFocus());
            break;
          case TitleScreenFocusTarget.spoilers:
            SpoilerDialog.show(context).then((_) => _ensureGameFocus());
            break;
          case TitleScreenFocusTarget.darthackHelp:
            DartHackHelpDialog.show(context).then((_) => _ensureGameFocus());
            break;
          case TitleScreenFocusTarget.none:
            // 未フォーカス時は誤爆防止
            break;
        }
        return KeyEventResult.handled;

      case TitleSelectLanguage(:final language):
        if (_selectedLanguage != language) {
          _changeLanguage(language);
        }
        return KeyEventResult.handled;

      case TitleEscape():
        if (_titleFocus != TitleScreenFocusTarget.none) {
          setState(() => _titleFocus = TitleScreenFocusTarget.none);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;

      case OpenDrawerMenu():
        if (_isDrawerOpen) {
          _closeDrawer();
        } else {
          _openMenu(context);
        }
        return KeyEventResult.handled;

      case OpenFullMap():
        _showFullMapDialog();
        return KeyEventResult.handled;

      case GameTab(:final forward):
        final currentStop = _isPermInventScrollMode
            ? GameFocusStop.permInvent
            : (_mapButtonFocus == MapButtonFocus.menu
                ? GameFocusStop.menu
                : (_mapButtonFocus == MapButtonFocus.fullMap
                    ? GameFocusStop.fullMap
                    : GameFocusStop.none));
        final nextStop = cycleGameFocusStop(
          current: currentStop,
          forward: forward,
          hasMenuButton: _isMenuButtonVisible,
          hasMapButton: _isMapButtonVisible,
          hasPermInvent: _isPermInventVisibleForContext(context),
        );
        setState(() {
          switch (nextStop) {
            case GameFocusStop.menu:
              _isPermInventScrollMode = false;
              _mapButtonFocus = MapButtonFocus.menu;
              break;
            case GameFocusStop.fullMap:
              _isPermInventScrollMode = false;
              _mapButtonFocus = MapButtonFocus.fullMap;
              break;
            case GameFocusStop.permInvent:
              _mapButtonFocus = MapButtonFocus.none;
              _isPermInventScrollMode = true;
              break;
            case GameFocusStop.none:
              _isPermInventScrollMode = false;
              _mapButtonFocus = MapButtonFocus.none;
              break;
          }
        });
        return KeyEventResult.handled;

      case AnyKeyTab(:final forward):
        _anyKeyOverlayKey.currentState?.cycleFocus(forward);
        return KeyEventResult.handled;

      case AnyKeySubmit():
        _anyKeyOverlayKey.currentState?.submitFocused();
        return KeyEventResult.handled;

      case SendKey(:final code, :final label):
        if (_isGetLineVisible && code == 27) {
          _sendGetLineResult(null);
          return KeyEventResult.handled;
        }
        if (_isAskNameVisible && code == 27) {
          _sendAskNameResult(null);
          return KeyEventResult.handled;
        }
        if (_isAnyKeyVisible) {
          if (code == 27) {
            _closeAnyKeyOverlay();
          } else if (_anyKeyOverlayKey.currentState != null) {
            _anyKeyOverlayKey.currentState!.handlePhysicalKeyCode(code);
          } else {
            _sendAnyKeyLookup(code);
          }
          return KeyEventResult.handled;
        }
        if (_screen.isMenuWindowVisible && code == 27) {
          _sendMenuCancel();
          return KeyEventResult.handled;
        }
        if (_waitingForInput) {
          _sendFfiKey(code, label);
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case SendYn(:final code):
        _sendYnResult(code);
        return KeyEventResult.handled;

      case YnAppendChar(:final char):
        _ynOverlayKey.currentState?.appendText(char);
        return KeyEventResult.handled;

      case YnBackspace():
        _ynOverlayKey.currentState?.deleteChar();
        return KeyEventResult.handled;

      case YnClear():
        _ynOverlayKey.currentState?.clearText();
        return KeyEventResult.handled;

      case YnSubmit():
        _ynOverlayKey.currentState?.submit();
        return KeyEventResult.handled;

      case TextOverlayAppendChar(:final char):
        if (_isGetLineVisible) {
          _getLineOverlayKey.currentState?.appendText(char);
        } else if (_isAskNameVisible) {
          if (char == ' ' &&
              _askNameOverlayKey.currentState?.currentFocusTarget ==
                  AskNameFocusTarget.playMode) {
            _askNameOverlayKey.currentState?.cyclePlayMode(true);
          } else {
            _askNameOverlayKey.currentState?.appendText(char);
          }
        } else if (_screen.isMenuWindowVisible) {
          _menuOverlayKey.currentState?.appendFilterText(char);
        }
        return KeyEventResult.handled;

      case TextOverlayBackspace():
        if (_isGetLineVisible) {
          _getLineOverlayKey.currentState?.deleteChar();
        } else if (_isAskNameVisible) {
          _askNameOverlayKey.currentState?.deleteChar();
        } else if (_screen.isMenuWindowVisible) {
          _menuOverlayKey.currentState?.deleteFilterChar();
        }
        return KeyEventResult.handled;

      case TextOverlayClear():
        if (_isGetLineVisible) {
          _getLineOverlayKey.currentState?.clearText();
        } else if (_isAskNameVisible) {
          _askNameOverlayKey.currentState?.clearText();
        } else if (_screen.isMenuWindowVisible) {
          _menuOverlayKey.currentState?.clearFilterText();
        }
        return KeyEventResult.handled;

      case TextOverlaySubmit():
        if (_isGetLineVisible) {
          if (_getLineOverlayKey.currentState != null) {
            _getLineOverlayKey.currentState!.submit();
          } else {
            _sendGetLineResult(_getlineController.text);
          }
        } else if (_isAskNameVisible) {
          if (_askNameOverlayKey.currentState != null) {
            _askNameOverlayKey.currentState!.submit();
          } else {
            _sendAskNameResult(_askNameController.text);
          }
        } else if (_screen.isMenuWindowVisible) {
          _menuOverlayKey.currentState?.submitExtCmdSelection();
        }
        return KeyEventResult.handled;

      case TextOverlayMoveCandidate(:final delta):
        if (_isGetLineVisible) {
          _getLineOverlayKey.currentState?.moveCandidate(delta);
        } else if (_isAskNameVisible) {
          _askNameOverlayKey.currentState?.moveSaveSelection(delta);
        } else if (_screen.isMenuWindowVisible) {
          _menuOverlayKey.currentState?.moveExtCmdCandidate(delta);
        }
        return KeyEventResult.handled;

      case TextOverlayPage(:final direction):
        if (_isGetLineVisible) {
          _getLineOverlayKey.currentState?.pageScroll(direction);
        } else if (_screen.isMenuWindowVisible) {
          _menuOverlayKey.currentState?.pageScroll(direction);
        }
        return KeyEventResult.handled;

      case TextOverlayAutocomplete():
        if (_isGetLineVisible) {
          _getLineOverlayKey.currentState?.autocompleteCandidate();
        } else if (_screen.isMenuWindowVisible) {
          _menuOverlayKey.currentState?.autocompleteExtCmdCandidate();
        }
        return KeyEventResult.handled;

      case TextOverlayHorizontalMove(:final direction):
        if (_isAskNameVisible) {
          _askNameOverlayKey.currentState?.handleHorizontalMove(direction);
        }
        return KeyEventResult.handled;

      case TextOverlaySpace():
        if (_isAskNameVisible) {
          _askNameOverlayKey.currentState?.handleSpace();
        }
        return KeyEventResult.handled;

      case TextOverlayTab(:final forward):
        if (_isGetLineVisible) {
          _getLineOverlayKey.currentState?.cycleFocus(forward);
        } else if (_isAskNameVisible) {
          _askNameOverlayKey.currentState?.cycleFocus(forward);
        } else if (_isYnVisible) {
          _ynOverlayKey.currentState?.cycleFocus(forward);
        } else if (_screen.isTextWindowVisible) {
          _textOverlayKey.currentState?.cycleFocus(forward);
        } else if (_screen.isMenuWindowVisible) {
          _menuOverlayKey.currentState?.cycleFocus(forward);
        }
        return KeyEventResult.handled;

      case MenuTab(:final forward):
        if (_screen.isMenuWindowVisible) {
          _menuOverlayKey.currentState?.cycleFocus(forward);
        }
        return KeyEventResult.handled;

      case SubmitText():
        if (_screen.isTextWindowVisible) {
          if (_textOverlayKey.currentState != null) {
            _textOverlayKey.currentState!.submit();
          } else {
            _sendFfiKey(32, "Space");
          }
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case DismissText():
        if (_screen.isTextWindowVisible) {
          if (_textOverlayKey.currentState != null) {
            _textOverlayKey.currentState!.dismiss();
          } else {
            _sendFfiKey(32, "Space");
          }
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case TextSpaceAction():
        if (_screen.isTextWindowVisible) {
          _textOverlayKey.currentState?.handleSpace();
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case TextScroll(:final direction):
        if (_screen.isTextWindowVisible) {
          _textOverlayKey.currentState?.scroll(direction);
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case TextPage(:final direction, :final step):
        if (_screen.isTextWindowVisible) {
          _textOverlayKey.currentState?.pageScroll(direction, step);
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case TextJumpEdge(:final toTop):
        if (_screen.isTextWindowVisible) {
          _textOverlayKey.currentState?.jumpToEdge(toTop);
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuSelectAll():
        if (_screen.isMenuWindowVisible) {
          final dotItem = _findMenuItemByAccelerator(46 /* '.' */);
          if (dotItem != null || _screen.menuHow == 1 /* PICK_ONE */) {
            if (dotItem != null) {
              _executeMenuItemSelection(dotItem);
            }
            return KeyEventResult.handled;
          }
          _menuOverlayKey.currentState?.handleSelectAll();
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuDeselectAll():
        if (_screen.isMenuWindowVisible) {
          final dashItem = _findMenuItemByAccelerator(45 /* '-' */);
          if (dashItem != null || _screen.menuHow == 1 /* PICK_ONE */) {
            if (dashItem != null) {
              _executeMenuItemSelection(dashItem);
            }
            return KeyEventResult.handled;
          }
          _menuOverlayKey.currentState?.handleDeselectAll();
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuInvertAll():
        if (_screen.isMenuWindowVisible) {
          final atItem = _findMenuItemByAccelerator(64 /* '@' */);
          if (atItem != null || _screen.menuHow == 1 /* PICK_ONE */) {
            if (atItem != null) {
              _executeMenuItemSelection(atItem);
            }
            return KeyEventResult.handled;
          }
          _menuOverlayKey.currentState?.handleInvertAll();
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuJumpEdge(:final toTop):
        if (_screen.isMenuWindowVisible) {
          final edgeItem = _findMenuItemByAccelerator(toTop ? 94 /* '^' */ : 124 /* '|' */);
          if (edgeItem != null && _screen.menuHow == 1 /* PICK_ONE */) {
            _executeMenuItemSelection(edgeItem);
            return KeyEventResult.handled;
          }
          _menuOverlayKey.currentState?.jumpToEdge(toTop);
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuDigit(:final digit):
        if (_screen.isMenuWindowVisible) {
          if (_menuPendingCount == null && digit == 0) {
            // 先頭の 0 は無視
            return KeyEventResult.handled;
          }
          final current = _menuPendingCount ?? 0;
          if (current < 100000) {
            final next = current * 10 + digit;
            setState(() {
              _menuPendingCount = next.clamp(0, 100000);
            });
          }
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuCountBackspace():
        if (_screen.isMenuWindowVisible) {
          if (_menuPendingCount != null) {
            final next = _menuPendingCount! ~/ 10;
            setState(() {
              _menuPendingCount = next > 0 ? next : null;
            });
          }
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuAccelerator(:final code):
        if (_screen.isMenuWindowVisible) {
          final item = _findMenuItemByAccelerator(code);
          if (item != null) {
            _executeMenuItemSelection(item);
          }
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuSubmit():
        if (_screen.isMenuWindowVisible) {
          if (_screen.menuItems.isEmpty && _screen.textLines.isNotEmpty) {
            _sendFfiKey(10, "Enter");
            return KeyEventResult.handled;
          }
          if (_screen.menuHow == 0 /* PICK_NONE */) {
            _sendMenuCancel();
          } else if (_screen.menuHow == 1 /* PICK_ONE */) {
            if (_menuOverlayKey.currentState?.currentFocusTarget == MenuFocusTarget.cancel) {
              _sendMenuCancel();
              return KeyEventResult.handled;
            }
            // autopickup_exception 等の特定メニューでのみ事前選択（「x - このメニューを終了」等）を実行し、
            // 死亡時所持品一覧や通常の閲覧系メニューでは Enter で安全に画面を閉じる
            final isAutopickupMenu = _screen.menuPrompt.contains('autopickup') ||
                _screen.menuPrompt.contains('自動拾い');
            final preselected = _menuSelectedCounts.entries
                .where((e) => e.key != 0 && e.key != 4294967294)
                .firstOrNull;
            if (isAutopickupMenu && preselected != null) {
              _sendMenuSelection(preselected.key, preselected.value);
            } else {
              _sendMenuCancel();
            }
          } else {
            if (_menuOverlayKey.currentState != null) {
              _menuOverlayKey.currentState!.submit();
            } else {
              _sendMenuSelections(_menuSelectedCounts);
            }
          }
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuCancel():
        if (_screen.isMenuWindowVisible) {
          if (_menuPendingCount != null && _menuPendingCount! > 0) {
            // 数量入力中なら数量のみをクリア（メニューは閉じない）
            setState(() {
              _menuPendingCount = null;
            });
            return KeyEventResult.handled;
          }
          if (_screen.menuItems.isEmpty && _screen.textLines.isNotEmpty) {
            _sendFfiKey(27, "ESC");
            return KeyEventResult.handled;
          }
          _sendMenuCancel();
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuScroll(:final direction):
        if (_screen.isMenuWindowVisible) {
          _menuOverlayKey.currentState?.scroll(direction);
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuHorizontalScroll(:final direction):
        if (_screen.isMenuWindowVisible) {
          _menuOverlayKey.currentState?.scrollHorizontal(direction);
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuHorizontalJumpEdge(:final toLeft):
        if (_screen.isMenuWindowVisible) {
          _menuOverlayKey.currentState?.jumpToHorizontalEdge(toLeft);
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuPage(:final direction):
        if (_screen.isMenuWindowVisible) {
          final pageItem = _findMenuItemByAccelerator(direction > 0 ? 62 /* '>' */ : 60 /* '<' */);
          if (pageItem != null && _screen.menuHow == 1 /* PICK_ONE */) {
            _executeMenuItemSelection(pageItem);
            return KeyEventResult.handled;
          }
          _menuOverlayKey.currentState?.pageScroll(direction);
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case MenuSpaceAction():
        if (_screen.isMenuWindowVisible) {
          _menuOverlayKey.currentState?.handleSpace();
          return KeyEventResult.handled;
        }
        return KeyEventResult.handled;

      case PermInventScroll(:final direction):
        _scrollPermInventByLines(direction);
        return KeyEventResult.handled;

      case PermInventPage(:final direction):
        _scrollPermInventByPage(direction);
        return KeyEventResult.handled;

      case PermInventJumpEdge(:final toTop):
        _jumpPermInventEdge(toTop);
        return KeyEventResult.handled;

      case PermInventSpaceAction():
        _handlePermInventSpace();
        return KeyEventResult.handled;

      case PermInventExit(:final resetScroll):
        _exitPermInventScrollMode(resetScroll: resetScroll);
        return KeyEventResult.handled;

      case PermInventSelectItem(:final charCode):
        _handlePermInventKeySelect(charCode);
        return KeyEventResult.handled;

      case ShowKeyboardHelp():
        _showKeyboardHelp();
        return KeyEventResult.handled;

      case ToggleFullscreen():
        if (Platform.isWindows) {
          unawaited(_toggleFullscreen());
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;

      case IgnoreKey():
        return KeyEventResult.ignored;

      case SwallowKey():
        return KeyEventResult.handled;
    }
  }

  void _showKeyboardHelp() {
    KeyboardHelpContext helpContext;
    if (!_isGameRunning) {
      if (_isAskNameVisible) {
        helpContext = KeyboardHelpContext.askName;
      } else {
        helpContext = KeyboardHelpContext.titleScreen;
      }
    } else if (_isAskNameVisible) {
      helpContext = KeyboardHelpContext.askName;
    } else if (_isGetLineVisible) {
      if (_extCmdList.isNotEmpty) {
        helpContext = KeyboardHelpContext.extCmd;
      } else {
        helpContext = KeyboardHelpContext.textInput;
      }
    } else if (_screen.isMenuWindowVisible) {
      if (isExtCmdMenuPrompt(_screen.menuPrompt)) {
        helpContext = KeyboardHelpContext.extCmd;
      } else {
        helpContext = KeyboardHelpContext.menu;
      }
    } else if (_screen.isTextWindowVisible) {
      if (_textOverlayKey.currentState?.isTopTen == true) {
        helpContext = KeyboardHelpContext.scoreboard;
      } else {
        helpContext = KeyboardHelpContext.textWindow;
      }
    } else if (_isAnyKeyVisible) {
      helpContext = KeyboardHelpContext.anyKey;
    } else if (_isYnVisible) {
      helpContext = KeyboardHelpContext.yn;
    } else if (_isPermInventScrollMode && _isPermInventVisibleForContext(context)) {
      helpContext = KeyboardHelpContext.permInvent;
    } else {
      helpContext = KeyboardHelpContext.game;
    }

    KeyboardHelpDialog.show(
      context,
      helpContext: helpContext,
      menuHow: _screen.menuHow,
      isJapanese: _selectedLanguage == 'ja',
    );
  }

  bool get _shouldShowController {
    return _isGameRunning && _isKeyboardVisible && !_hasAnyActiveOverlay;
  }

  double _controllerReservedHeight() {
    final controllerVisible = _shouldShowController;
    if (!controllerVisible) {
      return 0.0;
    }
    if (_controllerMode == ControllerMode.keyboard) {
      return 230.0; // ソフトウェアキーボードは scale 1.0 固定
    }
    // 新レイアウト: コマンドパネル(scaled) + 6(gap) + 6(上padding) + max(D-Pad, ShortcutPad) scaled
    // = cmdPanelHeight * cmdPanelEffective + 12 + max(150 * dpadEffective, 150 * shortcutPadEffective)
    final cmdPanelScaledHeight = _cmdPanelHeight * _cmdPanelEffectiveScale;
    final dpadOrShortcutScaledHeight =
        150.0 * (_dpadEffectiveScale > _shortcutPadEffectiveScale
                ? _dpadEffectiveScale
                : _shortcutPadEffectiveScale);
    return cmdPanelScaledHeight + 12.0 + dpadOrShortcutScaledHeight;
  }

  void _updateEffectiveScales(double screenWidth) {
    final result = calculatePadClamp(
      dpadScale: _dpadScale,
      shortcutPadScale: _shortcutPadScale,
      screenWidth: screenWidth,
    );
    _dpadEffectiveScale = result.dpadEffectiveScale;
    _shortcutPadEffectiveScale = result.shortcutPadEffectiveScale;
    _cmdPanelEffectiveScale = _cmdPanelScale; // CmdPanel はクランプなし
  }

  double _dialogBottomInset(BuildContext context) {
    final safeBottom = MediaQuery.of(context).padding.bottom;
    final reserved = _controllerReservedHeight();
    return reserved > 0.0 ? reserved + safeBottom + 12.0 : 16.0;
  }

  void _handleNativeKeyEvent(String key) {
    if (!_isGameRunning || !_waitingForInput) return;

    int action = 0;
    if (key == 'volume_up') {
      action = _volupAction;
    } else if (key == 'volume_down') {
      action = _voldownAction;
    } else if (key == 'back') {
      action = _backAction;
    }

    if (action != 0) {
      _sendFfiKey(action, "PhysicalKey($key)");
    }
  }

  MenuItemData? _findMenuItemByAccelerator(int code) {
    return _screen.menuItems.cast<MenuItemData?>().firstWhere(
          (i) => i != null && i.accelerator == code && i.ident != 0 && i.ident != 4294967294,
          orElse: () => null,
        );
  }

  void _executeMenuItemSelection(MenuItemData item) {
    if (_screen.menuHow == 0 /* PICK_NONE */) {
      return;
    }
    final pendingCount = _menuPendingCount;
    setState(() {
      _menuPendingCount = null;
    });
    if (_screen.menuHow == 1 /* PICK_ONE */) {
      // 数量未指定時は -1（全量ドロップ）、指定時は指定数量を送信
      _sendMenuSelection(item.ident, pendingCount ?? -1);
    } else {
      if (pendingCount != null && pendingCount > 0) {
        setState(() {
          _menuSelectedCounts[item.ident] = pendingCount;
        });
        _menuOverlayKey.currentState?.setSelectedCount(item.ident, pendingCount);
      } else {
        _menuOverlayKey.currentState?.toggleSelectionById(item.ident);
      }
    }
  }

  int _parseMaxCount(String text) => ItemCountParser.parseMaxCount(text);

  String _cleanItemText(String text) {
    final trimmed = text.trim();
    int i = 0;
    while (i < trimmed.length) {
      final code = trimmed.codeUnitAt(i);
      if (code >= 48 && code <= 57) {
        i++;
      } else {
        break;
      }
    }
    return i > 0 ? trimmed.substring(i).trim() : trimmed;
  }

  void _handleAmountSelection(MenuItemData item, int amount) {
    if (amount <= 0) return;
    final isMultiSelectMenu = !isExtCmdMenuPrompt(_screen.menuPrompt) && _screen.menuHow > 1;
    if (isMultiSelectMenu) {
      setState(() {
        _menuSelectedCounts[item.ident] = amount;
      });
      _menuOverlayKey.currentState?.setSelectedCount(item.ident, amount);
    } else {
      _sendMenuSelection(item.ident, amount);
    }
  }

  Future<void> _onMenuItemLongPress(MenuItemData item) async {
    if (item.ident == 0) return;
    if (!ItemCountParser.isQuantitySelectionAllowed(_screen.menuPrompt, _screen.menuHow)) {
      final isMultiSelectMenu = !isExtCmdMenuPrompt(_screen.menuPrompt) && _screen.menuHow > 1;
      if (isMultiSelectMenu) {
        _toggleMenuSelection(item.ident);
      } else {
        _sendMenuSelection(item.ident);
      }
      return;
    }
    final maxCount = _parseMaxCount(item.text);
    if (maxCount <= 1) return;

    final selected = await showDialog<int>(
      context: context,
      builder: (context) => AmountSelectorDialog(
        itemName: _cleanItemText(item.text),
        maxCount: maxCount,
        tileImage: _tileImage,
        tileWidth: _tileWidth,
        tileHeight: _tileHeight,
        tileIndex: item.tile,
      ),
    );

    if (selected != null && selected > 0) {
      _handleAmountSelection(item, selected);
    }
  }

  String _utf8DecodeLossy(Pointer<Utf8> ptr) {
    if (ptr == nullptr) return '';
    final Pointer<Uint8> temp = ptr.cast<Uint8>();
    int len = 0;
    while (temp[len] != 0) {
      len++;
    }
    final bytes = temp.asTypedList(len);
    return const Utf8Decoder(allowMalformed: true).convert(bytes);
  }

  void _loadExtCmds() {
    try {
      final ffi = NetHackFfi(_selectedLanguage);
      final ptr = ffi.getExtCmdsFlutter();
      if (ptr != nullptr) {
        final extCmdsStr = _utf8DecodeLossy(ptr);
        final parsed = <ExtCmdEntry>[];
        final rawItems = extCmdsStr.split('\n');

        for (final raw in rawItems) {
          final item = raw.trim();
          if (item.isEmpty) continue;

          final tabIndex = item.indexOf('\t');
          final rawCommand = tabIndex >= 0 ? item.substring(0, tabIndex).trim() : item;
          if (rawCommand.isEmpty) continue;

          final command = rawCommand.startsWith('#') ? rawCommand : '#$rawCommand';
          final description = tabIndex >= 0 ? item.substring(tabIndex + 1).trim() : '';
          parsed.add(ExtCmdEntry(command: command, description: description));
        }

        setState(() {
          _extCmdList = parsed;
        });
        _extCmdFilterController.clear();
      }
    } catch (e) {
      debugPrint("Error loading extcmds: $e");
    }
  }

  void _sendYnResult(int result) {
    _workerSendPort?.send({
      'type': 'yn_result',
      'result': result,
    });
    setState(() {
      _isYnVisible = false;
      _isAnyKeyVisible = false;
      _anyKeyDescription = null;
      _mapButtonFocus = MapButtonFocus.none;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureGameFocus());
  }

  void _sendYnTextResult(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    final parsed = YnChoiceParser.parse(
      question: _ynQuestion,
      choices: _ynChoices,
      defaultChoice: _ynDefault,
    );

    if (parsed.type == YnPromptType.countInput) {
      // 数量分割: 1文字目を yn_result で送信し、2文字目以降と Enter (10) をキーキューに連続供給して get_count を自動確定
      final firstCode = trimmed.codeUnitAt(0);
      final remaining = trimmed.substring(1);
      _sendYnResult(firstCode);
      _workerSendPort?.send({
        'type': 'keys',
        'keys': [...remaining.codeUnits, 10],
      });
    } else {
      // 通常のスロット文字または記号選択
      _sendYnResult(trimmed.codeUnitAt(0));
    }
  }

  void _sendGetLineResult(String? result) {
    // NetHack Cコアの getlin() 仕様に準拠し、キャンセル時 (result == null) は "\x1b" ("\033") を返送する。
    // これにより階層テレポート (level_tele) や "O" オプション変更 (autopickup_exception 等) での ESC キャンセルが正しく機能する。
    _workerSendPort?.send({
      'type': 'getline_result',
      'result': result ?? '\x1b',
    });
    setState(() {
      _isGetLineVisible = false;
      _mapButtonFocus = MapButtonFocus.none;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureGameFocus());
  }

  void _sendAskNameResult(String? result) {
    _workerSendPort?.send({
      'type': 'askname_result',
      'result': result,
      'mode': _selectedPlayMode.index,
    });
    setState(() {
      _isAskNameVisible = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureGameFocus());
    if (result != null && result.isNotEmpty) {
      AppPrefs.getInstance().then((prefs) {
        prefs.setString("lastUsername", result);
      });
    }
  }

  /// テレメトリ有効時にゲーム状態および実画面 UI 座標を JSON 出力する。
  void _dumpAutomationTelemetry() {
    if (!AutomationTelemetry.isActive || !mounted) return;
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;

    String overlay = 'none';
    if (_isAskNameVisible) {
      overlay = 'askname';
    } else if (_isYnVisible) {
      overlay = 'yn';
    } else if (_isAnyKeyVisible) {
      overlay = 'anykey';
    } else if (_isGetLineVisible) {
      overlay = 'getline';
    } else if (_screen.isMenuWindowVisible) {
      overlay = 'menu';
    } else if (_screen.isTextWindowVisible) {
      overlay = 'text';
    }

    final mapRows = <String>[
      for (final row in _screen.mapGrid)
        row.map((g) => g.char.isEmpty ? ' ' : g.char).join(),
    ];

    final uiBounds = <String, dynamic>{};
    final msgRect = AutomationTelemetry.captureKeyBounds(
      _telemetryMessageKey,
      dpr,
    );
    if (msgRect != null) uiBounds['messageBox'] = msgRect;
    final statusRect = AutomationTelemetry.captureKeyBounds(
      _telemetryStatusKey,
      dpr,
    );
    if (statusRect != null) uiBounds['statusBar'] = statusRect;
    final dpadRect = AutomationTelemetry.captureKeyBounds(
      _telemetryDpadKey,
      dpr,
    );
    if (dpadRect != null) uiBounds['dpad'] = dpadRect;
    final shortcutRect = AutomationTelemetry.captureKeyBounds(
      _telemetryShortcutKey,
      dpr,
    );
    if (shortcutRect != null) uiBounds['shortcutPad'] = shortcutRect;
    final mapViewportRect = AutomationTelemetry.captureKeyBounds(
      _mapViewportKey,
      dpr,
    );
    if (mapViewportRect != null) uiBounds['mapViewport'] = mapViewportRect;

    if (_screen.isMenuWindowVisible) {
      final menuBounds = _menuOverlayKey.currentState?.collectTelemetryBounds(
        dpr,
      );
      if (menuBounds != null) {
        uiBounds.addAll(menuBounds);
      }
    }

    final mapCamera = AutomationTelemetry.captureMapGridTransform(
      mapPaintKey: _telemetryMapPaintKey,
      devicePixelRatio: dpr,
      useTiles: _useTiles,
      tileWidth: _tileWidth,
      tileHeight: _tileHeight,
    );

    AutomationTelemetry.writeState({
      'isGameRunning': _isGameRunning,
      'isMainGameStarted': _isMainGameStarted,
      'waitingForInput': _waitingForInput,
      'isMoreActive': _screen.isMoreActive,
      'isCmdPanelExpanded': _isCmdPanelExpanded,
      'overlay': overlay,
      'playerX': _screen.playerX,
      'playerY': _screen.playerY,
      'cursorX': _screen.cursorX,
      'cursorY': _screen.cursorY,
      'ynQuestion': _ynQuestion,
      'ynChoices': _ynChoices,
      'menuPrompt': _screen.menuPrompt,
      'menuHow': _screen.menuHow,
      'menuItems': [
        for (final it in _screen.menuItems)
          {
            'ident': it.ident,
            'accel': it.accelerator >= 0x21 && it.accelerator <= 0x7E
                ? String.fromCharCode(it.accelerator)
                : '',
            'text': it.text,
          },
      ],
      'messages': List<String>.from(_screen.messages),
      'statusLines': List<String>.from(_screen.statusLines),
      'map': mapRows,
      'uiBounds': uiBounds,
      'mapCamera': ?mapCamera,
    });
  }

  @override
  void dispose() {
    _telemetryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _cameraAnimController.dispose();
    _mapAnimController.dispose();
    _transformationController.dispose();
    _focusNode.dispose();
    _drawerFocusNode.dispose();
    _getlineController.dispose();
    _askNameController.dispose();
    _extCmdFilterController.dispose();
    _extCmdMenuFilterController.dispose();
    _permInventScrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    debugPrint('[Lifecycle] AppLifecycleState changed to: $state');
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      SoundManager.instance.pauseForBackground();
    } else if (state == AppLifecycleState.resumed) {
      SoundManager.instance.resumeFromBackground();
      unawaited(_reloadDebugVfxTuning());
    }
  }

  void _sendAnimationSettingsToWorker() {
    _workerSendPort?.send({
      'type': 'set_animation_settings',
      'enabled': _mapAnimationEnabled,
      'speed': _mapAnimationSpeed.prefValue,
    });
    _workerSendPort?.send({
      'type': 'set_floating_text_enabled',
      'enabled': _floatingTextEnabled,
    });
  }

  void _onCameraAnimTick() {
    // 画面酔い防止のため、主人公の移動補間と同じ Curves.easeOutQuad で完全同期させる
    final t = Curves.easeOutQuad.transform(_cameraAnimController.value);
    final tx = ui.lerpDouble(_cameraStartTx, _cameraTargetTx, t) ?? _cameraTargetTx;
    final ty = ui.lerpDouble(_cameraStartTy, _cameraTargetTy, t) ?? _cameraTargetTy;
    // ズーム操作と競合しないよう、毎フレーム最新の2Dスケールを維持して平行移動のみ更新
    final activeScale = MapCamera.extractScale(_transformationController.value);
    final scale = activeScale > 0 ? activeScale : _currentScale;
    _transformationController.value = MapCamera.buildTransform(
      scale: scale,
      tx: tx,
      ty: ty,
    );
  }

  void _applyCameraTranslation(double targetTx, double targetTy, {required bool animate}) {
    // 同一目標へ向かって既に補間中なら中断せず完走させる（cliparound→curs→request_input 重複対策）
    if (_cameraAnimController.isAnimating &&
        animate &&
        _mapAnimationEnabled &&
        MapCamera.isSameTarget(_cameraTargetTx, _cameraTargetTy, targetTx, targetTy)) {
      return;
    }

    _cameraAnimController.stop();
    final currentMatrix = _transformationController.value;
    final currentTx = currentMatrix.storage[12];
    final currentTy = currentMatrix.storage[13];
    final activeScale = MapCamera.extractScale(currentMatrix);
    final scale = activeScale > 0 ? activeScale : _currentScale;
    _currentScale = scale;

    final dist = (targetTx - currentTx).abs() + (targetTy - currentTy).abs();
    if (!animate || !_mapAnimationEnabled || dist < 1.0) {
      _cameraTargetTx = targetTx;
      _cameraTargetTy = targetTy;
      _transformationController.value = MapCamera.buildTransform(
        scale: scale,
        tx: targetTx,
        ty: targetTy,
      );
      return;
    }

    _cameraStartTx = currentTx;
    _cameraStartTy = currentTy;
    _cameraTargetTx = targetTx;
    _cameraTargetTy = targetTy;
    final motion = _mapAnimController.tuning.motion;
    final ms = (motion.cameraFollowMs * motion.multiplierForMode(_mapAnimationSpeed.cMode))
        .round()
        .clamp(16, 1200);
    _cameraAnimController.duration = Duration(milliseconds: ms);
    _cameraAnimController.forward(from: 0.0);
  }

  /// 進行中の全マップ＆カメラアニメーションを即座に完了位置へスナップする（NethackModern 方式）。
  void _snapAllAnimations({bool advanceTurn = false}) {
    if (_cameraAnimController.isAnimating) {
      _cameraAnimController.stop();
      final activeScale = MapCamera.extractScale(_transformationController.value);
      final scale = activeScale > 0 ? activeScale : _currentScale;
      _transformationController.value = MapCamera.buildTransform(
        scale: scale,
        tx: _cameraTargetTx,
        ty: _cameraTargetTy,
      );
    }
    _mapAnimController.snapAll(
      minAcceptedTurnId: advanceTurn ? _lastInputRequestId : null,
    );
  }

  Future<void> _sendAutosaveSettingsToWorker() async {
    final prefs = await AppPrefs.getInstance();
    final enabled = prefs.getBool('autosave_enabled') ?? true;
    final interval = prefs.getInt('autosave_interval') ?? 50;
    _workerSendPort?.send({
      'type': 'set_autosave_settings',
      'enabled': enabled,
      'interval': interval,
    });
  }

  Future<void> _sendStatusOptionsToWorker({
    required bool hitpointbar,
    required bool hiliteStatus,
    required bool timeOpt,
    required bool showexp,
    required int statuslines,
    required bool weaponstatus,
    required bool armorstatus,
    required bool terrainstatus,
    required String statusLineLayout,
  }) async {
    _workerSendPort?.send({
      'type': 'request_status_options_change',
      'hitpointbar': hitpointbar,
      'hilite_status': hiliteStatus,
      'time': timeOpt,
      'showexp': showexp,
      'statuslines': statuslines,
      'weaponstatus': weaponstatus,
      'armorstatus': armorstatus,
      'terrainstatus': terrainstatus,
      'status_line_layout': statusLineLayout,
    });
  }

  void _centerOnPlayer(Size viewportSize) {
    if (!_isGameRunning) return;

    final cellSize = FontManager.instance.getMapCellSize(
      useTiles: _useTiles,
      tileWidth: _tileWidth,
      tileHeight: _tileHeight,
    );
    final cellWidth = cellSize.width;
    final cellHeight = cellSize.height;

    final isTargetingMode = _currentInputState == 2 /* getposInp */;
    // 通常時は playerX/Y を基準に追従し、cliparound→curs の到着順序差による誤判定を防ぐ
    final focusX = (!isTargetingMode && _screen.playerX >= 0)
        ? _screen.playerX
        : _screen.cursorX;
    final focusY = (!isTargetingMode && _screen.playerY >= 0)
        ? _screen.playerY
        : _screen.cursorY;

    // 巨大キャンバス (4000x3000) 内でのマップ全体のサイズと余白オフセット
    final mapWidth = 80 * cellWidth;
    final mapHeight = 21 * cellHeight;
    final mapOffsetX = (4000.0 - mapWidth) / 2;
    final mapOffsetY = (3000.0 - mapHeight) / 2;

    // キャンバス上の追従対象絶対ピクセル座標
    final playerX = mapOffsetX + focusX * cellWidth + (cellWidth / 2);
    final playerY = mapOffsetY + focusY * cellHeight + (cellHeight / 2);

    // コントローラの遮りを考慮し、視覚的中心に主人公が来るよう調整
    // パターン1（下部コントローラ等）: 上から40% (0.40)
    // パターン2（上部コントローラ等）: 上から60% (0.60)
    final activeScale = MapCamera.extractScale(_transformationController.value);
    if (activeScale > 0) {
      _currentScale = activeScale;
    }
    final double yRatio = (_layoutPattern == 2 || _dpadPosition.startsWith('top')) ? 0.60 : 0.40;
    final tx = (viewportSize.width / 2) - (playerX * _currentScale);
    final ty = (viewportSize.height * yRatio) - (playerY * _currentScale);

    final shouldAnimate = MapCamera.shouldAnimateFollow(
      force: _forceCameraReposition,
      isTargetingMode: isTargetingMode,
      prevX: _prevPlayerXForCam,
      prevY: _prevPlayerYForCam,
      nextX: _screen.playerX,
      nextY: _screen.playerY,
    );

    _applyCameraTranslation(tx, ty, animate: shouldAnimate);
    if (_screen.playerX >= 0 &&
        _screen.playerY >= 0 &&
        (_prevPlayerXForCam != _screen.playerX || _prevPlayerYForCam != _screen.playerY)) {
      _prevPlayerXForCam = _screen.playerX;
      _prevPlayerYForCam = _screen.playerY;
    }
    _forceCameraReposition = false;
    _isMapScrolledOrZoomed = false;
  }

  /// 操作盤（D-Pad、ショートカット、コマンドパネル、キーボード）およびメッセージ領域の重なりを除外した
  /// 実効的なマップ描画矩形（実効ビューポート）を算出する。
  Rect _computeEffectiveMapViewport(Size viewportSize) {
    final isLandscape = viewportSize.width > viewportSize.height;

    double insetTop = 0.0;
    double insetBottom = 0.0;
    double insetLeft = 0.0;
    double insetRight = 0.0;

    if (_shouldShowController) {
      final cmdPanelScaledHeight = _cmdPanelHeight * _cmdPanelEffectiveScale;
      final cmdPanelScaledWidth = 130.0 * _cmdPanelEffectiveScale;

      if (_controllerMode == ControllerMode.keyboard) {
        // キーボードモード (ソフトウェアキーボード: 高さ230px)
        const kbdHeight = 230.0;
        if (_cmdPanelPosition == 'top') {
          insetTop = cmdPanelScaledHeight;
          insetBottom = kbdHeight;
        } else {
          // コマンドパネルとキーボードの両方が下部
          insetBottom = cmdPanelScaledHeight + kbdHeight;
        }
      } else {
        // パッドモード (D-Pad, ショートカットパッド, コマンドパネル)
        final dpadW = 150.0 * _dpadEffectiveScale + 8.0;
        final dpadH = 150.0 * _dpadEffectiveScale + 6.0;
        final scW = 150.0 * _shortcutPadEffectiveScale + 8.0;
        final scH = 150.0 * _shortcutPadEffectiveScale + 6.0;

        if (isLandscape) {
          // 横長画面
          if (_cmdPanelPosition == 'top') {
            insetTop = math.max(insetTop, cmdPanelScaledHeight);
          } else if (_cmdPanelPosition == 'bottom') {
            insetBottom = math.max(insetBottom, cmdPanelScaledHeight);
          }

          double padLeft = 0.0;
          if (_dpadPosition.endsWith('left')) padLeft = math.max(padLeft, dpadW);
          if (_shortcutPosition.endsWith('left')) padLeft = math.max(padLeft, scW);

          double padRight = 0.0;
          if (_dpadPosition.endsWith('right')) padRight = math.max(padRight, dpadW);
          if (_shortcutPosition.endsWith('right')) padRight = math.max(padRight, scW);

          if (_cmdPanelPosition == 'left') {
            insetLeft = cmdPanelScaledWidth + padLeft;
            insetRight = padRight;
          } else if (_cmdPanelPosition == 'right') {
            insetLeft = padLeft;
            insetRight = cmdPanelScaledWidth + padRight;
          } else {
            insetLeft = padLeft;
            insetRight = padRight;
          }
        } else {
          // 縦長画面
          final isCmdBottom = _cmdPanelPosition == 'bottom';
          final isCmdTop = _cmdPanelPosition == 'top';

          double padTop = 0.0;
          if (_dpadPosition.startsWith('top')) padTop = math.max(padTop, dpadH);
          if (_shortcutPosition.startsWith('top')) padTop = math.max(padTop, scH);

          double padBottom = 0.0;
          if (_dpadPosition.startsWith('bottom')) padBottom = math.max(padBottom, dpadH);
          if (_shortcutPosition.startsWith('bottom')) padBottom = math.max(padBottom, scH);

          // 下部にコマンドパネルとパッドが重なる場合（標準配置）
          if (isCmdBottom && padBottom > 0.0) {
            insetBottom = cmdPanelScaledHeight + 6.0 + padBottom;
          } else if (isCmdBottom) {
            insetBottom = cmdPanelScaledHeight;
          } else if (padBottom > 0.0) {
            insetBottom = padBottom;
          }

          // 上部にコマンドパネルとパッドが重なる場合
          if (isCmdTop && padTop > 0.0) {
            insetTop = cmdPanelScaledHeight + 6.0 + padTop;
          } else if (isCmdTop) {
            insetTop = cmdPanelScaledHeight;
          } else if (padTop > 0.0) {
            insetTop = padTop;
          }

          // 左右配置のコマンドパネル
          if (_cmdPanelPosition == 'left') {
            insetLeft = math.max(insetLeft, cmdPanelScaledWidth);
          } else if (_cmdPanelPosition == 'right') {
            insetRight = math.max(insetRight, cmdPanelScaledWidth);
          }
        }
      }
    }

    // メッセージ表示領域分の余白確保（機能1）
    final applyMsgInset = _cameraFollowMode == 'fixed' && (
      _mapFixedMsgInsetMode == 'always_on' ||
      (_mapFixedMsgInsetMode == 'auto' && !isLandscape)
    );
    if (applyMsgInset) {
      final estimatedMsgHeight = (_msgFontSize * 1.35 + 2.0) * (_msgLineCount + 1) + 14.0;
      if (_msgPosition.startsWith('bottom')) {
        insetBottom += estimatedMsgHeight;
      } else {
        insetTop += estimatedMsgHeight;
      }
    }

    final effW = math.max(100.0, viewportSize.width - insetLeft - insetRight);
    final effH = math.max(100.0, viewportSize.height - insetTop - insetBottom);

    return Rect.fromLTWH(insetLeft, insetTop, effW, effH);
  }

  /// マップ固定モードにおいて、主人公とメッセージボックスが重なった際に
  /// メッセージ配置を動的に反転（横画面: 左右、縦画面: 上下）させる処理。
  void _updateDynamicMessagePosition(Size viewportSize) {
    if (!_isMainGameStarted || !_isGameRunning) return;
    if (_cameraFollowMode != 'fixed' || !_mapFixedMsgAvoidFlip) {
      if (_dynamicMsgPositionOverride != null) {
        setState(() => _dynamicMsgPositionOverride = null);
      }
      return;
    }

    final isLandscape = viewportSize.width > viewportSize.height;
    final isMsgInsetApplied = (
      _mapFixedMsgInsetMode == 'always_on' ||
      (_mapFixedMsgInsetMode == 'auto' && !isLandscape)
    );

    // 余白確保が有効な場合（縦長画面での auto、または always_on）は、
    // 最初から領域分離されて主人公と重ならないため動的反転は行わない
    if (isMsgInsetApplied) {
      if (_dynamicMsgPositionOverride != null) {
        setState(() => _dynamicMsgPositionOverride = null);
      }
      return;
    }

    // メッセージが現在非表示、または空の場合は反転不要
    final hasMessages = _screen.isMoreActive ||
        (_screen.topline != null && _screen.topline!.trim().isNotEmpty) ||
        _screen.messageHistory.isNotEmpty;
    if (!_shouldShowMessage || !hasMessages) {
      if (_dynamicMsgPositionOverride != null) {
        setState(() => _dynamicMsgPositionOverride = null);
      }
      return;
    }

    // 主人公の画面座標 (heroScreenX, heroScreenY) を算出
    final cellSize = FontManager.instance.getMapCellSize(
      useTiles: _useTiles,
      tileWidth: _tileWidth,
      tileHeight: _tileHeight,
    );
    final focusX = (_cameraFocusX >= 0) ? _cameraFocusX : _screen.cursorX;
    final focusY = (_cameraFocusY >= 0) ? _cameraFocusY : _screen.cursorY;
    final mapWidth = 80 * cellSize.width;
    final mapHeight = 21 * cellSize.height;
    final mapOffsetX = (4000.0 - mapWidth) / 2.0;
    final mapOffsetY = (3000.0 - mapHeight) / 2.0;

    final currentMatrix = _transformationController.value;
    final tx = currentMatrix.storage[12];
    final ty = currentMatrix.storage[13];

    final heroScreenX = (mapOffsetX + focusX * cellSize.width + cellSize.width / 2.0) * _currentScale + tx;
    final heroScreenY = (mapOffsetY + focusY * cellSize.height + cellSize.height / 2.0) * _currentScale + ty;
    final heroTileW = cellSize.width * _currentScale;
    final heroTileH = cellSize.height * _currentScale;
    final heroRect = Rect.fromCenter(
      center: Offset(heroScreenX, heroScreenY),
      width: heroTileW,
      height: heroTileH,
    );

    // メッセージの推定行数と推定寸法
    final int lineCount = math.min(
      _msgLineCount,
      _screen.messageHistory.length + (_screen.topline != null ? 1 : 0) + (_screen.isMoreActive ? 1 : 0),
    );
    final msgHeight = (_msgFontSize * 1.35 + 2.0) * math.max(1, lineCount) + 12.0;

    int maxChars = 20;
    for (final m in _screen.messageHistory.take(_msgLineCount)) {
      if (m.length > maxChars) maxChars = m.length;
    }
    if (_screen.topline != null && _screen.topline!.length > maxChars) {
      maxChars = _screen.topline!.length;
    }
    final screenW = viewportSize.width;
    final screenH = viewportSize.height;

    // 可変幅（最大幅は画面幅の65%）
    final double msgWidth = math.min(screenW * 0.65, math.max(160.0, maxChars * _msgFontSize * 0.9 + 24.0));
    final currentPos = _dynamicMsgPositionOverride ?? _msgPosition;

    if (isLandscape) {
      // 横長画面: 左右反転
      final isCurrentlyRight = currentPos.endsWith('right');
      final topY = 8.0 + ((_statusPosition == 'top') ? _statusHeight : 0.0);

      final leftRect = Rect.fromLTWH(8.0, topY, msgWidth, msgHeight);
      final rightRect = Rect.fromLTWH(screenW - msgWidth - 8.0, topY, msgWidth, msgHeight);

      final currentRect = isCurrentlyRight ? rightRect : leftRect;
      final oppositeRect = isCurrentlyRight ? leftRect : rightRect;

      if (currentRect.overlaps(heroRect)) {
        if (!oppositeRect.overlaps(heroRect)) {
          final newPos = isCurrentlyRight ? 'top_left' : 'top_right';
          if (_dynamicMsgPositionOverride != newPos) {
            setState(() => _dynamicMsgPositionOverride = newPos);
          }
        }
      }
    } else {
      // 縦長画面（余白確保OFF時）: 上下反転
      final isCurrentlyBottom = currentPos.startsWith('bottom');
      final dpadHeight = (150.0 * _dpadEffectiveScale + 8.0);

      final topRect = Rect.fromLTWH(8.0, 8.0 + ((_statusPosition == 'top') ? _statusHeight : 0.0), screenW - 16.0, msgHeight);
      final bottomRect = Rect.fromLTWH(8.0, screenH - msgHeight - dpadHeight - 8.0, screenW - 16.0, msgHeight);

      final currentRect = isCurrentlyBottom ? bottomRect : topRect;
      final oppositeRect = isCurrentlyBottom ? topRect : bottomRect;

      if (currentRect.overlaps(heroRect)) {
        if (!oppositeRect.overlaps(heroRect)) {
          final newPos = isCurrentlyBottom ? 'top' : 'bottom';
          if (_dynamicMsgPositionOverride != newPos) {
            setState(() => _dynamicMsgPositionOverride = newPos);
          }
        }
      }
    }
  }

  /// マップ固定モード（Fixed Map Mode）のカメラ配置および端スクロール処理。
  void _applyFixedCamera(Size viewportSize) {
    if (!_isGameRunning) return;
    _updateDynamicMessagePosition(viewportSize);

    final cellSize = FontManager.instance.getMapCellSize(
      useTiles: _useTiles,
      tileWidth: _tileWidth,
      tileHeight: _tileHeight,
    );
    final cellWidth = cellSize.width;
    final cellHeight = cellSize.height;

    // フォーカス対象セル (0..79, 0..20)
    final focusX = (_cameraFocusX >= 0) ? _cameraFocusX : _screen.cursorX;
    final focusY = (_cameraFocusY >= 0) ? _cameraFocusY : _screen.cursorY;

    // 巨大キャンバス (4000x3000) 内でのマップサイズとオフセット
    const mapCellsX = 80;
    const mapCellsY = 21;
    final mapWidth = mapCellsX * cellWidth;
    final mapHeight = mapCellsY * cellHeight;
    final mapOffsetX = (4000.0 - mapWidth) / 2.0;
    final mapOffsetY = (3000.0 - mapHeight) / 2.0;

    final effectiveViewport = _computeEffectiveMapViewport(viewportSize);

    final currentMatrix = _transformationController.value;
    final activeScale = MapCamera.extractScale(currentMatrix);
    if (activeScale > 0) {
      _currentScale = activeScale;
    }
    final currentTx = currentMatrix.storage[12];
    final currentTy = currentMatrix.storage[13];

    final newTx = MapCamera.computeAxis(
      viewStart: effectiveViewport.left,
      viewSize: effectiveViewport.width,
      mapStart: mapOffsetX,
      mapCells: mapCellsX,
      cell: cellWidth,
      scale: _currentScale,
      focus: focusX,
      currentT: currentTx,
      margin: _scrollMargin,
      amount: _scrollAmount,
      force: _forceCameraReposition,
    );

    final newTy = MapCamera.computeAxis(
      viewStart: effectiveViewport.top,
      viewSize: effectiveViewport.height,
      mapStart: mapOffsetY,
      mapCells: mapCellsY,
      cell: cellHeight,
      scale: _currentScale,
      focus: focusY,
      currentT: currentTy,
      margin: _scrollMargin,
      amount: _scrollAmount,
      force: _forceCameraReposition,
    );

    final isTargetingMode = _currentInputState == 2 /* getposInp */;
    final shouldAnimate = MapCamera.shouldAnimateFollow(
      force: _forceCameraReposition,
      isTargetingMode: isTargetingMode,
      prevX: _prevPlayerXForCam,
      prevY: _prevPlayerYForCam,
      nextX: _screen.playerX,
      nextY: _screen.playerY,
    );

    _applyCameraTranslation(newTx, newTy, animate: shouldAnimate);
    if (_screen.playerX >= 0 &&
        _screen.playerY >= 0 &&
        (_prevPlayerXForCam != _screen.playerX || _prevPlayerYForCam != _screen.playerY)) {
      _prevPlayerXForCam = _screen.playerX;
      _prevPlayerYForCam = _screen.playerY;
    }

    _isMapScrolledOrZoomed = false;
    _forceCameraReposition = false;
  }

  void _triggerCameraUpdate({bool force = false}) {
    if (force) {
      _forceCameraReposition = true;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final renderBox = _mapViewportKey.currentContext?.findRenderObject() as RenderBox?;
        if (renderBox != null) {
          if (_cameraFollowMode == 'fixed') {
            _applyFixedCamera(renderBox.size);
          } else {
            _centerOnPlayer(renderBox.size);
          }
        }
      }
    });
  }

  void _triggerCenterOnPlayer() => _triggerCameraUpdate();

  Future<void> _initAssets() async {
    _addLog("Initializing game assets...");
    try {
      String? currentBuildId;
      try {
        final ffi = NetHackFfi(_selectedLanguage);
        currentBuildId = ffi.getBuildId();
      } catch (e) {
        debugPrint("Ffi buildId lookup: $e");
      }

      final dstDir = await NetHackAssets.initialize(currentBuildId: currentBuildId);
      setState(() {
        _assetsPath = dstDir.path;
        _assetsReady = true;
      });
      _addLog("Assets initialized at: $_assetsPath (Build ID: ${currentBuildId ?? 'unknown'})");

      final defaultsHelper = DefaultsHelper();
      await defaultsHelper.syncFromPrefsToFile('$_assetsPath/defaults.nh');
      await defaultsHelper.syncFromFileToPrefs('$_assetsPath/defaults.nh');

      // 初期フレーム描画を阻害しないようタイル読み込みは非同期で後追いする
      unawaited(_loadTileset(_selectedTileset));
    } catch (e) {
      _addLog("Error initializing assets: $e");
    }
  }

  /// タイルセット画像（スプライトシート）を読み込むヘルパー関数。
  /// ※ Play Console 等のダウンサンプリング推奨警告対象となりますが、
  /// タイルセットはピクセル精度（32x32 等のグリッド切り出し）が重要なアトラス画像のため、
  /// targetWidth / targetHeight によるダウンサンプリング・補間処理は行わず原寸デコードを維持します。
  Future<ui.Image> _loadTileImageFromAsset(String assetPath) async {
    final data = await rootBundle.load(assetPath);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  Future<void> _loadTileset(String tilesetName) async {
    _addLog("Loading tileset: $tilesetName...");
    try {
      final info = TilesetManager.instance.getTilesetById(tilesetName);
      int width = info.tileWidth;
      int height = info.tileHeight;

      ui.Image img;
      if (!info.isBuiltIn && info.localFilePath != null) {
        final file = File(info.localFilePath!);
        if (await file.exists()) {
          final bytes = await file.readAsBytes();
          final codec = await ui.instantiateImageCodec(bytes);
          final frame = await codec.getNextFrame();
          img = frame.image;
        } else {
          throw Exception("Custom tileset file not found: ${info.localFilePath}");
        }
      } else {
        try {
          img = await _loadTileImageFromAsset('assets/tiles/$tilesetName.webp');
        } catch (_) {
          img = await _loadTileImageFromAsset('assets/tiles/$tilesetName.png');
        }
      }

      setState(() {
        _tileImage = img;
        _tileWidth = width;
        _tileHeight = height;
        _selectedTileset = tilesetName;
      });
      _addLog("Tileset loaded successfully: $tilesetName (${width}x$height)");
    } catch (e) {
      _addLog("Failed to load tileset $tilesetName: $e");
    }
  }

  void _addLog(String msg) {
    setState(() {
      _logs.add(msg);
    });
  }

  Future<void> _showCoreLoadErrorDialog(String libraryName, String errorDetails) {
    final presentation = WorkerStartupErrorPresentation.fromWorkerMessage(
      message: {
        'phase': WorkerErrorPhase.coreLoad,
        'coreStarted': false,
        'error': errorDetails,
      },
      libraryName: libraryName,
      isJapanese: _selectedLanguage == 'ja',
    );
    return _showStartupErrorDialog(
      title: presentation.title,
      msg: presentation.message,
      errorDetails: presentation.details,
    );
  }

  Future<void> _showStartupErrorDialog({
    required String title,
    required String msg,
    required String errorDetails,
  }) async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: Colors.grey[950],
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Colors.redAccent, width: 1.5),
          ),
          title: Row(
            children: [
              const Icon(Icons.error_outline, color: Colors.redAccent, size: 28),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: ListBody(
              children: [
                Text(
                  msg,
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
                if (errorDetails.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Text(
                      errorDetails,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                        color: Colors.redAccent,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                backgroundColor: Colors.redAccent.withValues(alpha: 0.3),
              ),
              child: const Text('OK'),
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _showExitDialogAndTerminate(String message) async {
    if (!mounted || _exitDialogShown) return;
    _exitDialogShown = true;

    final isJp = (_selectedLanguage == 'ja');
    final defaultMsg = isJp ? 'また会いましょう...' : 'See you again...';
    final dialogMessage = message.trim().isEmpty ? defaultMsg : message.trim();

    final prefs = await AppPrefs.getInstance();
    if (!mounted) return;
    final adFeaturesEnabled = prefs.getBool('ad_features_enabled') ?? true;
    final exitHighlightEnabled = prefs.getBool('ad_feature_exit_highlight') ?? true;

    if (adFeaturesEnabled && exitHighlightEnabled) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return ExitHighlightDialog(
            dialogMessage: dialogMessage,
            messageHistory: List<String>.from(_screen.messageHistory),
          );
        },
      );
    } else {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          return StandardExitDialog(
            dialogMessage: dialogMessage,
            isJapanese: isJp,
          );
        },
      );
    }

    if (mounted) {
      _stopGame();
    }
  }

  Future<void> _showNewLevelRestDialog() async {
    if (!mounted) return;
    if (!AdConfig.isMobilePlatform) {
      _workerSendPort?.send({
        'type': 'new_level_rest_result',
        'rewardAmount': 0,
      });
      return;
    }

    final prefs = await AppPrefs.getInstance();
    if (!mounted) return;
    final adFeaturesEnabled = prefs.getBool('ad_features_enabled') ?? true;
    final newLevelRestEnabled = prefs.getBool('ad_feature_new_level_rest') ?? true;

    if (!adFeaturesEnabled || !newLevelRestEnabled) {
      _workerSendPort?.send({
        'type': 'new_level_rest_result',
        'rewardAmount': 0,
      });
      return;
    }

    final isJp = (_selectedLanguage == 'ja');

    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return NewLevelRestDialog(
          isJapanese: isJp,
        );
      },
    );

    if (result == true) {
      RewardedAdManager.showRewardedAd(
        onUserEarnedReward: (int amount) {
          _workerSendPort?.send({
            'type': 'new_level_rest_result',
            'rewardAmount': amount,
          });
        },
        onAdClosed: (bool hasEarnedReward) {
          if (!hasEarnedReward) {
            if (mounted) {
              final isJp = _selectedLanguage == 'ja';
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(isJp ? '広告を表示できませんでした。そのまま進行します。' : 'Could not display ad. Proceeding game.'),
                  duration: const Duration(seconds: 2),
                ),
              );
            }
            _workerSendPort?.send({
              'type': 'new_level_rest_result',
              'rewardAmount': 0,
            });
          }
        },
      );
    } else {
      _workerSendPort?.send({
        'type': 'new_level_rest_result',
        'rewardAmount': 0,
      });
    }
  }

  Future<void> _startGame() async {
    if (_isGameRunning || !_canStartGame) return;

    // Cコアのロード可能性を事前検証（ロード失敗時はゲーム開始を阻止）
    try {
      NetHackCoreLoader.loadCore(langCode: _selectedLanguage);
    } catch (e) {
      debugPrint("[UI] Failed to load NetHack core library for '$_selectedLanguage': $e");
      final libName = NetHackCoreLoader.getLibraryName(langCode: _selectedLanguage);
      await _showCoreLoadErrorDialog(libName, e.toString());
      return;
    }

    SoundManager.instance.resetForNewGameSession();

    setState(() {
      _logs.clear();
      _isGameRunning = true;
      _isGameFinished = false;
      _waitingForInput = false;
      _currentInputState = 0;
      _isMainGameStarted = false;
      _mapWinId = null;
      _isTopDrawerOpen = false;
      _isBottomDrawerOpen = false;
      _exitDialogShown = false;
    });

    _applyScreenMode(_screenMode);
    _workerIsolate = null;
    _workerSendPort = null;

    // 二重起動防止のため _isGameRunning = true の確定後に設定を読み出す
    final prefs = await AppPrefs.getInstance();
    final initialAutosaveEnabled = prefs.getBool('autosave_enabled') ?? true;
    final initialAutosaveInterval = prefs.getInt('autosave_interval') ?? 50;
    if (!mounted) {
      _isGameRunning = false;
      return;
    }

    _addLog("Spawning NetHack Worker Isolate...");

    final receivePort = ReceivePort();
    bool workerStartupAborted = false;

    receivePort.listen((message) {
      if (message is Map) {
        final type = message['type'];
        if (type == 'worker_error') {
          debugPrint(
            "[UI WORKER ERROR] phase=${message['phase']} coreStarted=${message['coreStarted']} "
            "${message['error']}\n${message['stack']}",
          );
          _addLog("Worker Exception (${message['phase']}): ${message['error']}");
          final libName = NetHackCoreLoader.getLibraryName(langCode: _selectedLanguage);
          final presentation = WorkerStartupErrorPresentation.fromWorkerMessage(
            message: message,
            libraryName: libName,
            isJapanese: _selectedLanguage == 'ja',
          );
          if (presentation.shouldTerminateWorker) {
            // Cスレッド未起動時の失敗のみ安全にIsolate/Portを解放してタイトル画面へ戻す
            workerStartupAborted = true;
            _workerIsolate?.kill(priority: Isolate.immediate);
            _workerIsolate = null;
            _workerSendPort = null;
            receivePort.close();
            if (mounted) {
              setState(() {
                _isGameRunning = false;
                _isMainGameStarted = false;
              });
              _showStartupErrorDialog(
                title: presentation.title,
                msg: presentation.message,
                errorDetails: presentation.details,
              );
            }
          }
        } else if (type == 'ready') {
          if (workerStartupAborted) return;
          _workerSendPort = message['sendPort'];
          _addLog("Worker Isolate Ready. Starting Game...");
          _workerSendPort?.send({
            'type': 'start',
            'assetsPath': _assetsPath,
            'langCode': _selectedLanguage,
            'status_line_layout': _statusLineLayout,
            'autosave_enabled': initialAutosaveEnabled,
            'autosave_interval': initialAutosaveInterval,
            'map_animation_enabled': _mapAnimationEnabled,
            'map_animation_speed': _mapAnimationSpeed.prefValue,
            'floating_text_enabled': _floatingTextEnabled,
          });
        } else if (type == 'createWindow') {
          _screen.createWindow(message['winId'], message['winType']);
          if (message['winType'] == 3) { // 3 == NHW_MAP
            _mapWinId = message['winId'];
          }
        } else if (type == 'clearWindow') {
          final winId = message['winId'] as int;
          _screen.clearWindow(winId);
          if (winId == _mapWinId || winId == 3) {
            _forceCameraReposition = true;
            _prevPlayerXForCam = -1;
            _prevPlayerYForCam = -1;
            _snapAllAnimations();
            _mapAnimController.clearAll();
          }
        } else if (type == 'displayWindow') {
          final winId = message['winId'] as int;
          final blocking = (message['blocking'] as int? ?? 0) != 0;
          final plainVal = message['isPlain'] as int? ?? 0;
          final isPlain = plainVal != 0;
          final plainType = (message['plainType'] as int?) ?? plainVal;
          _addLog("displayWindow: winId=$winId, blocking=$blocking, isPlain=$isPlain, plainType=$plainType, textVisible=${_screen.isTextWindowVisible}, menuVisible=${_screen.isMenuWindowVisible}");
          _screen.displayWindow(winId, blocking, isPlain: isPlain, plainType: plainType);
          _addLog("displayWindow after: textVisible=${_screen.isTextWindowVisible}, menuVisible=${_screen.isMenuWindowVisible}");
          // C側の blocking に基づく
          if (blocking) {
            _waitingForInput = true;
          }
          if (_mapWinId != null && winId == _mapWinId) {
            final wasStarted = _isMainGameStarted;
            setState(() {
              _isMainGameStarted = true;
            });
            if (!wasStarted) {
              _addLog("Main game started! Notifying SoundManager...");
              SoundManager.instance.notifyMainGameStarted();
            }
          } else {
            // テキスト/メニューウィンドウの場合も setState を呼んで確実に UI を更新
            setState(() {});
          }
          WidgetsBinding.instance.addPostFrameCallback((_) => _ensureGameFocus());
        } else if (type == 'destroyWindow') {
          _addLog("destroyWindow: winId=${message['winId']}");
          _screen.destroyWindow(message['winId']);
        } else if (type == 'curs') {
          final winId = message['winId'] as int;
          final x = message['x'] as int;
          final y = message['y'] as int;
          _screen.setCursor(winId, x, y);
          if (winId == _mapWinId || winId == 3) {
            _cameraFocusX = x;
            _cameraFocusY = y;
            _triggerCameraUpdate();
          }
        } else if (type == 'putstr') {
          final text = (message['text'] as String?) ?? '';
          _screen.putString(message['winId'], message['attr'], text);
          if (_isAnyKeyVisible && text.trim().isNotEmpty && !text.contains("Ask about") && !text.contains("説明を読める") && !text.contains("どのコマンド")) {
            setState(() {
              _anyKeyDescription = text;
            });
          }
        } else if (type == 'putMixed') {
          // putmixed タイル ID 付き送信 (`/` 結果リスト用)。
          // putstr と同じダイアログ検出 (方向プロンプト) も行う。
          final text = (message['text'] as String?) ?? '';
          _screen.putMixedWithTile(
            message['winId'],
            message['attr'],
            message['tile'] ?? -1,
            text,
          );
        } else if (type == 'printGlyph') {
          _screen.printGlyph(
            message['winId'],
            message['x'],
            message['y'],
            message['tile'],
            message['ch'],
            message['color'],
            message['special'],
            (message['bktile'] as int?) ?? -1,
            (message['bkchar'] as int?) ?? 32,
            (message['bkcolor'] as int?) ?? 0,
          );
        } else if (type == 'anim_event') {
          _mapAnimController.handleEvent(MapAnimEvent.fromWorkerMap(message));
        } else if (type == 'cliparound') {
          // C 側からプレイヤー位置 (u.ux, u.uy) を受信。
          // マップの主人公タップ → #herecmdmenu 起動の判定に使用する。
          final playerX = (message['playerX'] as int?) ?? 0;
          final playerY = (message['playerY'] as int?) ?? 0;
          _screen.setPlayerPos(playerX, playerY);
          final focusX = (message['x'] as int?) ?? playerX;
          final focusY = (message['y'] as int?) ?? playerY;
          _cameraFocusX = focusX;
          _cameraFocusY = focusY;
          _triggerCameraUpdate();
        } else if (type == 'request_input') {
          final reqId = (message['requestId'] as int?) ?? _lastInputRequestId;
          _lastInputRequestId = reqId;
          final inputState = (message['input_state'] as int?) ?? 0;
          setState(() {
            _waitingForInput = true;
            _currentInputState = inputState;
          });

          final isGameOver = message['gameover'] as bool? ?? false;
          if (isGameOver && _screen.isMoreActive && !_screen.isTextWindowVisible) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _waitingForInput) {
                _sendFfiKey(32, 'Space(auto)');
              }
            });
          }
          _ensureGameFocus();
          _triggerCameraUpdate();
        } else if (type == 'yn_function') {
          _currentInputState = 0;
          final question = (message['question'] as String?) ?? '';
          final choices = (message['choices'] as String?) ?? '';
          final def = (message['def'] as int?) ?? 0;
          if (_isWhatCommandPrompt(question)) {
            final pending = _anyKeyPendingCode;
            _anyKeyPendingCode = null;
            if (pending != null) {
              _workerSendPort?.send({'type': 'yn_result', 'result': pending});
            }
            setState(() {
              _currentInputState = 0;
              _ynQuestion = question;
              _ynChoices = choices;
              _ynDefault = def;
              _isAnyKeyVisible = true;
              _isYnVisible = false;
            });
          } else {
            setState(() {
              _currentInputState = 0;
              _ynQuestion = question;
              _ynChoices = choices;
              _ynDefault = def;
              _isYnVisible = true;
              _isAnyKeyVisible = false;
              _mapButtonFocus = MapButtonFocus.none;
            });
          }
          WidgetsBinding.instance.addPostFrameCallback((_) => _ensureGameFocus());
        } else if (type == 'getline') {
          final prompt = message['prompt'] as String;
          final initText = message['initText'] as String;
          final lowerPrompt = prompt.toLowerCase();
          final isExtCmdPrompt = lowerPrompt.contains("extended command")
              || prompt.contains("拡張コマンド")
              || initText.trimLeft().startsWith('#');
          _getlineController.value = TextEditingValue(
            text: initText,
            selection: TextSelection.collapsed(offset: initText.length),
          );
          if (isExtCmdPrompt) {
            _loadExtCmds();
          } else {
            _extCmdList = [];
          }
          setState(() {
            _currentInputState = 0;
            _getlinePrompt = prompt;
            _isGetLineVisible = true;
            _mapButtonFocus = MapButtonFocus.none;
          });
          WidgetsBinding.instance.addPostFrameCallback((_) => _ensureGameFocus());
        } else if (type == 'askname') {
          final savesStr = message['saves'] as String;
          final saves = savesStr.isNotEmpty ? savesStr.split(';') : <String>[];
          final defaultName = saves.isNotEmpty ? saves[0] : "Player";
          _addLog("UI Isolate: askname event received, setting _isAskNameVisible = true (defaultName=$defaultName)");
          setState(() {
            _currentInputState = 0;
            _askNameSaves = saves;
            _askNameMaxChars = message['maxChars'];
            _isAskNameVisible = true;
            _selectedPlayMode = PlayMode.normal;
            _askNameController.text = defaultName;
            _mapButtonFocus = MapButtonFocus.none;
          });
          WidgetsBinding.instance.addPostFrameCallback((_) => _ensureGameFocus());
        } else if (type == 'config_error_alert') {
          final alertMsg = message['message'] as String? ?? '設定ファイルで警告が検出されました。';
          _showConfigErrorAlertDialog(alertMsg);
        } else if (type == 'number_pad_mode') {
          final state = message['state'] as int? ?? 0;
          setState(() {
            _numberPadMode = state;
            if (_numberPadMode > 0 &&
                (_dPadMoveMode == DPadMoveMode.upper ||
                    _dPadMoveMode == DPadMoveMode.ctrl)) {
              _dPadMoveMode = DPadMoveMode.normal;
              unawaited(_saveDPadModePrefs());
            }
          });
          _addLog("number_pad mode: $state");
        } else if (type == 'new_level_rest') {
          unawaited(_showNewLevelRestDialog());
        } else if (type == 'sound_event') {
          SoundManager.instance.handleSoundEvent(message);
        } else if (type == 'perm_invent_event') {
          final eventType = (message['eventType'] as int?) ?? 0;
          final payload = (message['payload'] as String?) ?? '';
          final prevEnabled = _screen.permInventState.enabledByCore;
          if (eventType == 0) {
            _screen.clearPermInvent();
            if (prevEnabled || _isPermInventScrollMode) {
              setState(() {
                _isPermInventScrollMode = false;
              });
            }
          } else if (eventType == 1) {
            _screen.applyPermInventSnapshot(payload);
            if (!prevEnabled) {
              setState(() {});
            }
          } else if (eventType == 2) {
            if (_isPermInventVisibleForContext(context) && !_hasAnyActiveOverlay) {
              setState(() {
                _isPermInventScrollMode = true;
              });
            }
          }
        } else if (type == 'startMenu') {
          _screen.startMenu(message['winId']);
        } else if (type == 'game_exit') {
          _snapAllAnimations();
          final exitMessage = (message['message'] as String?) ?? '';
          final skipDialog = shouldSkipExitDialogBeforeMainGame(
            isMainGameStarted: _isMainGameStarted,
            exitMessage: exitMessage,
          );
          setState(() {
            _waitingForInput = false;
            _currentInputState = 0;
            _isGameRunning = false;
            _isGameFinished = true;
          });
          if (skipDialog) {
            _stopGame();
          } else {
            unawaited(_showExitDialogAndTerminate(exitMessage));
          }
        } else if (type == 'addMenu') {
          _screen.addMenu(
            message['winId'],
            message['ident'],
            message['accelerator'],
            message['groupacc'],
            message['attr'],
            message['text'],
            message['preselected'],
            message['color'],
            message['tile'] ?? -1,
          );
        } else if (type == 'endMenu') {
          _screen.endMenu(message['winId'], message['prompt']);
        } else if (type == 'selectMenu') {
          _screen.selectMenu(message['winId'], message['how']);
          setState(() {
            _waitingForInput = true;
            _currentInputState = 0;
            _extCmdMenuFilter = "";
            _extCmdMenuFilterController.clear();
            _menuSelectedCounts = <int, int>{};
            _menuPendingCount = null;
            for (final item in _screen.menuItems) {
              if (item.ident > 0 && item.ident != 4294967294 && item.preselected != 0) {
                _menuSelectedCounts[item.ident] = _parseMaxCount(item.text);
              }
            }
          });
          _triggerCenterOnPlayer();
          WidgetsBinding.instance.addPostFrameCallback((_) => _ensureGameFocus());
        } else if (type == 'error') {
          _addLog("ERROR: ${message['message']}");
          _stopGame();
        }
      }
    });

    try {
      final spawnedIsolate = await Isolate.spawn(NetHackWorker.start, receivePort.sendPort);
      if (workerStartupAborted || !mounted) {
        spawnedIsolate.kill(priority: Isolate.immediate);
      } else {
        _workerIsolate = spawnedIsolate;
      }
    } catch (e) {
      receivePort.close();
      _workerIsolate = null;
      _workerSendPort = null;
      if (mounted) {
        final presentation = WorkerStartupErrorPresentation.fromWorkerMessage(
          message: {
            'phase': WorkerErrorPhase.workerInit,
            'coreStarted': false,
            'error': e.toString(),
          },
          libraryName: NetHackCoreLoader.getLibraryName(langCode: _selectedLanguage),
          isJapanese: _selectedLanguage == 'ja',
        );
        setState(() {
          _isGameRunning = false;
          _isMainGameStarted = false;
        });
        await _showStartupErrorDialog(
          title: presentation.title,
          msg: presentation.message,
          errorDetails: presentation.details,
        );
      }
    }
  }

  void _stopGame() {
    if (Platform.isAndroid) {
      // Android で libc exit(0) を呼ぶと稼働中スレッドと C++ 静的デストラクタ
      // (Skia/HarfBuzz の SkLRUCache 等) が競合し SIGABRT を起こすため、
      // Activity 終了経由 (MainActivity.onDestroy -> Process.killProcess) で安全終了する。
      unawaited(SystemNavigator.pop());
      return;
    }
    exit(0);
  }

  void _showConfigErrorAlertDialog(String errorMsg) {
    final isJp = _selectedLanguage == 'ja';
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1E1E1E),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent),
              const SizedBox(width: 8),
              Text(isJp ? '設定ファイルの確認・警告' : 'Configuration Check & Warning', style: const TextStyle(color: Colors.white, fontSize: 16)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isJp ? '起動時のファイルチェックで以下のメッセージが検出されました。OKを押して処理を継続します：' : 'The following message was detected during startup file check. Press OK to proceed:',
                  style: const TextStyle(fontSize: 13, color: Colors.white70),
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.orange.withValues(alpha: 0.5)),
                  ),
                  child: SelectableText(
                    errorMsg,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      color: Colors.yellowAccent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber[800],
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.of(context).pop();
                // OK ボタンが押されたらスペースキー (code 32) を Cコアに送信して待機を解除・進行させる
                _workerSendPort?.send({
                  'type': 'key',
                  'key': 32,
                });
              },
              child: Text(isJp ? 'OK (継続)' : 'OK (Proceed)'),
            ),
          ],
        );
      },
    );
  }

  String _moveModeLabel(DPadMoveMode mode, {bool shortLabel = false}) {
    final isJp = (_selectedLanguage == 'ja');
    switch (mode) {
      case DPadMoveMode.normal:
        return isJp ? '標準' : 'Normal';
      case DPadMoveMode.upper:
        if (shortLabel && !isJp) {
          return 'Upper';
        }
        return isJp ? '大文字' : 'Uppercase';
      case DPadMoveMode.gLower:
        return 'g';
      case DPadMoveMode.gUpper:
        return 'G';
      case DPadMoveMode.ctrl:
        return '^(Ctrl)';
      case DPadMoveMode.mCmd:
        return 'm';
      case DPadMoveMode.fCmd:
        return 'F';
    }
  }

  String _moveModeDescription(DPadMoveMode mode) {
    final isJp = (_selectedLanguage == 'ja');
    switch (mode) {
      case DPadMoveMode.normal:
        return isJp ? '指定方向へ1マス移動 (yuhjklbn)' : 'Move 1 step in specified direction (yuhjklbn)';
      case DPadMoveMode.upper:
        return isJp ? '指定方向へ、壁に当たるか何かにぶつかるまで進む (YUHJKLBN)' : 'Run in direction until hitting wall/obstacle (YUHJKLBN)';
      case DPadMoveMode.gLower:
        return isJp ? '指定方向へ、何か興味深いものを見つけるまで進む (g<dir>)' : 'Move until something interesting is found (g<dir>)';
      case DPadMoveMode.gUpper:
        return isJp ? '指定方向へ、何か興味深いものを見つけるまで進む（分岐無視） (G<dir>)' : 'Move until something interesting is found, ignore forks (G<dir>)';
      case DPadMoveMode.ctrl:
        return isJp ? '指定方向へ、何か興味深いものを見つけるまで進む（分岐無視） (^<dir>)' : 'Move until something interesting is found, ignore forks (^<dir>)';
      case DPadMoveMode.mCmd:
        return isJp ? 'アイテムを拾わずに移動、危険な地形でも移動 (m<dir>)' : 'Move without picking items or entering danger (m<dir>)';
      case DPadMoveMode.fCmd:
        return isJp ? 'モンスターを感知していなくても攻撃 (F<dir>)' : 'Fight even if monster is unperceived (F<dir>)';
    }
  }

  String _viToNumPad(String viKey) {
    if (_numberPadMode == 3 || _numberPadMode == 4) {
      // 電話配列 (phone keypad layout: 12346789)
      switch (viKey) {
        case 'y':
          return '1';
        case 'k':
          return '2';
        case 'u':
          return '3';
        case 'h':
          return '4';
        case 'l':
          return '6';
        case 'b':
          return '7';
        case 'j':
          return '8';
        case 'n':
          return '9';
        default:
          return viKey;
      }
    } else if (_numberPadMode == -1) {
      // ドイツ語 QWERTZ 配列 (y <-> z)
      switch (viKey) {
        case 'y':
          return 'z';
        default:
          return viKey;
      }
    } else if (_numberPadMode != 0) {
      // 標準テンキー (1, 2)
      switch (viKey) {
        case 'y':
          return '7';
        case 'k':
          return '8';
        case 'u':
          return '9';
        case 'h':
          return '4';
        case 'l':
          return '6';
        case 'b':
          return '1';
        case 'j':
          return '2';
        case 'n':
          return '3';
        default:
          return viKey;
      }
    }
    return viKey;
  }

  int _ctrlFromVi(String viKey) {
    final code = viKey.codeUnitAt(0);
    return code - 'a'.codeUnitAt(0) + 1;
  }

  String _applyMoveModeForDisplay(String baseDir) {
    switch (_dPadMoveMode) {
      case DPadMoveMode.normal:
        return baseDir;
      case DPadMoveMode.upper:
        return baseDir.toUpperCase();
      case DPadMoveMode.gLower:
        return 'g$baseDir';
      case DPadMoveMode.gUpper:
        return 'G$baseDir';
      case DPadMoveMode.ctrl:
        return '^$baseDir';
      case DPadMoveMode.mCmd:
        return 'm$baseDir';
      case DPadMoveMode.fCmd:
        return 'F$baseDir';
    }
  }

  String _directionDisplayLabel(String viKey) {
    final baseDir = _viToNumPad(viKey);
    return _applyMoveModeForDisplay(baseDir);
  }

  Map<String, String> _buildDirectionLabels() {
    return <String, String>{
      'y': _directionDisplayLabel('y'),
      'k': _directionDisplayLabel('k'),
      'u': _directionDisplayLabel('u'),
      'h': _directionDisplayLabel('h'),
      'l': _directionDisplayLabel('l'),
      'b': _directionDisplayLabel('b'),
      'j': _directionDisplayLabel('j'),
      'n': _directionDisplayLabel('n'),
    };
  }

  Future<void> _saveDPadModePrefs() async {
    final prefs = await AppPrefs.getInstance();
    await prefs.setString('dpad_move_mode', _moveModeName(_dPadMoveMode));
    await prefs.setString(
      'dpad_enabled_move_modes',
      _enabledDPadMoveModes.map(_moveModeName).join(','),
    );
  }

  Future<void> _saveControllerModePrefs() async {
    final prefs = await AppPrefs.getInstance();
    await prefs.setString(
      'controller_mode',
      _controllerMode == ControllerMode.keyboard ? 'keyboard' : 'pad',
    );
  }

  void _cycleDPadMoveMode() {
    List<DPadMoveMode> modes = _enabledDPadMoveModes.isEmpty
        ? <DPadMoveMode>[DPadMoveMode.normal]
        : List<DPadMoveMode>.from(_enabledDPadMoveModes);
    if (_numberPadMode > 0) {
      modes.remove(DPadMoveMode.upper);
      modes.remove(DPadMoveMode.ctrl);
      if (modes.isEmpty) {
        modes = <DPadMoveMode>[DPadMoveMode.normal];
      }
    }
    final currentIdx = modes.indexOf(_dPadMoveMode);
    final nextIdx = (currentIdx < 0) ? 0 : (currentIdx + 1) % modes.length;
    setState(() {
      _dPadMoveMode = modes[nextIdx];
    });
    unawaited(_saveDPadModePrefs());
  }

  void _handleCenterTap() {
    if (_isDirectionPromptActive) {
      _sendFfiKey('.'.codeUnitAt(0), '.');
    } else {
      _cycleDPadMoveMode();
    }
  }

  Future<void> _showMoveModeSelectDialog() async {
    final selected = Set<DPadMoveMode>.from(_enabledDPadMoveModes);

    final isJp = _selectedLanguage == 'ja';
    final l10n = AppLocalizations.of(context);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(isJp ? '使用する移動モードの選択' : 'Select Movement Modes to Use'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: _allDPadMoveModes.map((mode) {
                    return CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: selected.contains(mode),
                      title: Text(_moveModeLabel(mode)),
                      subtitle: Text(_moveModeDescription(mode)),
                      onChanged: (checked) {
                        setDialogState(() {
                          if (checked == true) {
                            selected.add(mode);
                          } else {
                            selected.remove(mode);
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(l10n?.cancel ?? (isJp ? 'キャンセル' : 'Cancel')),
                ),
                FilledButton(
                  onPressed: () {
                    final newModes = _allDPadMoveModes
                        .where((mode) => selected.contains(mode))
                        .toList();
                    if (newModes.isEmpty) {
                      newModes.add(DPadMoveMode.normal);
                    }
                    setState(() {
                      _enabledDPadMoveModes = newModes;
                      if (!_enabledDPadMoveModes.contains(_dPadMoveMode)) {
                        _dPadMoveMode = _enabledDPadMoveModes.first;
                      }
                    });
                    unawaited(_saveDPadModePrefs());
                    Navigator.of(dialogContext).pop();
                  },
                  child: const Text('OK'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  bool _isTextOrPromptInputActive() {
    if (_isDirectionPromptActive ||
        _isYnVisible ||
        _isGetLineVisible ||
        _isAskNameVisible ||
        _screen.isMenuWindowVisible ||
        _screen.isTextWindowVisible) {
      return true;
    }
    if (_screen.messages.isNotEmpty) {
      final lastMsg = _screen.messages.last.toLowerCase();
      if (lastMsg.contains('[y/n]') ||
          lastMsg.contains('[yn]') ||
          lastMsg.contains('(y/n)') ||
          lastMsg.contains('[y/n?]')) {
        return true;
      }
    }
    return false;
  }

  void _sendModeAppliedDirection(String viKey, {DPadMoveMode? modeOverride}) {
    if (_isTextOrPromptInputActive()) {
      final baseKey = _viToNumPad(viKey);
      _sendFfiKey(baseKey.codeUnitAt(0), baseKey);
      return;
    }

    final mode = modeOverride ?? _dPadMoveMode;
    final baseKey = _viToNumPad(viKey);

    switch (mode) {
      case DPadMoveMode.normal:
        _sendFfiKey(baseKey.codeUnitAt(0), baseKey);
        break;
      case DPadMoveMode.upper:
        if (_numberPadMode > 0) {
          _sendFfiKey(baseKey.codeUnitAt(0), baseKey);
        } else {
          final key = baseKey.toUpperCase();
          _sendFfiKey(key.codeUnitAt(0), key);
        }
        break;
      case DPadMoveMode.gLower:
        _sendFfiKeys(['g'.codeUnitAt(0), baseKey.codeUnitAt(0)], 'g$baseKey');
        break;
      case DPadMoveMode.gUpper:
        _sendFfiKeys(['G'.codeUnitAt(0), baseKey.codeUnitAt(0)], 'G$baseKey');
        break;
      case DPadMoveMode.ctrl:
        if (_numberPadMode > 0) {
          _sendFfiKey(baseKey.codeUnitAt(0), baseKey);
        } else {
          _sendFfiKey(_ctrlFromVi(baseKey), '^$baseKey');
        }
        break;
      case DPadMoveMode.mCmd:
        _sendFfiKeys(['m'.codeUnitAt(0), baseKey.codeUnitAt(0)], 'm$baseKey');
        break;
      case DPadMoveMode.fCmd:
        _sendFfiKeys(['F'.codeUnitAt(0), baseKey.codeUnitAt(0)], 'F$baseKey');
        break;
    }
  }

  void _sendFfiKey(int code, String label) {
    if (!_waitingForInput) return;

    if (MorePromptHelper.shouldDismissMoreOnSingleKey(
      isMoreActive: _screen.isMoreActive,
      isMenuWindowVisible: _screen.isMenuWindowVisible,
      isTextWindowVisible: _screen.isTextWindowVisible,
    )) {
      final resolvedCode = MorePromptHelper.resolveSingleKeyForMore(
        code: code,
        isMoreActive: _screen.isMoreActive,
        isMenuWindowVisible: _screen.isMenuWindowVisible,
        isTextWindowVisible: _screen.isTextWindowVisible,
      );
      _screen.setMoreActive(false);
      _snapAllAnimations(advanceTurn: true);
      setState(() {
        _waitingForInput = false;
      });
      _addLog("> Send Key (MORE Dismiss): '$label' ($code -> $resolvedCode)");
      _workerSendPort?.send({
        'type': 'key',
        'key': resolvedCode,
      });
      return;
    }

    // メニュー表示中は、メニューショートカットキー判定を行う
    if (_screen.isMenuWindowVisible) {
      // ブロッキング表示待機中のテキストメニューの場合は、Space/Enter/ESC での解除キー送信を許可する
      if (_screen.menuItems.isEmpty && _screen.textLines.isNotEmpty) {
        if (code == 32 || code == 10 || code == 13 || code == 27) {
          setState(() {
            _waitingForInput = false;
          });
          _addLog("> Send Key (Blocking Menu Dismiss): '$label' ($code)");
          _workerSendPort?.send({
            'type': 'key',
            'key': code,
          });
          return;
        }
      }

      // 拡張コマンドメニューの場合はアクセラレータ即決を行わない（検索フィルターに委ねる）
      if (isExtCmdMenuPrompt(_screen.menuPrompt)) {
        if (code == 27) {
          _sendMenuCancel();
        }
        return;
      }

      if (_screen.menuHow == 0 /* PICK_NONE */) {
        if (code == 32 || code == 10 || code == 13 || code == 27) {
          _sendMenuCancel();
        }
        return;
      }

      final isMultiSelectMenu = _screen.menuHow > 1;
      if (isMultiSelectMenu) {
        if (code == 27) {
          _sendMenuCancel();
          return;
        }
        if (code == 10 || code == 13) {
          if (_menuOverlayKey.currentState != null) {
            _menuOverlayKey.currentState!.submit();
          } else {
            _sendMenuSelections(_menuSelectedCounts);
          }
          return;
        }
        for (final item in _screen.menuItems) {
          if (item.ident != 0 && item.ident != 4294967294 && item.accelerator != 0 && item.accelerator == code) {
            _menuOverlayKey.currentState?.toggleSelectionById(item.ident);
            return;
          }
        }
        return;
      }

      // PICK_ONE
      if (code == 27) {
        _sendMenuCancel();
        return;
      }
      for (final item in _screen.menuItems) {
        if (item.ident != 0 && item.ident != 4294967294 && item.accelerator != 0 && item.accelerator == code) {
          _sendMenuSelection(item.ident);
          return;
        }
      }
      return; // メニュー表示中は他のキーは無視
    }

    _snapAllAnimations(advanceTurn: true);
    setState(() {
      _waitingForInput = false;
    });
    _addLog("> Send Key: '$label' ($code)");
    _workerSendPort?.send({
      'type': 'key',
      'key': code,
    });
  }

  void _sendFfiKeys(List<int> codes, String label) {
    if (!_waitingForInput) return;
    if (_screen.isMenuWindowVisible) return;
    if (_screen.isMoreActive) {
      _sendFfiKey(MorePromptHelper.keySpace, 'Space(more)');
      return;
    }

    _snapAllAnimations(advanceTurn: true);
    setState(() {
      _waitingForInput = false;
    });
    _addLog("> Send Keys: '$label' ($codes)");
    _workerSendPort?.send({
      'type': 'keys',
      'keys': codes,
    });
  }

  void _sendKeysToC(String command) {
    if (!_waitingForInput) return;
    if (_screen.isMenuWindowVisible) {
      // 仮想キーボードからの入力: 単一文字ならメニューアクセラレータキー判定へ転送
      if (command.length == 1) {
        _sendFfiKey(command.codeUnitAt(0), command);
      }
      return;
    }
    if (_screen.isTextWindowVisible) return;
    if (_isYnVisible) return;
    if (_isGetLineVisible) return;
    if (_isAskNameVisible) return;
    if (_screen.isMoreActive) {
      _sendFfiKey(MorePromptHelper.keySpace, 'Space(more)');
      return;
    }

    if (command.startsWith('#') && _isDirectionPromptActive) {
      _addLog("> Ignored extcmd '$command' during direction prompt");
      return;
    }

    final List<int> keys = _parseKeys(command);
    if (keys.isEmpty) return;

    _addLog("> Send Keys: '$command' (${keys.length} keys)");
    _snapAllAnimations(advanceTurn: true);
    setState(() {
      _waitingForInput = false;
    });
    _workerSendPort?.send({
      'type': 'keys',
      'keys': keys,
    });
  }

  void _sendShortcutToC(String command) {
    if (!_waitingForInput) return;
    if (_screen.isMenuWindowVisible) return;
    if (_screen.isTextWindowVisible) return;
    if (_isYnVisible) return;
    if (_isGetLineVisible) return;
    if (_isAskNameVisible) return;
    if (_screen.isMoreActive) {
      _sendFfiKey(MorePromptHelper.keySpace, 'Space(more)');
      return;
    }

    if (command.startsWith('#') && _isDirectionPromptActive) {
      _addLog("> Ignored extcmd shortcut '$command' during direction prompt");
      return;
    }

    final List<int> keys = _parseKeys(command);
    if (keys.isEmpty) return;

    _addLog("> Send Shortcut: '$command' (${keys.length} keys)");
    _snapAllAnimations(advanceTurn: true);
    setState(() {
      _waitingForInput = false;
    });
    _workerSendPort?.send({
      'type': 'shortcut',
      'keys': keys,
    });
  }

  void _triggerDatabaseSearch() {
    if (!_waitingForInput) return;
    if (_screen.isMenuWindowVisible) return;
    if (_screen.isTextWindowVisible) return;
    if (_isYnVisible) return;
    if (_isGetLineVisible) return;
    if (_isAskNameVisible) return;

    setState(() {
      _waitingForInput = false;
    });
    _addLog("> Database Search ( /? )");
    _workerSendPort?.send({
      'type': 'trigger_database_search',
    });
  }

  List<int> _parseKeys(String command) {
    final List<int> keys = [];
    int i = 0;
    while (i < command.length) {
      final c = command[i];
      if (c == '^' && i + 1 < command.length && command[i + 1] != ' ') {
        keys.add(command.codeUnitAt(i + 1) & 0x1f);
        i += 2;
      } else if (c == 'M' && i + 2 < command.length && command[i + 1] == '-') {
        keys.add(command.codeUnitAt(i + 2) | 0x80);
        i += 3;
      } else if (c == r'\' && i + 1 < command.length) {
        switch (command[i + 1]) {
          case 'e':
            keys.add(0x1B);
            break;
          case 'n':
          case 'r':
            keys.add(0x0A);
            break;
          case 's':
            keys.add(0x20);
            break;
          case 'b':
            keys.add(0x7F);
            break;
          default:
            keys.add(command.codeUnitAt(i + 1));
            break;
        }
        i += 2;
      } else {
        keys.add(c.codeUnitAt(0));
        i += 1;
      }
    }
    return keys;
  }



  // マップ座標 (SizedBox 4000x3000 ローカル) を 0-based タイル座標に変換する。
  // NetHackMapPainter.paint() と同じ計算式を共有する。
  ({int tileX, int tileY, bool inMap})? _mapLocalToTile(Offset localPosition) {
    final cellSize = FontManager.instance.getMapCellSize(
      useTiles: _useTiles,
      tileWidth: _tileWidth,
      tileHeight: _tileHeight,
    );
    final cellW = cellSize.width;
    final cellH = cellSize.height;
    const canvasW = 4000.0;
    const canvasH = 3000.0;
    final mapWidth = NetHackScreen.mapCols * cellW;
    final mapHeight = NetHackScreen.mapRows * cellH;
    final offsetX = (canvasW - mapWidth) / 2;
    final offsetY = (canvasH - mapHeight) / 2;

    final tileX = ((localPosition.dx - offsetX) / cellW).floor();
    final tileY = ((localPosition.dy - offsetY) / cellH).floor();

    if (tileX < 0 || tileX >= NetHackScreen.mapCols
        || tileY < 0 || tileY >= NetHackScreen.mapRows) {
      return null; // マップ領域外
    }
    return (tileX: tileX, tileY: tileY, inMap: true);
  }

  // マップタップ処理。
  // 主人公・隣接・離れたマスの相対位置および設定値 (_mapTapTravelMode) に応じて
  // MapTapResolver で適切な mod (1: メニュー, 2: アクション, 3: スマート隣接) を算出し、
  // PosCmd(x, y, mod) を C コアへ送信する。
  void _handleMapTap(TapDownDetails details) {
    if (!_isMainGameStarted) return;
    if (_screen.isMoreActive) {
      _sendFfiKey(MorePromptHelper.keySpace, 'Space(more)');
      return;
    }
    final px = _screen.playerX;
    final py = _screen.playerY;
    if (px < 0 || py < 0) return;

    final tile = _mapLocalToTile(details.localPosition);
    if (tile == null) return;

    // farlookモード (/) や ; / #travel コマンド等のターゲット選択（getposInp）入力待ち中の判定。
    // 文字列推測による誤爆を防ぐため、Cコアの program_state.input_state を直接参照する。
    final bool isGetposOrTargetingMode = _currentInputState == 2 /* getposInp */;

    final resolution = MapTapResolver.resolve(
      tileX: tile.tileX,
      tileY: tile.tileY,
      playerX: px,
      playerY: py,
      travelMode: _mapTapTravelMode,
      isMapScrolledOrZoomed: _isMapScrolledOrZoomed,
      isTargetingMode: isGetposOrTargetingMode,
    );

    if (resolution.mod == null) {
      if (_mapTapTravelMode == 'disabled') {
        _addLog("Map tap travel ignored: travel disabled");
      } else if (_mapTapTravelMode == 'after_scroll') {
        _addLog("Map tap travel ignored: scroll or zoom required");
      }
      return;
    }

    if (resolution.consumeScrollZoom) {
      _isMapScrolledOrZoomed = false;
    }

    sendPosCmd(tile.tileX, tile.tileY, resolution.mod!);
  }

  // マップ右クリック・中ボタン処理 (PC / マウス接続時向け)
  // 設定されたアクション ('menu' / 'smart' / 'action' / 'disabled') に応じて PosCmd を送信する。
  void _handleMapMouseButtonTap(Offset localPosition, String action) {
    if (!_isMainGameStarted) return;
    final px = _screen.playerX;
    final py = _screen.playerY;
    if (px < 0 || py < 0) return;

    final tile = _mapLocalToTile(localPosition);
    if (tile == null) return;

    final bool isGetposOrTargetingMode = _currentInputState == 2 /* getposInp */;
    final resolution = MapTapResolver.resolveMouseButton(
      tileX: tile.tileX,
      tileY: tile.tileY,
      playerX: px,
      playerY: py,
      action: action,
      isTargetingMode: isGetposOrTargetingMode,
    );

    if (resolution.mod == null) return;
    sendPosCmd(tile.tileX, tile.tileY, resolution.mod!);
  }

  // マップ上のマウスホイール回転処理
  // 'zoom' の場合は InteractiveViewer 標準のズームに任せ、
  // 'scroll' または 'disabled' の場合は PointerSignalResolver でイベントを消費する。
  void _handleMapPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    if (_mouseWheelAction == 'zoom') {
      return;
    }

    GestureBinding.instance.pointerSignalResolver.register(event, (PointerSignalEvent resolvedEvent) {
      if (_mouseWheelAction != 'scroll') return;
      if (resolvedEvent is! PointerScrollEvent) return;

      final currentMatrix = _transformationController.value;
      final activeScale = MapCamera.extractScale(currentMatrix);
      if (activeScale > 0) {
        _currentScale = activeScale;
      }
      final currentTx = currentMatrix.storage[12];
      final currentTy = currentMatrix.storage[13];

      final rawTx = currentTx - resolvedEvent.scrollDelta.dx;
      final rawTy = currentTy - resolvedEvent.scrollDelta.dy;

      // InteractiveViewer の boundaryMargin (2000.0) と整合するクランプ範囲を算出
      const double canvasW = 4000.0;
      const double canvasH = 3000.0;
      const double margin = 2000.0;
      final double viewW = _lastMapViewportSize.width;
      final double viewH = _lastMapViewportSize.height;

      final double scaledW = canvasW * _currentScale;
      final double scaledH = canvasH * _currentScale;
      final double minTx = viewW - scaledW - margin * _currentScale;
      final double maxTx = margin * _currentScale;
      final double minTy = viewH - scaledH - margin * _currentScale;
      final double maxTy = margin * _currentScale;

      final double newTx = minTx <= maxTx ? rawTx.clamp(minTx, maxTx) : rawTx;
      final double newTy = minTy <= maxTy ? rawTy.clamp(minTy, maxTy) : rawTy;

      _transformationController.value = MapCamera.buildTransform(
        scale: _currentScale,
        tx: newTx,
        ty: newTy,
      );
      _isMapScrolledOrZoomed = true;
    });
  }

  // マップ座標クリック (PosCmd) を C コアに送信する。
  // C コアの flutter_nh_poskey が PosCmd キューを消費し、click_to_cmd 経由で
  // #therecmdmenu (および主人公タイル時は #herecmdmenu) を起動する。
  void sendPosCmd(int x, int y, int mod) {
    if (_screen.isMoreActive) {
      _sendFfiKey(MorePromptHelper.keySpace, 'Space(more)');
      return;
    }
    _snapAllAnimations(advanceTurn: true);
    _workerSendPort?.send({
      'type': 'pos_cmd',
      'x': x,
      'y': y,
      'mod': mod,
    });
  }

  void _sendMenuCancel() {
    if (!_waitingForInput || !_screen.isMenuWindowVisible) return;
    if (_screen.menuItems.isEmpty && _screen.textLines.isNotEmpty) {
      _sendFfiKey(32, "Space");
      return;
    }
    setState(() {
      _waitingForInput = false;
      _extCmdMenuFilter = "";
      _extCmdMenuFilterController.clear();
    });
    _addLog("> Menu Cancel");
    _workerSendPort?.send({
      'type': 'menu_cancel',
    });
    _screen.clearMenu();
    _menuSelectedCounts = <int, int>{};
    _menuPendingCount = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureGameFocus());
  }

  void _sendMenuSelection(int ident, [int count = -1]) {
    if (!_waitingForInput || !_screen.isMenuWindowVisible) return;
    // ブロッキング表示（flutter_nhgetch() 待機中）のテキストメニューウィンドウの場合は、
    // menu_select ではなく key イベント (32: Space) を送って待機を解除する
    if (_screen.menuItems.isEmpty && _screen.textLines.isNotEmpty) {
      _sendFfiKey(32, "Space");
      return;
    }
    // フェイルセーフ: ident == -1 のアイテムが現在のメニュー項目に実在しない場合、
    // キャンセル要求とみなして安全にキャンセルを送信する
    if (ident == -1 && !_screen.menuItems.any((item) => item.ident == -1)) {
      _sendMenuCancel();
      return;
    }
    setState(() {
      _waitingForInput = false;
      _extCmdMenuFilter = "";
      _extCmdMenuFilterController.clear();
    });
    _addLog("> Menu Select: ID $ident (count: $count)");
    _workerSendPort?.send({
      'type': 'menu_select',
      'ident': ident,
      'count': count,
    });
    _screen.clearMenu();
    _menuSelectedCounts = <int, int>{};
    _menuPendingCount = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureGameFocus());
  }

  void _sendMenuSelections(Map<int, int> selections) {
    if (!_waitingForInput || !_screen.isMenuWindowVisible) return;
    setState(() {
      _waitingForInput = false;
      _extCmdMenuFilter = "";
      _extCmdMenuFilterController.clear();
    });
    final validEntries = selections.entries.where((e) =>
        e.key != 0 &&
        e.key != 4294967294 &&
        _screen.menuItems.any((item) => item.ident == e.key));
    _addLog("> Menu Selects: ${validEntries.length} item(s)");
    final List<Map<String, int>> payload = validEntries
        .map((e) => {'ident': e.key, 'count': e.value})
        .toList();
    _workerSendPort?.send({
      'type': 'menu_selects',
      'selections': payload,
    });
    _screen.clearMenu();
    _menuSelectedCounts = <int, int>{};
    _menuPendingCount = null;
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureGameFocus());
  }

  void _toggleMenuSelection(int ident) {
    if (ident == 0 || ident == 4294967294) return;
    setState(() {
      if (_menuSelectedCounts.containsKey(ident)) {
        _menuSelectedCounts.remove(ident);
      } else {
        try {
          final item = _screen.menuItems.firstWhere((i) => i.ident == ident);
          final maxCount = _parseMaxCount(item.text);
          _menuSelectedCounts[ident] = maxCount;
        } catch (_) {
          _menuSelectedCounts[ident] = 1;
        }
      }
    });
  }



  Widget _buildMenuOverlay() {
    return MenuOverlay(
      key: _menuOverlayKey,
      menuPrompt: _screen.menuPrompt,
      menuItems: _screen.menuItems,
      menuHow: _screen.menuHow,
      initialSelectedCounts: _menuSelectedCounts,
      initialSearchQuery: _extCmdMenuFilter,
      onSelectionChanged: (counts) => setState(() => _menuSelectedCounts = counts),
      onSingleSelect: (ident) => _sendMenuSelection(ident),
      onMultiSelect: (counts) => _sendMenuSelections(counts),
      onCancel: _sendMenuCancel,
      onItemLongPress: (item) => _onMenuItemLongPress(item),
      bottomInset: _dialogBottomInset(context),
      pendingCount: _menuPendingCount,
      useTiles: _useTiles,
      tileImage: _tileImage,
      tileWidth: _tileWidth,
      tileHeight: _tileHeight,
      usePhysicalKeyboardNotation: _usePhysicalKeyboardNotation,
    );
  }

  bool _isWhatCommandPrompt(String question) {
    final lowerQ = question.toLowerCase();
    return lowerQ.contains("what command") ||
           question.contains("どのコマンド") ||
           question.contains("which command") ||
           question == "]";
  }

  Widget _buildYnOverlay() {
    final recentMsgs = shouldShowRecentMessagesInDialog(_ynQuestion)
        ? extractRecentContextMessages(
            _screen.messageHistory,
            prompt: _ynQuestion,
          )
        : const <String>[];
    return YnOverlay(
      key: _ynOverlayKey,
      question: _ynQuestion,
      choices: _ynChoices,
      defaultChoice: _ynDefault,
      onSelect: (choiceCode) => _sendYnResult(choiceCode),
      onSelectText: _sendYnTextResult,
      onShowMsgHistory: _showMsgHistoryPanel,
      bottomInset: _dialogBottomInset(context),
      recentMessages: recentMsgs,
      usePhysicalKeyboardNotation: _usePhysicalKeyboardNotation,
    );
  }

  void _sendAnyKeyLookup(int choiceCode) {
    if (choiceCode == 27) {
      _closeAnyKeyOverlay();
      return;
    }
    if (!_waitingForInput) {
      // 初回 (Cコアが yn_function 待機中): キャンセルではなく選択キーを直ちに yn_result で返送してエラー ^@ を回避
      _workerSendPort?.send({
        'type': 'yn_result',
        'result': choiceCode,
      });
    } else {
      // 2回目以降 (Cコアがメインループ中): FFI 直通 lookup_key を送信
      _workerSendPort?.send({
        'type': 'lookup_key',
        'code': choiceCode,
      });
    }
  }

  void _closeAnyKeyOverlay() {
    if (!_waitingForInput) {
      _workerSendPort?.send({
        'type': 'yn_result',
        'result': 27,
      });
    }
    setState(() {
      _isAnyKeyVisible = false;
      _anyKeyDescription = null;
      _anyKeyPendingCode = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureGameFocus());
  }

  Widget _buildAnyKeyOverlay() {
    return AnyKeyOverlay(
      key: _anyKeyOverlayKey,
      question: _ynQuestion,
      defaultChoice: _ynDefault,
      descriptionText: _anyKeyDescription,
      onSelect: (choiceCode) => _sendAnyKeyLookup(choiceCode),
      onClose: _closeAnyKeyOverlay,
      onShowMsgHistory: _showMsgHistoryPanel,
      bottomInset: _dialogBottomInset(context),
    );
  }

  Widget _buildGetLineOverlay() {
    final recentMsgs = shouldShowRecentMessagesInDialog(_getlinePrompt)
        ? extractRecentContextMessages(
            _screen.messageHistory,
            prompt: _getlinePrompt,
          )
        : const <String>[];
    return GetLineOverlay(
      key: _getLineOverlayKey,
      prompt: _getlinePrompt,
      inputController: _getlineController,
      extCmdList: _extCmdList,
      onSubmit: (result) => _sendGetLineResult(result),
      onShowMsgHistory: _showMsgHistoryPanel,
      bottomInset: _dialogBottomInset(context),
      isCallOrNamePrompt: isCallOrNamePrompt,
      recentMessages: recentMsgs,
      usePhysicalKeyboardNotation: _usePhysicalKeyboardNotation,
    );
  }

  Widget _buildAskNameOverlay() {
    return AskNameOverlay(
      key: _askNameOverlayKey,
      nameController: _askNameController,
      maxChars: _askNameMaxChars,
      saves: _askNameSaves,
      initialPlayMode: _selectedPlayMode,
      onSubmit: (mode, name) {
        _selectedPlayMode = mode;
        _sendAskNameResult(name);
      },
      bottomInset: _dialogBottomInset(context),
      usePhysicalKeyboardNotation: _usePhysicalKeyboardNotation,
    );
  }

  void _showShortcutEditDialog(int index) {
    _loadExtCmds();
    showShortcutEditDialog(
      context: context,
      index: index,
      extCmdList: _extCmdList,
      onSaved: () {
        if (mounted) {
          setState(() {
            _controlsVersion++;
          });
        }
      },
    );
  }

  void _showMsgHistoryPanel() {
    if (!mounted) return;
    showMsgHistoryPanel(
      context: context,
      messages: List<String>.from(_screen.messageHistory),
      msgFontSize: _msgFontSize,
    );
  }



  double _getEffectiveMinScale(Size viewportSize) {
    if (_cameraFollowMode != 'fixed') {
      return 0.5;
    }
    final cellSize = FontManager.instance.getMapCellSize(
      useTiles: _useTiles,
      tileWidth: _tileWidth,
      tileHeight: _tileHeight,
    );
    final fit = MapCamera.fitScale(
      viewportSize: viewportSize,
      mapWidth: 80 * cellSize.width,
      mapHeight: 21 * cellSize.height,
    );
    return math.min(0.5, math.max(0.05, fit));
  }

  Widget _buildGameScreen() {
    return ListenableBuilder(
      listenable: _screen,
      builder: (context, _) {
        final mapWidget = LayoutBuilder(
          builder: (context, constraints) {
            final viewportSize = Size(constraints.maxWidth, constraints.maxHeight);
            if ((_lastMapViewportSize.width - viewportSize.width).abs() > 1.0 ||
                (_lastMapViewportSize.height - viewportSize.height).abs() > 1.0) {
              _lastMapViewportSize = viewportSize;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _isGameRunning) {
                  _triggerCameraUpdate(force: true);
                }
              });
            }
            final effectiveMinScale = _getEffectiveMinScale(viewportSize);

            return Container(
              key: _mapViewportKey,
              color: Colors.black,
              child: ValueListenableBuilder<Offset>(
                valueListenable: _mapAnimController.screenShakeNotifier,
                builder: (context, shakeOffset, child) {
                  if (shakeOffset == Offset.zero) return child!;
                  return Transform.translate(offset: shakeOffset, child: child);
                },
                child: InteractiveViewer(
                transformationController: _transformationController,
                boundaryMargin: const EdgeInsets.all(2000.0),
                constrained: false,
                maxScale: 6.0,
                minScale: effectiveMinScale,
                onInteractionStart: (details) {
                  _cameraAnimController.stop();
                  _isMapScrolledOrZoomed = true;
                },
                onInteractionUpdate: (details) {
                  final activeScale = MapCamera.extractScale(_transformationController.value);
                  if (activeScale > 0) {
                    _currentScale = activeScale;
                  }
                  _isMapScrolledOrZoomed = true;
                },
                child: Center(
                  child: SizedBox(
                    width: 4000.0,
                    height: 3000.0,
                    child: Listener(
                      behavior: HitTestBehavior.translucent,
                      onPointerSignal: _handleMapPointerSignal,
                      onPointerDown: (event) {
                        if (event.kind == PointerDeviceKind.mouse &&
                            (event.buttons & (kSecondaryMouseButton | kMiddleMouseButton)) != 0) {
                          _activeMouseButtonDowns[event.pointer] = (
                            localPosition: event.localPosition,
                            buttons: event.buttons,
                          );
                        }
                      },
                      onPointerUp: (event) {
                        final down = _activeMouseButtonDowns.remove(event.pointer);
                        if (down == null) return;
                        if ((event.localPosition - down.localPosition).distance <= 8.0) {
                          _ensureGameFocus();
                          if ((down.buttons & kSecondaryMouseButton) != 0) {
                            _handleMapMouseButtonTap(event.localPosition, _mouseRightClickAction);
                          } else if ((down.buttons & kMiddleMouseButton) != 0) {
                            _handleMapMouseButtonTap(event.localPosition, _mouseMiddleClickAction);
                          }
                        }
                      },
                      onPointerCancel: (event) {
                        _activeMouseButtonDowns.remove(event.pointer);
                      },
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTapDown: (details) {
                          _lastMapTapDownDetails = details;
                        },
                        onTap: () {
                          _ensureGameFocus();
                          if (_lastMapTapDownDetails != null) {
                            _handleMapTap(_lastMapTapDownDetails!);
                          }
                        },
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            RepaintBoundary(
                              child: CustomPaint(
                                key: kEnableAutomationTelemetry ? _telemetryMapPaintKey : null,
                                painter: NetHackMapPainter(
                                  screen: _screen,
                                  tileImage: _tileImage,
                                  tileWidth: _tileWidth,
                                  tileHeight: _tileHeight,
                                  useTiles: _useTiles,
                                  isTransparentTileset: TilesetManager.instance
                                      .getTilesetById(_selectedTileset)
                                      .isTransparent,
                                  fontId: FontManager.instance.getSelectedFont(FontTarget.map).id,
                                ),
                              ),
                            ),
                            IgnorePointer(
                              child: CustomPaint(
                                painter: NetHackAnimationOverlayPainter(
                                  screen: _screen,
                                  animationController: _mapAnimController,
                                  tileImage: _tileImage,
                                  tileWidth: _tileWidth,
                                  tileHeight: _tileHeight,
                                  useTiles: _useTiles,
                                  isTransparentTileset: TilesetManager.instance
                                      .getTilesetById(_selectedTileset)
                                      .isTransparent,
                                  fontId: FontManager.instance.getSelectedFont(FontTarget.map).id,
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
              ),
            );
          },
        );

        final horizontalStatusWidget = LayoutBuilder(
          builder: (context, constraints) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                final RenderBox? box = context.findRenderObject() as RenderBox?;
                if (box != null && box.hasSize) {
                  final h = box.size.height;
                  if ((_statusHeight - h).abs() > 0.5) {
                    setState(() => _statusHeight = h);
                  }
                }
              }
            });
            final canInteract = _isGameRunning && _isMainGameStarted && _waitingForInput;
            return StatusBarInteractiveView(
              key: kEnableAutomationTelemetry ? _telemetryStatusKey : null,
              statusLines: _screen.statusLines,
              statusDisplayMode: _statusDisplayMode,
              statusFontSize: _statusFontSize,
              onStatusTap: canInteract ? () => _sendShortcutToC('#attributes\n') : null,
              onEquipmentTap: canInteract ? () => _sendShortcutToC('#seeall\n') : null,
            );
          },
        );

        final permLayout = _computePermInventLayout(MediaQuery.of(context).size);
        final Widget? permInventWidget = permLayout.isVisible
            ? PermanentInventoryPanel(
                permInventNotifier: _screen.permInventNotifier,
                scrollController: _permInventScrollController,
                width: permLayout.width,
                isLeftSide: _permInventPosition == 'left',
                isScrollMode: _isPermInventScrollMode,
                canTapItem: _isGameRunning &&
                    _isMainGameStarted &&
                    _waitingForInput &&
                    !_hasAnyActiveOverlay,
                useTiles: _useTiles,
                tileImage: _tileImage,
                tileWidth: _tileWidth,
                tileHeight: _tileHeight,
                onItemTap: _handlePermInventItemTap,
              )
            : null;

        return buildGameSplitLayout(
          statusPosition: _statusPosition,
          mapWidget: mapWidget,
          horizontalStatusWidget: horizontalStatusWidget,
          buildVerticalStatusPanel: _buildVerticalStatusPanel,
          showPermInvent: permLayout.isVisible,
          permInventPosition: _permInventPosition,
          permInventWidget: permInventWidget,
        );
      },
    );
  }

  void _showScoreboardDialog() {
    List<TopTenEntry> entries = [];
    final isJp = _selectedLanguage == 'ja';

    try {
      final recordPath = findRecordFilePath(_assetsPath);
      if (recordPath != null) {
        entries = parseRecordFile(recordPath, isJp: isJp);
      }
    } catch (e) {
      debugPrint('parseRecordFile error: $e');
    }

    showDialog(
      context: context,
      builder: (context) => ScoreboardDialog(
        entries: entries,
        isJp: isJp,
        usePhysicalKeyboardNotation: _usePhysicalKeyboardNotation,
      ),
    ).then((_) {
      _ensureGameFocus();
    });
  }

  Widget _buildVerticalStatusPanel(bool isRight) {
    return LayoutBuilder(
      builder: (context, constraints) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            final RenderBox? box = context.findRenderObject() as RenderBox?;
            if (box != null && box.hasSize) {
              final w = box.size.width;
              if ((_statusWidth - w).abs() > 0.5) {
                setState(() => _statusWidth = w);
              }
            }
          }
        });

        final VoidCallback? tapHandler =
            (_isGameRunning && _isMainGameStarted && _waitingForInput)
                ? () => _sendShortcutToC('#attributes\n')
                : null;
        final VoidCallback? equipmentTapHandler =
            (_isGameRunning && _isMainGameStarted && _waitingForInput)
                ? () => _sendShortcutToC('#seeall\n')
                : null;

        return VerticalStatusPanelView(
          statusLines: _screen.statusLines,
          statusFontSize: _statusFontSize,
          isRight: isRight,
          onStatusTap: tapHandler,
          onEquipmentTap: equipmentTapHandler,
        );
      },
    );
  }

  void _showSettingsDialog() {
    unawaited(_openSettingsDialogAsync());
  }

  Future<void> _openSettingsDialogAsync() async {
    final beforePrefs = await AppPrefs.getInstance();
    final beforeHpBar = beforePrefs.getBool('nh_opt_hitpointbar') ?? true;
    final beforeHilite = beforePrefs.getBool('nh_opt_hilite_status') ?? true;
    final beforeTime = beforePrefs.getBool('nh_opt_time') ?? true;
    final beforeShowexp = beforePrefs.getBool('nh_opt_showexp') ?? true;
    final beforeStatuslines = (beforePrefs.getInt('nh_opt_statuslines') ?? 2) == 3 ? 3 : 2;
    final beforeWeaponstatus = beforePrefs.getBool('nh_opt_weaponstatus') ?? false;
    final beforeArmorstatus = beforePrefs.getBool('nh_opt_armorstatus') ?? false;
    final beforeTerrainstatus = beforePrefs.getBool('nh_opt_terrainstatus') ?? false;
    final beforeStatusLayout = beforePrefs.getString('status_line_layout') ?? 'standard';
    final beforePermInvent = beforePrefs.getBool('nh_opt_perm_invent') ?? false;

    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => SettingsPage(
          defaultsFilePath: '$_assetsPath/defaults.nh',
          dataDirString: _assetsPath,
        ),
      ),
    );

    await _loadPreferences();
    if (_isGameRunning) {
      _applyScreenMode(_screenMode);
      _sendAutosaveSettingsToWorker();
      final afterPrefs = await AppPrefs.getInstance();
      final afterHpBar = afterPrefs.getBool('nh_opt_hitpointbar') ?? true;
      final afterHilite = afterPrefs.getBool('nh_opt_hilite_status') ?? true;
      final afterTime = afterPrefs.getBool('nh_opt_time') ?? true;
      final afterShowexp = afterPrefs.getBool('nh_opt_showexp') ?? true;
      final afterStatuslines = (afterPrefs.getInt('nh_opt_statuslines') ?? 2) == 3 ? 3 : 2;
      final afterWeaponstatus = afterPrefs.getBool('nh_opt_weaponstatus') ?? false;
      final afterArmorstatus = afterPrefs.getBool('nh_opt_armorstatus') ?? false;
      final afterTerrainstatus = afterPrefs.getBool('nh_opt_terrainstatus') ?? false;
      final afterStatusLayout = afterPrefs.getString('status_line_layout') ?? 'standard';
      final afterPermInvent = afterPrefs.getBool('nh_opt_perm_invent') ?? false;
      if (beforePermInvent != afterPermInvent) {
        _workerSendPort?.send({
          'type': 'set_perm_invent',
          'enabled': afterPermInvent,
        });
      }
      if (beforeHpBar != afterHpBar ||
          beforeHilite != afterHilite ||
          beforeTime != afterTime ||
          beforeShowexp != afterShowexp ||
          beforeStatuslines != afterStatuslines ||
          beforeWeaponstatus != afterWeaponstatus ||
          beforeArmorstatus != afterArmorstatus ||
          beforeTerrainstatus != afterTerrainstatus ||
          beforeStatusLayout != afterStatusLayout) {
        await _sendStatusOptionsToWorker(
          hitpointbar: afterHpBar,
          hiliteStatus: afterHilite,
          timeOpt: afterTime,
          showexp: afterShowexp,
          statuslines: afterStatuslines,
          weaponstatus: afterWeaponstatus,
          armorstatus: afterArmorstatus,
          terrainstatus: afterTerrainstatus,
          statusLineLayout: afterStatusLayout,
        );
      }
      _triggerCameraUpdate(force: true);
    }
  }

  Widget _buildTextOverlay() {
    return TextOverlay(
      key: _textOverlayKey,
      textLines: List<String>.unmodifiable(_screen.textLines),
      textAttrs: List<int>.unmodifiable(_screen.textAttrs),
      textTiles: List<int>.unmodifiable(_screen.textTiles),
      isPlainDialog: _screen.isPlainDialog,
      plainType: _screen.plainType,
      tombstoneDisplayMode: _tombstoneDisplayMode,
      showCommandLabels: _showCommandLabels,
      onDismiss: () => _sendFfiKey(32, "Space"),
      onShowMsgHistory: _showMsgHistoryPanel,
      bottomInset: _dialogBottomInset(context),
      useTiles: _useTiles,
      tileImage: _tileImage,
      tileWidth: _tileWidth,
      tileHeight: _tileHeight,
      assetsPath: _assetsPath,
      onRestoreGameFocus: _ensureGameFocus,
      windowRevision: _screen.textWindowRevision,
      usePhysicalKeyboardNotation: _usePhysicalKeyboardNotation,
    );
  }

  Widget _buildMessageWidget() {
    return ListenableBuilder(
      listenable: _screen,
      builder: (context, _) {
        final displayedLines = List<String>.from(
          _screen.messageHistory.sublist(
            _screen.messageHistory.length > _msgLineCount
                ? _screen.messageHistory.length - _msgLineCount
                : 0,
          ),
        );
        final topline = _screen.topline;
        final isToplineActive = topline != null;
        if (isToplineActive) {
          if (displayedLines.isNotEmpty) {
            displayedLines[displayedLines.length - 1] = topline;
          } else {
            displayedLines.add(topline);
          }
        }
        if (_screen.isMoreActive) {
          displayedLines.add(" -- MORE --");
        }

        if (displayedLines.isEmpty) return const SizedBox.shrink();

        final screenSize = MediaQuery.of(context).size;
        final permLayout = _computePermInventLayout(screenSize);
        final availWidth = permLayout.mapAreaWidth;
        final screenHeight = screenSize.height;
        final isLandscape = screenSize.width > screenHeight;
        final effectivePos = _dynamicMsgPositionOverride ?? _msgPosition;
        final double maxWidth = isLandscape
            ? (availWidth * 0.65).clamp(160.0, availWidth)
            : (availWidth - 16.0).clamp(120.0, availWidth);

        return Align(
          alignment: _getAlignment(effectivePos),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Material(
              color: Colors.black.withValues(alpha: _msgOpacity),
              borderRadius: BorderRadius.circular(6.0),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                borderRadius: BorderRadius.circular(6.0),
                highlightColor: TapHighlightStyle.highlightColor(
                  opacity: _msgOpacity,
                ),
                splashColor: TapHighlightStyle.splashColor(
                  opacity: _msgOpacity,
                ),
                onTap: () {
                  if (_screen.isMoreActive) {
                    _sendFfiKey(32, 'Space');
                    _screen.setMoreActive(false);
                  } else {
                    _showMsgHistoryPanel();
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: displayedLines.asMap().entries.map((entry) {
                      final index = entry.key;
                      final line = entry.value;
                      final isMoreLine = _screen.isMoreActive && index == displayedLines.length - 1;
                      final isToplineLine = isToplineActive &&
                          index == displayedLines.length - 1 - (_screen.isMoreActive ? 1 : 0);
                      final double ratio = displayedLines.length > 1
                          ? index / (displayedLines.length - 1)
                          : 1.0;
                      final color = isMoreLine
                          ? Colors.amber[400]!
                          : isToplineLine
                              ? Colors.cyanAccent[200]!
                              : Color.lerp(Colors.white30, Colors.white, ratio)!;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 2.0),
                        child: Text(
                          line.replaceAll('\r', '').replaceAll('\n', ' '),
                          style: FontManager.instance.getStyle(
                            FontTarget.message,
                            color: color,
                            fontSize: _msgFontSize,
                            fontWeight: (isMoreLine || isToplineLine)
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
  Alignment _getAlignment(String position) {
    switch (position) {
      case 'top':
      case 'top_left':
        return Alignment.topLeft;
      case 'top_right':
        return Alignment.topRight;
      case 'bottom':
      case 'bottom_left':
        return Alignment.bottomLeft;
      case 'bottom_right':
        return Alignment.bottomRight;
      default:
        return Alignment.bottomLeft;
    }
  }

  Widget _buildControllerOverlay() {
    if (!_shouldShowController) {
      return const SizedBox.shrink();
    }

    final screenSize = MediaQuery.of(context).size;
    final permLayout = _computePermInventLayout(screenSize);
    final screenWidth = screenSize.width;
    final screenHeight = screenSize.height;

    final statusTopOffset = (_statusPosition == 'top') ? _statusHeight : 0.0;
    final statusBottomOffset = (_statusPosition == 'bottom') ? _statusHeight : 0.0;
    final statusLeftOffset =
        ((_statusPosition == 'left') ? _statusWidth : 0.0) + permLayout.leftInset;
    final statusRightOffset =
        ((_statusPosition == 'right') ? _statusWidth : 0.0) + permLayout.rightInset;

    final cmdWidth = (screenWidth - statusLeftOffset - statusRightOffset).clamp(0.0, screenWidth);
    final cmdHeight = screenHeight - statusTopOffset - statusBottomOffset;

    final cmdPanelScaledHeight = _cmdPanelHeight * _cmdPanelEffectiveScale;
    final cmdPanelScaledWidth = 130.0 * _cmdPanelEffectiveScale;
    const padTopPadding = 6.0;
    const sideMargin = 8.0;

    // オフセット算出用
    double cmdPanelTopOffset = 0.0;
    double cmdPanelLeftOffset = 0.0;
    double cmdPanelRightOffset = 0.0;

    if (_cmdPanelPosition == 'top') {
      cmdPanelTopOffset = cmdPanelScaledHeight;
    } else if (_cmdPanelPosition == 'left') {
      cmdPanelLeftOffset = cmdPanelScaledWidth;
    } else if (_cmdPanelPosition == 'right') {
      cmdPanelRightOffset = cmdPanelScaledWidth;
    }

    // DPad オフセット計算
    double? dpadTop, dpadBottom, dpadLeft, dpadRight;
    if (_dpadPosition.startsWith('top')) {
      dpadTop = statusTopOffset + padTopPadding + (_cmdPanelPosition == 'top' ? cmdPanelTopOffset : 0.0);
    } else {
      dpadBottom = statusBottomOffset + padTopPadding + (_cmdPanelPosition == 'bottom' ? cmdPanelScaledHeight : 0.0);
    }

    if (_dpadPosition.endsWith('left')) {
      dpadLeft = statusLeftOffset + sideMargin + (_cmdPanelPosition == 'left' ? cmdPanelLeftOffset : 0.0);
    } else {
      dpadRight = statusRightOffset + sideMargin + (_cmdPanelPosition == 'right' ? cmdPanelRightOffset : 0.0);
    }

    // ShortcutPad オフセット計算
    double? scTop, scBottom, scLeft, scRight;
    bool sameAsDpad = _shortcutPosition == _dpadPosition;
    double dpadSizeShift = sameAsDpad ? (150.0 * _dpadEffectiveScale + 12.0) : 0.0;

    if (_shortcutPosition.startsWith('top')) {
      scTop = statusTopOffset + padTopPadding + (_cmdPanelPosition == 'top' ? cmdPanelTopOffset : 0.0) + (sameAsDpad && _dpadPosition.startsWith('top') ? dpadSizeShift : 0.0);
    } else {
      scBottom = statusBottomOffset + padTopPadding + (_cmdPanelPosition == 'bottom' ? cmdPanelScaledHeight : 0.0) + (sameAsDpad && _dpadPosition.startsWith('bottom') ? dpadSizeShift : 0.0);
    }

    if (_shortcutPosition.endsWith('left')) {
      scLeft = statusLeftOffset + sideMargin + (_cmdPanelPosition == 'left' ? cmdPanelLeftOffset : 0.0);
    } else {
      scRight = statusRightOffset + sideMargin + (_cmdPanelPosition == 'right' ? cmdPanelRightOffset : 0.0);
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        // 1. コマンドパネル (常時表示)
        Positioned(
          left: _cmdPanelPosition == 'right' ? null : statusLeftOffset,
          right: _cmdPanelPosition == 'left' ? null : statusRightOffset,
          top: _cmdPanelPosition == 'top'
              ? statusTopOffset
              : (_cmdPanelPosition == 'left' || _cmdPanelPosition == 'right' ? statusTopOffset : null),
          bottom: _cmdPanelPosition == 'bottom'
              ? statusBottomOffset
              : (_cmdPanelPosition == 'left' || _cmdPanelPosition == 'right' ? statusBottomOffset : null),
          child: SizedBox(
            width: (_cmdPanelPosition == 'left' || _cmdPanelPosition == 'right')
                ? (130.0 * _cmdPanelEffectiveScale)
                : cmdWidth,
            height: (_cmdPanelPosition == 'top' || _cmdPanelPosition == 'bottom')
                ? (_cmdPanelHeight * _cmdPanelEffectiveScale)
                : cmdHeight,
            child: FittedBox(
              fit: BoxFit.fill,
              alignment: _cmdPanelPosition == 'top'
                  ? Alignment.topCenter
                  : (_cmdPanelPosition == 'bottom'
                      ? Alignment.bottomCenter
                      : (_cmdPanelPosition == 'left' ? Alignment.centerLeft : Alignment.centerRight)),
              child: SizedBox(
                width: (_cmdPanelPosition == 'left' || _cmdPanelPosition == 'right') ? 130.0 : cmdWidth,
                height: (_cmdPanelPosition == 'top' || _cmdPanelPosition == 'bottom') ? _cmdPanelHeight : cmdHeight,
                child: NetHackCmdPanel(
                  key: ValueKey(_controlsVersion),
                  opacity: _padOpacity,
                  showPanelNames: _showPanelNames,
                  position: _cmdPanelPosition,
                  isVertical: _cmdPanelPosition == 'left' || _cmdPanelPosition == 'right',
                  isKeyboardMode: _controllerMode == ControllerMode.keyboard,
                  isExpanded: _isCmdPanelExpanded,
                  onExpandedChanged: (expanded) async {
                    if (_isCmdPanelExpanded != expanded) {
                      setState(() {
                        _isCmdPanelExpanded = expanded;
                      });
                      final prefs = await AppPrefs.getInstance();
                      await prefs.setBool('cmd_panel_expanded', expanded);
                    }
                  },
                  extCmdList: _extCmdList.map((e) => {'command': e.command, 'description': e.description}).toList(),
                  onKeyPress: (key) => _sendKeysToC(key),
                  onShortcut: (cmd) => _sendShortcutToC(cmd),
                  onRawKeyCode: (code) => _sendFfiKey(
                    code,
                    (code >= 1 && code <= 26) ? "^${String.fromCharCode(code + 96)}" : "Raw($code)",
                  ),
                  onPanelHeightChanged: (height) {
                    if ((_cmdPanelHeight - height).abs() < 0.1) {
                      return;
                    }
                    if (!mounted) {
                      return;
                    }
                    setState(() {
                      _cmdPanelHeight = height;
                    });
                  },
                  onToggleMode: () {
                    setState(() {
                      _controllerMode = _controllerMode == ControllerMode.keyboard
                          ? ControllerMode.pad
                          : ControllerMode.keyboard;
                    });
                    unawaited(_saveControllerModePrefs());
                  },
                ),
              ),
            ),
          ),
        ),
        // 2. キーボード (キーボードモード時のみ)
        if (_controllerMode == ControllerMode.keyboard) ...[
          Positioned(
            left: statusLeftOffset,
            right: statusRightOffset,
            top: _cmdPanelPosition == 'top'
                ? (statusTopOffset + cmdPanelScaledHeight)
                : null,
            bottom: _cmdPanelPosition != 'top'
                ? (statusBottomOffset + cmdPanelScaledHeight)
                : null,
            child: NetHackKeyboard(
              opacity: _padOpacity,
              onKeyPress: (key) => _sendKeysToC(key),
              onRawKeyCode: (code) => _sendFfiKey(code, "Raw($code)"),
              onToggleMode: () {
                setState(() {
                  _controllerMode = ControllerMode.pad;
                });
                unawaited(_saveControllerModePrefs());
              },
            ),
          ),
        ],
        // 3. 移動パッド (DPad) (パッドモード時のみ)
        // 方向入力プロンプト中は D-Pad の画面内側（ショートカットパッドとの間）に < / > ボタンを並べる。
        // 同一の Positioned 内 Row で管理することで、D-Pad 非表示時は確実に同時非表示となり、
        // 左右入れ替え時でも D-Pad 位置を動かさず常に画面内側へ配置される。
        if (_controllerMode != ControllerMode.keyboard) ...[
          Positioned(
            top: dpadTop,
            bottom: dpadBottom,
            left: dpadLeft,
            right: dpadRight,
            child: Padding(
              padding: const EdgeInsets.only(top: padTopPadding),
              child: Builder(
                builder: (context) {
                  final double dpadBoxSize = 150.0 * _dpadEffectiveScale;
                  final double verticalPadGap = 4.0 * _dpadEffectiveScale;
                  final double horizontalCmdOffset =
                      (_cmdPanelPosition == 'left' ? cmdPanelLeftOffset : 0.0) +
                      (_cmdPanelPosition == 'right' ? cmdPanelRightOffset : 0.0);
                  final placement = DirectionPromptHelper.resolveVerticalDirPadPlacement(
                    screenWidth: MediaQuery.of(context).size.width,
                    statusLeftOffset: statusLeftOffset,
                    statusRightOffset: statusRightOffset,
                    sideMargin: sideMargin,
                    horizontalCmdOffset: horizontalCmdOffset,
                    dpadPosition: _dpadPosition,
                    shortcutPosition: _shortcutPosition,
                    dpadScale: _dpadEffectiveScale,
                    shortcutScale: _shortcutPadEffectiveScale,
                  );

                  final Widget dpadWidget = SizedBox(
                    width: dpadBoxSize,
                    height: dpadBoxSize,
                    child: FittedBox(
                      fit: BoxFit.fill,
                      alignment: _getAlignment(_dpadPosition),
                      child: SizedBox(
                        width: 150.0,
                        height: 150.0,
                        child: KeyedSubtree(
                          key: kEnableAutomationTelemetry ? _telemetryDpadKey : null,
                          child: NetHackDPad(
                          opacity: _padOpacity,
                          directionLabels: _buildDirectionLabels(),
                          centerLabel: _isDirectionPromptActive ? '.' : _moveModeLabel(_dPadMoveMode, shortLabel: true),
                          onDirectionPress: (viKey) {
                            _sendModeAppliedDirection(viKey);
                          },
                          onDirectionLongPress: (viKey) {
                            _sendModeAppliedDirection(viKey, modeOverride: _dPadLongPressMoveMode);
                          },
                          onCenterTap: _handleCenterTap,
                          onCenterLongPress: () {
                            _showMoveModeSelectDialog();
                          },
                        ),
                        ),
                      ),
                    ),
                  );

                  if (!_isDirectionPromptActive) {
                    return dpadWidget;
                  }

                  final bool isHorizontalFallback =
                      placement == VerticalDirPadPlacement.above ||
                      placement == VerticalDirPadPlacement.below;
                  final Widget verticalDirWidget = SizedBox(
                    width: (isHorizontalFallback ? 150.0 : 50.0) * _dpadEffectiveScale,
                    height: (isHorizontalFallback ? 50.0 : 150.0) * _dpadEffectiveScale,
                    child: FittedBox(
                      fit: BoxFit.fill,
                      child: NetHackVerticalDirPad(
                        opacity: _padOpacity,
                        axis: isHorizontalFallback ? Axis.horizontal : Axis.vertical,
                        onUpPress: () {
                          _sendFfiKey('<'.codeUnitAt(0), '<');
                        },
                        onDownPress: () {
                          _sendFfiKey('>'.codeUnitAt(0), '>');
                        },
                      ),
                    ),
                  );

                  switch (placement) {
                    case VerticalDirPadPlacement.sideRight:
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          dpadWidget,
                          SizedBox(width: verticalPadGap),
                          verticalDirWidget,
                        ],
                      );
                    case VerticalDirPadPlacement.sideLeft:
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          verticalDirWidget,
                          SizedBox(width: verticalPadGap),
                          dpadWidget,
                        ],
                      );
                    case VerticalDirPadPlacement.above:
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          verticalDirWidget,
                          SizedBox(height: verticalPadGap),
                          dpadWidget,
                        ],
                      );
                    case VerticalDirPadPlacement.below:
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          dpadWidget,
                          SizedBox(height: verticalPadGap),
                          verticalDirWidget,
                        ],
                      );
                  }
                },
              ),
            ),
          ),
          // 4. ショートカットパッド (パッドモード時のみ)
          Positioned(
            top: scTop,
            bottom: scBottom,
            left: scLeft,
            right: scRight,
            child: Padding(
              padding: const EdgeInsets.only(top: padTopPadding),
              child: SizedBox(
                width: 150.0 * _shortcutPadEffectiveScale,
                height: 150.0 * _shortcutPadEffectiveScale,
                child: FittedBox(
                  fit: BoxFit.fill,
                  alignment: _getAlignment(_shortcutPosition),
                  child: SizedBox(
                    width: 150.0,
                    height: 150.0,
                    child: KeyedSubtree(
                      key: kEnableAutomationTelemetry ? _telemetryShortcutKey : null,
                      child: NetHackShortcutPad(
                      key: ValueKey(_controlsVersion),
                      opacity: _padOpacity,
                      onKeyPress: (key) => _sendKeysToC(key),
                      onRawKeyCode: (code) => _sendFfiKey(code, "Raw($code)"),
                      onShortcut: (cmd) => _sendShortcutToC(cmd),
                      onShortcutLongPress: (index) => _showShortcutEditDialog(index),
                    ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  bool get _shouldShowMessage {
    if (!_isGameRunning || _hasAnyActiveOverlay) return false;
    if (!_isKeyboardVisible && _hideMsgWithControls) return false;
    return true;
  }

  Widget _buildMessageOverlay() {
    if (!_shouldShowMessage) {
      return const SizedBox.shrink();
    }

    final permLayout = _computePermInventLayout(MediaQuery.of(context).size);
    final statusTopOffset = (_statusPosition == 'top') ? _statusHeight : 0.0;
    final statusBottomOffset = (_statusPosition == 'bottom') ? _statusHeight : 0.0;
    final statusLeftOffset =
        ((_statusPosition == 'left') ? _statusWidth : 0.0) + permLayout.leftInset;
    final statusRightOffset =
        ((_statusPosition == 'right') ? _statusWidth : 0.0) + permLayout.rightInset;

    final isControllerVisible = _shouldShowController;

    final cmdPanelScaledHeight = isControllerVisible ? (_cmdPanelHeight * _cmdPanelEffectiveScale) : 0.0;
    final cmdPanelScaledWidth = isControllerVisible ? (130.0 * _cmdPanelEffectiveScale) : 0.0;
    const padTopPadding = 6.0;
    const sideMargin = 8.0;

    // オフセット算出用
    double cmdPanelTopOffset = 0.0;
    double cmdPanelLeftOffset = 0.0;
    double cmdPanelRightOffset = 0.0;

    if (_cmdPanelPosition == 'top') {
      cmdPanelTopOffset = cmdPanelScaledHeight;
    } else if (_cmdPanelPosition == 'left') {
      cmdPanelLeftOffset = cmdPanelScaledWidth;
    } else if (_cmdPanelPosition == 'right') {
      cmdPanelRightOffset = cmdPanelScaledWidth;
    }

    final dpadShift = (isControllerVisible && _controllerMode != ControllerMode.keyboard && _dpadPosition.startsWith('bottom'))
        ? (150.0 * _dpadEffectiveScale)
        : 0.0;

    final effectivePos = _dynamicMsgPositionOverride ?? _msgPosition;

    // メッセージ領域 オフセット計算
    double? msgTop, msgBottom, msgLeft, msgRight;
    if (effectivePos == 'bottom') {
      msgBottom = statusBottomOffset + (_cmdPanelPosition == 'bottom' ? cmdPanelScaledHeight : 0.0) +
          dpadShift + 12.0;
      msgLeft = statusLeftOffset;
      msgRight = statusRightOffset;
    } else if (effectivePos == 'top') {
      msgTop = statusTopOffset + padTopPadding + (_cmdPanelPosition == 'top' ? cmdPanelTopOffset : 0.0);
      msgLeft = statusLeftOffset;
      msgRight = statusRightOffset;
    } else {
      if (effectivePos.startsWith('top')) {
        msgTop = statusTopOffset + padTopPadding + (_cmdPanelPosition == 'top' ? cmdPanelTopOffset : 0.0);
      } else {
        msgBottom = statusBottomOffset + padTopPadding + (_cmdPanelPosition == 'bottom' ? cmdPanelScaledHeight : 0.0);
      }

      if (effectivePos.endsWith('left')) {
        msgLeft = statusLeftOffset + sideMargin + (_cmdPanelPosition == 'left' ? cmdPanelLeftOffset : 0.0);
      } else {
        msgRight = statusRightOffset + sideMargin + (_cmdPanelPosition == 'right' ? cmdPanelRightOffset : 0.0);
      }
    }

    return Positioned(
      top: msgTop,
      bottom: msgBottom,
      left: msgLeft,
      right: msgRight,
      child: kEnableAutomationTelemetry
          ? KeyedSubtree(
              key: _telemetryMessageKey,
              child: _buildMessageWidget(),
            )
          : _buildMessageWidget(),
    );
  }

  Widget _buildStartScreen() {
    return StartScreen(
      assetsReady: _canStartGame,
      selectedLanguage: _selectedLanguage,
      onLanguageChanged: _changeLanguage,
      onStartGame: _startGame,
      onShowSettings: _showSettingsDialog,
      currentFocusTarget: _titleFocus,
    );
  }

  Widget _buildEndScreen() {
    return const EndScreen();
  }

  @override
  Widget build(BuildContext context) {
    if (_ageGateAction.isBlocked) {
      return Localizations.override(
        context: context,
        locale: _resolveBlockedScreenLocale(),
        child: AgeGateBlockedScreen(
          action: _ageGateAction,
          onOpenPlayStore: AgeSignalsService.openPlayStore,
          onExitApp: AgeSignalsService.exitApp,
        ),
      );
    }
    final screenSize = MediaQuery.of(context).size;
    final permLayout = _computePermInventLayout(screenSize);
    _updateEffectiveScales(permLayout.padClampAvailableWidth);
    if (_isPermInventScrollMode &&
        (!permLayout.isVisible || _hasAnyActiveOverlay || _screen.isMoreActive || !_isGameRunning)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isPermInventScrollMode) {
          setState(() => _isPermInventScrollMode = false);
        }
      });
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        if (_isGameRunning && _isMainGameStarted) {
          final isJp = (_selectedLanguage == 'ja');
          final action = await showDialog<String>(
            context: context,
            builder: (context) => AlertDialog(
              backgroundColor: Colors.grey[900],
              title: Text(isJp ? "ゲームの終了" : "Quit Game", style: const TextStyle(color: Colors.white)),
              content: Text(
                isJp
                    ? "本当に終了しますか？\n（進行状況はセーブされません。セーブして終了するにはメニューの「セーブして終了」を使用してください。）"
                    : "Really quit?\n(Progress will not be saved. To save and quit, use 'Save and Quit' from the menu.)",
                style: const TextStyle(color: Colors.white70),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop('cancel'),
                  child: Text(isJp ? "キャンセル" : "Cancel", style: const TextStyle(color: Colors.blueAccent)),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop('menu'),
                  child: Text(isJp ? "メニューを開く" : "Open Menu", style: const TextStyle(color: Colors.amberAccent)),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop('quit'),
                  child: Text(isJp ? "終了する" : "Quit", style: const TextStyle(color: Colors.redAccent)),
                ),
              ],
            ),
          );
          if (action == 'quit') {
            _stopGame();
          } else if (action == 'menu') {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _openMenu(context);
            });
          }
        } else {
          _stopGame();
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawerEdgeDragWidth: MediaQuery.of(context).size.width * 0.2,
        drawer: _isMainGameStarted && _drawerPosition == 'left' ? Drawer(
          child: ExcludeFocus(
            excluding: _hasAnyActiveOverlay,
            child: Container(
              color: Colors.grey[950],
              child: _buildDrawerContent(),
            ),
          ),
        ) : null,
        endDrawer: _isMainGameStarted && _drawerPosition == 'right' ? Drawer(
          child: ExcludeFocus(
            excluding: _hasAnyActiveOverlay,
            child: Container(
              color: Colors.grey[950],
              child: _buildDrawerContent(),
            ),
          ),
        ) : null,
      body: SafeArea(
        child: Focus(
          focusNode: _focusNode,
          autofocus: true,
          onKeyEvent: _onHardwareKey,
          child: Stack(
            children: [
              _isGameRunning
                  ? ExcludeFocus(
                      excluding: _hasAnyActiveOverlay,
                      child: Column(
                        children: [
                          Expanded(
                            child: MediaQuery.withNoTextScaling(
                              child: _buildGameScreen(),
                            ),
                          ),
                        ],
                      ),
                    )
                  : (_isGameFinished ? _buildEndScreen() : _buildStartScreen()),
              ExcludeFocus(
                excluding: _hasAnyActiveOverlay,
                child: MediaQuery.withNoTextScaling(
                  child: _buildControllerOverlay(),
                ),
              ),
              ExcludeFocus(
                excluding: _hasAnyActiveOverlay,
                child: MediaQuery.withNoTextScaling(
                  child: _buildMessageOverlay(),
                ),
              ),
              if (_isGameRunning && _isMainGameStarted) ...[
                _buildMenuButton(),
                _buildMapButton(),
                _buildDrawerBarrier(_isTopDrawerOpen, () => setState(() => _isTopDrawerOpen = false)),
                _buildDrawerBarrier(_isBottomDrawerOpen, () => setState(() => _isBottomDrawerOpen = false)),
                _buildTopDrawer(),
                _buildBottomDrawer(),
              ],
              // ★ダイアログ・メニュー・テキストオーバーレイ（最前面・ゲーム全フェーズで描画可能）
              if (_screen.isMenuWindowVisible) _buildMenuOverlay(),
              if (_isYnVisible) _buildYnOverlay(),
              if (_isAnyKeyVisible) _buildAnyKeyOverlay(),
              if (_isGetLineVisible) _buildGetLineOverlay(),
              if (_isAskNameVisible) _buildAskNameOverlay(),
              if (_screen.isTextWindowVisible) _buildTextOverlay(),
            ],
          ),
        ),
      ),
    ),
  );
}
}




