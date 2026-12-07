import 'package:flutter/material.dart';
import '../utils/command_label_helper.dart';

/// コマンド入力欄の内容に応じてコマンド名・既定ラベル・説明をリアルタイム表示するカード。
class LiveCommandDescriptionCard extends StatelessWidget {
  final ValueKey<String>? cardKey;
  final TextEditingController controller;
  final bool isJp;
  final List<Map<String, String>>? extCmdList;

  const LiveCommandDescriptionCard({
    super.key,
    this.cardKey,
    required this.controller,
    required this.isJp,
    this.extCmdList,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final langCode = isJp ? 'ja' : 'en';
        final rawCmd = value.text.trim();
        final desc = CommandLabelHelper.lookupDescription(
          rawCmd,
          langCode: langCode,
          extCmdList: extCmdList,
        );
        final dictLabel = CommandLabelHelper.lookupLabel(
          rawCmd,
          langCode: langCode,
        );
        if (rawCmd.isEmpty && desc == null) {
          return const SizedBox.shrink();
        }
        return Container(
          key: cardKey,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          margin: const EdgeInsets.only(bottom: 10),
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
                dictLabel != null && dictLabel != rawCmd
                    ? (isJp ? 'コマンド: $rawCmd（$dictLabel）' : 'Command: $rawCmd ($dictLabel)')
                    : (isJp ? 'コマンド: $rawCmd' : 'Command: $rawCmd'),
                style: const TextStyle(
                  color: Color(0xFFA7FFEB),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                desc ?? (isJp ? '説明なし' : 'No description available'),
                style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.3),
              ),
            ],
          ),
        );
      },
    );
  }
}
