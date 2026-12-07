import 'package:flutter/widgets.dart';

/// TextEditingController の現在のカーソル位置にテキストを挿入する。
/// 選択範囲がある場合は置換し、カーソル位置が未確定の場合は末尾に追記する。
/// 挿入後、カーソルを挿入文字列の直後に配置する。
///
/// [prependSpaceIfNeeded] が true の場合、挿入位置の直前に空白以外の文字があれば
/// 先頭に半角スペースを1つ補う（スペース区切りの複数コマンド欄向け）。
/// [focusNode] を指定すると、すでにフォーカスが当たっている場合のみフォーカスを維持する
/// （未フォーカス状態から強制的にフォーカスを当てて IME を開くことはしない）。
void insertTextAtCursor(
  TextEditingController controller,
  String textToInsert, {
  bool prependSpaceIfNeeded = false,
  FocusNode? focusNode,
}) {
  final text = controller.text;
  final selection = controller.selection;

  if (selection.isValid && selection.start >= 0 && selection.end >= 0) {
    final start = selection.start.clamp(0, text.length);
    final end = selection.end.clamp(0, text.length);
    final before = text.substring(0, start);
    final after = text.substring(end);
    final actualInsert =
        (prependSpaceIfNeeded && before.isNotEmpty && !before.endsWith(' '))
            ? ' $textToInsert'
            : textToInsert;
    final newText = '$before$actualInsert$after';
    controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: start + actualInsert.length,
      ),
    );
  } else {
    final actualInsert =
        (prependSpaceIfNeeded && text.isNotEmpty && !text.endsWith(' '))
            ? ' $textToInsert'
            : textToInsert;
    final newText = '$text$actualInsert';
    controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newText.length),
    );
  }

  if (focusNode != null && focusNode.hasFocus) {
    focusNode.requestFocus();
  }
}
