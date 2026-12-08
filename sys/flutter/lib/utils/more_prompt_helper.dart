/// `-- MORE --` 表示中 (`WIN_MESSAGE` ブロッキング待機中) の入力解決ヘルパー。
///
/// NetHack の正規応答キー (Space / Enter / ESC) はそのまま維持し、
/// それ以外の単一キー・複数キー・ショートカット・マップタップは
/// すべて解除専用の Space (32) に統一する。
class MorePromptHelper {
  static const int keySpace = 32;
  static const int keyLf = 10;
  static const int keyCr = 13;
  static const int keyEsc = 27;

  /// NetHack の正規 `-- MORE --` 応答キー (Space / Enter / ESC) かどうかを判定する。
  static bool isNativeMoreDismissKey(int code) {
    return code == keySpace || code == keyLf || code == keyCr || code == keyEsc;
  }

  /// 単一キー送信によって `-- MORE --` を解除する対象状態かどうかを判定する。
  static bool shouldDismissMoreOnSingleKey({
    required bool isMoreActive,
    required bool isMenuWindowVisible,
    required bool isTextWindowVisible,
  }) {
    return isMoreActive && !isMenuWindowVisible && !isTextWindowVisible;
  }

  /// `-- MORE --` 表示中の単一キー送信時に C コアへ渡すべきキーコードを返す。
  ///
  /// 正規応答キーはそのまま維持し、それ以外のキーは Space (32) に正規化する。
  static int resolveSingleKeyForMore({
    required int code,
    required bool isMoreActive,
    required bool isMenuWindowVisible,
    required bool isTextWindowVisible,
  }) {
    if (!shouldDismissMoreOnSingleKey(
      isMoreActive: isMoreActive,
      isMenuWindowVisible: isMenuWindowVisible,
      isTextWindowVisible: isTextWindowVisible,
    )) {
      return code;
    }
    return isNativeMoreDismissKey(code) ? code : keySpace;
  }
}
