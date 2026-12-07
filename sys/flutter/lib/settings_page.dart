import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'utils/app_prefs.dart';
import 'defaults_editor.dart';
import 'models/ext_cmd_entry.dart';
import 'nethack_cmd_panel.dart';
import 'nethack_shortcut_pad.dart';
import 'nethack_ffi.dart';
import 'utils/defaults_helper.dart';
import 'utils/map_camera.dart';
import 'utils/responsive_window_layout.dart';
import 'utils/scale_clamp.dart';
import 'utils/text_insert_helper.dart';
import 'widgets/shortcut_edit_dialog.dart';
import 'l10n/app_localizations.dart';
import 'services/sound_manager.dart';
import 'widgets/sound_credits_dialog.dart';
import 'widgets/font_credits_dialog.dart';
import 'tileset_selection_page.dart';
import 'package:file_picker/file_picker.dart';
import 'services/font_manager.dart';
import 'services/tileset_manager.dart';
import 'widgets/keyboard_help_dialog.dart';
import 'widgets/status_bar_view.dart';
import 'config/ad_config.dart';


/// 設定画面内の操作モード（物理キーボード操作中か、画面タップ操作中か）を子孫へ伝播する InheritedNotifier
class _SettingsInteractionMode extends InheritedNotifier<ValueNotifier<bool>> {
  const _SettingsInteractionMode({
    required ValueNotifier<bool> super.notifier,
    required super.child,
  });

  static bool isKeyboard(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<_SettingsInteractionMode>()
            ?.notifier
            ?.value ??
        false;
  }
}

class SettingsPage extends StatefulWidget {
  final String defaultsFilePath;
  final String dataDirString;

  const SettingsPage({
    super.key,
    required this.defaultsFilePath,
    required this.dataDirString,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final ScrollController _scrollController = ScrollController();
  final FocusNode _rootFocusNode = FocusNode();
  final FocusNode _backButtonFocusNode = FocusNode();
  final ValueNotifier<bool> _isKeyboardMode = ValueNotifier<bool>(false);

  void _enableKeyboardMode() {
    if (!_isKeyboardMode.value) {
      _isKeyboardMode.value = true;
    }
    if (FocusManager.instance.highlightStrategy != FocusHighlightStrategy.alwaysTraditional) {
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    }
  }

  void _disableKeyboardMode() {
    if (_isKeyboardMode.value) {
      _isKeyboardMode.value = false;
    }
    if (FocusManager.instance.highlightStrategy != FocusHighlightStrategy.automatic) {
      FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
    }
  }

  KeyEventResult _handleEarlyKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent || event is KeyRepeatEvent) {
      _enableKeyboardMode();
    }
    return KeyEventResult.ignored;
  }

  void _handleGlobalPointerEvent(PointerEvent event) {
    if (event is PointerDownEvent) {
      _disableKeyboardMode();
    }
  }

  static const List<String> _sectionKeys = [
    'tileset',
    'font',
    'screen',
    'status',
    'message',
    'sound',
    'uiLayout',
    'controller',
    'shortcut',
    'cmdPanel',
    'keyAction',
    'autosave',
    'gameRules',
    'hardMode',
    'advanced',
    'other',
    'credits',
  ];
  final Map<String, FocusNode> _sectionFocusNodes = {};
  // ignore: deprecated_member_use
  final Map<String, ExpansionTileController> _sectionControllers = {};

  FocusNode _getSectionFocusNode(String key) {
    return _sectionFocusNodes.putIfAbsent(key, () => FocusNode());
  }

  // ignore: deprecated_member_use
  ExpansionTileController _getSectionController(String key) {
    // ignore: deprecated_member_use
    return _sectionControllers.putIfAbsent(key, () => ExpansionTileController());
  }
  String _appVersion = '';
  bool _useTiles = true;
  String _selectedLanguage = 'ja';
  String _selectedTileset = 'pixelhack_32x32';
  String _selectedSymset = 'IBMGraphics_2';
  String _selectedRogueSymset = 'Default';
  int _statusDisplayMode = 0;
  String _statusLineLayout = 'standard'; // 'standard', 'single_all', 'single_compact'
  int _tombstoneDisplayMode = 0; // 0: 画像+文字オーバーレイ, 1: Cコア出力そのまま(テキスト)
  bool _adFeaturesEnabled = true;
  bool _adFeatureNewLevelRest = true;
  bool _adFeatureExitHighlight = true;
  bool _usePhysicalKeyboardNotation = Platform.isWindows;
  int _screenMode = 0; // 0: 通常, 1: イマーシブ
  double _padOpacity = 0.8;
  double _dpadScale = 1.0;
  double _shortcutPadScale = 1.0;
  double _cmdPanelScale = 1.0;
  String _drawerPosition = 'left';
  String _menuButtonPosition = 'bottom_left';
  // ignore: unused_field
  bool _showMapButton = true;
  String _mapButtonPosition = 'bottom_right';
  bool _hideMsgWithControls = false;
  bool _hideMapBtnWithControls = false;
  bool _hideMenuBtnWithControls = false;
  String _dpadPosition = 'bottom_left';
  String _shortcutPosition = 'bottom_right';
  String _msgPosition = 'bottom';
  // ignore: unused_field
  int _msgCharWidth = 30; // main.dart での設定ロード互換のため保持
  String _statusPosition = 'bottom';
  String _cmdPanelPosition = 'top';
  int _layoutPattern = 1; // UIレイアウトパターン (1 or 2)
  bool _swapPadSide = false; // 移動パッドとショートカットパッドの左右反転
  String _dpadLongPressMoveMode = 'G_UPPER';
  String _mapTapTravelMode = 'always';
  String _mouseRightClickAction = 'menu';
  String _mouseWheelAction = 'zoom';
  String _mouseMiddleClickAction = 'disabled';
  String _cameraFollowMode = MapCamera.defaultFollowMode();
  int _scrollMargin = MapCamera.defaultScrollMargin();
  int _scrollAmount = MapCamera.defaultScrollAmount();
  String _mapFixedMsgInsetMode = 'auto';
  bool _mapFixedMsgAvoidFlip = true;
  bool _optPermInvent = false;
  String _permInventPosition = 'right';
  double _permInventWidthRatio = 0.28;
  bool _mapAnimationEnabled = true;
  String _mapAnimationSpeed = 'normal';
  bool _floatingTextEnabled = true;
  bool _autosaveEnabled = true;
  int _autosaveInterval = 50;

  // サウンド設定
  bool _soundMasterEnabled = true;
  bool _soundBgmEnabled = true;
  double _soundBgmVolume = SoundManager.defaultBgmVolume;
  bool _soundSeEnabled = true;
  double _soundSeVolume = SoundManager.defaultSeVolume;
  bool _soundAmbienceEnabled = true;
  double _soundAmbienceVolume = SoundManager.defaultAmbienceVolume;

  // defaults.nh 連動ゲームオプション
  int _optTutorialMode = 0;
  bool _optAutopickup = true;
  String _optPickupTypes = r'$"=/!?+';
  bool _optTime = true;
  bool _optShowexp = true;
  bool _optPriceQuotes = true;
  bool _optHitpointbar = true;
  bool _optHiliteStatus = true;
  bool _optMenucolor = true;
  bool _optCmdassist = true;
  bool _optSafeWait = true;
  bool _optAutoquiver = false;
  int _optStatuslines = 2;
  bool _optWeaponstatus = false;
  bool _optArmorstatus = false;
  bool _optTerrainstatus = false;
  String _optName = '';
  String _optDogname = '';
  String _optCatname = '';
  String _optHorsename = '';
  String _optFruit = '';
  int _optNumberPad = 0;
  String _optRunmode = 'walk';

  // ハードモード・縛りプレイオプション (defaults.nh 連動)
  bool _optBlind = false;
  bool _optNudist = false;
  bool _optDeaf = false;
  bool _optPauper = false;
  bool _optBones = true; // true = 骨塚あり（通常）, false = 骨塚禁止

  Map<String, String> _getItemTypeSymbols(AppLocalizations l10n) => {
    '\$': l10n.itemGold,
    '"': l10n.itemAmulet,
    '[': l10n.itemArmor,
    '%': l10n.itemFood,
    '?': l10n.itemScroll,
    '+': l10n.itemSpellbook,
    '/': l10n.itemWand,
    '=': l10n.itemRing,
    '!': l10n.itemPotion,
    '(': l10n.itemTool,
    '*': l10n.itemGem,
    '0': l10n.itemBall,
    ')': l10n.itemWeapon,
    '_': l10n.itemOther,
  };

  // メッセージ領域設定
  int _msgLineCount = 5;      // 表示行数 (1〜15)
  double _msgOpacity = 0.40;  // 背景透過度 (0.0〜1.0)

  // 物理キー割り当て (デフォルト: 0 = なし)
  int _volupAction = 0;
  int _voldownAction = 0;
  int _backAction = 0;

  // ショートカット設定 (0～8)
  final List<String> _shortcuts = List.filled(9, "");
  List<String> get _defaultShortcuts => NetHackShortcutPad.defaultShortcuts;

  String _buttonDisplayMode = 'label';

  String _getShortcutButtonLabel(AppLocalizations l10n, int index) {
    final positions = [
      l10n.shortcutBtnTL, l10n.shortcutBtnTC, l10n.shortcutBtnTR,
      l10n.shortcutBtnML, l10n.shortcutBtnMC, l10n.shortcutBtnMR,
      l10n.shortcutBtnBL, l10n.shortcutBtnBC, l10n.shortcutBtnBR,
    ];
    return l10n.shortcutLabelFormat(positions[index], index.toString());
  }

  final _channel = const MethodChannel('jp.satokiyo.darthack/key_interceptor');

  bool _showPanelNames = true;

  // コマンドパネル編集用
  final List<Map<String, dynamic>> _panels = [];

  static const List<String> _fallbackExtCommands = [
    'adjust', 'annotate', 'apply', 'attributes', 'cast', 'chat', 'chronicle',
    'close', 'force', 'invoke', 'jump', 'loot', 'monster', 'name', 'offer',
    'open', 'overview', 'pay', 'pray', 'quaff', 'quit', 'read', 'rest',
    'ride', 'rub', 'search', 'sit', 'surrender', 'takeoff', 'teleport',
    'terrain', 'therecmdmenu', 'turn', 'untrap', 'version', 'wear', 'wield',
    'wipe'
  ];

  List<Map<String, String>> _extCommands = [];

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
        final parsed = <Map<String, String>>[];
        final rawItems = extCmdsStr.split('\n');
        for (final item in rawItems) {
          if (item.isEmpty) continue;
          final parts = item.split('\t');
          var command = parts[0];
          final description = parts.length > 1 ? parts[1] : '';

          if (!command.startsWith('#') && !command.startsWith('?')) {
            command = '#$command';
          }
          parsed.add({'command': command, 'description': description});
        }
        if (parsed.isNotEmpty) {
          setState(() {
            _extCommands = parsed;
          });
          return;
        }
      }
    } catch (e) {
      debugPrint("Error loading extcmds from FFI: $e");
    }

    // フォールバック
    final parsed = <Map<String, String>>[];
    for (final cmd in _fallbackExtCommands) {
      var command = cmd;
      if (!command.startsWith('#') && !command.startsWith('?')) {
        command = '#$command';
      }
      parsed.add({'command': command, 'description': ''});
    }
    setState(() {
      _extCommands = parsed;
    });
  }


  Future<void> _loadAppVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      final version = info.version;
      final build = info.buildNumber;
      final fullVersion = build.isNotEmpty ? 'v$version+$build' : 'v$version';
      setState(() {
        _appVersion = fullVersion;
      });
    } catch (e) {
      debugPrint("アプリバージョン情報の取得エラー: $e");
    }
  }

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_handleEarlyKeyEvent);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_handleGlobalPointerEvent);
    _loadAllSettings();
    _loadExtCmds();
    _loadAppVersion();
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_handleEarlyKeyEvent);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_handleGlobalPointerEvent);
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
    _isKeyboardMode.dispose();
    _rootFocusNode.dispose();
    _backButtonFocusNode.dispose();
    for (final node in _sectionFocusNodes.values) {
      node.dispose();
    }
    _sectionFocusNodes.clear();
    _sectionControllers.clear();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadAllSettings() async {
    final defaultsHelper = DefaultsHelper();
    await defaultsHelper.syncFromFileToPrefs(widget.defaultsFilePath);

    final prefs = await AppPrefs.getInstance();
    await NetHackCmdPanel.migrateDefaultPanelsIfNeeded(prefs);
    await FontManager.instance.syncFromPrefs();
    setState(() {
      _useTiles = prefs.getBool('use_tiles') ?? true;
      _selectedLanguage = prefs.getString('selected_language') ?? 'ja';
      _selectedTileset = prefs.getString('selected_tileset') ?? 'pixelhack_32x32';
      _selectedSymset = prefs.getString('nh_opt_symset') ?? 'IBMGraphics_2';
      if (!_availableSymsets.contains(_selectedSymset)) {
        _selectedSymset = 'IBMGraphics_2';
      }
      _selectedRogueSymset = prefs.getString('nh_opt_roguesymset') ?? 'Default';
      if (!_availableRogueSymsets.contains(_selectedRogueSymset)) {
        _selectedRogueSymset = 'Default';
      }
      _statusDisplayMode = prefs.getInt('status_display_mode') ?? 0;
      final rawLayout = prefs.getString('status_line_layout') ?? 'standard';
      _statusLineLayout =
          const ['standard', 'single_all', 'single_compact'].contains(rawLayout)
              ? rawLayout
              : 'standard';
      final tombstoneModeRaw = prefs.getInt('tombstone_display_mode');
      _tombstoneDisplayMode = (tombstoneModeRaw == 1) ? 1 : 0;
      _adFeaturesEnabled = prefs.getBool('ad_features_enabled') ?? true;
      _adFeatureNewLevelRest = prefs.getBool('ad_feature_new_level_rest') ?? true;
      _adFeatureExitHighlight = prefs.getBool('ad_feature_exit_highlight') ?? true;
      _usePhysicalKeyboardNotation =
          prefs.getBool('use_physical_keyboard_notation') ?? Platform.isWindows;
      final screenModeRaw = prefs.getInt('screen_mode');
      _screenMode = (screenModeRaw == 1) ? 1 : 0;
      _cameraFollowMode = prefs.getString('camera_follow_mode') ?? MapCamera.defaultFollowMode();
      _scrollMargin = prefs.getInt('scroll_margin') ?? MapCamera.defaultScrollMargin();
      _scrollAmount = prefs.getInt('scroll_amount') ?? MapCamera.defaultScrollAmount();
      _mapFixedMsgInsetMode = prefs.getString('map_fixed_msg_inset_mode') ?? 'auto';
      _mapFixedMsgAvoidFlip = prefs.getBool('map_fixed_msg_avoid_flip') ?? true;
      _mapAnimationEnabled = prefs.getBool('map_animation_enabled') ?? true;
      final rawAnimSpeed = prefs.getString('map_animation_speed') ?? 'normal';
      _mapAnimationSpeed = const ['fast', 'normal', 'slow'].contains(rawAnimSpeed)
          ? rawAnimSpeed
          : 'normal';
      _floatingTextEnabled = prefs.getBool('floating_text_enabled') ?? true;
      _optPermInvent = prefs.getBool('nh_opt_perm_invent') ?? false;
      final rawPermPos = prefs.getString('perm_invent_position') ?? 'right';
      _permInventPosition = (rawPermPos == 'left') ? 'left' : 'right';
      _permInventWidthRatio =
          (prefs.getDouble('perm_invent_width_ratio') ?? 0.28).clamp(0.20, 0.45);
      _padOpacity = prefs.getDouble('pad_opacity') ?? 0.8;
      _dpadScale = prefs.getDouble('dpad_scale') ?? 1.0;
      _shortcutPadScale = prefs.getDouble('shortcut_pad_scale') ?? 1.0;
      _cmdPanelScale = prefs.getDouble('cmd_panel_scale') ?? 1.0;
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
      _msgCharWidth = prefs.getInt('msg_char_width') ?? 30;
      _statusPosition = prefs.getString('status_position') ?? 'top';
      _cmdPanelPosition = prefs.getString('cmd_panel_position') ?? 'bottom';
      _layoutPattern = prefs.getInt('layout_pattern') ?? 1;
      _swapPadSide = prefs.getBool('swap_pad_side') ?? false;
      // パターン番号から各配置変数を復元（左右反転も反映）
      final patternDef = _layoutPatterns[_layoutPattern];
      if (patternDef != null) {
        var dpadPos = patternDef['dpad_position'] ?? _dpadPosition;
        var scPos = patternDef['shortcut_position'] ?? _shortcutPosition;
        if (_swapPadSide) {
          dpadPos = _swapPositionLeftRight(dpadPos);
          scPos = _swapPositionLeftRight(scPos);
        }
        _dpadPosition       = dpadPos;
        _shortcutPosition   = scPos;
        _msgPosition        = patternDef['msg_position'] ?? _msgPosition;
        _statusPosition     = patternDef['status_position'] ?? _statusPosition;
        _cmdPanelPosition   = patternDef['cmd_panel_position'] ?? _cmdPanelPosition;
      }
      _dpadLongPressMoveMode = prefs.getString('dpad_long_press_move_mode') ?? 'G_UPPER';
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
      _autosaveEnabled = prefs.getBool('autosave_enabled') ?? true;
      _autosaveInterval = prefs.getInt('autosave_interval') ?? 50;

      _volupAction = prefs.getInt('key_volup_action') ?? 0;
      _voldownAction = prefs.getInt('key_voldown_action') ?? 0;
      _backAction = prefs.getInt('key_back_action') ?? 0;

      // メッセージ領域設定のロード
      _msgLineCount = prefs.getInt('msg_line_count') ?? 5;
      _msgOpacity = prefs.getDouble('msg_opacity') ?? 0.40;

      // サウンド設定のロード
      _soundMasterEnabled = !(prefs.getBool('sound_muted') ?? false);
      _soundBgmEnabled = prefs.getBool('sound_bgm_enabled') ?? true;
      _soundBgmVolume = prefs.getDouble('sound_bgm_volume') ?? SoundManager.defaultBgmVolume;
      _soundSeEnabled = prefs.getBool('sound_se_enabled') ?? true;
      _soundSeVolume = prefs.getDouble('sound_se_volume') ?? SoundManager.defaultSeVolume;
      _soundAmbienceEnabled = prefs.getBool('sound_ambience_enabled') ?? true;
      _soundAmbienceVolume = prefs.getDouble('sound_ambience_volume') ?? SoundManager.defaultAmbienceVolume;

      // ゲームオプション (defaults.nh 連動) のロード
      _optTutorialMode = prefs.getInt('nh_opt_tutorial_mode') ?? 0;
      _optAutopickup = prefs.getBool('nh_opt_autopickup') ?? true;
      _optPickupTypes = prefs.getString('nh_opt_pickup_types') ?? r'$"=/!?+';
      _optTime = prefs.getBool('nh_opt_time') ?? true;
      _optShowexp = prefs.getBool('nh_opt_showexp') ?? true;
      _optPriceQuotes = prefs.getBool('nh_opt_price_quotes') ?? true;
      _optHitpointbar = prefs.getBool('nh_opt_hitpointbar') ?? true;
      _optHiliteStatus = prefs.getBool('nh_opt_hilite_status') ?? true;
      _optMenucolor = prefs.getBool('nh_opt_menucolor') ?? true;
      _optCmdassist = prefs.getBool('nh_opt_cmdassist') ?? true;
      _optSafeWait = prefs.getBool('nh_opt_safe_wait') ?? true;
      _optAutoquiver = prefs.getBool('nh_opt_autoquiver') ?? false;
      _optStatuslines = (prefs.getInt('nh_opt_statuslines') ?? 2) == 3 ? 3 : 2;
      _optWeaponstatus = prefs.getBool('nh_opt_weaponstatus') ?? false;
      _optArmorstatus = prefs.getBool('nh_opt_armorstatus') ?? false;
      _optTerrainstatus = prefs.getBool('nh_opt_terrainstatus') ?? false;
      _optName = prefs.getString('nh_opt_name') ?? '';
      _optDogname = prefs.getString('nh_opt_dogname') ?? '';
      _optCatname = prefs.getString('nh_opt_catname') ?? '';
      _optHorsename = prefs.getString('nh_opt_horsename') ?? '';
      _optFruit = prefs.getString('nh_opt_fruit') ?? '';
      _optNumberPad = prefs.getInt('nh_opt_number_pad') ?? 0;
      _optRunmode = prefs.getString('nh_opt_runmode') ?? 'walk';
      _optBlind = prefs.getBool('nh_opt_blind') ?? false;
      _optNudist = prefs.getBool('nh_opt_nudist') ?? false;
      _optDeaf = prefs.getBool('nh_opt_deaf') ?? false;
      _optPauper = prefs.getBool('nh_opt_pauper') ?? false;
      _optBones = prefs.getBool('nh_opt_bones') ?? true;

      for (int i = 0; i < 9; i++) {
        _shortcuts[i] = prefs.getString('shortcut_btn_$i') ?? _defaultShortcuts[i];
      }

      _showPanelNames = prefs.getBool('show_panel_names') ?? true;
      _buttonDisplayMode = prefs.getString('button_display_mode') ?? 'label';

      // コマンドパネル情報のロード
      final bool hasSavedPanels = prefs.containsKey('panel_count');
      final int panelCount = prefs.getInt('panel_count') ?? NetHackCmdPanel.defaultPanels.length;
      _panels.clear();

      for (int i = 0; i < panelCount; i++) {
        String defaultName = "パネル ${i + 1}";
        String defaultCmds = "";
        if (i < NetHackCmdPanel.defaultPanels.length) {
          defaultName = NetHackCmdPanel.defaultPanels[i]['nameJp']!;
          defaultCmds = NetHackCmdPanel.defaultPanels[i]['cmds']!;
        }

        final name = prefs.getString('pName_$i') ?? defaultName;
        final cmdsStr = prefs.getString('pCmdString_$i') ?? (hasSavedPanels && i >= NetHackCmdPanel.defaultPanels.length ? "" : defaultCmds);
        _panels.add({
          'name': name,
          'cmds': cmdsStr,
        });
      }
    });

    _syncNativeKeySettings();
  }

  // UIレイアウトパターン定義
  // キー: パターン番号 (1, 2, ...)
  // 値: SharedPreferences キー -> 設定値 の Map
  static const Map<int, Map<String, String>> _layoutPatterns = {
    1: {
      'status_position':   'top',
      'msg_position':      'top',
      'dpad_position':     'bottom_left',
      'shortcut_position': 'bottom_right',
      'cmd_panel_position':'bottom',
      'menu_button_position': 'bottom_left',
      'map_button_position':  'bottom_right',
    },
    2: {
      'status_position':   'bottom',
      'msg_position':      'bottom',
      'dpad_position':     'top_left',
      'shortcut_position': 'top_right',
      'cmd_panel_position':'top',
      'menu_button_position': 'top_left',
      'map_button_position':  'top_right',
    },
  };

  /// 位置文字列の left と right を入れ替える
  String _swapPositionLeftRight(String pos) {
    if (pos.endsWith('left')) {
      return pos.replaceAll('left', 'right');
    } else if (pos.endsWith('right')) {
      return pos.replaceAll('right', 'left');
    }
    return pos;
  }

  /// パターンを適用して個別設定キーを一括保存し、UIに反映する
  Future<void> _applyPattern(int pattern) async {
    final def = _layoutPatterns[pattern];
    if (def == null) return;

    var dpadPos = def['dpad_position']!;
    var scPos = def['shortcut_position']!;
    if (_swapPadSide) {
      dpadPos = _swapPositionLeftRight(dpadPos);
      scPos = _swapPositionLeftRight(scPos);
    }

    setState(() {
      _layoutPattern        = pattern;
      _statusPosition       = def['status_position']!;
      _msgPosition          = def['msg_position']!;
      _dpadPosition         = dpadPos;
      _shortcutPosition     = scPos;
      _cmdPanelPosition     = def['cmd_panel_position']!;
      _menuButtonPosition   = def['menu_button_position']!;
      _mapButtonPosition    = def['map_button_position']!;
    });

    // 個別キーとパターン番号を SharedPreferences に一括保存
    final prefs = await AppPrefs.getInstance();
    await prefs.setInt('layout_pattern', pattern);
    for (final entry in def.entries) {
      if (entry.key == 'dpad_position') {
        await prefs.setString('dpad_position', dpadPos);
      } else if (entry.key == 'shortcut_position') {
        await prefs.setString('shortcut_position', scPos);
      } else {
        await prefs.setString(entry.key, entry.value);
      }
    }
  }

  Future<void> _saveSetting<T>(String key, T value) async {
    final prefs = await AppPrefs.getInstance();
    if (value is bool) {
      await prefs.setBool(key, value);
    } else if (value is double) {
      await prefs.setDouble(key, value);
    } else if (value is int) {
      await prefs.setInt(key, value);
    } else if (value is String) {
      await prefs.setString(key, value);
    }
  }

  Future<void> _saveGameOption<T>(String key, T value) async {
    await _saveSetting(key, value);
    final defaultsHelper = DefaultsHelper();
    await defaultsHelper.syncFromPrefsToFile(widget.defaultsFilePath);
  }

  Future<void> _syncNativeKeySettings() async {
    try {
      await _channel.invokeMethod('updateInterceptorSettings', {
        'volumeUp': _volupAction != 0,
        'volumeDown': _voldownAction != 0,
        'back': _backAction != 0,
      });
    } catch (e) {
      debugPrint("Native key settings sync failed: $e");
    }
  }

  // クリップボードへエクスポート
  Future<void> _exportSettings() async {
    final l10n = AppLocalizations.of(context)!;
    final prefs = await AppPrefs.getInstance();
    final keys = prefs.getKeys();
    final Map<String, dynamic> settingsMap = {};
    for (final key in keys) {
      if (!AppPrefs.isSystemKey(key)) {
        settingsMap[key] = prefs.get(key);
      }
    }

    final jsonStr = const JsonEncoder.withIndent('  ').convert(settingsMap);
    await Clipboard.setData(ClipboardData(text: jsonStr));

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.copiedJsonSuccess)),
      );
    }
  }

  // クリップボードからインポート
  Future<void> _importSettings() async {
    final l10n = AppLocalizations.of(context)!;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data == null || data.text == null || data.text!.isEmpty) {
      _showErrorDialog(l10n.noTextInClipboard);
      return;
    }

    try {
      final Map<String, dynamic> settingsMap = jsonDecode(data.text!);
      final prefs = await AppPrefs.getInstance();
      
      const doubleKeys = {
        'pad_opacity',
        'dpad_scale',
        'shortcut_pad_scale',
        'cmd_panel_scale',
        'status_font_size',
        'msg_opacity',
        'msg_font_size',
        'menu_font_size',
        'perm_invent_font_size',
        'ui_font_scale',
        FontManager.prefMapAsciiScale,
        'sound_bgm_volume',
        'sound_se_volume',
        'sound_ambience_volume',
        'sound_voice_volume',
        'perm_invent_width_ratio',
      };

      for (final entry in settingsMap.entries) {
        final key = entry.key;
        if (AppPrefs.isSystemKey(key)) {
          continue;
        }
        final value = entry.value;
        if (value is bool) {
          await prefs.setBool(key, value);
        } else if (doubleKeys.contains(key) && value is num) {
          await prefs.setDouble(key, value.toDouble());
        } else if (value is double) {
          await prefs.setDouble(key, value);
        } else if (value is int) {
          await prefs.setInt(key, value);
        } else if (value is String) {
          await prefs.setString(key, value);
        }
      }

      await DefaultsHelper().syncFromPrefsToFile(widget.defaultsFilePath);
      await _loadAllSettings();
      await SoundManager.instance.syncFromPrefs();


      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.importedSuccess)),
        );
      }
    } catch (e) {
      _showErrorDialog(l10n.importErrorMsg(e.toString()));
    }
  }

  void _showErrorDialog(String msg) {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.importErrorTitle),
        content: Text(msg),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.ok)),
        ],
      ),
    );
  }

  // ショートカット編集ダイアログ
  void _editShortcut(int index) {
    if (_extCommands.isEmpty) {
      _loadExtCmds();
    }
    final extCmdEntries = _extCommands
        .map((e) => ExtCmdEntry(
              command: e['command'] ?? '',
              description: e['description'] ?? '',
            ))
        .toList();

    showShortcutEditDialog(
      context: context,
      index: index,
      extCmdList: extCmdEntries,
      onSaved: () async {
        final prefs = await AppPrefs.getInstance();
        setState(() {
          _shortcuts[index] = prefs.getString('shortcut_btn_$index') ?? _defaultShortcuts[index];
        });
      },
    );
  }

  bool _isSectionHeaderFocused(FocusNode sectionNode) {
    if (!sectionNode.hasFocus) return false;
    if (sectionNode.hasPrimaryFocus) return true;
    final firstFocusable = sectionNode.descendants
        .where((n) => n.canRequestFocus && !n.skipTraversal)
        .firstOrNull;
    return firstFocusable != null && firstFocusable.hasPrimaryFocus;
  }

  Widget _buildSectionCard({
    required String sectionKey,
    required Widget child,
  }) {
    final focusNode = _getSectionFocusNode(sectionKey);
    final controller = _getSectionController(sectionKey);
    return Focus(
      focusNode: focusNode,
      onKeyEvent: (node, event) {
        if (!_isSectionHeaderFocused(node)) return KeyEventResult.ignored;
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter ||
            event.logicalKey == LogicalKeyboardKey.space) {
          if (controller.isExpanded) {
            controller.collapse();
          } else {
            controller.expand();
          }
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: AnimatedBuilder(
        animation: Listenable.merge([focusNode, _isKeyboardMode]),
        builder: (context, _) {
          final isKeyboard = _isKeyboardMode.value;
          final isCardFocused = isKeyboard && focusNode.hasFocus;
          final isHeaderFocused = isKeyboard && _isSectionHeaderFocused(focusNode);

          final Color headerHighlightBg = Color.alphaBlend(
            Colors.amberAccent.withValues(alpha: 0.25),
            const Color(0xFF25262E),
          );

          final BorderSide borderSide;
          if (isHeaderFocused) {
            borderSide = const BorderSide(color: Colors.amberAccent, width: 2.5);
          } else if (isCardFocused) {
            borderSide = BorderSide(color: Colors.amberAccent.withValues(alpha: 0.65), width: 1.5);
          } else {
            borderSide = const BorderSide(color: Colors.white12, width: 1.0);
          }

          return Card(
            color: const Color(0xFF25262E),
            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            elevation: isHeaderFocused ? 6 : (isCardFocused ? 4 : 3),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: borderSide,
            ),
            clipBehavior: Clip.antiAlias,
            child: ExpansionTileTheme(
              data: ExpansionTileThemeData(
                backgroundColor: isHeaderFocused ? headerHighlightBg : const Color(0xFF1E1F24),
                collapsedBackgroundColor: isHeaderFocused ? headerHighlightBg : const Color(0xFF25262E),
                textColor: isHeaderFocused ? Colors.amberAccent : null,
                iconColor: isHeaderFocused ? Colors.amberAccent : null,
                collapsedTextColor: isHeaderFocused ? Colors.amberAccent : null,
                collapsedIconColor: isHeaderFocused ? Colors.amberAccent : null,
              ),
              child: child,
            ),
          );
        },
      ),
    );
  }

  List<Widget> _withDividers(List<Widget> children) {
    if (children.isEmpty) return children;
    final List<Widget> items = [];
    for (int i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(const Divider(
          height: 1,
          indent: 16,
          endIndent: 16,
          color: Colors.white12,
        ));
      }
    }
    return [
      Material(
        color: const Color(0xFF1E1F24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: items,
        ),
      ),
    ];
  }

  /// セクション内の関連項目をまとめる薄い枠線付きサブグループカード
  Widget _buildSettingSubGroupCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required List<Widget> children,
  }) {
    final List<Widget> bodyItems = [];
    for (int i = 0; i < children.length; i++) {
      bodyItems.add(children[i]);
      if (i < children.length - 1) {
        bodyItems.add(const Divider(
          height: 1,
          indent: 16,
          endIndent: 16,
          color: Colors.white12,
        ));
      }
    }
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF252730),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(9),
        child: Material(
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                color: Colors.white.withValues(alpha: 0.04),
                child: Row(
                  children: [
                    Icon(icon, size: 16, color: iconColor),
                    const SizedBox(width: 8),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: iconColor,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: Colors.white12),
              ...bodyItems,
            ],
          ),
        ),
      ),
    );
  }

  /// プルダウン設定項目の共通ビルダー
  Widget _buildDropdownSettingTile<T>({
    required String title,
    String? description,
    Widget? leading,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?>? onChanged,
    String? hintText,
  }) {
    return _SettingsDropdownTile<T>(
      title: title,
      description: description,
      leading: leading,
      value: value,
      items: items,
      onChanged: onChanged,
      hintText: hintText,
    );
  }

  Widget _buildScreenDisplaySection() {
    final l10n = AppLocalizations.of(context)!;
    return _buildSectionCard(
      sectionKey: 'screen',
      child: ExpansionTile(
        controller: _getSectionController('screen'),
        leading: const Icon(Icons.fullscreen, color: Colors.greenAccent),
        title: Text(l10n.secScreenTitle),
        subtitle: Text(l10n.secScreenSub),
        children: [
          Material(
            color: const Color(0xFF1E1F24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildDropdownSettingTile<int>(
                  title: l10n.screenMode,
                  value: _screenMode,
                  items: [
                    DropdownMenuItem(value: 0, child: Text(l10n.screenModeNormal)),
                    DropdownMenuItem(value: 1, child: Text(l10n.screenModeImmersive)),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _screenMode = val);
                      _saveSetting('screen_mode', val);
                    }
                  },
                ),
                const Divider(height: 1, indent: 16, endIndent: 16, color: Colors.white12),
                _SettingsSwitchTile(
                  title: Text(l10n.usePhysicalKeyboardNotation),
                  subtitle: Text(l10n.usePhysicalKeyboardNotationSub),
                  value: _usePhysicalKeyboardNotation,
                  onChanged: (val) {
                    setState(() => _usePhysicalKeyboardNotation = val);
                    _saveSetting('use_physical_keyboard_notation', val);
                  },
                ),
                const SizedBox(height: 4),
                _buildSettingSubGroupCard(
                  icon: Icons.videocam_outlined,
                  iconColor: const Color(0xFF81D4FA),
                  title: l10n.screenGroupCamera,
                  children: [
                    _buildDropdownSettingTile<String>(
                      title: l10n.cameraFollowMode,
                      value: _cameraFollowMode,
                      items: [
                        DropdownMenuItem(value: 'center', child: Text(l10n.cameraModeCenter)),
                        DropdownMenuItem(value: 'fixed', child: Text(l10n.cameraModeFixed)),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _cameraFollowMode = val);
                          _saveSetting('camera_follow_mode', val);
                        }
                      },
                    ),
                    _SettingsSliderTile(
                      child: ListTile(
                        title: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(l10n.scrollMargin),
                            Text('$_scrollMargin', style: const TextStyle(fontSize: 14, color: Colors.white70)),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SettingsSlider(
                              child: Slider(
                                value: _scrollMargin.toDouble(),
                                min: 1.0,
                                max: 10.0,
                                divisions: 9,
                                label: '$_scrollMargin',
                                onChanged: _cameraFollowMode == 'fixed'
                                    ? (val) {
                                        final intVal = val.round();
                                        setState(() => _scrollMargin = intVal);
                                        _saveSetting('scroll_margin', intVal);
                                      }
                                    : null,
                              ),
                            ),
                            Text(
                              _cameraFollowMode == 'fixed' ? l10n.scrollMarginDesc : l10n.cameraScrollOnlyFixed,
                              style: TextStyle(
                                fontSize: 12,
                                color: _cameraFollowMode == 'fixed' ? Colors.white60 : Colors.white38,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _SettingsSliderTile(
                      child: ListTile(
                        title: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(l10n.scrollAmount),
                            Text('$_scrollAmount', style: const TextStyle(fontSize: 14, color: Colors.white70)),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SettingsSlider(
                              child: Slider(
                                value: _scrollAmount.toDouble(),
                                min: 1.0,
                                max: 10.0,
                                divisions: 9,
                                label: '$_scrollAmount',
                                onChanged: _cameraFollowMode == 'fixed'
                                    ? (val) {
                                        final intVal = val.round();
                                        setState(() => _scrollAmount = intVal);
                                        _saveSetting('scroll_amount', intVal);
                                      }
                                    : null,
                              ),
                            ),
                            Text(
                              _cameraFollowMode == 'fixed' ? l10n.scrollAmountDesc : l10n.cameraScrollOnlyFixed,
                              style: TextStyle(
                                fontSize: 12,
                                color: _cameraFollowMode == 'fixed' ? Colors.white60 : Colors.white38,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _buildDropdownSettingTile<String>(
                      title: l10n.msgInsetMode,
                      description: _cameraFollowMode == 'fixed' ? l10n.msgInsetModeDesc : l10n.cameraScrollOnlyFixed,
                      value: _mapFixedMsgInsetMode,
                      items: [
                        DropdownMenuItem(value: 'auto', child: Text(l10n.msgInsetModeAuto)),
                        DropdownMenuItem(value: 'always_on', child: Text(l10n.msgInsetModeAlwaysOn)),
                        DropdownMenuItem(value: 'always_off', child: Text(l10n.msgInsetModeAlwaysOff)),
                      ],
                      onChanged: (val) {
                        if (_cameraFollowMode == 'fixed' && val != null) {
                          setState(() => _mapFixedMsgInsetMode = val);
                          _saveSetting('map_fixed_msg_inset_mode', val);
                        }
                      },
                    ),
                    _SettingsSwitchTile(
                      title: Text(l10n.msgAvoidFlip),
                      subtitle: Text(
                        _cameraFollowMode == 'fixed' ? l10n.msgAvoidFlipDesc : l10n.cameraScrollOnlyFixed,
                        style: TextStyle(
                          fontSize: 12,
                          color: _cameraFollowMode == 'fixed' ? Colors.white60 : Colors.white38,
                        ),
                      ),
                      value: _mapFixedMsgAvoidFlip,
                      onChanged: _cameraFollowMode == 'fixed'
                          ? (val) {
                              setState(() => _mapFixedMsgAvoidFlip = val);
                              _saveSetting('map_fixed_msg_avoid_flip', val);
                            }
                          : null,
                    ),
                  ],
                ),
                _buildSettingSubGroupCard(
                  icon: Icons.inventory_2_outlined,
                  iconColor: const Color(0xFFFFCC80),
                  title: l10n.screenGroupPermInvent,
                  children: [
                    _SettingsSwitchTile(
                      title: Text(l10n.optPermInvent),
                      subtitle: Text(l10n.permInventSub),
                      value: _optPermInvent,
                      onChanged: (val) {
                        setState(() => _optPermInvent = val);
                        _saveGameOption('nh_opt_perm_invent', val);
                      },
                    ),
                    _buildDropdownSettingTile<String>(
                      title: l10n.permInventPosition,
                      value: _permInventPosition,
                      items: [
                        DropdownMenuItem(value: 'right', child: Text(l10n.permInventPosRight)),
                        DropdownMenuItem(value: 'left', child: Text(l10n.permInventPosLeft)),
                      ],
                      onChanged: (val) {
                        if (_optPermInvent && val != null) {
                          setState(() => _permInventPosition = val);
                          _saveSetting('perm_invent_position', val);
                        }
                      },
                    ),
                    _SettingsSliderTile(
                      child: ListTile(
                        enabled: _optPermInvent,
                        title: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n.permInventWidth,
                              style: TextStyle(color: _optPermInvent ? Colors.white : Colors.white38),
                            ),
                            Text(
                              '${(_permInventWidthRatio * 100).round()}%',
                              style: TextStyle(
                                fontSize: 14,
                                color: _optPermInvent ? Colors.white70 : Colors.white38,
                              ),
                            ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SettingsSlider(
                              child: Slider(
                                value: _permInventWidthRatio.clamp(0.20, 0.45),
                                min: 0.20,
                                max: 0.45,
                                divisions: 25,
                                label: '${(_permInventWidthRatio * 100).round()}%',
                                onChanged: _optPermInvent
                                    ? (val) {
                                        final rounded = (val * 100).round() / 100.0;
                                        setState(() => _permInventWidthRatio = rounded);
                                        _saveSetting('perm_invent_width_ratio', rounded);
                                      }
                                    : null,
                              ),
                            ),
                            Text(
                              l10n.permInventWidthSub,
                              style: TextStyle(
                                fontSize: 12,
                                color: _optPermInvent ? Colors.white60 : Colors.white38,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                _buildSettingSubGroupCard(
                  icon: Icons.auto_awesome_outlined,
                  iconColor: const Color(0xFFCE93D8),
                  title: l10n.screenGroupAnimation,
                  children: [
                    _SettingsSwitchTile(
                      title: Text(l10n.mapAnimationEnabled),
                      subtitle: Text(l10n.mapAnimationEnabledDesc),
                      value: _mapAnimationEnabled,
                      onChanged: (val) {
                        setState(() => _mapAnimationEnabled = val);
                        _saveSetting('map_animation_enabled', val);
                      },
                    ),
                    _buildDropdownSettingTile<String>(
                      title: l10n.mapAnimationSpeed,
                      description: _mapAnimationEnabled
                          ? l10n.mapAnimationSpeedDesc
                          : l10n.mapAnimationSpeedOnlyEnabled,
                      value: _mapAnimationSpeed,
                      items: [
                        DropdownMenuItem(value: 'fast', child: Text(l10n.mapAnimationSpeedFast)),
                        DropdownMenuItem(value: 'normal', child: Text(l10n.mapAnimationSpeedNormal)),
                        DropdownMenuItem(value: 'slow', child: Text(l10n.mapAnimationSpeedSlow)),
                      ],
                      onChanged: _mapAnimationEnabled
                          ? (val) {
                              if (val != null) {
                                setState(() => _mapAnimationSpeed = val);
                                _saveSetting('map_animation_speed', val);
                              }
                            }
                          : null,
                    ),
                    _SettingsSwitchTile(
                      title: Text(l10n.floatingTextEnabled),
                      subtitle: Text(l10n.floatingTextEnabledDesc),
                      value: _floatingTextEnabled,
                      onChanged: (val) {
                        setState(() => _floatingTextEnabled = val);
                        _saveSetting('floating_text_enabled', val);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String get _statusLayoutSelection {
    if (_statusLineLayout == 'single_compact') return '1_compact';
    if (_statusLineLayout == 'single_all') return '1_all';
    return _optStatuslines == 3 ? '3' : '2';
  }

  Future<void> _setStatusLayoutSelection(String selection) async {
    final String nextLayout;
    final int nextStatuslines;
    switch (selection) {
      case '1_compact':
        nextLayout = 'single_compact';
        nextStatuslines = 2;
        break;
      case '1_all':
        nextLayout = 'single_all';
        nextStatuslines = 2;
        break;
      case '3':
        nextLayout = 'standard';
        nextStatuslines = 3;
        break;
      case '2':
      default:
        nextLayout = 'standard';
        nextStatuslines = 2;
        break;
    }
    setState(() {
      _statusLineLayout = nextLayout;
      _optStatuslines = nextStatuslines;
    });
    await _saveSetting('status_line_layout', nextLayout);
    await _saveGameOption('nh_opt_statuslines', nextStatuslines);
  }

  /// ステータス領域設定セクション（独立項目）
  Widget _buildStatusSection() {
    final l10n = AppLocalizations.of(context)!;
    return _buildSectionCard(
      sectionKey: 'status',
      child: ExpansionTile(
        controller: _getSectionController('status'),
        leading: const Icon(Icons.view_headline, color: Colors.amberAccent),
        title: Text(l10n.secStatusTitle),
        subtitle: Text(l10n.secStatusSub),
        children: _withDividers([
          _buildDropdownSettingTile<int>(
            title: l10n.statusDisplayMode,
            value: _statusDisplayMode,
            items: [
              DropdownMenuItem(value: 0, child: Text(l10n.statusModeAuto)),
              DropdownMenuItem(value: 1, child: Text(l10n.statusModeVariable)),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _statusDisplayMode = val);
                _saveSetting('status_display_mode', val);
              }
            },
          ),
          _buildDropdownSettingTile<String>(
            title: l10n.statusLineLayoutTitle,
            description: l10n.statusLineLayoutSub,
            value: _statusLayoutSelection,
            items: [
              DropdownMenuItem(value: '1_compact', child: Text(l10n.statusLineLayoutCompact1)),
              DropdownMenuItem(value: '1_all', child: Text(l10n.statusLineLayoutSingleAll)),
              DropdownMenuItem(value: '2', child: Text(l10n.statusLineLayoutTwo)),
              DropdownMenuItem(value: '3', child: Text(l10n.statusLineLayoutThree)),
            ],
            onChanged: (val) {
              if (val != null) {
                _setStatusLayoutSelection(val);
              }
            },
          ),
          if (_statusLayoutSelection == '1_all')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
              child: Text(
                l10n.statusSingleAllNote,
                style: const TextStyle(fontSize: 12, color: Colors.amberAccent),
              ),
            ),
          _SettingsSwitchTile(
            title: Text(l10n.optHitpointbar),
            subtitle: Text(l10n.hitpointbarSub),
            value: _optHitpointbar,
            onChanged: (val) {
              setState(() => _optHitpointbar = val);
              _saveGameOption('nh_opt_hitpointbar', val);
            },
          ),
          _SettingsSwitchTile(
            title: Text(l10n.optHiliteStatus),
            subtitle: Text(l10n.hiliteStatusSub),
            value: _optHiliteStatus,
            onChanged: (val) {
              setState(() => _optHiliteStatus = val);
              _saveGameOption('nh_opt_hilite_status', val);
            },
          ),
          _buildCompactAwareSwitchTile(
            title: l10n.optTime,
            subtitle: l10n.timeSub,
            value: _optTime,
            isHiddenInCompact: _statusLayoutSelection == '1_compact',
            l10n: l10n,
            onChanged: (val) {
              setState(() => _optTime = val);
              _saveGameOption('nh_opt_time', val);
            },
          ),
          _buildCompactAwareSwitchTile(
            title: l10n.optShowexp,
            subtitle: l10n.showexpSub,
            value: _optShowexp,
            isHiddenInCompact: _statusLayoutSelection == '1_compact',
            l10n: l10n,
            onChanged: (val) {
              setState(() => _optShowexp = val);
              _saveGameOption('nh_opt_showexp', val);
            },
          ),
          _buildCompactAwareSwitchTile(
            title: l10n.optWeaponstatus,
            subtitle: l10n.weaponstatusSub,
            value: _optWeaponstatus,
            isHiddenInCompact: _statusLayoutSelection == '1_compact',
            l10n: l10n,
            onChanged: (val) {
              setState(() => _optWeaponstatus = val);
              _saveGameOption('nh_opt_weaponstatus', val);
            },
          ),
          _buildCompactAwareSwitchTile(
            title: l10n.optArmorstatus,
            subtitle: l10n.armorstatusSub,
            value: _optArmorstatus,
            isHiddenInCompact: _statusLayoutSelection == '1_compact',
            l10n: l10n,
            onChanged: (val) {
              setState(() => _optArmorstatus = val);
              _saveGameOption('nh_opt_armorstatus', val);
            },
          ),
          _buildCompactAwareSwitchTile(
            title: l10n.optTerrainstatus,
            subtitle: l10n.terrainstatusSub,
            value: _optTerrainstatus,
            isHiddenInCompact: _statusLayoutSelection == '1_compact',
            l10n: l10n,
            onChanged: (val) {
              setState(() => _optTerrainstatus = val);
              _saveGameOption('nh_opt_terrainstatus', val);
            },
          ),
          _buildStatusPreview(l10n),
        ]),
      ),
    );
  }

  /// 「1行（超コンパクト）」時に非表示となるトグル項目を半透明減光＋注記付きで構築
  Widget _buildCompactAwareSwitchTile({
    required String title,
    required String subtitle,
    required bool value,
    required bool isHiddenInCompact,
    required AppLocalizations l10n,
    required ValueChanged<bool> onChanged,
  }) {
    final tile = _SettingsSwitchTile(
      title: Text(title),
      subtitle: isHiddenInCompact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(subtitle),
                const SizedBox(height: 2),
                Text(
                  l10n.statusCompactHiddenHint,
                  style: const TextStyle(fontSize: 11, color: Colors.amberAccent),
                ),
              ],
            )
          : Text(subtitle),
      value: value,
      onChanged: onChanged,
    );
    return isHiddenInCompact ? Opacity(opacity: 0.52, child: tile) : tile;
  }

  /// ステータス領域の設定プレビュー
  Widget _buildStatusPreview(AppLocalizations l10n) {
    final isEn = _selectedLanguage == 'en' || l10n.localeName.startsWith('en');
    String hilite(String colorCode8, String text) =>
        _optHiliteStatus ? '\\C$colorCode8$text\\c' : text;

    // プレビューは HP 75% (12/16) の状態を例示するため、defaults.nh 準拠で
    // hilite_status ON 時は <100% の brightgreen (0x0A)、OFF 時は NO_COLOR (0x08) を使う
    final hpBarColorHex = _optHiliteStatus ? '0000000A' : '00000008';
    String hpBarOrText(String text, String fallbackColorHex) => _optHitpointbar
        ? '\\B$hpBarColorHex,075:$text\\b'
        : hilite(fallbackColorHex, text);

    final selection = _statusLayoutSelection;
    final titleText = isEn ? 'Hero the Stripling' : '主人公 若き盾乙女';
    final statsStr = isEn
        ? 'St:18 Dx:14 Co:15 In:10 Wi:12 Ch:9'
        : '筋力:18 器用:14 耐久:15 知力:10 賢明:12 魅力:9';
    final alignStr = isEn ? 'Lawful' : '属性:秩序';
    final dlvlText = isEn ? 'Dlvl:1' : '階層:1';
    final hpMaxText = isEn ? 'HP:12(16)' : '体力:12(16)';
    final pwAcText = isEn ? 'Pw:5(5) AC:6' : '魔力:5(5) 防御(AC):6';
    final xpLabel = isEn ? 'Xp:2' : 'レベル:2';
    final expPart = _optShowexp ? '/42' : '';
    final turnPart = _optTime ? (isEn ? ' T:120' : ' ターン:120') : '';
    final hungryToken = hilite('00000009', isEn ? 'Hungry' : '空腹');
    final blindToken = hilite('0000000B', isEn ? 'Blnd' : '盲目');

    final extraParts = <String>[
      if (_optWeaponstatus) '\\Lequipment:${isEn ? 'Sword' : '武器:剣'}\\l',
      if (_optArmorstatus) '\\Lequipment:${isEn ? 'GCA+' : '防具:手外鎧+'}\\l',
      if (_optTerrainstatus) isEn ? 'Floor' : '地形:床',
    ];
    final extraSuffix = extraParts.isEmpty ? '' : ' ${extraParts.join(' ')}';

    // 実機 Cコア (botl.c / winflutter.c) と同じマークアップ境界で組み立てる
    final vitalsToken =
        '${hilite('0000000A', hpMaxText)} $pwAcText ${hilite('00000002', xpLabel)}$expPart';
    final titleWithStats = '${hpBarOrText(titleText, '0000000F')} $statsStr';

    final List<String> previewLines;
    if (selection == '1_compact') {
      previewLines = [
        'Dlvl:1 ${hpBarOrText('HP:12/16', '0000000A')} Pw:5/5 AC:6 '
            '${hilite('00000002', 'Xp:2')} $hungryToken $blindToken',
      ];
    } else if (selection == '1_all') {
      previewLines = [
        '$titleWithStats $alignStr $dlvlText \$:50 '
            '$vitalsToken$turnPart $hungryToken $blindToken$extraSuffix',
      ];
    } else if (selection == '3') {
      previewLines = [
        titleWithStats,
        '$alignStr \$:50 $vitalsToken $hungryToken',
        '$dlvlText$turnPart $blindToken$extraSuffix',
      ];
    } else {
      previewLines = [
        '$titleWithStats $alignStr',
        '$dlvlText \$:50 $vitalsToken$turnPart $hungryToken $blindToken$extraSuffix',
      ];
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.preview,
            style: const TextStyle(fontSize: 12, color: Colors.white38),
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: Colors.white12),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: ListenableBuilder(
                listenable: FontManager.instance,
                builder: (context, _) => StatusBarInteractiveView(
                  statusLines: previewLines,
                  statusDisplayMode: _statusDisplayMode,
                  statusFontSize: FontManager.instance.statusFontSize,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// シンボルセット選択肢
  static const List<String> _availableSymsets = [
    'Default',
    'IBMGraphics_1',
    'IBMGraphics_2',
    'DECgraphics',
    'MACgraphics',
    'Enhanced1',
    'Enhanced2',
  ];

  static const List<String> _availableRogueSymsets = [
    'Default',
    'RogueIBM',
    'RogueEpyx',
    'RogueWindows',
  ];

  /// フォント設定セクション
  Widget _buildFontSection() {
    final l10n = AppLocalizations.of(context)!;
    final isEn = _selectedLanguage == 'en' || l10n.localeName.startsWith('en');
    final fontMgr = FontManager.instance;
    final availableFonts = fontMgr.availableFonts;

    return _buildSectionCard(
      sectionKey: 'font',
      child: ExpansionTile(
        controller: _getSectionController('font'),
        leading: const Icon(Icons.text_fields_rounded, color: Colors.orangeAccent),
        title: Text(l10n.secFontTitle),
        subtitle: Text(l10n.secFontSub, style: const TextStyle(fontSize: 12, color: Colors.white60)),
        children: _withDividers([
          // 一括フォント変更
          _buildDropdownSettingTile<String>(
            title: l10n.fontAllLabel,
            description: isEn
                ? 'Apply the selected font to all 5 UI and map components at once.'
                : 'マップ、メッセージ、ステータス、メニュー、UIの全5系統に同じフォントを一括適用します。',
            value: null,
            hintText: isEn ? 'Select Font' : 'フォント選択',
            items: availableFonts.map((f) {
              return DropdownMenuItem<String>(
                value: f.id,
                child: Text(f.getDisplayName(!isEn), style: const TextStyle(fontSize: 13)),
              );
            }).toList(),
            onChanged: (val) {
              if (val != null) {
                setState(() {});
                fontMgr.setAllFonts(val);
              }
            },
          ),
          // サイズ一括プリセット（標準 / 大きめ / 特大）
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.fontSizePresetTitle,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.fontSizePresetDesc,
                  style: const TextStyle(fontSize: 12, color: Colors.white60, height: 1.3),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () {
                        fontMgr.applySizePreset(FontSizePreset.standard);
                        setState(() {});
                      },
                      child: Text(l10n.fontSizePresetStandard),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        fontMgr.applySizePreset(FontSizePreset.large);
                        setState(() {});
                      },
                      child: Text(l10n.fontSizePresetLarge),
                    ),
                    OutlinedButton(
                      onPressed: () {
                        fontMgr.applySizePreset(FontSizePreset.extraLarge);
                        setState(() {});
                      },
                      child: Text(l10n.fontSizePresetExtraLarge),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // 1. マップフォント ＋ アスキーマップ表示倍率
          _buildFontTargetTile(
            target: FontTarget.map,
            title: l10n.fontMapLabel,
            description: l10n.fontMapDesc,
          ),
          _SettingsSliderTile(
            child: ListTile(
              title: Text(l10n.fontAsciiScale),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${fontMgr.mapAsciiScale.toStringAsFixed(1)}x',
                    style: const TextStyle(color: Colors.cyanAccent, fontWeight: FontWeight.bold),
                  ),
                  _SettingsSlider(
                    child: Slider(
                      value: fontMgr.mapAsciiScale,
                      min: 1.0,
                      max: 2.5,
                      divisions: 15,
                      label: '${fontMgr.mapAsciiScale.toStringAsFixed(1)}x',
                      onChanged: (val) {
                        setState(() {});
                        fontMgr.setMapAsciiScale(val);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          // 2. メッセージフォント ＋ メッセージフォントサイズ
          _buildFontTargetTile(
            target: FontTarget.message,
            title: l10n.fontMsgLabel,
          ),
          _buildFontSizePtTile(
            title: l10n.msgFontSizeTitle,
            value: fontMgr.messageFontSize,
            labelText: l10n.fontSizePtLabel(fontMgr.messageFontSize.round().toString()),
            onChanged: (val) {
              setState(() {});
              fontMgr.setMessageFontSize(val);
            },
          ),
          // 3. ステータスフォント ＋ ステータスフォントサイズ
          _buildFontTargetTile(
            target: FontTarget.status,
            title: l10n.fontStatusLabel,
          ),
          _buildFontSizePtTile(
            title: l10n.statusFontSizeTitle,
            value: fontMgr.statusFontSize,
            labelText: l10n.fontSizePtLabel(fontMgr.statusFontSize.round().toString()),
            onChanged: (val) {
              setState(() {});
              fontMgr.setStatusFontSize(val);
            },
          ),
          // 4. メニュー＆テキストフォント ＋ メニュー＆テキストフォントサイズ
          _buildFontTargetTile(
            target: FontTarget.menu,
            title: l10n.fontMenuLabel,
          ),
          _buildFontSizePtTile(
            title: l10n.menuFontSizeTitle,
            description: l10n.menuFontSizeDesc,
            value: fontMgr.menuFontSize,
            labelText: l10n.fontSizePtLabel(fontMgr.menuFontSize.round().toString()),
            onChanged: (val) {
              setState(() {});
              fontMgr.setMenuFontSize(val);
            },
          ),
          // 5. 常時表示インベントリフォント ＋ 常時表示インベントリフォントサイズ
          _buildFontTargetTile(
            target: FontTarget.permInvent,
            title: l10n.fontPermInventLabel,
          ),
          _buildFontSizePtTile(
            title: l10n.permInventFontSizeTitle,
            description: l10n.permInventFontSizeDesc,
            value: fontMgr.permInventFontSize,
            labelText: l10n.fontSizePtLabel(fontMgr.permInventFontSize.round().toString()),
            onChanged: (val) {
              setState(() {});
              fontMgr.setPermInventFontSize(val);
            },
          ),
          // 6. UIフォント ＋ UI全体拡大倍率
          _buildFontTargetTile(
            target: FontTarget.ui,
            title: l10n.fontUiLabel,
          ),
          _SettingsSliderTile(
            child: ListTile(
              title: Text(l10n.uiFontScaleTitle),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.uiFontScaleDesc,
                    style: const TextStyle(fontSize: 12, color: Colors.white60, height: 1.3),
                  ),
                  const SizedBox(height: 4),
                  _SettingsSlider(
                    child: Slider(
                      value: fontMgr.uiFontScale,
                      min: 0.5,
                      max: 2.5,
                      divisions: 40,
                      label: '${fontMgr.uiFontScale.toStringAsFixed(2)}x',
                      onChanged: (val) {
                        setState(() {});
                        fontMgr.setUiFontScale(val);
                      },
                    ),
                  ),
                  Text(
                    l10n.uiScaleLabel(fontMgr.uiFontScale.toStringAsFixed(2)),
                    style: const TextStyle(fontSize: 12, color: Colors.white54),
                  ),
                ],
              ),
            ),
          ),
          // 外部フォント追加ボタン
          Material(
            color: Colors.transparent,
            child: ListTile(
              leading: const Icon(Icons.file_upload_outlined, color: Colors.lightGreenAccent),
              title: Text(l10n.fontAddCustom),
              subtitle: Text(
                _selectedLanguage == 'en'
                    ? 'Import your own TTF, OTF, TTC, or WOFF font files securely.'
                    : 'お持ちのフォントファイル (.ttf / .otf / .ttc / .woff) を安全に読み込んで追加します。',
                style: const TextStyle(fontSize: 12, color: Colors.white60),
              ),
              onTap: () => _pickAndImportCustomFont(l10n),
            ),
          ),
          // 追加済み外部フォント管理ダイアログボタン
          if (availableFonts.any((f) => !f.isBuiltIn))
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
                title: Text(l10n.fontDeleteCustom),
                onTap: () => _showManageCustomFontsDialog(l10n),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _buildFontSizePtTile({
    required String title,
    String? description,
    required double value,
    required String labelText,
    required ValueChanged<double> onChanged,
  }) {
    return _SettingsSliderTile(
      child: ListTile(
        title: Text(title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (description != null) ...[
              Text(
                description,
                style: const TextStyle(fontSize: 12, color: Colors.white60, height: 1.3),
              ),
              const SizedBox(height: 4),
            ],
            _SettingsSlider(
              child: Slider(
                value: value,
                min: 8.0,
                max: 32.0,
                divisions: 24,
                label: '${value.round()} pt',
                onChanged: onChanged,
              ),
            ),
            Text(
              labelText,
              style: const TextStyle(fontSize: 12, color: Colors.white54),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFontTargetTile({
    required FontTarget target,
    required String title,
    String? description,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final isEn = _selectedLanguage == 'en' || l10n.localeName.startsWith('en');
    final fontMgr = FontManager.instance;
    final currentFont = fontMgr.getSelectedFont(target);
    final availableFonts = fontMgr.availableFonts;

    return _buildDropdownSettingTile<String>(
      title: title,
      description: description,
      value: availableFonts.any((f) => f.id == currentFont.id) ? currentFont.id : 'system',
      items: availableFonts.map((f) {
        return DropdownMenuItem<String>(
          value: f.id,
          child: Text(f.getDisplayName(!isEn), style: const TextStyle(fontSize: 13)),
        );
      }).toList(),
      onChanged: (val) {
        if (val != null) {
          setState(() {});
          fontMgr.setFont(target, val);
        }
      },
    );
  }

  Future<void> _pickAndImportCustomFont(AppLocalizations l10n) async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['ttf', 'otf', 'ttc', 'woff'],
      );

      if (result.isEmpty) return;

      final file = result.first;
      final bytes = await file.readAsBytes();

      if (bytes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('ファイルデータの読み込みに失敗しました')),
          );
        }
        return;
      }

      final validation = await FontManager.instance.importCustomFont(bytes, file.name);
      if (!mounted) return;

      if (validation.isValid) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.fontImportSuccess(file.name))),
        );
      } else {
        showDialog(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            title: Row(
              children: const [
                Icon(Icons.error_outline, color: Colors.redAccent),
                SizedBox(width: 8),
                Text('フォント検証エラー'),
              ],
            ),
            content: Text(l10n.fontImportFailed(validation.errorMessage ?? '不明なエラー')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: Text(l10n.confirm),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('エラー: $e')),
        );
      }
    }
  }

  void _showManageCustomFontsDialog(AppLocalizations l10n) {
    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final fontMgr = FontManager.instance;
          final customFonts = fontMgr.availableFonts.where((f) => !f.isBuiltIn).toList();

          return AlertDialog(
            title: Text(l10n.fontDeleteCustom),
            content: customFonts.isEmpty
                ? Text(l10n.fontNoCustomFonts)
                : SizedBox(
                    width: double.maxFinite,
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: customFonts.length,
                      itemBuilder: (context, index) {
                        final item = customFonts[index];
                        return ListTile(
                          title: Text(item.getDisplayName(_selectedLanguage != 'en')),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.redAccent),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  title: Text(l10n.confirmTitle),
                                  content: Text(l10n.fontDeleteConfirm(item.getDisplayName(_selectedLanguage != 'en'))),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(c, false),
                                      child: Text(l10n.cancel),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(c, true),
                                      child: Text(l10n.confirm),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm == true) {
                                await fontMgr.deleteCustomFont(item.id);
                                setDialogState(() {});
                                setState(() {});
                              }
                            },
                          ),
                        );
                      },
                    ),
                  ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: Text(l10n.confirm),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _pickAndImportCustomTileset(AppLocalizations l10n) async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['png', 'webp', 'bmp'],
      );

      if (result.isEmpty) return;

      final file = result.first;
      final bytes = await file.readAsBytes();

      if (bytes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.tilesetImportFailed('画像データを読み込めませんでした'))),
          );
        }
        return;
      }

      final validation = await TilesetManager.instance.importCustomTileset(bytes, file.name);
      if (!mounted) return;

      if (validation.isValid) {
        final sizeStr = '${validation.tileWidth}x${validation.tileHeight}';
        final newlyAdded = TilesetManager.instance.customTilesets.lastOrNull;
        if (newlyAdded != null) {
          setState(() => _selectedTileset = newlyAdded.id);
          _saveSetting('selected_tileset', newlyAdded.id);
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.tilesetImportSuccess(file.name, sizeStr)),
            backgroundColor: Colors.teal.shade700,
          ),
        );
      } else {
        showDialog(
          context: context,
          builder: (dialogCtx) => AlertDialog(
            title: Row(
              children: const [
                Icon(Icons.error_outline, color: Colors.amberAccent),
                SizedBox(width: 8),
                Text('タイルセット検証エラー'),
              ],
            ),
            content: Text(
              validation.errorMessage ?? '不明なバリデーションエラーが発生しました',
              style: const TextStyle(height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: Text(l10n.confirm),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.tilesetImportFailed(e.toString()))),
        );
      }
    }
  }

  void _showManageCustomTilesetsDialog(AppLocalizations l10n) {
    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final tilesetMgr = TilesetManager.instance;
          final customTilesets = tilesetMgr.customTilesets;

          return AlertDialog(
            title: Text(l10n.tilesetDeleteCustom),
            content: customTilesets.isEmpty
                ? Text(l10n.tilesetNoCustomTilesets)
                : SizedBox(
                    width: double.maxFinite,
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: customTilesets.length,
                      itemBuilder: (context, index) {
                        final item = customTilesets[index];
                        return ListTile(
                          title: Text(item.displayName),
                          subtitle: Text('${item.tileWidth}x${item.tileHeight}'),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.redAccent),
                            onPressed: () async {
                              final confirm = await showDialog<bool>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  title: Text(l10n.confirmTitle),
                                  content: Text(l10n.tilesetDeleteConfirm(item.displayName)),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(c, false),
                                      child: Text(l10n.cancel),
                                    ),
                                    TextButton(
                                      onPressed: () => Navigator.pop(c, true),
                                      child: Text(l10n.confirm),
                                    ),
                                  ],
                                ),
                              );
                              if (confirm == true) {
                                await tilesetMgr.deleteCustomTileset(item.id);
                                if (_selectedTileset == item.id) {
                                  _selectedTileset = TilesetManager.defaultTilesetId;
                                  _saveSetting('selected_tileset', _selectedTileset);
                                }
                                setDialogState(() {});
                                setState(() {});
                              }
                            },
                          ),
                        );
                      },
                    ),
                  ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: Text(l10n.confirm),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildTilesetSection() {
    final l10n = AppLocalizations.of(context)!;
    final isEn = _selectedLanguage == 'en';
    return _buildSectionCard(
      sectionKey: 'tileset',
      child: ExpansionTile(
        controller: _getSectionController('tileset'),
        leading: const Icon(Icons.palette, color: Colors.deepPurpleAccent),
        title: Text(l10n.secTilesetTitle),
        children: _withDividers([
          _SettingsSwitchTile(
            title: Text(l10n.useTiles),
            subtitle: Text(l10n.useTilesSub),
            value: _useTiles,
            onChanged: (val) {
              setState(() => _useTiles = val);
              _saveSetting('use_tiles', val);
            },
          ),
          if (_useTiles) ...[
            Material(
              color: Colors.transparent,
              child: ListTile(
                title: Text(l10n.tilesetSelect),
                subtitle: Text(
                  '${TilesetManager.instance.getTilesetById(_selectedTileset).displayName} (${l10n.tilesetAuthorLabel(TilesetManager.instance.getTilesetById(_selectedTileset).author)})',
                  style: const TextStyle(fontSize: 13, color: Colors.white70),
                ),
                trailing: const Icon(Icons.chevron_right, color: Colors.white70),
                onTap: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => TilesetSelectionPage(
                        currentTileset: _selectedTileset,
                        onTilesetSelected: (val) {
                          setState(() => _selectedTileset = val);
                        },
                      ),
                    ),
                  );
                  // 画面から戻った際に最新の SharedPreferences から再取得して同期
                  final prefs = await AppPrefs.getInstance();
                  final savedTileset = prefs.getString('selected_tileset') ?? _selectedTileset;
                  if (mounted && savedTileset != _selectedTileset) {
                    setState(() => _selectedTileset = savedTileset);
                  }
                },
              ),
            ),
            Material(
              color: Colors.transparent,
              child: ListTile(
                leading: const Icon(Icons.add_photo_alternate_outlined, color: Colors.cyanAccent),
                title: Text(l10n.tilesetAddCustom),
                subtitle: Text(
                  isEn
                      ? 'Import custom NetHack tileset images (.png / .webp / .bmp).'
                      : 'デバイス上の画像ファイル (.png / .webp / .bmp) をタイルセットとして追加します。',
                  style: const TextStyle(fontSize: 12, color: Colors.white60),
                ),
                onTap: () => _pickAndImportCustomTileset(l10n),
              ),
            ),
            if (TilesetManager.instance.customTilesets.isNotEmpty)
              Material(
                color: Colors.transparent,
                child: ListTile(
                  leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  title: Text(l10n.tilesetDeleteCustom),
                  onTap: () => _showManageCustomTilesetsDialog(l10n),
                ),
              ),
          ],
          if (!_useTiles) ...[
            // 1. 通常階層 symset
            _buildDropdownSettingTile<String>(
              title: l10n.symsetLabel,
              description: isEn
                  ? 'Symbol characters used for dungeon floors, walls, and items in ASCII mode.'
                  : 'アスキー描画時に壁・床・道具等を描画するシンボル定義セットです。',
              value: _availableSymsets.contains(_selectedSymset) ? _selectedSymset : 'Default',
              items: _availableSymsets.map((s) {
                return DropdownMenuItem<String>(
                  value: s,
                  child: Text(s, style: const TextStyle(fontSize: 14)),
                );
              }).toList(),
              onChanged: (val) async {
                if (val != null) {
                  setState(() => _selectedSymset = val);
                  await _saveGameOption('nh_opt_symset', val);
                  try {
                    final ffi = NetHackFfi(_selectedLanguage);
                    ffi.requestSymsetChange(val, isRogue: false);
                  } catch (_) {}
                }
              },
            ),
            // 2. ローグ階層 roguesymset
            _buildDropdownSettingTile<String>(
              title: l10n.roguesymsetLabel,
              description: isEn
                  ? 'Symbol characters used specifically in Rogue levels.'
                  : 'ローグ階層専用のアスキーシンボル定義セットです。',
              value: _availableRogueSymsets.contains(_selectedRogueSymset) ? _selectedRogueSymset : 'Default',
              items: _availableRogueSymsets.map((s) {
                return DropdownMenuItem<String>(
                  value: s,
                  child: Text(s, style: const TextStyle(fontSize: 14)),
                );
              }).toList(),
              onChanged: (val) async {
                if (val != null) {
                  setState(() => _selectedRogueSymset = val);
                  await _saveGameOption('nh_opt_roguesymset', val);
                  try {
                    final ffi = NetHackFfi(_selectedLanguage);
                    ffi.requestSymsetChange(val, isRogue: true);
                  } catch (_) {}
                }
              },
            ),
          ],
        ]),
      ),
    );
  }

  Widget _buildUILayoutSection() {
    final l10n = AppLocalizations.of(context)!;
    final patternDescriptions = {
      1: l10n.layoutPatternDesc1,
      2: l10n.layoutPatternDesc2,
    };

    return _buildSectionCard(
      sectionKey: 'uiLayout',
      child: ExpansionTile(
        controller: _getSectionController('uiLayout'),
        leading: const Icon(Icons.dashboard_customize, color: Colors.cyanAccent),
        title: Text(l10n.secUILayoutTitle),
        subtitle: Text(l10n.secUILayoutSub),
        children: _withDividers([
          // パターン選択 (RadioGroup)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 16.0, bottom: 4.0),
                  child: Text(l10n.layoutPatternLabel, style: const TextStyle(fontSize: 14, color: Colors.white70)),
                ),
                // ignore: deprecated_member_use
                for (final entry in patternDescriptions.entries)
                  // ignore: deprecated_member_use
                  ListTile(
                    leading: Radio<int>(
                      value: entry.key,
                      // ignore: deprecated_member_use
                      groupValue: _layoutPattern,
                      // ignore: deprecated_member_use
                      onChanged: (val) {
                        if (val != null) _applyPattern(val);
                      },
                    ),
                    title: Text(entry.key == 1 ? l10n.layoutPattern1 : l10n.layoutPattern2),
                    subtitle: Text(entry.value, style: const TextStyle(fontSize: 12)),
                    onTap: () => _applyPattern(entry.key),
                  ),
              ],
            ),
          ),
          // 移動パッドとショートカットの左右入れ替えスイッチ
          _SettingsSwitchTile(
            title: Text(l10n.swapPadSideTitle),
            subtitle: Text(l10n.swapPadSideDesc),
            value: _swapPadSide,
            onChanged: (val) {
              setState(() => _swapPadSide = val);
              _saveSetting('swap_pad_side', val);
              _applyPattern(_layoutPattern);
            },
          ),
          // メニューボタン・地図ボタンの配置設定（個別設定として残す）
          _buildDropdownSettingTile<String>(
            title: l10n.menuButtonPos,
            value: _menuButtonPosition,
            items: [
              DropdownMenuItem(value: 'top_left', child: Text(l10n.posTopLeft)),
              DropdownMenuItem(value: 'top_right', child: Text(l10n.posTopRight)),
              DropdownMenuItem(value: 'left_edge', child: Text(l10n.posLeftEdge)),
              DropdownMenuItem(value: 'right_edge', child: Text(l10n.posRightEdge)),
              DropdownMenuItem(value: 'bottom_left', child: Text(l10n.posBottomLeft)),
              DropdownMenuItem(value: 'bottom_right', child: Text(l10n.posBottomRight)),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _menuButtonPosition = val);
                _saveSetting('menu_button_position', val);
              }
            },
          ),
          _buildDropdownSettingTile<String>(
            title: l10n.mapButtonPos,
            value: _mapButtonPosition,
            items: [
              DropdownMenuItem(value: 'top_left', child: Text(l10n.posTopLeft)),
              DropdownMenuItem(value: 'top_right', child: Text(l10n.posTopRight)),
              DropdownMenuItem(value: 'left_edge', child: Text(l10n.posLeftEdge)),
              DropdownMenuItem(value: 'right_edge', child: Text(l10n.posRightEdge)),
              DropdownMenuItem(value: 'bottom_left', child: Text(l10n.posBottomLeft)),
              DropdownMenuItem(value: 'bottom_right', child: Text(l10n.posBottomRight)),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _mapButtonPosition = val);
                _saveSetting('map_button_position', val);
              }
            },
          ),
          // 操作ボタン非表示時の連動設定サブグループ
          Padding(
            padding: const EdgeInsets.only(top: 14.0, bottom: 4.0, left: 16.0, right: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.hideWithControlsGroupTitle,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.cyanAccent),
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.hideWithControlsGroupDesc,
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ],
            ),
          ),
          _SettingsSwitchTile(
            title: Text(l10n.hideMsgWithControlsTitle),
            subtitle: Text(l10n.hideMsgWithControlsDesc),
            value: _hideMsgWithControls,
            onChanged: (val) {
              setState(() => _hideMsgWithControls = val);
              _saveSetting('hide_msg_with_controls', val);
            },
          ),
          _SettingsSwitchTile(
            title: Text(l10n.hideMapBtnWithControlsTitle),
            subtitle: Text(l10n.hideMapBtnWithControlsDesc),
            value: _hideMapBtnWithControls,
            onChanged: (val) {
              setState(() => _hideMapBtnWithControls = val);
              _saveSetting('hide_map_btn_with_controls', val);
            },
          ),
          _SettingsSwitchTile(
            title: Text(l10n.hideMenuBtnWithControlsTitle),
            subtitle: Text(l10n.hideMenuBtnWithControlsDesc),
            value: _hideMenuBtnWithControls,
            onChanged: (val) async {
              if (val) {
                final confirmed = await _showHideMenuConfirmDialog();
                if (!confirmed) return;
              }
              setState(() => _hideMenuBtnWithControls = val);
              _saveSetting('hide_menu_btn_with_controls', val);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 6.0),
            child: Container(
              padding: const EdgeInsets.all(10.0),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8.0),
                border: Border.all(color: Colors.amber.withValues(alpha: 0.3)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_outline, color: Colors.amber, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.hideMenuBtnNotice,
                      style: const TextStyle(fontSize: 12, color: Colors.amberAccent),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Future<bool> _showHideMenuConfirmDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: Text(l10n.hideMenuBtnConfirmTitle, style: const TextStyle(color: Colors.white)),
        content: Text(
          l10n.hideMenuBtnConfirmMsg,
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel, style: const TextStyle(color: Colors.blueAccent)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.confirm, style: const TextStyle(color: Colors.amberAccent)),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Widget _buildControllerSection() {
    final l10n = AppLocalizations.of(context)!;
    return _buildSectionCard(
      sectionKey: 'controller',
      child: ExpansionTile(
        controller: _getSectionController('controller'),
        leading: const Icon(Icons.gamepad, color: Colors.amber),
        title: Text(l10n.secControllerTitle),
        children: _withDividers([
          _buildDropdownSettingTile<String>(
            title: l10n.buttonDisplayModeTitle,
            description: l10n.buttonDisplayModeSub,
            value: _buttonDisplayMode,
            items: [
              DropdownMenuItem(value: 'label', child: Text(l10n.btnDisplayModeLabel)),
              DropdownMenuItem(value: 'cmd', child: Text(l10n.btnDisplayModeCmd)),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _buttonDisplayMode = val);
                _saveSetting('button_display_mode', val);
              }
            },
          ),
          _SettingsSliderTile(
            child: ListTile(
              title: Text(l10n.padOpacityTitle),
              subtitle: _SettingsSlider(
                child: Slider(
                  value: _padOpacity,
                  min: 0.1,
                  max: 1.0,
                  divisions: 9,
                  label: _padOpacity.toStringAsFixed(1),
                  onChanged: (val) {
                    setState(() => _padOpacity = val);
                    _saveSetting('pad_opacity', val);
                  },
                ),
              ),
            ),
          ),
          _SettingsSliderTile(
            child: ListTile(
              title: Text(l10n.dpadScaleTitle),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SettingsSlider(
                    child: Slider(
                      value: _dpadScale,
                      min: 0.6,
                      max: 1.5,
                      divisions: 9,
                      label: _dpadScale.toStringAsFixed(1),
                      onChanged: (val) {
                        setState(() => _dpadScale = val);
                        _saveSetting('dpad_scale', val);
                      },
                    ),
                  ),
                  _buildAppliedScaleLabel(
                    setting: _dpadScale,
                    effective: _previewDpadEffectiveScale,
                    label: l10n.dpadScaleLabel,
                  ),
                ],
              ),
            ),
          ),
          _buildDropdownSettingTile<String>(
            title: l10n.dpadLongPressTitle,
            value: _dpadLongPressMoveMode,
            items: [
              DropdownMenuItem(value: 'NORMAL', child: Text(l10n.dpadModeNormal)),
              DropdownMenuItem(value: 'UPPER', child: Text(l10n.dpadModeUpper)),
              DropdownMenuItem(value: 'G_LOWER', child: Text(l10n.dpadModeGLower)),
              DropdownMenuItem(value: 'G_UPPER', child: Text(l10n.dpadModeGUpper)),
              DropdownMenuItem(value: 'CTRL', child: Text(l10n.dpadModeCtrl)),
              DropdownMenuItem(value: 'M_CMD', child: Text(l10n.dpadModeMCmd)),
              DropdownMenuItem(value: 'F_CMD', child: Text(l10n.dpadModeFCmd)),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _dpadLongPressMoveMode = val);
                _saveSetting('dpad_long_press_move_mode', val);
              }
            },
          ),
          _SettingsSliderTile(
            child: ListTile(
              title: Text(l10n.shortcutPadScaleTitle),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SettingsSlider(
                    child: Slider(
                      value: _shortcutPadScale,
                      min: 0.6,
                      max: 1.5,
                      divisions: 9,
                      label: _shortcutPadScale.toStringAsFixed(1),
                      onChanged: (val) {
                        setState(() => _shortcutPadScale = val);
                        _saveSetting('shortcut_pad_scale', val);
                      },
                    ),
                  ),
                  _buildAppliedScaleLabel(
                    setting: _shortcutPadScale,
                    effective: _previewShortcutPadEffectiveScale,
                    label: l10n.shortcutPadScaleLabel,
                  ),
                ],
              ),
            ),
          ),
          _SettingsSliderTile(
            child: ListTile(
              title: Text(l10n.cmdPanelScaleTitle),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SettingsSlider(
                    child: Slider(
                      value: _cmdPanelScale,
                      min: 0.6,
                      max: 1.5,
                      divisions: 9,
                      label: _cmdPanelScale.toStringAsFixed(1),
                      onChanged: (val) {
                        setState(() => _cmdPanelScale = val);
                        _saveSetting('cmd_panel_scale', val);
                      },
                    ),
                  ),
                  _buildAppliedScaleLabel(
                    setting: _cmdPanelScale,
                    effective: _cmdPanelScale,
                    label: l10n.cmdPanelScaleLabel,
                  ),
                ],
              ),
            ),
          ),
          _buildDropdownSettingTile<String>(
            title: l10n.drawerPosTitle,
            value: _drawerPosition,
            items: [
              DropdownMenuItem(value: 'left', child: Text(l10n.posLeft)),
              DropdownMenuItem(value: 'right', child: Text(l10n.posRight)),
              DropdownMenuItem(value: 'top', child: Text(l10n.posTop)),
              DropdownMenuItem(value: 'bottom', child: Text(l10n.posBottom)),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _drawerPosition = val);
                _saveSetting('drawer_position', val);
              }
            },
          ),
          _buildSettingSubGroupCard(
            icon: Icons.mouse,
            iconColor: Colors.amber,
            title: l10n.mouseSettingsHeader,
            children: [
              _buildDropdownSettingTile<String>(
                title: l10n.mapTapTravelTitle,
                description: l10n.mapTapTravelSub,
                value: _mapTapTravelMode,
                items: [
                  DropdownMenuItem(value: 'menu', child: Text(l10n.mapTapMenu)),
                  DropdownMenuItem(value: 'always', child: Text(l10n.mapTapAlways)),
                  DropdownMenuItem(value: 'after_scroll', child: Text(l10n.mapTapAfterScroll)),
                  DropdownMenuItem(value: 'disabled', child: Text(l10n.mapTapDisabled)),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _mapTapTravelMode = val);
                    _saveSetting('map_tap_travel_mode', val);
                  }
                },
              ),
              _buildDropdownSettingTile<String>(
                title: l10n.mouseRightClickTitle,
                value: _mouseRightClickAction,
                items: [
                  DropdownMenuItem(value: 'menu', child: Text(l10n.mouseBtnMenu)),
                  DropdownMenuItem(value: 'smart', child: Text(l10n.mouseBtnSmart)),
                  DropdownMenuItem(value: 'action', child: Text(l10n.mouseBtnAction)),
                  DropdownMenuItem(value: 'disabled', child: Text(l10n.mouseBtnDisabled)),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _mouseRightClickAction = val);
                    _saveSetting('mouse_right_click_action', val);
                  }
                },
              ),
              _buildDropdownSettingTile<String>(
                title: l10n.mouseWheelTitle,
                value: _mouseWheelAction,
                items: [
                  DropdownMenuItem(value: 'zoom', child: Text(l10n.mouseWheelZoom)),
                  DropdownMenuItem(value: 'scroll', child: Text(l10n.mouseWheelScroll)),
                  DropdownMenuItem(value: 'disabled', child: Text(l10n.mouseWheelDisabled)),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _mouseWheelAction = val);
                    _saveSetting('mouse_wheel_action', val);
                  }
                },
              ),
              _buildDropdownSettingTile<String>(
                title: l10n.mouseMiddleClickTitle,
                value: _mouseMiddleClickAction,
                items: [
                  DropdownMenuItem(value: 'disabled', child: Text(l10n.mouseBtnDisabled)),
                  DropdownMenuItem(value: 'menu', child: Text(l10n.mouseBtnMenu)),
                  DropdownMenuItem(value: 'smart', child: Text(l10n.mouseBtnSmart)),
                  DropdownMenuItem(value: 'action', child: Text(l10n.mouseBtnAction)),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setState(() => _mouseMiddleClickAction = val);
                    _saveSetting('mouse_middle_click_action', val);
                  }
                },
              ),
            ],
          ),
        ]),
      ),
    );
  }

  double get _previewDpadEffectiveScale {
    if (!mounted) return _dpadScale;
    final width = MediaQuery.of(context).size.width;
    return calculatePadClamp(
      dpadScale: _dpadScale,
      shortcutPadScale: _shortcutPadScale,
      screenWidth: width,
    ).dpadEffectiveScale;
  }

  double get _previewShortcutPadEffectiveScale {
    if (!mounted) return _shortcutPadScale;
    final width = MediaQuery.of(context).size.width;
    return calculatePadClamp(
      dpadScale: _dpadScale,
      shortcutPadScale: _shortcutPadScale,
      screenWidth: width,
    ).shortcutPadEffectiveScale;
  }

  Widget _buildAppliedScaleLabel({
    required double setting,
    required double effective,
    required String label,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final isClamped = (setting - effective).abs() > 0.01;
    final clampedColor = Colors.amber[300] ?? const Color(0xFFFFD54F);
    final color = isClamped ? clampedColor : Colors.white60;
    final fontWeight = isClamped ? FontWeight.bold : FontWeight.normal;
    return Padding(
      padding: const EdgeInsets.only(top: 2, bottom: 4),
      child: Row(
        children: [
          Text(
            l10n.appliedScale(effective.toStringAsFixed(2)),
            style: TextStyle(
              fontSize: 11,
              color: color,
              fontWeight: fontWeight,
            ),
          ),
          if (isClamped) ...[
            const SizedBox(width: 6),
            Text(
              l10n.autoAdjustedScreen,
              style: TextStyle(
                fontSize: 10,
                color: clampedColor,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// ステータス・メッセージ領域の表示設定セクション
  Widget _buildMessageSection() {
    final l10n = AppLocalizations.of(context)!;
    return _buildSectionCard(
      sectionKey: 'message',
      child: ExpansionTile(
        controller: _getSectionController('message'),
        leading: const Icon(Icons.chat_bubble_outline, color: Colors.tealAccent),
        title: Text(l10n.secMsgTitle),
        subtitle: Text(l10n.secMsgSub),
        children: _withDividers([         
          // 行数スライダー（1〜15）
          _SettingsSliderTile(
            child: ListTile(
              title: Text(l10n.msgLineCount),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SettingsSlider(
                    child: Slider(
                      value: _msgLineCount.toDouble(),
                      min: 1,
                      max: 15,
                      divisions: 14,
                      label: '$_msgLineCount',
                      onChanged: (val) {
                        final intVal = val.round();
                        setState(() => _msgLineCount = intVal);
                        _saveSetting('msg_line_count', intVal);
                      },
                    ),
                  ),
                  Text(
                    l10n.msgLineCountLabel(_msgLineCount.toString()),
                    style: const TextStyle(fontSize: 12, color: Colors.white54),
                  ),
                ],
              ),
            ),
          ),
          // 透過度スライダー（0〜100、実際は 0.0〜1.0 で保存）
          _SettingsSliderTile(
            child: ListTile(
              title: Text(l10n.msgOpacity),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SettingsSlider(
                    child: Slider(
                      value: _msgOpacity,
                      min: 0.0,
                      max: 1.0,
                      divisions: 20,
                      label: '${(_msgOpacity * 100).round()}%',
                      onChanged: (val) {
                        setState(() => _msgOpacity = val);
                        _saveSetting('msg_opacity', val);
                      },
                    ),
                  ),
                  Text(
                    l10n.msgOpacityLabel((_msgOpacity * 100).round().toString()),
                    style: const TextStyle(fontSize: 12, color: Colors.white54),
                  ),
                ],
              ),
            ),
          ),
          // プレビュー
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.preview,
                  style: const TextStyle(fontSize: 12, color: Colors.white38),
                ),
                const SizedBox(height: 4),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.blueGrey[900],
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.white12),
                  ),
                  padding: const EdgeInsets.all(6),
                  child: Stack(
                    children: [
                      // 背景（マップのイメージ）
                      Container(
                        height: 80,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.blueGrey[900]!, Colors.blueGrey[800]!],
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Center(
                          child: Text(
                            '.  .  .  @  .  .\n.  .  .  .  .  .\n.  .  .  .  d  .',
                            style: TextStyle(
                              color: Colors.white24,
                              fontFamily: 'monospace',
                              fontSize: 12,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      // メッセージオーバーレイのプレビュー
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: ListenableBuilder(
                          listenable: FontManager.instance,
                          builder: (context, _) => Container(
                            color: Colors.black.withValues(alpha: _msgOpacity),
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                            child: Text(
                              l10n.msgSampleText,
                              style: FontManager.instance.getStyle(
                                FontTarget.message,
                                color: Colors.white,
                                fontSize: FontManager.instance.messageFontSize,
                              ),
                              maxLines: _msgLineCount,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  /// サウンド設定セクション（BGM・SE・環境音のON/OFFおよび音量調整）
  Widget _buildSoundSection() {
    final l10n = AppLocalizations.of(context)!;
    return _buildSectionCard(
      sectionKey: 'sound',
      child: ExpansionTile(
        controller: _getSectionController('sound'),
        leading: Icon(
          _soundMasterEnabled ? Icons.volume_up : Icons.volume_off,
          color: _soundMasterEnabled ? Colors.amberAccent : Colors.grey,
        ),
        title: Text(l10n.secSoundTitle),
        subtitle: Text(l10n.secSoundSub),
        children: _withDividers([
          // マスター（全体）ON/OFF スイッチ
          _SettingsSwitchTile(
            secondary: Icon(
              _soundMasterEnabled ? Icons.volume_up : Icons.volume_off,
              color: _soundMasterEnabled ? Colors.amberAccent : Colors.grey,
            ),
            title: Text(l10n.soundMaster),
            subtitle: Text(l10n.soundMasterSub),
            value: _soundMasterEnabled,
            onChanged: (val) {
              setState(() => _soundMasterEnabled = val);
              SoundManager.instance.setMuted(!val);
            },
          ),
          // BGM 個別ON/OFF スイッチ
          _SettingsSwitchTile(
            secondary: const Icon(Icons.music_note, color: Colors.tealAccent),
            title: Text(l10n.soundBgm),
            value: _soundBgmEnabled,
            onChanged: _soundMasterEnabled
                ? (val) {
                    setState(() => _soundBgmEnabled = val);
                    SoundManager.instance.setBgmEnabled(val);
                  }
                : null,
          ),
          // BGM 音量スライダー
          _buildVolumeSliderTile(
            title: l10n.soundBgmVolume,
            enabled: _soundMasterEnabled && _soundBgmEnabled,
            volume: _soundBgmVolume,
            onChanged: (val) {
              setState(() => _soundBgmVolume = val);
              SoundManager.instance.updateBgmVolume(val);
            },
            onChangeEnd: (val) {
              SoundManager.instance.setBgmVolume(val);
            },
          ),
          // 効果音(SE) 個別ON/OFF スイッチ
          _SettingsSwitchTile(
            secondary: const Icon(Icons.touch_app, color: Colors.orangeAccent),
            title: Text(l10n.soundSe),
            value: _soundSeEnabled,
            onChanged: _soundMasterEnabled
                ? (val) {
                    setState(() => _soundSeEnabled = val);
                    SoundManager.instance.setSeEnabled(val);
                  }
                : null,
          ),
          // 効果音(SE) 音量スライダー
          _buildVolumeSliderTile(
            title: l10n.soundSeVolume,
            enabled: _soundMasterEnabled && _soundSeEnabled,
            volume: _soundSeVolume,
            onChanged: (val) {
              setState(() => _soundSeVolume = val);
              SoundManager.instance.updateSeVolume(val);
            },
            onChangeEnd: (val) {
              SoundManager.instance.setSeVolume(val);
              SoundManager.instance.playPreviewSe();
            },
          ),
          // 環境音 個別ON/OFF スイッチ
          _SettingsSwitchTile(
            secondary: const Icon(Icons.waves, color: Colors.lightBlueAccent),
            title: Text(l10n.soundAmbience),
            value: _soundAmbienceEnabled,
            onChanged: _soundMasterEnabled
                ? (val) {
                    setState(() => _soundAmbienceEnabled = val);
                    SoundManager.instance.setAmbienceEnabled(val);
                  }
                : null,
          ),
          // 環境音 音量スライダー
          _buildVolumeSliderTile(
            title: l10n.soundAmbienceVolume,
            enabled: _soundMasterEnabled && _soundAmbienceEnabled,
            volume: _soundAmbienceVolume,
            onChanged: (val) {
              setState(() => _soundAmbienceVolume = val);
              SoundManager.instance.updateAmbienceVolume(val);
            },
            onChangeEnd: (val) {
              SoundManager.instance.setAmbienceVolume(val);
            },
          ),
        ]),
      ),
    );
  }

  Widget _buildVolumeSliderTile({
    required String title,
    required bool enabled,
    required double volume,
    required ValueChanged<double> onChanged,
    ValueChanged<double>? onChangeEnd,
  }) {
    final int percent = (volume * 100).round();
    return _SettingsSliderTile(
      child: ListTile(
        enabled: enabled,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: TextStyle(color: enabled ? Colors.white : Colors.white38)),
            Text(
              '$percent%',
              style: TextStyle(
                fontSize: 13,
                color: enabled ? Colors.amberAccent : Colors.white38,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        subtitle: _SettingsSlider(
          child: Slider(
            value: enabled ? volume : 0.0,
            min: 0.0,
            max: 1.0,
            divisions: 20,
            label: '$percent%',
            onChanged: enabled ? onChanged : null,
            onChangeEnd: enabled ? onChangeEnd : null,
          ),
        ),
      ),
    );
  }

  Widget _buildKeyActionSection() {
    final l10n = AppLocalizations.of(context)!;
    final volActions = {
      0: l10n.volActNone,
      10: l10n.volActEnter,
      32: l10n.volActSpace,
      27: l10n.volActEsc,
      105: l10n.volActInv,
      115: l10n.volActSearch,
      18: l10n.volActRedraw,
    };

    final backActions = {
      0: l10n.backActNone,
      27: l10n.backActEsc,
      105: l10n.backActInv,
      115: l10n.backActSearch,
      46: l10n.backActWait,
      83: l10n.backActSave,
    };

    return _buildSectionCard(
      sectionKey: 'keyAction',
      child: ExpansionTile(
        controller: _getSectionController('keyAction'),
        leading: const Icon(Icons.keyboard, color: Colors.blueAccent),
        title: Text(l10n.secKeyTitle),
        subtitle: Text(l10n.secKeySub),
        children: _withDividers([
          _buildDropdownSettingTile<int>(
            title: l10n.keyVolUpTitle,
            value: _volupAction,
            items: volActions.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
            onChanged: (val) {
              if (val != null) {
                setState(() => _volupAction = val);
                _saveSetting('key_volup_action', val);
                _syncNativeKeySettings();
              }
            },
          ),
          _buildDropdownSettingTile<int>(
            title: l10n.keyVolDownTitle,
            value: _voldownAction,
            items: volActions.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
            onChanged: (val) {
              if (val != null) {
                setState(() => _voldownAction = val);
                _saveSetting('key_voldown_action', val);
                _syncNativeKeySettings();
              }
            },
          ),
          _buildDropdownSettingTile<int>(
            title: l10n.keyBackTitle,
            value: _backAction,
            items: backActions.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(),
            onChanged: (val) {
              if (val != null) {
                setState(() => _backAction = val);
                _saveSetting('key_back_action', val);
                _syncNativeKeySettings();
              }
            },
          ),
        ]),
      ),
    );
  }

  Widget _buildShortcutSection() {
    final l10n = AppLocalizations.of(context)!;
    return _buildSectionCard(
      sectionKey: 'shortcut',
      child: ExpansionTile(
        controller: _getSectionController('shortcut'),
        leading: const Icon(Icons.grid_3x3, color: Colors.cyanAccent),
        title: Text(l10n.secShortcutTitle),
        subtitle: Text(l10n.secShortcutSub),
        children: _withDividers([
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.all(12),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.2,
            ),
            itemCount: 9,
            itemBuilder: (context, index) {
              final raw = _shortcuts[index];
              final parsed = CmdItem.parseCmds(raw);
              final item = parsed.isNotEmpty ? parsed.first : CmdItem(command: raw);
              final isJa = Localizations.localeOf(context).languageCode == 'ja';
              final displayStr = item.getEffectiveLabel(
                showLabel: _buttonDisplayMode == 'label',
                langCode: isJa ? 'ja' : 'en',
              );
              return ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey[900],
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                onPressed: () => _editShortcut(index),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _getShortcutButtonLabel(l10n, index).split(' ')[0],
                      style: const TextStyle(fontSize: 10, color: Colors.grey),
                    ),
                    Text(
                      displayStr.isEmpty ? l10n.shortcutNotSet : displayStr,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.amberAccent),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12, bottom: 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.refresh, size: 18, color: Colors.orangeAccent),
                label: Text(l10n.resetAllShortcuts, style: const TextStyle(color: Colors.orangeAccent)),
                onPressed: _showResetShortcutsConfirmDialog,
              ),
            ),
          ),
        ]),
      ),
    );
  }

  void _showResetShortcutsConfirmDialog() {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.resetAllShortcutsConfirmTitle),
        content: Text(l10n.resetAllShortcutsConfirmMsg),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.pop(ctx);
              final prefs = await AppPrefs.getInstance();
              for (int i = 0; i < 9; i++) {
                await prefs.remove('shortcut_btn_$i');
                _shortcuts[i] = _defaultShortcuts[i];
              }
              setState(() {});
            },
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
  }

  Widget _buildOtherSection() {
    final l10n = AppLocalizations.of(context)!;
    return _buildSectionCard(
      sectionKey: 'other',
      child: ExpansionTile(
        controller: _getSectionController('other'),
        leading: const Icon(Icons.more_horiz, color: Colors.lightBlueAccent),
        title: Text(l10n.secOtherTitle),
        children: _withDividers([
          _buildDropdownSettingTile<int>(
            leading: const Icon(Icons.history_edu, color: Colors.tealAccent),
            title: l10n.tombstoneModeTitle,
            value: _tombstoneDisplayMode,
            items: [
              DropdownMenuItem(value: 0, child: Text(l10n.tombstoneModeImage)),
              DropdownMenuItem(value: 1, child: Text(l10n.tombstoneModeText)),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _tombstoneDisplayMode = val);
                _saveSetting('tombstone_display_mode', val);
              }
            },
          ),
          if (AdConfig.isMobilePlatform) ...[
            _SettingsSwitchTile(
              secondary: const Icon(Icons.campaign_outlined, color: Colors.amberAccent),
              title: Text(l10n.optAdFeaturesTitle),
              subtitle: Text(l10n.optAdFeaturesSub),
              value: _adFeaturesEnabled,
              onChanged: (val) {
                setState(() => _adFeaturesEnabled = val);
                _saveSetting('ad_features_enabled', val);
              },
            ),
            Padding(
              padding: const EdgeInsets.only(left: 24.0),
              child: _SettingsSwitchTile(
                title: Text(
                  l10n.optAdFeatureNewLevelRestTitle,
                  style: TextStyle(
                    color: _adFeaturesEnabled ? null : Colors.white38,
                  ),
                ),
                subtitle: Text(
                  l10n.optAdFeatureNewLevelRestSub,
                  style: TextStyle(
                    fontSize: 12,
                    color: _adFeaturesEnabled ? Colors.white60 : Colors.white38,
                  ),
                ),
                value: _adFeatureNewLevelRest,
                onChanged: _adFeaturesEnabled
                    ? (val) {
                        setState(() => _adFeatureNewLevelRest = val);
                        _saveSetting('ad_feature_new_level_rest', val);
                      }
                    : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 24.0),
              child: _SettingsSwitchTile(
                title: Text(
                  l10n.optAdFeatureExitHighlightTitle,
                  style: TextStyle(
                    color: _adFeaturesEnabled ? null : Colors.white38,
                  ),
                ),
                subtitle: Text(
                  l10n.optAdFeatureExitHighlightSub,
                  style: TextStyle(
                    fontSize: 12,
                    color: _adFeaturesEnabled ? Colors.white60 : Colors.white38,
                  ),
                ),
                value: _adFeatureExitHighlight,
                onChanged: _adFeaturesEnabled
                    ? (val) {
                        setState(() => _adFeatureExitHighlight = val);
                        _saveSetting('ad_feature_exit_highlight', val);
                      }
                    : null,
              ),
            ),
          ],

          ListTile(
            leading: const Icon(Icons.restore, color: Colors.orangeAccent),
            title: Text(l10n.resetAppSettingsTitle),
            subtitle: Text(l10n.resetAppSettingsSub),
            onTap: _resetAppSettings,
          ),
          ListTile(
            leading: const Icon(Icons.restore_page, color: Colors.deepOrangeAccent),
            title: Text(l10n.resetDefaultsFileTitle),
            subtitle: Text(l10n.resetDefaultsFileSub),
            onTap: _resetDefaultsFile,
          ),
        ]),
      ),
    );
  }

  Future<void> _resetAppSettings() async {
    final l10n = AppLocalizations.of(context)!;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.resetAppSettingsTitle),
        content: Text(l10n.resetAppSettingsConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.btnCancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.btnResetConfirm, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final prefs = await AppPrefs.getInstance();
    final keys = prefs.getKeys().toList();
    for (final key in keys) {
      if (!key.startsWith('nh_opt_') && !AppPrefs.isSystemKey(key)) {
        await prefs.remove(key);
      }
    }

    await SoundManager.instance.setMuted(false);
    await SoundManager.instance.setBgmEnabled(true);
    await SoundManager.instance.setSeEnabled(true);
    await SoundManager.instance.setAmbienceEnabled(true);
    await SoundManager.instance.setBgmVolume(SoundManager.defaultBgmVolume);
    await SoundManager.instance.setSeVolume(SoundManager.defaultSeVolume);
    await SoundManager.instance.setAmbienceVolume(SoundManager.defaultAmbienceVolume);

    await _loadAllSettings();
    _syncNativeKeySettings();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.resetAppSettingsSuccess)),
      );
    }
  }

  Future<void> _resetDefaultsFile() async {
    final l10n = AppLocalizations.of(context)!;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.resetDefaultsFileTitle),
        content: Text(l10n.resetDefaultsFileConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.btnCancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.btnResetConfirm, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final initialContent = await rootBundle.loadString('assets/nethackdir/common/defaults.nh');
      final targetFile = File(widget.defaultsFilePath);
      await targetFile.writeAsString(initialContent, flush: true);

      final defaultsHelper = DefaultsHelper();
      await defaultsHelper.syncFromFileToPrefs(widget.defaultsFilePath);
      await _loadAllSettings();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.resetDefaultsFileSuccess)),
        );
      }
    } catch (e) {
      _showErrorDialog(l10n.fileReadError(e.toString()));
    }
  }

  Widget _buildAdvancedSection() {
    final l10n = AppLocalizations.of(context)!;
    return _buildSectionCard(
      sectionKey: 'advanced',
      child: ExpansionTile(
        controller: _getSectionController('advanced'),
        leading: const Icon(Icons.tune, color: Colors.orangeAccent),
        title: Text(l10n.secAdvancedTitle),
        children: _withDividers([
          ListTile(
            leading: const Icon(Icons.edit_note, color: Colors.white),
            title: Text(l10n.manualEditDefaults),
            subtitle: Text(l10n.manualEditDefaultsSub),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => DefaultsEditor(defaultsFilePath: widget.defaultsFilePath),
                ),
              );
              _loadAllSettings();
            },
          ),
          ListTile(
            leading: const Icon(Icons.file_upload, color: Colors.lightBlueAccent),
            title: Text(l10n.exportSettings),
            subtitle: Text(l10n.exportSettingsSub),
            onTap: _exportSettings,
          ),
          ListTile(
            leading: const Icon(Icons.file_download, color: Colors.lightGreenAccent),
            title: Text(l10n.importSettings),
            subtitle: Text(l10n.importSettingsSub),
            onTap: _importSettings,
          ),
        ]),
      ),
    );
  }

  void _editPickupTypes() {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: _optPickupTypes);
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            final currentText = controller.text;
            final symbolsMap = _getItemTypeSymbols(l10n);

            void submitPickupTypes() {
              final val = controller.text.trim();
              setState(() {
                _optPickupTypes = val;
              });
              _saveGameOption('nh_opt_pickup_types', val);
              Navigator.pop(context);
            }

            return Focus(
              autofocus: true,
              onKeyEvent: (node, event) {
                if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
                  return KeyEventResult.ignored;
                }
                if (event.logicalKey == LogicalKeyboardKey.escape) {
                  if (event is KeyDownEvent) {
                    Navigator.pop(context);
                  }
                  return KeyEventResult.handled;
                }
                final isTextFieldFocused =
                    FocusManager.instance.primaryFocus?.context?.widget is EditableText;
                if (isTextFieldFocused) {
                  return KeyEventResult.ignored;
                }
                if (event.logicalKey == LogicalKeyboardKey.enter ||
                    event.logicalKey == LogicalKeyboardKey.numpadEnter) {
                  if (event is KeyDownEvent) {
                    submitPickupTypes();
                  }
                  return KeyEventResult.handled;
                }
                if (event.logicalKey == LogicalKeyboardKey.backspace) {
                  if (controller.text.isNotEmpty) {
                    controller.text = controller.text.substring(0, controller.text.length - 1);
                    setStateDialog(() {});
                  }
                  return KeyEventResult.handled;
                }
                if (event.logicalKey == LogicalKeyboardKey.delete) {
                  controller.clear();
                  setStateDialog(() {});
                  return KeyEventResult.handled;
                }
                final ch = event.character;
                if (ch != null && ch.isNotEmpty) {
                  final code = ch.codeUnitAt(0);
                  if (code >= 32 && code <= 126) {
                    controller.text += ch;
                    setStateDialog(() {});
                    return KeyEventResult.handled;
                  }
                }
                return KeyEventResult.ignored;
              },
              child: AlertDialog(
                scrollable: true,
                insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                title: Text(l10n.pickupTypesDialogTitle),
                content: SizedBox(
                  width: double.maxFinite,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextField(
                          controller: controller,
                          autofocus: false,
                          decoration: InputDecoration(
                            labelText: l10n.directInputLabel,
                            hintText: l10n.directInputHint,
                            helperText: l10n.directInputHelper,
                          ),
                          onChanged: (val) {
                            setStateDialog(() {});
                          },
                          onSubmitted: (_) => submitPickupTypes(),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.toggleFromOptions,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        const SizedBox(height: 8),
                        ...symbolsMap.entries.map((entry) {
                          final char = entry.key;
                          final label = entry.value;
                          final isSelected = currentText.contains(char);

                          return CheckboxListTile(
                            dense: true,
                            title: Text(label),
                            value: isSelected,
                            onChanged: (checked) {
                              var text = controller.text;
                              if (checked == true) {
                                if (!text.contains(char)) {
                                  text += char;
                                }
                              } else {
                                text = text.replaceAll(char, '');
                              }
                              controller.text = text;
                              setStateDialog(() {});
                            },
                          );
                        }),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l10n.cancel),
                  ),
                  ElevatedButton(
                    onPressed: submitPickupTypes,
                    child: Text(l10n.save),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _editStringOption(String title, String prefKey, String currentVal, int maxChars) {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController(text: currentVal);
    final maxBytes = maxChars > 0 ? maxChars - 1 : 31;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            final bytesCount = utf8.encode(controller.text).length;
            final isOverflow = bytesCount > maxBytes;

            void submitStringOpt() {
              if (utf8.encode(controller.text).length > maxBytes) return;
              final val = controller.text.trim();
              setState(() {
                if (prefKey == 'nh_opt_name') _optName = val;
                if (prefKey == 'nh_opt_dogname') _optDogname = val;
                if (prefKey == 'nh_opt_catname') _optCatname = val;
                if (prefKey == 'nh_opt_horsename') _optHorsename = val;
                if (prefKey == 'nh_opt_fruit') _optFruit = val;
              });
              _saveGameOption(prefKey, val);
              Navigator.pop(context);
            }

            return Focus(
              autofocus: true,
              onKeyEvent: (node, event) {
                if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
                  return KeyEventResult.ignored;
                }
                if (event.logicalKey == LogicalKeyboardKey.escape) {
                  if (event is KeyDownEvent) {
                    Navigator.pop(context);
                  }
                  return KeyEventResult.handled;
                }
                final isTextFieldFocused =
                    FocusManager.instance.primaryFocus?.context?.widget is EditableText;
                if (isTextFieldFocused) {
                  return KeyEventResult.ignored;
                }
                if (event.logicalKey == LogicalKeyboardKey.enter ||
                    event.logicalKey == LogicalKeyboardKey.numpadEnter) {
                  if (event is KeyDownEvent) {
                    submitStringOpt();
                  }
                  return KeyEventResult.handled;
                }
                if (event.logicalKey == LogicalKeyboardKey.backspace) {
                  if (controller.text.isNotEmpty) {
                    controller.text = controller.text.substring(0, controller.text.length - 1);
                    setStateDialog(() {});
                  }
                  return KeyEventResult.handled;
                }
                if (event.logicalKey == LogicalKeyboardKey.delete) {
                  controller.clear();
                  setStateDialog(() {});
                  return KeyEventResult.handled;
                }
                final ch = event.character;
                if (ch != null && ch.isNotEmpty) {
                  final code = ch.codeUnitAt(0);
                  if (code >= 32 && code <= 126) {
                    final next = controller.text + ch;
                    if (utf8.encode(next).length <= maxBytes) {
                      controller.text = next;
                      setStateDialog(() {});
                    }
                    return KeyEventResult.handled;
                  }
                }
                return KeyEventResult.ignored;
              },
              child: AlertDialog(
                scrollable: true,
                insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                title: Text(title),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: controller,
                      autofocus: false,
                      decoration: InputDecoration(
                        hintText: l10n.hintEmptyDefault,
                        counterText: l10n.bytesCount(bytesCount, maxBytes),
                        counterStyle: TextStyle(
                          color: isOverflow ? Colors.red : Colors.white70,
                          fontWeight: isOverflow ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      onChanged: (val) {
                        setStateDialog(() {});
                      },
                      onSubmitted: (_) => submitStringOpt(),
                    ),
                    if (isOverflow) ...[
                      const SizedBox(height: 6),
                      Text(
                        prefKey == 'nh_opt_name'
                            ? l10n.nameTooLongMaxBytes(maxBytes.toString())
                            : l10n.textTooLongMaxBytes(maxBytes.toString()),
                        style: const TextStyle(
                          color: Colors.redAccent,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l10n.cancel),
                  ),
                  ElevatedButton(
                    onPressed: isOverflow ? null : submitStringOpt,
                    child: Text(l10n.save),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildGameRulesSection() {
    final l10n = AppLocalizations.of(context)!;
    return _buildSectionCard(
      sectionKey: 'gameRules',
      child: ExpansionTile(
        controller: _getSectionController('gameRules'),
        leading: const Icon(Icons.sports_esports, color: Colors.tealAccent),
        title: Text(l10n.secGameRulesTitle),
        subtitle: Text(l10n.secGameRulesSub),
        children: _withDividers([
          _buildDropdownSettingTile<int>(
            title: l10n.tutorialModeTitle,
            description: l10n.tutorialModeSub,
            value: _optTutorialMode,
            items: [
              DropdownMenuItem(value: 0, child: Text(l10n.tutorialAsk)),
              DropdownMenuItem(value: 1, child: Text(l10n.tutorialAlways)),
              DropdownMenuItem(value: 2, child: Text(l10n.tutorialNever)),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _optTutorialMode = val);
                _saveGameOption('nh_opt_tutorial_mode', val);
              }
            },
          ),
          _buildDropdownSettingTile<int>(
            title: l10n.numberPadTitle,
            description: l10n.numberPadSub,
            value: _optNumberPad,
            items: [
              DropdownMenuItem(value: 0, child: Text(l10n.numPadOff)),
              DropdownMenuItem(value: 1, child: Text(l10n.numPadStandard)),
              DropdownMenuItem(value: 2, child: Text(l10n.numPadPCHack)),
              DropdownMenuItem(value: 3, child: Text(l10n.numPadPhone)),
              DropdownMenuItem(value: 4, child: Text(l10n.numPadPhonePCHack)),
              DropdownMenuItem(value: -1, child: Text(l10n.numPadGerman)),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _optNumberPad = val);
                _saveGameOption('nh_opt_number_pad', val);
              }
            },
          ),
          _buildDropdownSettingTile<String>(
            title: l10n.runmodeTitle,
            description: l10n.runmodeSub,
            value: _optRunmode,
            items: [
              DropdownMenuItem(value: 'walk', child: Text(l10n.runmodeWalk)),
              DropdownMenuItem(value: 'run', child: Text(l10n.runmodeRun)),
              DropdownMenuItem(value: 'crawl', child: Text(l10n.runmodeCrawl)),
              DropdownMenuItem(value: 'teleport', child: Text(l10n.runmodeTeleport)),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _optRunmode = val);
                _saveGameOption('nh_opt_runmode', val);
              }
            },
          ),
          _SettingsSwitchTile(
            title: Text(l10n.optAutopickup),
            subtitle: Text(l10n.autopickupSub),
            value: _optAutopickup,
            onChanged: (val) async {
              setState(() {
                _optAutopickup = val;
                if (val && _optPickupTypes.isEmpty) {
                  _optPickupTypes = r'$"=/!?+';
                }
              });
              await _saveSetting('nh_opt_autopickup', val);
              if (val) {
                await _saveSetting('nh_opt_pickup_types', _optPickupTypes);
              }
              final defaultsHelper = DefaultsHelper();
              await defaultsHelper.syncFromPrefsToFile(widget.defaultsFilePath);
            },
          ),
          ListTile(
            enabled: _optAutopickup,
            title: Text(l10n.pickupTypesTitle),
            subtitle: Text(
              _optAutopickup
                  ? (_optPickupTypes.isEmpty ? l10n.pickupTypesAll : l10n.pickupTypesSymbols(_optPickupTypes))
                  : l10n.pickupTypesDisabledNote,
              style: TextStyle(
                color: _optAutopickup ? Colors.white70 : Colors.grey,
              ),
            ),
            onTap: _optAutopickup ? _editPickupTypes : null,
          ),
          _SettingsSwitchTile(
            title: Text(l10n.optPriceQuotes),
            subtitle: Text(l10n.priceQuotesSub),
            value: _optPriceQuotes,
            onChanged: (val) {
              setState(() => _optPriceQuotes = val);
              _saveGameOption('nh_opt_price_quotes', val);
            },
          ),
          _SettingsSwitchTile(
            title: Text(l10n.optMenucolor),
            subtitle: Text(l10n.menucolorSub),
            value: _optMenucolor,
            onChanged: (val) {
              setState(() => _optMenucolor = val);
              _saveGameOption('nh_opt_menucolor', val);
            },
          ),
          SwitchListTile(
            title: Text(l10n.optCmdassist),
            subtitle: Text(l10n.cmdassistSub),
            value: _optCmdassist,
            onChanged: (val) {
              setState(() => _optCmdassist = val);
              _saveGameOption('nh_opt_cmdassist', val);
            },
          ),
          SwitchListTile(
            title: Text(l10n.optSafeWait),
            subtitle: Text(l10n.safeWaitSub),
            value: _optSafeWait,
            onChanged: (val) {
              setState(() => _optSafeWait = val);
              _saveGameOption('nh_opt_safe_wait', val);
            },
          ),
          SwitchListTile(
            title: Text(l10n.optAutoquiver),
            subtitle: Text(l10n.autoquiverSub),
            value: _optAutoquiver,
            onChanged: (val) {
              setState(() => _optAutoquiver = val);
              _saveGameOption('nh_opt_autoquiver', val);
            },
          ),
          ListTile(
            title: Text(l10n.nameSub),
            subtitle: Text(_optName.isEmpty ? l10n.defaultUnspecified : _optName),
            onTap: () => _editStringOption(l10n.nameSub, 'nh_opt_name', _optName, 32),
          ),
          ListTile(
            title: Text(l10n.dognameSub),
            subtitle: Text(_optDogname.isEmpty ? l10n.defaultUnspecified : _optDogname),
            onTap: () => _editStringOption(l10n.dognameSub, 'nh_opt_dogname', _optDogname, 63),
          ),
          ListTile(
            title: Text(l10n.catnameSub),
            subtitle: Text(_optCatname.isEmpty ? l10n.defaultUnspecified : _optCatname),
            onTap: () => _editStringOption(l10n.catnameSub, 'nh_opt_catname', _optCatname, 63),
          ),
          ListTile(
            title: Text(l10n.horsenameSub),
            subtitle: Text(_optHorsename.isEmpty ? l10n.defaultUnspecified : _optHorsename),
            onTap: () => _editStringOption(l10n.horsenameSub, 'nh_opt_horsename', _optHorsename, 63),
          ),
          ListTile(
            title: Text(l10n.fruitSub),
            subtitle: Text(_optFruit.isEmpty ? l10n.defaultSlimeMold : _optFruit),
            onTap: () => _editStringOption(l10n.fruitSub, 'nh_opt_fruit', _optFruit, 64),
          ),
        ]),
      ),
    );
  }

  Widget _buildHardModeSection() {
    final l10n = AppLocalizations.of(context)!;
    return _buildSectionCard(
      sectionKey: 'hardMode',
      child: ExpansionTile(
        controller: _getSectionController('hardMode'),
        leading: const Icon(Icons.dangerous, color: Colors.deepOrangeAccent),
        title: Text(l10n.secHardModeTitle),
        subtitle: Text(l10n.secHardModeSub),
        children: _withDividers([
          _SettingsSwitchTile(
            title: Text(l10n.optBlindTitle),
            subtitle: Text(l10n.optBlindSub),
            value: _optBlind,
            onChanged: (val) {
              setState(() => _optBlind = val);
              _saveGameOption('nh_opt_blind', val);
            },
          ),
          _SettingsSwitchTile(
            title: Text(l10n.optNudistTitle),
            subtitle: Text(l10n.optNudistSub),
            value: _optNudist,
            onChanged: (val) {
              setState(() {
                _optNudist = val;
                // 裸族をOFFにした場合、裸族を内包する一文無しも自動的にOFF
                if (!val && _optPauper) {
                  _optPauper = false;
                  _saveGameOption('nh_opt_pauper', false);
                }
              });
              _saveGameOption('nh_opt_nudist', val);
            },
          ),
          _SettingsSwitchTile(
            title: Text(l10n.optDeafTitle),
            subtitle: Text(l10n.optDeafSub),
            value: _optDeaf,
            onChanged: (val) {
              setState(() => _optDeaf = val);
              _saveGameOption('nh_opt_deaf', val);
            },
          ),
          _SettingsSwitchTile(
            title: Text(l10n.optPauperTitle),
            subtitle: Text(l10n.optPauperSub),
            value: _optPauper,
            onChanged: (val) {
              setState(() {
                _optPauper = val;
                // 一文無しをONにした場合、防具なしの裸族も自動的にON
                if (val && !_optNudist) {
                  _optNudist = true;
                  _saveGameOption('nh_opt_nudist', true);
                }
              });
              _saveGameOption('nh_opt_pauper', val);
            },
          ),
          _SettingsSwitchTile(
            title: Text(l10n.optNoBonesTitle),
            subtitle: Text(l10n.optNoBonesSub),
            value: !_optBones, // bonesがfalseのときに骨塚禁止ON
            onChanged: (val) {
              setState(() => _optBones = !val);
              _saveGameOption('nh_opt_bones', !val);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                icon: const Icon(Icons.restore, color: Colors.orangeAccent),
                label: Text(l10n.resetHardModeTitle, style: const TextStyle(color: Colors.orangeAccent)),
                onPressed: _resetHardModeSettings,
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _resetHardModeSettings() async {
    final l10n = AppLocalizations.of(context)!;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.resetHardModeConfirmTitle),
        content: Text(l10n.resetHardModeConfirmMsg),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.btnCancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.btnResetConfirm, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() {
      _optBlind = false;
      _optNudist = false;
      _optDeaf = false;
      _optPauper = false;
      _optBones = true;
    });

    await _saveSetting('nh_opt_blind', false);
    await _saveSetting('nh_opt_nudist', false);
    await _saveSetting('nh_opt_deaf', false);
    await _saveSetting('nh_opt_pauper', false);
    await _saveSetting('nh_opt_bones', true);

    final defaultsHelper = DefaultsHelper();
    await defaultsHelper.syncFromPrefsToFile(widget.defaultsFilePath);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.resetHardModeSuccess)),
      );
    }
  }

  Widget _buildUrlCopyRow({
    String? label,
    required String url,
    required String copiedMessage,
    required String tooltipMessage,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () {
          Clipboard.setData(ClipboardData(text: url));
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(copiedMessage)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4.0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (label != null && label.isNotEmpty) ...[
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  url,
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.lightBlue.shade300,
                    decoration: TextDecoration.underline,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: tooltipMessage,
                child: Icon(
                  Icons.copy_rounded,
                  size: 16,
                  color: Colors.lightBlue.shade300,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCreditsSection() {
    final l10n = AppLocalizations.of(context)!;
    return _buildSectionCard(
      sectionKey: 'credits',
      child: ExpansionTile(
        controller: _getSectionController('credits'),
        leading: const Icon(Icons.info_outline, color: Colors.pinkAccent),
        title: Text(l10n.secCreditsTitle),
        children: _withDividers([
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _appVersion.isNotEmpty ? "DartHack $_appVersion" : "DartHack",
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.amberAccent),
                ),
                const SizedBox(height: 8),
                Text(l10n.creditsBody1),
                const SizedBox(height: 8),
                Text(l10n.creditsBody2),
                const SizedBox(height: 8),
                Text(
                  l10n.creditsSourceCode,
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white70),
                ),
                const SizedBox(height: 4),
                _buildUrlCopyRow(
                  label: "DartHack:",
                  url: "https://github.com/satokiyon/DartHack",
                  copiedMessage: l10n.creditsCopiedUrl,
                  tooltipMessage: l10n.tilesetTapToCopy,
                ),
                _buildUrlCopyRow(
                  label: "NetHackJP:",
                  url: "https://github.com/satokiyon/NetHackJP",
                  copiedMessage: l10n.creditsCopiedUrl,
                  tooltipMessage: l10n.tilesetTapToCopy,
                ),
                const SizedBox(height: 8),
                Text(l10n.creditsBody3),
                const SizedBox(height: 12),
                Text(
                  l10n.creditsContributors,
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white70),
                ),
                const SizedBox(height: 4),
                Text(l10n.creditsContributorList),
                const SizedBox(height: 12),
                Text(
                  l10n.creditsSupport,
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white70),
                ),
                const SizedBox(height: 4),
                _buildUrlCopyRow(
                  label: "Ko-fi:",
                  url: "https://ko-fi.com/satokiyon",
                  copiedMessage: l10n.creditsCopiedUrl,
                  tooltipMessage: l10n.tilesetTapToCopy,
                ),
                _buildUrlCopyRow(
                  label: "GitHub Sponsors:",
                  url: "https://github.com/sponsors/satokiyon",
                  copiedMessage: l10n.creditsCopiedUrl,
                  tooltipMessage: l10n.tilesetTapToCopy,
                ),
                const Divider(color: Colors.white24, height: 28),
                Text(
                  l10n.creditsSpoilersTitle,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.amberAccent),
                ),
                const SizedBox(height: 4),
                Text(l10n.creditsSpoilersDesc, style: const TextStyle(fontSize: 13, color: Colors.white70)),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.teal.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.tealAccent.withValues(alpha: 0.4), width: 0.8),
                  ),
                  child: Text(
                    l10n.creditsSpoilersLicense,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.tealAccent),
                  ),
                ),
                const SizedBox(height: 6),
                _buildUrlCopyRow(
                  label: l10n.creditsSpoilersEnLabel,
                  url: 'https://davidbau.github.io/nethack-companion/spoilers/',
                  copiedMessage: l10n.creditsSpoilersCopiedUrl,
                  tooltipMessage: l10n.tilesetTapToCopy,
                ),
                _buildUrlCopyRow(
                  label: l10n.creditsSpoilersJaLabel,
                  url: 'https://satokiyon.github.io/nethack-companion-jp/spoilers/index.jp.html',
                  copiedMessage: l10n.creditsSpoilersCopiedUrl,
                  tooltipMessage: l10n.tilesetTapToCopy,
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.music_note, color: Colors.amberAccent, size: 20),
                      label: Text(
                        l10n.soundCreditsButton,
                        style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.amberAccent),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () => SoundCreditsDialog.show(context),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.text_fields_rounded, color: Colors.amberAccent, size: 20),
                      label: Text(
                        l10n.fontCreditsButton,
                        style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.amberAccent),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () => FontCreditsDialog.show(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  String _getPanelDisplayName(int index, String rawName) {
    final l10n = AppLocalizations.of(context);
    final isJp = Localizations.localeOf(context).languageCode == 'ja';
    if (index == 0) {
      if (rawName.isEmpty || rawName == "標準" || rawName == "標準パネル" || rawName == "Default" || rawName == "Default Panel") {
        return l10n?.panelNameDefault ?? (isJp ? "標準" : "Default");
      }
    } else if (index == 1) {
      if (rawName.isEmpty || rawName == "戦闘" || rawName == "Combat") {
        return l10n?.panelNameCombat ?? (isJp ? "戦闘" : "Combat");
      }
    } else if (index == 2) {
      if (rawName.isEmpty || rawName == "道具" || rawName == "Items") {
        return l10n?.panelNameItems ?? (isJp ? "道具" : "Items");
      }
    } else if (index == 3) {
      if (rawName.isEmpty || rawName == "情報" || rawName == "Info") {
        return l10n?.panelNameInfo ?? (isJp ? "情報" : "Info");
      }
    } else {
      final defaultJp = "パネル ${index + 1}";
      final defaultEn = "Panel ${index + 1}";
      if (rawName.isEmpty || rawName == defaultJp || rawName == defaultEn) {
        return l10n?.panelNName((index + 1).toString()) ?? (isJp ? defaultJp : defaultEn);
      }
    }
    return rawName;
  }

  Widget _buildAutosaveSection() {
    final isJa = Localizations.localeOf(context).languageCode == 'ja';

    return _buildSectionCard(
      sectionKey: 'autosave',
      child: ExpansionTile(
        controller: _getSectionController('autosave'),
        leading: const Icon(Icons.save, color: Colors.lightBlueAccent),
        initiallyExpanded: false,
        title: Text(isJa ? '自動セーブ' : 'Autosave'),
        children: _withDividers([
          _SettingsSwitchTile(
            title: Text(isJa ? '自動セーブを有効化' : 'Enable Autosave'),
            subtitle: Text(isJa
                ? '階層移動時、および一定ターン毎に入力待ち状態で自動セーブします'
                : 'Autosave on level transition, and after set turns'),
            value: _autosaveEnabled,
            onChanged: (val) {
              setState(() => _autosaveEnabled = val);
              _saveSetting('autosave_enabled', val);
            },
          ),
          if (_autosaveEnabled)
            _buildDropdownSettingTile<int>(
              title: isJa ? '自動セーブのターン間隔' : 'Autosave Turn Interval',
              value: _autosaveInterval,
              items: [
                DropdownMenuItem(value: 20, child: Text(isJa ? '20 ターン毎' : 'Every 20 turns')),
                DropdownMenuItem(value: 50, child: Text(isJa ? '50 ターン毎 (推奨)' : 'Every 50 turns (Recommended)')),
                DropdownMenuItem(value: 100, child: Text(isJa ? '100 ターン毎' : 'Every 100 turns')),
                DropdownMenuItem(value: 0, child: Text(isJa ? 'ターン毎のセーブ無効（階層移動時のみ）' : 'Disabled (Level transition only)')),
              ],
              onChanged: (val) {
                if (val != null) {
                  setState(() => _autosaveInterval = val);
                  _saveSetting('autosave_interval', val);
                }
              },
            ),
        ]),
      ),
    );
  }

  KeyEventResult _onSettingsKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final isDown = event is KeyDownEvent;
    final key = event.logicalKey;

    // Escape: 前の画面へ戻る
    if (key == LogicalKeyboardKey.escape) {
      if (isDown) Navigator.maybePop(context);
      return KeyEventResult.handled;
    }

    // F1 / Alt-h: 操作ヘルプの表示（設定のON/OFFに関わらず常時有効）
    final isAlt = HardwareKeyboard.instance.isAltPressed;
    final isHelpKey = key == LogicalKeyboardKey.f1 ||
        (isAlt && key == LogicalKeyboardKey.keyH);
    if (isHelpKey) {
      if (isDown) {
        KeyboardHelpDialog.show(
          context,
          helpContext: KeyboardHelpContext.settings,
          isJapanese: Localizations.localeOf(context).languageCode == 'ja',
        );
      }
      return KeyEventResult.handled;
    }

    // PageDown
    if (key == LogicalKeyboardKey.pageDown) {
      if (_scrollController.hasClients) {
        final viewport = _scrollController.position.viewportDimension;
        final step = viewport > 0 ? viewport * 0.85 : 400.0;
        final next = (_scrollController.offset + step)
            .clamp(0.0, _scrollController.position.maxScrollExtent);
        _scrollController.animateTo(next,
            duration: const Duration(milliseconds: 150), curve: Curves.easeOut);
      }
      return KeyEventResult.handled;
    }

    // PageUp
    if (key == LogicalKeyboardKey.pageUp) {
      if (_scrollController.hasClients) {
        final viewport = _scrollController.position.viewportDimension;
        final step = viewport > 0 ? viewport * 0.85 : 400.0;
        final next = (_scrollController.offset - step)
            .clamp(0.0, _scrollController.position.maxScrollExtent);
        _scrollController.animateTo(next,
            duration: const Duration(milliseconds: 150), curve: Curves.easeOut);
      }
      return KeyEventResult.handled;
    }

    // Home: 先頭へ
    if (key == LogicalKeyboardKey.home) {
      if (isDown && _scrollController.hasClients) {
        _scrollController.animateTo(0.0,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
      return KeyEventResult.handled;
    }

    // End: 末尾へ
    if (key == LogicalKeyboardKey.end) {
      if (isDown && _scrollController.hasClients) {
        _scrollController.animateTo(_scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
      return KeyEventResult.handled;
    }

    // Tab キー (Tab / Shift+Tab) および上下カーソルキー (ArrowDown / ArrowUp)
    final isTab = key == LogicalKeyboardKey.tab;
    final isDownKey = key == LogicalKeyboardKey.arrowDown;
    final isUpKey = key == LogicalKeyboardKey.arrowUp;

    if (isTab || isDownKey || isUpKey) {
      if (!isDown) return KeyEventResult.handled;

      final isShift = HardwareKeyboard.instance.isShiftPressed;
      final isForward = isTab ? !isShift : isDownKey;

      final primaryFocus = FocusManager.instance.primaryFocus;
      final firstNode = _getSectionFocusNode(_sectionKeys.first);
      final lastNode = _getSectionFocusNode(_sectionKeys.last);
      final isBackFocused = _backButtonFocusNode.hasPrimaryFocus;
      final isFirstFocused = _isSectionHeaderFocused(firstNode);
      final isLastFocused = _isSectionHeaderFocused(lastNode);

      // 未選択状態: ルートFocusNodeにいるか、まだ具体的なコントロールにフォーカスがない
      final isUnfocused = primaryFocus == null ||
          primaryFocus == _rootFocusNode ||
          primaryFocus.context == null;

      if (isForward) {
        if (isUnfocused) {
          // 下カーソルまたは Tab: 一番上の項目が選択され、最上部へスクロール
          firstNode.requestFocus();
          _scrollToTop();
          return KeyEventResult.handled;
        } else if (isLastFocused && !_getSectionController(_sectionKeys.last).isExpanded) {
          // 一番下の項目（折りたたみ時）から順方向へ -> AppBar戻るボタンへループ
          _backButtonFocusNode.requestFocus();
          _scrollToTop();
          return KeyEventResult.handled;
        } else if (isBackFocused) {
          // AppBar戻るボタンから順方向へ -> 一番上の項目へ
          firstNode.requestFocus();
          _scrollToTop();
          return KeyEventResult.handled;
        } else {
          // カード見出しにフォーカスがある場合
          final currentSectionIndex =
              _sectionKeys.indexWhere((k) => _isSectionHeaderFocused(_getSectionFocusNode(k)));
          if (currentSectionIndex != -1) {
            final controller = _getSectionController(_sectionKeys[currentSectionIndex]);
            if (!controller.isExpanded) {
              // 折りたたまれている場合は子ツリーに入らず直接次のセクション（またはAppBar戻るボタン）へジャンプ
              if (currentSectionIndex < _sectionKeys.length - 1) {
                _getSectionFocusNode(_sectionKeys[currentSectionIndex + 1]).requestFocus();
                _ensureFocusedVisible();
                return KeyEventResult.handled;
              } else {
                _backButtonFocusNode.requestFocus();
                _scrollToTop();
                return KeyEventResult.handled;
              }
            }
          }

          // 通常の順送り
          final moved = primaryFocus.nextFocus();
          if (!moved) {
            // 末尾に達した場合は AppBar戻るボタンへループ
            _backButtonFocusNode.requestFocus();
            _scrollToTop();
          } else {
            // 展開中のカードの見出しから進んだ際、内部ヘッダーノードに止まった場合はもう1歩進めて最初の設定項目へ
            if (currentSectionIndex != -1) {
              final newFocus = FocusManager.instance.primaryFocus;
              final secNode = _getSectionFocusNode(_sectionKeys[currentSectionIndex]);
              if (newFocus != null && _isSectionHeaderFocused(secNode)) {
                newFocus.nextFocus();
              }
            }
            _ensureFocusedVisible();
          }
          return KeyEventResult.handled;
        }
      } else {
        // 逆方向 (ArrowUp または Shift+Tab)
        if (isUnfocused) {
          // 上カーソルまたは Shift+Tab: 一番下の項目が選択され、最下部へスクロール
          lastNode.requestFocus();
          _scrollToBottom();
          return KeyEventResult.handled;
        } else if (isFirstFocused) {
          // 一番上の項目から逆方向へ -> AppBar戻るボタンへ
          _backButtonFocusNode.requestFocus();
          _scrollToTop();
          return KeyEventResult.handled;
        } else if (isBackFocused) {
          // AppBar戻るボタンから逆方向へ -> 一番下の項目へループ
          lastNode.requestFocus();
          _scrollToBottom();
          return KeyEventResult.handled;
        } else {
          final currentSectionIndex =
              _sectionKeys.indexWhere((k) => _isSectionHeaderFocused(_getSectionFocusNode(k)));
          if (currentSectionIndex != -1) {
            // 見出しにフォーカスがある場合
            if (currentSectionIndex == 0) {
              // 一番上のセクションの見出しからは開閉状態に関わらず AppBar 戻るボタンへ
              _backButtonFocusNode.requestFocus();
              _scrollToTop();
              return KeyEventResult.handled;
            } else {
              final prevSectionKey = _sectionKeys[currentSectionIndex - 1];
              final prevController = _getSectionController(prevSectionKey);
              if (!prevController.isExpanded) {
                // 1つ前のカードが折りたたまれている場合は直接そのカードの見出しへジャンプ
                _getSectionFocusNode(prevSectionKey).requestFocus();
                _ensureFocusedVisible();
                return KeyEventResult.handled;
              }
            }
          }

          // 通常の逆送り
          final moved = primaryFocus.previousFocus();
          if (!moved) {
            // 先頭に達した場合は AppBar戻るボタンへ
            _backButtonFocusNode.requestFocus();
            _scrollToTop();
          } else {
            // 逆送り後にいずれかのセクションの内部ヘッダーに着地した場合は、正規の sectionFocusNode に補正
            final newFocus = FocusManager.instance.primaryFocus;
            if (newFocus != null) {
              final landedIndex =
                  _sectionKeys.indexWhere((k) => _isSectionHeaderFocused(_getSectionFocusNode(k)));
              if (landedIndex != -1) {
                final targetNode = _getSectionFocusNode(_sectionKeys[landedIndex]);
                if (!targetNode.hasPrimaryFocus) {
                  targetNode.requestFocus();
                }
              }
            }
            _ensureFocusedVisible();
          }
          return KeyEventResult.handled;
        }
      }
    }

    return KeyEventResult.ignored;
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(0.0,
          duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(_scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    }
  }

  void _ensureFocusedVisible() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final current = FocusManager.instance.primaryFocus;
      if (current != null && current.context != null && mounted) {
        Scrollable.ensureVisible(
          current.context!,
          alignment: 0.3,
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return _SettingsInteractionMode(
      notifier: _isKeyboardMode,
      child: Theme(
        data: theme.copyWith(
          focusColor: Colors.amberAccent.withValues(alpha: 0.25),
        ),
        child: Focus(
          focusNode: _rootFocusNode,
          autofocus: true,
          onKeyEvent: _onSettingsKeyEvent,
          child: FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: Scaffold(
              backgroundColor: const Color(0xFF121214),
              appBar: AppBar(
                title: Text(l10n.detailedSettings),
                backgroundColor: const Color(0xFF1A1A1E),
                leading: Focus(
                  focusNode: _backButtonFocusNode,
                  onKeyEvent: (node, event) {
                    if (event is KeyDownEvent &&
                        (event.logicalKey == LogicalKeyboardKey.enter ||
                         event.logicalKey == LogicalKeyboardKey.numpadEnter ||
                         event.logicalKey == LogicalKeyboardKey.space)) {
                      Navigator.maybePop(context);
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_backButtonFocusNode, _isKeyboardMode]),
                    builder: (context, child) {
                      final isFocused = _backButtonFocusNode.hasFocus && _isKeyboardMode.value;
                      return Container(
                        margin: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: isFocused ? Border.all(color: Colors.amberAccent, width: 2.5) : null,
                          boxShadow: isFocused
                              ? [
                                  BoxShadow(
                                    color: Colors.amberAccent.withValues(alpha: 0.8),
                                    blurRadius: 8,
                                    spreadRadius: 1,
                                  )
                                ]
                              : null,
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.arrow_back),
                          onPressed: () => Navigator.maybePop(context),
                          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                        ),
                      );
                    },
                  ),
                ),
              ),
            body: ListView(
              controller: _scrollController,
              padding: ResponsiveWindowLayout.computeCenteredListPadding(
                screenSize: MediaQuery.sizeOf(context),
                maxContentWidth: 760.0,
                fontScale: ResponsiveWindowLayout.effectiveUiFontScale(context),
              ),
              children: [
                _buildTilesetSection(), //タイル／シンボル設定
                _buildFontSection(), //フォント設定
                _buildScreenDisplaySection(), // 画面表示設定（画面モード・カメラ追従）
                _buildStatusSection(), // ステータス領域設定
                _buildMessageSection(),  // メッセージ領域設定
                _buildSoundSection(),    // サウンド設定
                const Divider(height: 1),   //区切り線
                _buildUILayoutSection(), // UI配置カスタマイズ
                _buildControllerSection(), //コントローラー設定
                _buildShortcutSection(), // ショートカットカスタマイズ
                _buildCmdPanelSection(), //コマンドパネル編集
                _buildKeyActionSection(), // 物理キーカスタムアクション
                const Divider(height: 1),   //区切り線
                _buildAutosaveSection(), // 自動セーブ設定
                _buildGameRulesSection(), //ゲームルール・プレイ設定
                _buildHardModeSection(), // ハードモード・縛りプレイ設定
                _buildAdvancedSection(), // 高度な設定
                _buildOtherSection(), // その他の設定
                const Divider(height: 1),   //区切り線
                _buildCreditsSection(),  // クレジット
                const SizedBox(height: 40),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
  Future<void> _savePanels() async {
    final prefs = await AppPrefs.getInstance();
    await prefs.setInt('panel_count', _panels.length);
    for (int i = 0; i < _panels.length; i++) {
      await prefs.setString('pName_$i', _panels[i]['name']);
      await prefs.setString('pCmdString_$i', _panels[i]['cmds']);
    }
    // 古い定義を消去
    for (int i = _panels.length; i < 20; i++) {
      await prefs.remove('pName_$i');
      await prefs.remove('pCmdString_$i');
    }
  }

  void _showResetPanelsConfirmDialog() {
    final l10n = AppLocalizations.of(context)!;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.resetAllPanelsConfirmTitle),
        content: Text(l10n.resetAllPanelsConfirmMsg),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.pop(ctx);
              setState(() {
                _panels.clear();
                for (final dp in NetHackCmdPanel.defaultPanels) {
                  _panels.add({
                    'name': dp['name'] ?? '',
                    'cmds': dp['cmds'] ?? '',
                  });
                }
              });
              await _savePanels();
            },
            child: Text(l10n.confirm),
          ),
        ],
      ),
    );
  }

  void _appendCmdToController(TextEditingController controller, String cmdToAppend) {
    final text = controller.text;
    final selection = controller.selection;
    if (selection.isValid && selection.start >= 0 && selection.end >= 0) {
      final before = text.substring(0, selection.start);
      final after = text.substring(selection.end);
      String insertText = cmdToAppend;
      if (before.isNotEmpty && !before.endsWith(' ')) {
        insertText = ' $insertText';
      }
      if (after.isNotEmpty && !after.startsWith(' ')) {
        insertText = '$insertText ';
      }
      final newText = before + insertText + after;
      controller.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(offset: selection.start + insertText.length),
      );
    } else {
      if (text.isEmpty) {
        controller.text = cmdToAppend;
      } else if (text.endsWith(' ')) {
        controller.text = '$text$cmdToAppend';
      } else {
        controller.text = '$text $cmdToAppend';
      }
      controller.selection = TextSelection.collapsed(offset: controller.text.length);
    }
  }

  void _editPanel(int index) {
    final l10n = AppLocalizations.of(context)!;
    final nameController = TextEditingController(text: _getPanelDisplayName(index, _panels[index]['name']));
    final cmdsController = TextEditingController(text: _panels[index]['cmds']);
    final cmdsFocusNode = FocusNode();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        title: Text(l10n.editPanelTitle((index + 1).toString())),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(labelText: l10n.panelNameLabel),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: cmdsController,
              focusNode: cmdsFocusNode,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: l10n.cmdListLabel,
                helperText: l10n.cmdListHelper,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ActionChip(
                  label: const Text('Enter'),
                  onPressed: () => _appendCmdToController(cmdsController, r'\n'),
                ),
                ActionChip(
                  label: const Text('Space'),
                  onPressed: () => _appendCmdToController(cmdsController, r'\s'),
                ),
                ActionChip(
                  label: const Text('Esc'),
                  onPressed: () => _appendCmdToController(cmdsController, r'\e'),
                ),
                ActionChip(
                  label: const Text('Ctrl (^)'),
                  onPressed: () => insertTextAtCursor(
                    cmdsController,
                    '^',
                    prependSpaceIfNeeded: true,
                    focusNode: cmdsFocusNode,
                  ),
                ),
                ActionChip(
                  label: const Text('Meta (M-)'),
                  onPressed: () => insertTextAtCursor(
                    cmdsController,
                    'M-',
                    prependSpaceIfNeeded: true,
                    focusNode: cmdsFocusNode,
                  ),
                ),
                ActionChip(
                  label: const Text('[kbd] / [pad]'),
                  onPressed: () => _appendCmdToController(cmdsController, '[kbd]'),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                _panels[index]['name'] = nameController.text.trim();
                _panels[index]['cmds'] = cmdsController.text.trim();
              });
              _savePanels();
              Navigator.pop(context);
            },
            child: Text(l10n.save),
          ),
        ],
      ),
    ).whenComplete(() {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        nameController.dispose();
        cmdsController.dispose();
        cmdsFocusNode.dispose();
      });
    });
  }

  Widget _buildCmdPanelSection() {
    final l10n = AppLocalizations.of(context)!;
    return _buildSectionCard(
      sectionKey: 'cmdPanel',
      child: ExpansionTile(
        controller: _getSectionController('cmdPanel'),
        leading: const Icon(Icons.dashboard_customize, color: Colors.indigoAccent),
        title: Text(l10n.secCmdPanelTitle),
        subtitle: Text(l10n.secCmdPanelSub),
        children: _withDividers([
          _SettingsSwitchTile(
            title: Text(l10n.showPanelNamesTitle),
            subtitle: Text(l10n.showPanelNamesSub),
            value: _showPanelNames,
            onChanged: (val) {
              setState(() => _showPanelNames = val);
              _saveSetting('show_panel_names', val);
            },
          ),
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _panels.length,
            itemBuilder: (context, index) {
              final panel = _panels[index];
              return ListTile(
                title: Text(_getPanelDisplayName(index, panel['name'])),
                subtitle: Text(
                  panel['cmds'].toString().isEmpty ? l10n.noButtons : panel['cmds'].toString(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.amber),
                      onPressed: () => _editPanel(index),
                    ),
                    if (_panels.length > 1)
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () {
                          setState(() {
                            _panels.removeAt(index);
                          });
                          _savePanels();
                        },
                      ),
                  ],
                ),
              );
            },
          ),
          ListTile(
            leading: Icon(
              Icons.add,
              color: _panels.length < 7 ? Colors.green : Colors.grey,
            ),
            title: Text(
              '${l10n.addNewPanel} (${_panels.length}/7)',
              style: TextStyle(
                color: _panels.length < 7 ? null : Colors.grey,
              ),
            ),
            onTap: () {
              if (_panels.length >= 7) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.maxPanelsReached)),
                );
                return;
              }
              setState(() {
                _panels.add({
                  'name': l10n.panelNName((_panels.length + 1).toString()),
                  'cmds': "e d r z Z q t f w x i",
                });
              });
              _savePanels();
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12, bottom: 8),
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.refresh, size: 18, color: Colors.orangeAccent),
                label: Text(l10n.resetAllPanels, style: const TextStyle(color: Colors.orangeAccent)),
                onPressed: _showResetPanelsConfirmDialog,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// 物理キーボードで左右キーで値変更、上下キーでフォーカス移動を行うための Slider ラッパー
class _SettingsSlider extends StatelessWidget {
  final Widget child;
  const _SettingsSlider({required this.child});

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        navigationMode: NavigationMode.directional,
      ),
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (node, event) {
          if (event is! KeyDownEvent) return KeyEventResult.ignored;
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            FocusManager.instance.primaryFocus?.nextFocus();
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            FocusManager.instance.primaryFocus?.previousFocus();
            return KeyEventResult.handled;
          }
          return KeyEventResult.ignored;
        },
        child: child,
      ),
    );
  }
}

/// 物理キーボードでフォーカス時に行全体をハイライトし、
/// Enter / Space でトグル、上下キーで前後の設定項目へフォーカス移動するスイッチ項目用ラッパー
class _SettingsSwitchTile extends StatefulWidget {
  final Widget title;
  final Widget? subtitle;
  final Widget? secondary;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const _SettingsSwitchTile({
    required this.title,
    this.subtitle,
    this.secondary,
    required this.value,
    this.onChanged,
  });

  @override
  State<_SettingsSwitchTile> createState() => _SettingsSwitchTileState();
}

class _SettingsSwitchTileState extends State<_SettingsSwitchTile> {
  final FocusNode _focusNode = FocusNode();
  final FocusNode _innerFocusNode = FocusNode(canRequestFocus: false, skipTraversal: true);
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _innerFocusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_hasFocus != _focusNode.hasFocus) {
      setState(() => _hasFocus = _focusNode.hasFocus);
    }
  }

  void _toggle() {
    if (widget.onChanged != null) {
      widget.onChanged!(!widget.value);
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    // Enter / Space: トグル切り替え
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter ||
        event.logicalKey == LogicalKeyboardKey.space) {
      _toggle();
      return KeyEventResult.handled;
    }

    // 上下キー: 前後の設定項目へフォーカス移動
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      FocusManager.instance.primaryFocus?.nextFocus();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      FocusManager.instance.primaryFocus?.previousFocus();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final bool showHighlight = _hasFocus && _SettingsInteractionMode.isKeyboard(context);

    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        color: showHighlight ? Colors.amberAccent.withValues(alpha: 0.25) : Colors.transparent,
        child: Material(
          color: Colors.transparent,
          child: SwitchListTile(
            focusNode: _innerFocusNode,
            secondary: widget.secondary,
            title: widget.title,
            subtitle: widget.subtitle,
            value: widget.value,
            onChanged: widget.onChanged,
          ),
        ),
      ),
    );
  }
}

/// 物理キーボードでフォーカス時に行全体の背景をハイライトする Slider 項目用ラッパー
class _SettingsSliderTile extends StatefulWidget {
  final Widget child;
  const _SettingsSliderTile({required this.child});

  @override
  State<_SettingsSliderTile> createState() => _SettingsSliderTileState();
}

class _SettingsSliderTileState extends State<_SettingsSliderTile> {
  bool _hasFocus = false;

  @override
  Widget build(BuildContext context) {
    final bool showHighlight = _hasFocus && _SettingsInteractionMode.isKeyboard(context);

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (has) {
        if (_hasFocus != has) {
          setState(() => _hasFocus = has);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        color: showHighlight ? Colors.amberAccent.withValues(alpha: 0.25) : Colors.transparent,
        child: widget.child,
      ),
    );
  }
}

/// 物理キーボードで左右キーで値変更、Enter/Spaceでダイアログ選択、
/// 上下キーでフォーカス移動、およびフォーカス時に背景ハイライトを行うプルダウン項目ラッパー
class _SettingsDropdownTile<T> extends StatefulWidget {
  final String title;
  final String? description;
  final Widget? leading;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? hintText;

  const _SettingsDropdownTile({
    required this.title,
    this.description,
    this.leading,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hintText,
  });

  @override
  State<_SettingsDropdownTile<T>> createState() => _SettingsDropdownTileState<T>();
}

class _SettingsDropdownTileState<T> extends State<_SettingsDropdownTile<T>> {
  final FocusNode _focusNode = FocusNode();
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_hasFocus != _focusNode.hasFocus) {
      setState(() => _hasFocus = _focusNode.hasFocus);
    }
  }

  void _stepValue(int step) {
    final onChanged = widget.onChanged;
    if (onChanged == null || widget.items.isEmpty) return;
    final currentIndex = widget.items.indexWhere((item) => item.value == widget.value);
    int newIndex;
    if (currentIndex == -1) {
      newIndex = 0;
    } else {
      newIndex = (currentIndex + step).clamp(0, widget.items.length - 1);
    }
    if (newIndex != currentIndex) {
      onChanged(widget.items[newIndex].value);
    }
  }

  Future<void> _openSelectionDialog() async {
    final onChanged = widget.onChanged;
    if (onChanged == null || widget.items.isEmpty) return;

    final selected = await showDialog<T>(
      context: context,
      builder: (dialogContext) {
        // 保存値と一致する最初のアイテムを検索。なければ先頭（0番目）を初期フォーカスに確定
        final selectedIndex = widget.items.indexWhere((item) => item.value == widget.value);
        final initialFocusIndex = (selectedIndex != -1) ? selectedIndex : 0;

        final screenHeight = MediaQuery.of(dialogContext).size.height;

        return FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: SimpleDialog(
            title: Text(widget.title),
            backgroundColor: const Color(0xFF1E1F24),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Colors.amberAccent, width: 1.5),
            ),
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: screenHeight * 0.7,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: widget.items.asMap().entries.map((entry) {
                      final index = entry.key;
                      final item = entry.value;
                      final isSelected = item.value == widget.value;
                      final shouldAutofocus = (index == initialFocusIndex);

                      return _DropdownDialogItem<T>(
                        item: item,
                        isSelected: isSelected,
                        autofocus: shouldAutofocus,
                        onSelect: () => Navigator.of(dialogContext).pop(item.value),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (selected != null && selected != widget.value) {
      onChanged(selected);
    }
    if (mounted) {
      if (_SettingsInteractionMode.isKeyboard(context)) {
        _focusNode.requestFocus();
      } else {
        _focusNode.unfocus();
      }
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    // 左右キーで直接選択肢を前後に切り替え
    if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _stepValue(-1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
      _stepValue(1);
      return KeyEventResult.handled;
    }

    // 上下キーはスライダーと同様に前後の設定項目へフォーカス移動
    if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
      FocusManager.instance.primaryFocus?.nextFocus();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      FocusManager.instance.primaryFocus?.previousFocus();
      return KeyEventResult.handled;
    }

    // Enter / Space: 選択肢一覧を展開して選択可能に
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter ||
        event.logicalKey == LogicalKeyboardKey.space) {
      _openSelectionDialog();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isNarrow = screenWidth < 600;
    final bool isEnabled = widget.onChanged != null;
    final bool showHighlight = _hasFocus && _SettingsInteractionMode.isKeyboard(context);

    final dropdownWidget = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      decoration: BoxDecoration(
        color: isEnabled ? const Color(0xFF262638) : const Color(0xFF1D1D29),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: showHighlight
              ? Colors.amberAccent
              : (isEnabled ? Colors.white24 : Colors.white12),
          width: showHighlight ? 1.5 : 1.0,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: widget.value,
          isExpanded: true,
          hint: widget.hintText != null
              ? Text(widget.hintText!, style: const TextStyle(fontSize: 13, color: Colors.white70))
              : null,
          dropdownColor: const Color(0xFF1E1E2C),
          style: TextStyle(
            fontSize: 13,
            color: isEnabled ? Colors.white : Colors.white38,
          ),
          icon: Icon(
            Icons.arrow_drop_down,
            color: !isEnabled
                ? Colors.white24
                : (showHighlight ? Colors.amberAccent : Colors.white70),
          ),
          items: widget.items,
          onChanged: isEnabled
              ? (val) {
                  widget.onChanged!(val);
                  if (!_SettingsInteractionMode.isKeyboard(context)) {
                    FocusManager.instance.primaryFocus?.unfocus();
                  }
                }
              : null,
        ),
      ),
    );

    Widget content;
    if (isNarrow) {
      content = Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (widget.leading != null) ...[widget.leading!, const SizedBox(width: 12)],
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                ),
              ],
            ),
            if (widget.description != null) ...[
              const SizedBox(height: 4),
              Text(
                widget.description!,
                style: const TextStyle(fontSize: 12, color: Colors.white60, height: 1.4),
              ),
            ],
            const SizedBox(height: 8),
            dropdownWidget,
          ],
        ),
      );
    } else {
      content = ListTile(
        leading: widget.leading,
        title: Text(widget.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        subtitle: widget.description != null
            ? Text(widget.description!, style: const TextStyle(fontSize: 12, color: Colors.white60, height: 1.3))
            : null,
        trailing: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: dropdownWidget,
        ),
      );
    }

    return Focus(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        color: showHighlight ? Colors.amberAccent.withValues(alpha: 0.25) : Colors.transparent,
        child: content,
      ),
    );
  }
}

/// プルダウン一覧ダイアログ内の選択肢行コンポーネント
/// キーボードフォーカス時に鮮やかなアンバー色で行全体をハイライトし、自動スクロール追従する
class _DropdownDialogItem<T> extends StatefulWidget {
  final DropdownMenuItem<T> item;
  final bool isSelected;
  final bool autofocus;
  final VoidCallback onSelect;

  const _DropdownDialogItem({
    required this.item,
    required this.isSelected,
    required this.autofocus,
    required this.onSelect,
  });

  @override
  State<_DropdownDialogItem<T>> createState() => _DropdownDialogItemState<T>();
}

class _DropdownDialogItemState<T> extends State<_DropdownDialogItem<T>> {
  final FocusNode _focusNode = FocusNode();
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_hasFocus != _focusNode.hasFocus) {
      setState(() => _hasFocus = _focusNode.hasFocus);
      if (_focusNode.hasFocus && mounted) {
        Scrollable.ensureVisible(
          context,
          alignment: 0.5,
          duration: const Duration(milliseconds: 100),
        );
      }
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    // Enter / Space で決定
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter ||
        event.logicalKey == LogicalKeyboardKey.space) {
      widget.onSelect();
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    // 背景ハイライトは「現在カーソルが合っている行（1行）」だけに限定
    final Color bgColor = _hasFocus
        ? Colors.amberAccent.withValues(alpha: 0.35)
        : Colors.transparent;

    return Focus(
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      onKeyEvent: _handleKeyEvent,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 100),
        color: bgColor,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            canRequestFocus: false,
            onTap: widget.onSelect,
            child: ListTile(
              leading: widget.isSelected
                  ? const Icon(Icons.check_circle, color: Colors.amberAccent)
                  : const Icon(Icons.radio_button_unchecked, color: Colors.white54),
              title: DefaultTextStyle(
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.white,
                  fontWeight: widget.isSelected ? FontWeight.bold : FontWeight.normal,
                ),
                child: widget.item.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
