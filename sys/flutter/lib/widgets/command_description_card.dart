import 'package:flutter/material.dart';
import '../utils/command_label_helper.dart';

/// 単一コマンドのコマンド名・既定ラベル・説明を表示するカード。
class CommandDescriptionCard extends StatelessWidget {
  final ValueKey<String>? cardKey;
  final String rawCmd;
  final bool isJp;
  final List<Map<String, String>>? extCmdList;
  final EdgeInsetsGeometry margin;

  const CommandDescriptionCard({
    super.key,
    this.cardKey,
    required this.rawCmd,
    required this.isJp,
    this.extCmdList,
    this.margin = const EdgeInsets.only(bottom: 10),
  });

  @override
  Widget build(BuildContext context) {
    final langCode = isJp ? 'ja' : 'en';
    final trimmed = rawCmd.trim();
    final desc = CommandLabelHelper.lookupDescription(
      trimmed,
      langCode: langCode,
      extCmdList: extCmdList,
    );
    final dictLabel = CommandLabelHelper.lookupLabel(
      trimmed,
      langCode: langCode,
    );
    if (trimmed.isEmpty && desc == null) {
      return const SizedBox.shrink();
    }

    final String bodyText;
    if (desc != null) {
      bodyText = desc;
    } else if (trimmed == 'M-') {
      bodyText = isJp
          ? '続けてキーを入力してください（例: M-p, M-e）'
          : 'Enter a key after M- (e.g. M-p, M-e)';
    } else {
      bodyText = isJp ? '説明なし' : 'No description available';
    }

    return Container(
      key: cardKey,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      margin: margin,
      decoration: BoxDecoration(
        color: const Color(0xFF103A35).withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Colors.tealAccent.withValues(alpha: 0.4),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            dictLabel != null && dictLabel != trimmed
                ? (isJp ? 'コマンド: $trimmed（$dictLabel）' : 'Command: $trimmed ($dictLabel)')
                : (isJp ? 'コマンド: $trimmed' : 'Command: $trimmed'),
            style: const TextStyle(
              color: Color(0xFFA7FFEB),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            bodyText,
            style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.3),
          ),
        ],
      ),
    );
  }
}

/// コマンド入力欄の内容に応じてコマンド名・既定ラベル・説明をリアルタイム表示するカード。
class LiveCommandDescriptionCard extends StatelessWidget {
  final ValueKey<String>? cardKey;
  final TextEditingController controller;
  final bool isJp;
  final List<Map<String, String>>? extCmdList;
  final EdgeInsetsGeometry margin;

  const LiveCommandDescriptionCard({
    super.key,
    this.cardKey,
    required this.controller,
    required this.isJp,
    this.extCmdList,
    this.margin = const EdgeInsets.only(bottom: 10),
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return CommandDescriptionCard(
          cardKey: cardKey,
          rawCmd: value.text,
          isJp: isJp,
          extCmdList: extCmdList,
          margin: margin,
        );
      },
    );
  }
}
