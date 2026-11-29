import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../l10n/app_localizations.dart';
import '../models/age_signals_decision.dart';

/// ブロック画面内のフォーカス対象ボタン
enum _AgeGateButtonFocus {
  openPlayStore,
  exitApp,
}

/// Play Age Signals API により利用がブロックされた際に表示する専用画面
class AgeGateBlockedScreen extends StatefulWidget {
  final AgeGateAction action;
  final Future<bool> Function() onOpenPlayStore;
  final Future<void> Function() onExitApp;

  const AgeGateBlockedScreen({
    super.key,
    required this.action,
    required this.onOpenPlayStore,
    required this.onExitApp,
  });

  @override
  State<AgeGateBlockedScreen> createState() => _AgeGateBlockedScreenState();
}

class _AgeGateBlockedScreenState extends State<AgeGateBlockedScreen> {
  late _AgeGateButtonFocus _focusedButton;

  bool get _showPlayStoreButton =>
      widget.action == AgeGateAction.blockVerificationRequired;

  @override
  void initState() {
    super.initState();
    _focusedButton = _showPlayStoreButton
        ? _AgeGateButtonFocus.openPlayStore
        : _AgeGateButtonFocus.exitApp;
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape) {
      widget.onExitApp();
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.tab ||
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      if (_showPlayStoreButton) {
        setState(() {
          _focusedButton = _focusedButton == _AgeGateButtonFocus.openPlayStore
              ? _AgeGateButtonFocus.exitApp
              : _AgeGateButtonFocus.openPlayStore;
        });
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      if (_showPlayStoreButton &&
          _focusedButton == _AgeGateButtonFocus.openPlayStore) {
        widget.onOpenPlayStore();
      } else {
        widget.onExitApp();
      }
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isVerification = _showPlayStoreButton;

    final title = isVerification
        ? (l10n?.ageGateVerificationTitle ?? 'Age Verification Required')
        : (l10n?.ageGateParentalTitle ?? 'Parental Approval Required');
    final body = isVerification
        ? (l10n?.ageGateVerificationBody ??
            'Due to local laws in your region, you must complete age verification in the Google Play Store before using this app. Please verify your age in Google Play and restart the app.')
        : (l10n?.ageGateParentalBody ??
            'Parental approval is required to use this app. Please restart the app after your parent or guardian has approved it.');
    final openPlayStoreLabel =
        l10n?.ageGateOpenPlayStore ?? 'Open Google Play';
    final exitLabel = l10n?.ageGateExitApp ?? 'Exit App';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          widget.onExitApp();
        }
      },
      child: Focus(
        autofocus: true,
        onKeyEvent: _handleKeyEvent,
        child: Scaffold(
          backgroundColor: const Color(0xFF121212),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        isVerification
                            ? Icons.verified_user_outlined
                            : Icons.family_restroom_outlined,
                        size: 56,
                        color: const Color(0xFFCE93D8),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        body,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.6,
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 32),
                      if (isVerification) ...[
                        _buildActionButton(
                          label: openPlayStoreLabel,
                          icon: Icons.storefront_outlined,
                          isPrimary: true,
                          isFocused: _focusedButton ==
                              _AgeGateButtonFocus.openPlayStore,
                          onPressed: widget.onOpenPlayStore,
                        ),
                        const SizedBox(height: 12),
                      ],
                      _buildActionButton(
                        label: exitLabel,
                        icon: Icons.exit_to_app,
                        isPrimary: !isVerification,
                        isFocused:
                            _focusedButton == _AgeGateButtonFocus.exitApp,
                        onPressed: widget.onExitApp,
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
  }

  Widget _buildActionButton({
    required String label,
    required IconData icon,
    required bool isPrimary,
    required bool isFocused,
    required Future<void> Function() onPressed,
  }) {
    final backgroundColor =
        isPrimary ? const Color(0xFF004D40) : const Color(0xFF262626);
    final borderColor = isFocused
        ? Colors.amberAccent
        : (isPrimary ? const Color(0xFF4DB6AC) : Colors.white24);

    return ElevatedButton.icon(
      onPressed: () {
        onPressed();
      },
      icon: Icon(icon, color: Colors.white),
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: backgroundColor,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: borderColor,
            width: isFocused ? 2.5 : 1.0,
          ),
        ),
      ),
    );
  }
}
