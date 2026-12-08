// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'DartHack';

  @override
  String get selectLanguage => 'Select Language';

  @override
  String get japanese => '日本語 (Japanese)';

  @override
  String get english => 'English';

  @override
  String get startGame => 'Start Game';

  @override
  String get settings => 'Settings';

  @override
  String get guidebookTooltip => 'Guidebook';

  @override
  String get settingsTooltip => 'Game Settings';

  @override
  String get preparingAssets => 'Preparing assets...';

  @override
  String get startAdventure => 'Start Adventure';

  @override
  String get drawerTitle => 'DartHack Menu';

  @override
  String get menuExtCmds => 'Extended Commands';

  @override
  String get menuGuidebook => 'Guidebook';

  @override
  String get menuSettings => 'Game Settings';

  @override
  String get menuFullMap => 'Full Map View';

  @override
  String get menuMsgHistory => 'Message History';

  @override
  String get menuSaveQuit => 'Save & Exit';

  @override
  String get menuQuitWithoutSave => 'Quit without Saving';

  @override
  String get confirmQuitTitle => 'Quit without Saving';

  @override
  String get confirmQuitMsg =>
      'Current progress will not be saved. Are you sure you want to quit?';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get confirmTitle => 'Confirm';

  @override
  String get history => 'History';

  @override
  String get quit => 'Quit';

  @override
  String get scoreboard => 'Scoreboard';

  @override
  String get readGuidebook => 'Read Guidebook';

  @override
  String get showHelp => 'Show Help (?)';

  @override
  String get dbSearch => 'Database Search (/?)';

  @override
  String get gameOptions => 'Game Options (O)';

  @override
  String get showFullMap => 'Show Full Map (M-z)';

  @override
  String get hideKeyboard => 'Hide Controls';

  @override
  String get showKeyboard => 'Show Controls';

  @override
  String get openSettings => 'Open Game Settings';

  @override
  String get secStatusTitle => 'Status Area Settings';

  @override
  String get secStatusSub => 'Configure status bar display on game screen';

  @override
  String get secScreenTitle => 'Screen Display Settings';

  @override
  String get secScreenSub => 'Configure screen mode and camera follow settings';

  @override
  String get screenMode => 'Screen Mode';

  @override
  String get screenModeNormal => 'Normal';

  @override
  String get screenModeImmersive => 'Immersive';

  @override
  String get statusDisplayMode => 'Status Area Mode';

  @override
  String get statusModeAuto => 'Auto Shrink Fit';

  @override
  String get statusModeVariable => 'Variable Height';

  @override
  String get secTilesetTitle => 'Tileset & Symbol Settings';

  @override
  String get useTiles => 'Use Tile Graphics';

  @override
  String get useTilesSub => 'If disabled, ASCII text map is used';

  @override
  String get tilesetSelect => 'Select Tileset';

  @override
  String get secControllerTitle => 'Controller Settings';

  @override
  String get controllerMode => 'Controller Mode';

  @override
  String get modePad => 'Virtual Pad (D-Pad)';

  @override
  String get modeKeyboard => 'Full Keyboard';

  @override
  String get layoutPattern => 'Layout Pattern';

  @override
  String get layoutPattern1 => 'Pattern 1';

  @override
  String get layoutPattern2 => 'Pattern 2';

  @override
  String get swapPadSide => 'Swap Left/Right Pads';

  @override
  String get swapPadSideSub => 'Swap positions of D-Pad and Shortcut Pad';

  @override
  String get dpadScale => 'D-Pad Scale';

  @override
  String get shortcutPadScale => 'Shortcut Pad Scale';

  @override
  String get cmdPanelScale => 'Command Panel Scale';

  @override
  String get padOpacity => 'Controller Opacity';

  @override
  String get dpadLongPressMode => 'D-Pad Long Press Action';

  @override
  String get mapTapTravelMode => 'Map Tap Travel Mode';

  @override
  String get tapModeAlways => 'Always (1-tap travel)';

  @override
  String get tapModeDouble => 'Double Tap Only';

  @override
  String get tapModeOff => 'Disabled';

  @override
  String get secMsgTitle => 'Message Area Settings';

  @override
  String get msgLineCount => 'Display Line Count';

  @override
  String get msgOpacity => 'Background Opacity';

  @override
  String get msgFontSize => 'Font Size';

  @override
  String get secKeyTitle => 'Physical Key Assignments';

  @override
  String get keyVolUp => 'Volume Up Key';

  @override
  String get keyVolDown => 'Volume Down Key';

  @override
  String get keyBack => 'Back Key / Gesture';

  @override
  String get keyActionNone => 'None';

  @override
  String get keyActionEsc => 'Cancel (ESC)';

  @override
  String get keyActionSpace => 'Confirm/Next (Space)';

  @override
  String get keyActionMenu => 'Show Menu';

  @override
  String get secShortcutTitle => 'Edit Shortcuts';

  @override
  String get secCmdPanelTitle => 'Edit Command Panel';

  @override
  String get secDefaultsTitle => 'Edit defaults.nh Directly';

  @override
  String get secDefaultsSub => 'Edit NetHack configuration file in text editor';

  @override
  String get secGameOptTitle => 'Game Options (defaults.nh)';

  @override
  String get optTutorial => 'Tutorial Mode';

  @override
  String get optAutopickup => 'Auto Pickup (autopickup)';

  @override
  String get optPickupTypes => 'Auto Pickup Types';

  @override
  String get optTime => 'Show Elapsed Turns (time)';

  @override
  String get optShowexp => 'Show Exp Points (showexp)';

  @override
  String get optPriceQuotes => 'Price Quotes (price_quotes)';

  @override
  String get optHitpointbar => 'Hitpoint Bar (hitpointbar)';

  @override
  String get optHiliteStatus => 'Highlight Status (hilite_status)';

  @override
  String get optMenucolor => 'Menu Color (menucolor)';

  @override
  String get optCmdassist => 'Command Assist (cmdassist)';

  @override
  String get optSafeWait => 'Safe Wait Near Enemies (safe_wait)';

  @override
  String get optAutoquiver => 'Auto Quiver Ammo (autoquiver)';

  @override
  String get optName => 'Player Name (name)';

  @override
  String get optDogname => 'Dog Name (dogname)';

  @override
  String get optCatname => 'Cat Name (catname)';

  @override
  String get optHorsename => 'Horse Name (horsename)';

  @override
  String get optFruit => 'Fruit Name (fruit)';

  @override
  String get resetDefaults => 'Reset All Settings to Defaults';

  @override
  String get resetDefaultsConfirm => 'Reset all settings to default values?';

  @override
  String get ok => 'OK';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String get close => 'Close';

  @override
  String get search => 'Search';

  @override
  String get clear => 'Clear';

  @override
  String get enterNamePrompt => 'Enter player name';

  @override
  String get enterTextPrompt => 'Enter text';

  @override
  String get selectQuantity => 'Select Quantity';

  @override
  String get all => 'All';

  @override
  String get count => 'Count';

  @override
  String get guidebookTitle => 'NetHack Guidebook';

  @override
  String get fullMapTitle => 'Dungeon Full Map';

  @override
  String get msgHistoryTitle => 'Message History';

  @override
  String get tombstoneRIP => 'Rest In Peace';

  @override
  String get keyboardTitle => 'NetHack Keyboard';

  @override
  String get dpadNormal => 'Normal Move';

  @override
  String get dpadUpper => 'Run (Shift)';

  @override
  String get dpadGLower => 'Go To (g)';

  @override
  String get dpadGUpper => 'Run Go To (G)';

  @override
  String get dpadCtrl => 'Control (Ctrl)';

  @override
  String get dpadMCmd => 'Meta (Alt)';

  @override
  String get dpadFCmd => 'Fight (F)';

  @override
  String get whoAreYou => 'Who are you?';

  @override
  String get savedGames => 'Saved games:';

  @override
  String get playMode => 'Play mode:';

  @override
  String get playModeNormal => 'Normal';

  @override
  String get playModeExplore => 'Explore';

  @override
  String get playModeWizard => 'Wizard';

  @override
  String get modeDescNormal =>
      '🏆 Standard gameplay. If you die, your game ends (perma-death). For beginners or practice, \'Explore\' mode is recommended.';

  @override
  String get modeDescExplore =>
      '🔍 Practice mode. You can choose to resurrect upon death. High scores are not saved.';

  @override
  String get modeDescWizard =>
      '🧙 Debug and testing mode with wizard commands. Name is fixed to \"wizard\".';

  @override
  String bytesCount(Object count, Object max) {
    return '$count / $max bytes';
  }

  @override
  String nameTooLong(Object max) {
    return 'Name is too long. Maximum $max bytes allowed.';
  }

  @override
  String get enterText => 'Enter text';

  @override
  String get selectExtCmd => 'Extended commands:';

  @override
  String get filterCmds => 'Filter commands...';

  @override
  String get selectAll => '.:Select All';

  @override
  String get deselectAll => '-:Deselect All';

  @override
  String get invertAll => '@:Invert All';

  @override
  String get howMany => 'How many?';

  @override
  String get runHighlights => '【Run Highlights】';

  @override
  String get recallingMemories => 'Recalling dungeon memories...';

  @override
  String get none => 'None';

  @override
  String entriesCount(Object count) {
    return '$count entries';
  }

  @override
  String get noMsgHistory => 'No message history.';

  @override
  String get fullLevelMap => 'Full level map';

  @override
  String get pinchToZoom => 'Pinch to zoom in / out';

  @override
  String get fullMapHint => 'Pinch to zoom • Long-press to jump camera';

  @override
  String editShortcutTitle(Object name) {
    return 'Edit $name';
  }

  @override
  String get shortcutHint => 'e.g. i, d, #terrain, #herecmdmenu, etc.';

  @override
  String get shortcutHelper =>
      'Commands starting with # are sent as extended commands.';

  @override
  String get searchCmdOrDesc => 'Search by command or description...';

  @override
  String get noCmdFound => 'No matching commands found.';

  @override
  String get detailedSettings => 'Game Settings';

  @override
  String get secUILayoutTitle => 'UI Layout Customization';

  @override
  String get secUILayoutSub => 'Select screen layout patterns';

  @override
  String get layoutPatternLabel => 'Layout Pattern';

  @override
  String get layoutPatternDesc1 => 'Status/Msg: Top / D-Pad/Shortcuts: Bottom';

  @override
  String get layoutPatternDesc2 => 'Status/Msg: Bottom / D-Pad/Shortcuts: Top';

  @override
  String get swapPadSideTitle => 'Swap D-Pad and Shortcut Pad';

  @override
  String get swapPadSideDesc =>
      'Places D-Pad on the right and Shortcut buttons on the left';

  @override
  String get menuButtonPos => 'Translucent Menu Button Position';

  @override
  String get mapButtonPos => 'Translucent Map Button Position';

  @override
  String get hideWithControlsGroupTitle => 'Hide With Controls Settings';

  @override
  String get hideWithControlsGroupDesc =>
      'Select UI elements to also hide when controls are hidden';

  @override
  String get hideMsgWithControlsTitle => 'Hide Message Area';

  @override
  String get hideMsgWithControlsDesc =>
      'Also hide the message area when controls are hidden';

  @override
  String get hideMapBtnWithControlsTitle => 'Hide Full Map Button';

  @override
  String get hideMapBtnWithControlsDesc =>
      'Also hide the full map button when controls are hidden';

  @override
  String get hideMenuBtnWithControlsTitle => 'Hide Menu Button';

  @override
  String get hideMenuBtnWithControlsDesc =>
      'Also hide the semi-transparent menu button when controls are hidden';

  @override
  String get hideMenuBtnNotice =>
      'Note: Even if the menu button is hidden, you can always open the drawer menu by swiping from the screen edge or using the Back gesture/button.';

  @override
  String get hideMenuBtnConfirmTitle => 'About Hiding Menu Button';

  @override
  String get hideMenuBtnConfirmMsg =>
      'Hiding the menu button removes it from the screen.\nTo open the drawer menu, swipe from the screen edge or tap \'Open Menu\' in the Back gesture dialog.\n\nEnable this setting?';

  @override
  String get openMenu => 'Open Menu';

  @override
  String get posTopLeft => 'Top Left';

  @override
  String get posTopRight => 'Top Right';

  @override
  String get posLeftEdge => 'Left Edge (Center)';

  @override
  String get posRightEdge => 'Right Edge (Center)';

  @override
  String get posBottomLeft => 'Bottom Left';

  @override
  String get posBottomRight => 'Bottom Right';

  @override
  String get posTop => 'Top';

  @override
  String get posBottom => 'Bottom';

  @override
  String get posLeft => 'Left Side (Swipeable)';

  @override
  String get posRight => 'Right Side (Swipeable)';

  @override
  String get padOpacityTitle => 'Button Opacity';

  @override
  String get dpadScaleTitle => 'D-Pad Scale Multiplier';

  @override
  String get dpadScaleLabel => 'D-Pad';

  @override
  String get dpadLongPressTitle => 'D-Pad Long Press Move Mode';

  @override
  String get dpadModeNormal => 'Normal: 1-step move';

  @override
  String get dpadModeUpper => 'Uppercase: Dash to obstacle';

  @override
  String get dpadModeGLower => 'g: Move until discovery';

  @override
  String get dpadModeGUpper => 'G: Move until discovery (ignore forks)';

  @override
  String get dpadModeCtrl => '^(Ctrl): Straight run (ignore forks)';

  @override
  String get dpadModeMCmd => 'm: Move without picking items';

  @override
  String get dpadModeFCmd => 'F: Force fight';

  @override
  String get mapTapTravelTitle => 'Action on Far Tap';

  @override
  String get mapTapTravelSub => 'Left-click also follows this tap setting.';

  @override
  String get mapTapMenu => 'Show Menu (Travel / Look)';

  @override
  String get mapTapAlways => 'Immediate Travel (Always)';

  @override
  String get mapTapAfterScroll => 'Immediate Travel (After Scroll/Zoom)';

  @override
  String get mapTapDisabled => 'Disabled';

  @override
  String get mouseSettingsHeader => 'Mouse Actions (When Mouse Connected)';

  @override
  String get mouseRightClickTitle => 'Right-Click Action';

  @override
  String get mouseMiddleClickTitle => 'Middle-Click Action';

  @override
  String get mouseWheelTitle => 'Mouse Wheel Action';

  @override
  String get mouseBtnMenu => 'Show Menu (All Tiles)';

  @override
  String get mouseBtnSmart => 'Smart Move (Safe / Default Tap)';

  @override
  String get mouseBtnAction => 'Direct Action (Immediate / No Confirm)';

  @override
  String get mouseBtnDisabled => 'Disabled';

  @override
  String get mouseWheelZoom => 'Zoom Map';

  @override
  String get mouseWheelScroll => 'Scroll Map';

  @override
  String get mouseWheelDisabled => 'Disabled';

  @override
  String get shortcutPadScaleTitle => 'Shortcut Pad Scale Multiplier';

  @override
  String get shortcutPadScaleLabel => 'Shortcuts';

  @override
  String get cmdPanelScaleTitle => 'Command Panel Scale Multiplier';

  @override
  String get cmdPanelScaleLabel => 'Command Panel';

  @override
  String get drawerPosTitle => 'Menu (Drawer) Position';

  @override
  String appliedScale(Object scale) {
    return 'Applied scale: $scale';
  }

  @override
  String get autoAdjustedScreen => '⚠ Auto-adjusted by screen width';

  @override
  String get secMsgSub => 'Line count, opacity, font size for message area';

  @override
  String msgLineCountLabel(Object count) {
    return 'Current: $count lines (shows latest $count lines)';
  }

  @override
  String msgOpacityLabel(Object percent) {
    return 'Current: $percent% (0% = transparent / 100% = opaque)';
  }

  @override
  String msgFontSizeLabel(Object size) {
    return 'Current: $size pt';
  }

  @override
  String get preview => 'Preview';

  @override
  String get msgSampleText => 'Sample message text.\nWelcome to NetHackJP!';

  @override
  String get secKeySub => 'Assign game commands to volume keys or back gesture';

  @override
  String get keyVolUpTitle => 'Volume Up Key';

  @override
  String get keyVolDownTitle => 'Volume Down Key';

  @override
  String get keyBackTitle => 'Back Button';

  @override
  String get volActNone => 'None (Normal Volume Change)';

  @override
  String get volActEnter => 'Confirm (Enter)';

  @override
  String get volActSpace => 'Space';

  @override
  String get volActEsc => 'Escape (Esc)';

  @override
  String get volActInv => 'Inventory (i)';

  @override
  String get volActSearch => 'Search Surroundings (s)';

  @override
  String get volActRedraw => 'Redraw Screen (^R)';

  @override
  String get backActNone => 'None (Close App Normally)';

  @override
  String get backActEsc => 'Escape (Esc / Close Dialog)';

  @override
  String get backActInv => 'Inventory (i)';

  @override
  String get backActSearch => 'Search Surroundings (s)';

  @override
  String get backActWait => 'Wait (.)';

  @override
  String get backActSave => 'Save and Quit (S)';

  @override
  String get secShortcutSub => 'Configure key assignments for 3x3 Shortcut Pad';

  @override
  String get shortcutNotSet => '(Not Set)';

  @override
  String shortcutLabelFormat(Object index, Object position) {
    return '$position Button ($index)';
  }

  @override
  String get shortcutBtnTL => 'Top-Left';

  @override
  String get shortcutBtnTC => 'Top-Center';

  @override
  String get shortcutBtnTR => 'Top-Right';

  @override
  String get shortcutBtnML => 'Mid-Left';

  @override
  String get shortcutBtnMC => 'Mid-Center';

  @override
  String get shortcutBtnMR => 'Mid-Right';

  @override
  String get shortcutBtnBL => 'Bottom-Left';

  @override
  String get shortcutBtnBC => 'Bottom-Center';

  @override
  String get shortcutBtnBR => 'Bottom-Right';

  @override
  String get secCmdPanelSub =>
      'Manage swipeable command button panels at bottom';

  @override
  String get showPanelNamesTitle => 'Show Panel Names';

  @override
  String get showPanelNamesSub =>
      'Show name badges at the left of each panel row';

  @override
  String get noButtons => '(No buttons)';

  @override
  String get addNewPanel => 'Add New Command Panel';

  @override
  String editPanelTitle(Object index) {
    return 'Edit Panel $index';
  }

  @override
  String get panelNameLabel => 'Panel Name';

  @override
  String get cmdListLabel => 'Button Command List';

  @override
  String get cmdListHelper => 'Enter commands separated by spaces';

  @override
  String get defaultPanelName => 'Default';

  @override
  String get panelNameDefault => 'Default';

  @override
  String get panelNameCombat => 'Combat';

  @override
  String get panelNameItems => 'Items';

  @override
  String get panelNameInfo => 'Info';

  @override
  String panelNName(Object index) {
    return 'Panel $index';
  }

  @override
  String get buttonDisplayModeTitle => 'Button Display Mode';

  @override
  String get buttonDisplayModeSub =>
      'Configure display text for command panels and shortcuts';

  @override
  String get btnDisplayModeLabel => 'Show Labels';

  @override
  String get btnDisplayModeCmd => 'Show Commands';

  @override
  String get maxPanelsReached => 'Maximum of 7 command panels reached';

  @override
  String get resetAllPanels => 'Reset Panels to Default';

  @override
  String get resetAllPanelsConfirmTitle => 'Reset Command Panels';

  @override
  String get resetAllPanelsConfirmMsg =>
      'Reset all command panels to the default configuration (4 specialized panels)? Your current customizations will be lost.';

  @override
  String get resetAllShortcuts => 'Reset Shortcuts to Default';

  @override
  String get resetAllShortcutsConfirmTitle => 'Reset Shortcuts';

  @override
  String get resetAllShortcutsConfirmMsg =>
      'Reset all shortcuts to the default configuration (9 frequent buttons)? Your current customizations will be lost.';

  @override
  String get btnLabelHelperDefault =>
      'Leave empty to use default label or command name';

  @override
  String get btnLabelHelperCommand => 'Leave empty to use command name';

  @override
  String get secGameRulesTitle => 'Game Rules & Options (defaults.nh)';

  @override
  String get secGameRulesSub =>
      'Configure game engine options (*Requires starting a new game)';

  @override
  String get tutorialModeTitle => 'Tutorial Mode';

  @override
  String get tutorialModeSub => 'Configure tutorial prompts at game start';

  @override
  String get tutorialAsk => 'Ask Every Time\n (Default)';

  @override
  String get tutorialAlways => 'Always Start\n (OPTIONS=tutorial)';

  @override
  String get tutorialNever => 'Always Normal Play\n (OPTIONS=!tutorial)';

  @override
  String get numberPadTitle => 'Numpad Movement (number_pad)';

  @override
  String get numberPadSub => 'Configure numpad (1-9) movement and layout';

  @override
  String get numPadOff => 'OFF (!number_pad)';

  @override
  String get numPadStandard => '1: Standard Numpad';

  @override
  String get numPadPCHack => '2: PC Hack Compatible';

  @override
  String get numPadPhone => '3: Phone Layout';

  @override
  String get numPadPhonePCHack => '4: Phone + PC Hack';

  @override
  String get numPadGerman => '-1: German Layout';

  @override
  String get runmodeTitle => 'Run Mode (runmode)';

  @override
  String get runmodeSub =>
      'Controls map update frequency during running or multi-step travel';

  @override
  String get runmodeWalk => 'walk (every step)';

  @override
  String get runmodeRun => 'run (every 7 steps)';

  @override
  String get runmodeCrawl => 'crawl (slow step)';

  @override
  String get runmodeTeleport => 'teleport (at destination)';

  @override
  String get autopickupSub => 'Automatically pick up items underfoot';

  @override
  String get pickupTypesTitle => 'Auto Pickup Item Types (pickup_types)';

  @override
  String get pickupTypesAll => 'Pick up all';

  @override
  String pickupTypesSymbols(Object symbols) {
    return 'Target symbols: $symbols';
  }

  @override
  String get pickupTypesDisabledNote =>
      '*Only active when auto pickup is enabled';

  @override
  String get timeSub => 'Display turn counter in status bar';

  @override
  String get showexpSub => 'Display experience points in status bar';

  @override
  String get priceQuotesSub =>
      'Display price information on unidentified items';

  @override
  String get hitpointbarSub =>
      'Displays a gauge showing current HP percentage behind the character name and role';

  @override
  String get hiliteStatusSub => 'Highlight HP and status changes with colors';

  @override
  String get menucolorSub => 'Colorize items in inventory and dialogs';

  @override
  String get cmdassistSub =>
      'Show helpful hints on direction or command input errors';

  @override
  String get safeWaitSub =>
      'Prevent accidental waiting (.) or searching (s) next to hostile monsters';

  @override
  String get autoquiverSub =>
      'Automatically ready appropriate ammo when firing (f) with an empty quiver';

  @override
  String get nameSub => 'Default Player Name (name)';

  @override
  String get dognameSub => 'Dog Name (dogname)';

  @override
  String get catnameSub => 'Cat Name (catname)';

  @override
  String get horsenameSub => 'Horse Name (horsename)';

  @override
  String get fruitSub => 'Fruit Name (fruit)';

  @override
  String get defaultUnspecified => 'Default (Unspecified)';

  @override
  String get defaultSlimeMold => 'Default (slime mold)';

  @override
  String get pickupTypesDialogTitle => 'Auto-Pickup Items';

  @override
  String get directInputLabel => 'Direct Input (Symbol List)';

  @override
  String get directInputHint => 'e.g. \$\"=/!?+';

  @override
  String get directInputHelper => 'Enter symbols for items you want to pick up';

  @override
  String get toggleFromOptions => 'Or toggle from options:';

  @override
  String get save => 'Save';

  @override
  String nameTooLongMaxBytes(Object maxBytes) {
    return 'Name is too long. Please use $maxBytes bytes or less.';
  }

  @override
  String textTooLongMaxBytes(Object maxBytes) {
    return 'Text is too long. Please use $maxBytes bytes or less.';
  }

  @override
  String get hintEmptyDefault => 'Leave blank for default';

  @override
  String get itemGold => 'Gold (\$)';

  @override
  String get itemAmulet => 'Amulet (\")';

  @override
  String get itemArmor => 'Armor ([)';

  @override
  String get itemFood => 'Food (%)';

  @override
  String get itemScroll => 'Scroll (?)';

  @override
  String get itemSpellbook => 'Spellbook (+)';

  @override
  String get itemWand => 'Wand (/)';

  @override
  String get itemRing => 'Ring (=)';

  @override
  String get itemPotion => 'Potion (!)';

  @override
  String get itemTool => 'Tool (()';

  @override
  String get itemGem => 'Gem (*)';

  @override
  String get itemBall => 'Ammo/Component (0)';

  @override
  String get itemWeapon => 'Weapon ()';

  @override
  String get itemOther => 'Other (_)';

  @override
  String get secAdvancedTitle => 'Advanced Settings';

  @override
  String get secOtherTitle => 'Other Settings';

  @override
  String get tombstoneModeTitle => 'Death Tombstone Display Mode';

  @override
  String get tombstoneModeImage => 'Image Display';

  @override
  String get tombstoneModeText => 'Text Display';

  @override
  String get manualEditDefaults => 'Edit defaults.nh manually';

  @override
  String get manualEditDefaultsSub =>
      'Edit detailed game configuration file directly (*Requires starting a new game)';

  @override
  String get exportSettings => 'Export Settings';

  @override
  String get exportSettingsSub =>
      'Copy current settings as JSON string to clipboard';

  @override
  String get importSettings => 'Import Settings';

  @override
  String get importSettingsSub =>
      'Import and apply settings JSON from clipboard';

  @override
  String get copiedJsonSuccess => 'Copied settings JSON to clipboard.';

  @override
  String get noTextInClipboard => 'No text found in clipboard.';

  @override
  String get importedSuccess => 'Settings imported successfully.';

  @override
  String get importErrorTitle => 'Import Error';

  @override
  String importErrorMsg(Object error) {
    return 'Import failed. Invalid JSON format.\n$error';
  }

  @override
  String get secCreditsTitle => 'Credits';

  @override
  String get creditsBody1 =>
      'DartHack is a Flutter/Dart implementation of NetHack\'s user interface, designed to provide a better gameplay experience on mobile devices. This application uses the original NetHack game core, but is not affiliated with The NetHack DevTeam.';

  @override
  String get creditsBody2 =>
      'Distributed under the NetHack General Public License (NGPL).';

  @override
  String get creditsSourceCode => 'Source code available at:';

  @override
  String get creditsCopiedUrl => 'URL copied to clipboard';

  @override
  String get creditsBody3 =>
      'Part of the UI design is inspired by gurrhack\'s ForkFront.';

  @override
  String get creditsContributors => 'Contributors:';

  @override
  String get creditsContributorList =>
      '• @satokiyon\n• assisted by Gemini via Google Antigravity';

  @override
  String get creditsSupport => 'Support the Developer:';

  @override
  String get soundCreditsButton => 'BGM & Sound Effects';

  @override
  String get soundCreditsDialogTitle => 'BGM & Sound Effects Credits';

  @override
  String get soundCreditsDialogDesc =>
      'List of sources and licenses for BGM and sound effects used in DartHack.';

  @override
  String soundCreditsAuthor(Object name) {
    return 'Author: $name';
  }

  @override
  String soundCreditsItemsCount(Object count) {
    return '$count items';
  }

  @override
  String get soundCreditsCopiedUrl => 'URL copied to clipboard';

  @override
  String soundCreditsBgmList(Object count) {
    return 'BGM Tracks ($count)';
  }

  @override
  String get soundCreditsPlay => 'Play';

  @override
  String get soundCreditsStop => 'Stop';

  @override
  String get fontCreditsButton => 'Fonts';

  @override
  String get fontCreditsDialogTitle => 'Font Licenses & Credits';

  @override
  String get fontCreditsDialogDesc =>
      'List of authors and licenses for fonts bundled with DartHack.';

  @override
  String fontCreditsAuthor(String name) {
    return 'Author / Copyright: $name';
  }

  @override
  String fontCreditsLicense(String license) {
    return 'License: $license';
  }

  @override
  String get fontCreditsCopiedUrl => 'URL copied to clipboard';

  @override
  String get editDefaultsTitle => 'Edit defaults.nh';

  @override
  String get saveTooltip => 'Save';

  @override
  String get defaultsSaved => 'defaults.nh saved.';

  @override
  String get saveErrorTitle => 'Save Error';

  @override
  String saveErrorMsg(Object error) {
    return 'Failed to save file.\n$error';
  }

  @override
  String get discardChangesTitle => 'Discard Changes';

  @override
  String get discardChangesMsg => 'Unsaved changes. Discard and go back?';

  @override
  String get discard => 'Discard';

  @override
  String get defaultsNotFound => 'defaults.nh not found.';

  @override
  String fileReadError(Object error) {
    return 'File read error: $error';
  }

  @override
  String get defaultsEditNotice =>
      '*Editing defaults.nh requires starting a new game to take effect';

  @override
  String get enterOptionHint => 'Enter options here...';

  @override
  String selectedCountLabel(Object selectedCount, Object maxCount) {
    return ' ($selectedCount selected / $maxCount)';
  }

  @override
  String get resetAppSettingsTitle => 'Reset UI & Control Settings';

  @override
  String get resetAppSettingsSub =>
      'Reset UI layout, pads, message lines, and key bindings to default';

  @override
  String get resetAppSettingsConfirm =>
      'Are you sure you want to reset all UI & control settings to default?';

  @override
  String get resetDefaultsFileTitle => 'Reset defaults.nh to Default File';

  @override
  String get resetDefaultsFileSub =>
      'Overwrite defaults.nh file with the initial asset template';

  @override
  String get resetDefaultsFileConfirm =>
      'Are you sure you want to reset defaults.nh to its initial state? Custom settings will be overwritten.';

  @override
  String get resetAppSettingsSuccess =>
      'UI & control settings reset to defaults.';

  @override
  String get resetDefaultsFileSuccess => 'defaults.nh reset to default file.';

  @override
  String get btnResetConfirm => 'Reset';

  @override
  String get btnCancel => 'Cancel';

  @override
  String get anyKeyPromptTitle => 'Check Key Function';

  @override
  String get anyKeyPromptSubtitle => 'Type a key to get info, or select below:';

  @override
  String get anyKeyPlaceholder => 'Type a key...';

  @override
  String get searchAnotherKey => 'Check another key';

  @override
  String get secSoundTitle => 'Sound Settings';

  @override
  String get secSoundSub =>
      'Configure BGM, sound effects, ambience, and volume levels';

  @override
  String get soundMaster => 'Master Sound';

  @override
  String get soundMasterSub => 'Enable or disable all sound output';

  @override
  String get soundBgm => 'BGM';

  @override
  String get soundBgmVolume => 'BGM Volume';

  @override
  String get soundSe => 'Sound Effects (SE)';

  @override
  String get soundSeVolume => 'SE Volume';

  @override
  String get soundAmbience => 'Ambience';

  @override
  String get soundAmbienceVolume => 'Ambience Volume';

  @override
  String get secHardModeTitle => 'Hard Mode & Challenge Settings (defaults.nh)';

  @override
  String get secHardModeSub =>
      'Advanced challenges imposing extra restrictions (Requires new game)';

  @override
  String get optBlindTitle => 'Blindness Challenge (blind)';

  @override
  String get optBlindSub => 'Permanently blind from birth';

  @override
  String get optNudistTitle => 'Nudist Challenge (nudist)';

  @override
  String get optNudistSub => 'Start without armor and never wear any armor';

  @override
  String get optDeafTitle => 'Deafness Challenge (deaf)';

  @override
  String get optDeafSub => 'Permanently deaf from birth';

  @override
  String get optPauperTitle => 'Pauper Challenge (pauper)';

  @override
  String get optPauperSub =>
      'Start with zero items, gold, or spells (implies nudist)';

  @override
  String get optNoBonesTitle => 'Disable Bones (!bones)';

  @override
  String get optNoBonesSub =>
      'Disallow loading bones files from previous adventurers';

  @override
  String get resetHardModeTitle => 'Reset All Challenge Settings';

  @override
  String get resetHardModeConfirmTitle => 'Reset Challenge Settings';

  @override
  String get resetHardModeConfirmMsg =>
      'Are you sure you want to disable all challenge options and reset to default (all OFF)?';

  @override
  String get resetHardModeSuccess =>
      'All challenge options disabled and reset to defaults.';

  @override
  String get tilesetSelectionTitle => 'Select Tileset';

  @override
  String tilesetAuthorLabel(String author) {
    return 'Author: $author';
  }

  @override
  String get tilesetUrlCopied => 'URL copied to clipboard';

  @override
  String get tilesetCurrentSelected => 'Selected';

  @override
  String get tilesetTapToCopy => 'Tap to copy URL';

  @override
  String get spoilersTooltip => 'Spoilers (Strategy Guide)';

  @override
  String get readSpoilers => 'Read Spoilers';

  @override
  String get spoilersTitle => 'NetHack Spoilers';

  @override
  String get searchSpoilersHint => 'Search Spoilers...';

  @override
  String get dartHackHelpTooltip => 'Manual';

  @override
  String get readDartHackHelp => 'Read Manual';

  @override
  String get dartHackHelpTitle => 'DartHack Manual';

  @override
  String get searchDartHackHelpHint => 'Search Manual...';

  @override
  String failedToLoadDartHackHelp(String error) {
    return 'Failed to load manual: $error';
  }

  @override
  String get creditsSpoilersTitle =>
      'NetHack Spoilers: A Traveler\'s Companion to the Mazes of Menace';

  @override
  String get creditsSpoilersDesc => 'Compiled by David Bau';

  @override
  String get creditsSpoilersLicense => 'CC BY-SA 4.0';

  @override
  String get creditsSpoilersEnLabel => 'English:';

  @override
  String get creditsSpoilersJaLabel => 'Japanese:';

  @override
  String get creditsSpoilersCopiedUrl => 'Spoiler URL copied to clipboard';

  @override
  String tocTitle(int count) {
    return 'Table of Contents ($count items)';
  }

  @override
  String get tocFilterHint => 'Filter Table of Contents...';

  @override
  String get tocFilterAll => 'All';

  @override
  String get tocFilterChaptersOnly => 'Chapters Only';

  @override
  String get tocCurrentLocation => 'Current';

  @override
  String failedToLoadSpoilers(String error) {
    return 'Failed to load Spoilers: $error';
  }

  @override
  String get secSymsetTitle => 'Symbol Set Settings (symset)';

  @override
  String get secSymsetSub => 'Select symbol sets for ASCII map rendering';

  @override
  String get symsetLabel => 'Dungeon Symbol Set (symset)';

  @override
  String get roguesymsetLabel => 'Rogue Level Symbol Set (roguesymset)';

  @override
  String get secFontTitle => 'Font Settings';

  @override
  String get secFontSub =>
      'Configure fonts and text sizes for UI components and ASCII map';

  @override
  String get fontAllLabel => 'Apply Font to All';

  @override
  String get fontSizePresetTitle => 'Size Preset (All)';

  @override
  String get fontSizePresetDesc =>
      'Adjust all font sizes and scales at once according to your screen size or preference';

  @override
  String get fontSizePresetStandard => 'Standard';

  @override
  String get fontSizePresetLarge => 'Large';

  @override
  String get fontSizePresetExtraLarge => 'Extra Large';

  @override
  String get fontMapLabel => 'Map Font';

  @override
  String get fontMapDesc => 'Used for ASCII map rendering when tiles are OFF';

  @override
  String get fontMsgLabel => 'Message Font';

  @override
  String get msgFontSizeTitle => 'Message Font Size';

  @override
  String get fontStatusLabel => 'Status Font';

  @override
  String get statusFontSizeTitle => 'Status Font Size';

  @override
  String get fontMenuLabel => 'Menu & Text Font';

  @override
  String get menuFontSizeTitle => 'Menu & Text Font Size';

  @override
  String get menuFontSizeDesc =>
      'Applied to inventory, menus, help, database, guidebook, exit highlights, etc.';

  @override
  String get fontUiLabel => 'UI & Controller Font';

  @override
  String get uiFontScaleTitle => 'UI Overall Scale';

  @override
  String get uiFontScaleDesc =>
      'Adjusts text scale for settings, drawers, and dialogs (excludes virtual controllers)';

  @override
  String fontSizePtLabel(String size) {
    return 'Current: $size pt';
  }

  @override
  String uiScaleLabel(String scale) {
    return 'Current: ${scale}x';
  }

  @override
  String get fontAsciiScale => 'ASCII Map Scale';

  @override
  String get fontAddCustom => 'Add Custom Font (.ttf / .otf / .woff)';

  @override
  String get fontDeleteCustom => 'Manage Custom Fonts';

  @override
  String fontImportSuccess(String name) {
    return 'Successfully imported font \"$name\"';
  }

  @override
  String fontImportFailed(String error) {
    return 'Failed to import font: $error';
  }

  @override
  String fontDeleteConfirm(String name) {
    return 'Are you sure you want to delete font \"$name\"?';
  }

  @override
  String get fontNoCustomFonts => 'No custom fonts added yet';

  @override
  String get tilesetAddCustom => 'Add Custom Tileset (.png / .webp / .bmp)';

  @override
  String get tilesetDeleteCustom => 'Manage Custom Tilesets';

  @override
  String tilesetImportSuccess(String name, String size) {
    return 'Successfully imported tileset \"$name\" ($size)';
  }

  @override
  String tilesetImportFailed(String error) {
    return 'Failed to import tileset: $error';
  }

  @override
  String tilesetDeleteConfirm(String name) {
    return 'Are you sure you want to delete tileset \"$name\"?';
  }

  @override
  String get tilesetNoCustomTilesets => 'No custom tilesets added yet';

  @override
  String get tilesetCustomBadge => 'Custom';

  @override
  String tilesetSizeLabel(int width, int height) {
    return 'Size: ${width}x$height';
  }

  @override
  String tilesetAspectLabel(String aspect) {
    return 'Aspect: $aspect';
  }

  @override
  String tilesetLicenseLabel(String license) {
    return 'License: $license';
  }

  @override
  String get tilesetTransparencyModifiedBadge => 'Modified (Transparent BG)';

  @override
  String get delete => 'Delete';

  @override
  String get cameraFollowMode => 'Camera follow mode';

  @override
  String get cameraModeCenter => 'Always center on hero';

  @override
  String get cameraModeFixed => 'Fixed map (PC style, edge scroll)';

  @override
  String get scrollMargin => 'Scroll margin';

  @override
  String get scrollMarginDesc => 'Scroll when this many cells from the edge';

  @override
  String get scrollAmount => 'Scroll amount';

  @override
  String get scrollAmountDesc => 'Extra cells to scroll at the margin';

  @override
  String get cameraScrollOnlyFixed => 'Effective in fixed map mode only';

  @override
  String get msgInsetMode => 'Message Area Inset';

  @override
  String get msgInsetModeDesc =>
      'Reserve message area as map edge inset to prevent hero overlap';

  @override
  String get msgInsetModeAuto => 'ON in Portrait (Recommended)';

  @override
  String get msgInsetModeAlwaysOn => 'Always ON';

  @override
  String get msgInsetModeAlwaysOff => 'Always OFF';

  @override
  String get msgAvoidFlip => 'Auto-flip Message Position';

  @override
  String get msgAvoidFlipDesc =>
      'Automatically move message to opposite side when overlapping hero';

  @override
  String get optAdFeaturesTitle => 'Ad-Supported Features';

  @override
  String get optAdFeaturesSub =>
      'Enable or disable additional ad-supported features';

  @override
  String get optAdFeatureNewLevelRestTitle =>
      'Confirm HP/PW restore on new floor';

  @override
  String get optAdFeatureNewLevelRestSub =>
      'Prompt to rest by watching an ad upon reaching a new floor';

  @override
  String get optAdFeatureExitHighlightTitle => 'Show highlights on game end';

  @override
  String get optAdFeatureExitHighlightSub =>
      'Display run highlights with banner ad when the game ends';

  @override
  String get gameEndDialogTitle => 'Game Over';

  @override
  String get usePhysicalKeyboardNotation => 'Show Shortcut Keys on Buttons';

  @override
  String get usePhysicalKeyboardNotationSub =>
      'Show shortcut keys (y:, n:, Esc:, etc.) on buttons (press F1 or M-h (Alt-h) anytime for controls help)';

  @override
  String get statusFontSize => 'Font Size';

  @override
  String statusFontSizeLabel(Object size) {
    return 'Current: $size pt';
  }

  @override
  String get statusLineLayoutTitle => 'Status lines & layout';

  @override
  String get statusLineLayoutSub =>
      'Choose 1 to 3 lines (ultra compact keeps essential combat fields only)';

  @override
  String get statusLineLayoutCompact1 => '1 line (Ultra compact)';

  @override
  String get statusLineLayoutSingleAll => '1 line (All fields)';

  @override
  String get statusLineLayoutTwo => '2 lines (Standard)';

  @override
  String get statusLineLayoutThree => '3 lines (Expanded)';

  @override
  String get optWeaponstatus => 'Wielded Weapon (weaponstatus)';

  @override
  String get weaponstatusSub =>
      'Show wielded weapon summary on status bar (tap or long-press for full equipment)';

  @override
  String get optArmorstatus => 'Worn Armor (armorstatus)';

  @override
  String get armorstatusSub =>
      'Show worn armor summary on status bar (tap or long-press for full equipment)';

  @override
  String get optTerrainstatus => 'Current Terrain (terrainstatus)';

  @override
  String get terrainstatusSub =>
      'Show current floor/terrain name on status bar';

  @override
  String get statusSingleAllNote =>
      'Note: \'1 line (All fields)\' works best with Variable Height or wide screens.';

  @override
  String get statusCompactHiddenHint =>
      '* Hidden in 1 line (Ultra compact) mode';

  @override
  String get optPermInvent => 'Permanent Inventory (perm_invent)';

  @override
  String get permInventSub =>
      'Split-display your inventory on the side in landscape mode (auto-hidden in portrait)';

  @override
  String get permInventPosition => 'Permanent Inventory Position';

  @override
  String get permInventPosRight => 'Right';

  @override
  String get permInventPosLeft => 'Left';

  @override
  String get permInventWidth => 'Permanent Inventory Width';

  @override
  String get permInventWidthSub =>
      'Width ratio in landscape mode (auto-clamped or hidden on narrow screens)';

  @override
  String get permInventTitle => 'Inventory';

  @override
  String get permInventScrollModeHint =>
      'Focused (a-z:Item / ↑↓/PgUp/PgDn/Space/Enter/Esc)';

  @override
  String get permInventEmpty => 'Not carrying anything';

  @override
  String get fontPermInventLabel => 'Permanent Inventory';

  @override
  String get permInventFontSizeTitle => 'Permanent Inventory Font Size';

  @override
  String get permInventFontSizeDesc =>
      'Adjusts the font size of the persistent inventory panel in landscape mode.';

  @override
  String get mapAnimationEnabled => 'Smooth Animations';

  @override
  String get mapAnimationEnabledDesc =>
      'Smoothly animate movement, combat, and camera tracking without blocking input';

  @override
  String get mapAnimationSpeed => 'Animation Speed';

  @override
  String get mapAnimationSpeedDesc =>
      'Select the playback speed of movement and combat animations';

  @override
  String get mapAnimationSpeedOnlyEnabled =>
      '* Available only when Smooth Animations is enabled';

  @override
  String get mapAnimationSpeedFast => 'Fast';

  @override
  String get mapAnimationSpeedNormal => 'Normal';

  @override
  String get mapAnimationSpeedSlow => 'Slow';

  @override
  String get floatingTextEnabled => 'Floating Text';

  @override
  String get floatingTextEnabledDesc =>
      'Show damage, misses, healing, and status changes as pop-up text on the map (independent of Smooth Animations)';

  @override
  String get ageGateVerificationTitle => 'Age Verification Required';

  @override
  String get ageGateVerificationBody =>
      'Due to local laws in your region, you must complete age verification in the Google Play Store before using this app. Please verify your age in Google Play and restart the app.';

  @override
  String get ageGateParentalTitle => 'Parental Approval Required';

  @override
  String get ageGateParentalBody =>
      'Parental approval is required to use this app. Please restart the app after your parent or guardian has approved it.';

  @override
  String get ageGateOpenPlayStore => 'Open Google Play';

  @override
  String get ageGateExitApp => 'Exit App';

  @override
  String get screenGroupCamera => 'Camera & Scrolling';

  @override
  String get screenGroupPermInvent => 'Permanent Inventory';

  @override
  String get screenGroupAnimation => 'Animations & Effects';
}
