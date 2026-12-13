---
name: darthack-video-automation
description: >-
  Windows版 DartHack のクローズドループ自動操作、UI実画面座標テレメトリ連携、
  Remotion と AivisSpeech / Edge-TTS を使った解説・プロモーション動画制作、
  および自動プレイによるリグレッションテスト・バグ再現デバッグを行うためのワークフローと実践知見。
  Use when creating promo/tutorial/release videos for DartHack, automating Windows gameplay
  for QA/debugging, or extending the DARTHACK_TELEMETRY + Remotion pipeline.
---

# DartHack Video Automation & Closed-Loop Debug Skill

Windows 版 DartHack を **コードとテレメトリで確実に自動操作・録画・編集・検証** するための実践ガイドです。
動画制作（チュートリアル・リリース紹介・プロモーション・Shorts）と、自動操作によるデバッグ・リグレッションテストの両方に使用します。

関連ツール一式は [sys/flutter/tools/video_automation/](../../sys/flutter/tools/video_automation/) に隔離配置されています。

---

## 1. Core Principles（必ず守る 7 原則）

1. **実アプリを録画する（モック禁止）**:
   - 画面は必ず実際の Windows 版 DartHack を自動操作して 1920×1080 / 30fps + WASAPI ゲーム音声で収録する。
   - 録画前に毎回 `shared_preferences.json` を動画用プリセットへ初期化し、テストキャラ（`Guide` 等）の既存セーブ・レベルファイルを削除してクリーン開始する。
   - NVIDIA オーバーレイ通知（`Alt+Z`）等の OS 通知がフェードアウトまで完全に消えるよう、アプリ起動後 **13 秒以上待機** してから録画を開始する。
2. **動画をコード（Remotion）として構築する**:
   - コンポジション・カメラ・スポットライト・キーフレーム追従枠・字幕・エフェクトは React コンポーネントとして再利用し、新しい動画は台本 JSON とタイムライン JSON を差し替えるだけで制作する。
   - 元の録画フッテージ（`artifacts/recordings/`）は改変・削除しない。
3. **音声尺ドリブン 1.0x 等倍完全同期**:
   - 必ず **TTS 音声を先に生成して実測尺を確定** し、録画側がその実測尺＋十分なポーズ長（1.0〜1.4 秒以上）を満たすまで等倍待機する。
   - 動画の再生速度を伸縮（0.6x 等）して音声に合わせるのは音ズレの元凶になるため禁止。
4. **固定マクロ禁止・クローズドループ制御を徹底**:
   - 扉の開閉失敗・施錠・ランダム罠・隠し扉探索・`--More--`・メニュー遷移の揺らぎは固定キー連打では必ず破綻する。
   - 必ず `DARTHACK_TELEMETRY` が吐き出すリアルタイム状態 JSON を毎ステップ読みながら操作・リトライする。
5. **長尺動画は必ずパイロット版で合意してから本編へ進む**:
   - フル尺（5〜10 分以上）をいきなり作らず、まず冒頭 1〜2 分のパイロット版をレンダリングして UI サイズ・テンポ・語り口・枠の見やすさをユーザーに確認してもらう。
6. **exit code 0 を信用せず、必ず目で確認してから本レンダリングする**:
   - 録画やタイムライン生成がエラー 0 でも、枠ズレ・文字見切れ・通知映り込みは起きる。
   - 本レンダリング前に必ず `verify_storyboard_frames.py`（全カット枠付きコンタクトシート）および `npx remotion still` で重要フレームを視覚検証する。
7. **最終公開は人間が行う**:
   - YouTube アップロードや公開設定の最終実行はユーザーが行い、エージェントは MP4・メタデータ・タイムスタンプ・サムネイル案の整備までを担当する。

---

## 2. Telemetry & Closed-Loop Automation（動画・デバッグ共通基盤）

### コンパイル時フラグによる安全なテレメトリ有効化
- テレメトリ実装は `sys/flutter/lib/utils/automation_telemetry.dart` に集約されており、`const bool.fromEnvironment('DARTHACK_TELEMETRY')`（デフォルト `false`）でガードされている。
- **通常ビルドでは Tree-shaking によりバイナリから完全除外** されるため、本番配布物への影響はゼロ。
- 実行時も環境変数 `DARTHACK_STATE_DUMP_PATH` が設定されている場合のみ JSON を書き出す二重ガード構造。
- テレメトリ有効版の Windows ビルドは `DartHack_private/build_files/windows_build.ps1 -Mode Release -EnableTelemetry`（`--dart-define=DARTHACK_TELEMETRY=true`）を使用する。

### 取得できるリアルタイム状態（`live_state.json`）
- **ゲーム状態**: `playerX/Y`, `cursorX/Y`, `overlay` (`none`/`askname`/`yn`/`anykey`/`getline`/`menu`/`text`), `isMoreActive`, `isCmdPanelExpanded`, `ynQuestion`, `ynChoices`, `menuPrompt`, `menuHow` (`1`=単一選択, `2`=複数選択), `menuItems`, `messages`, `statusLines`, `map`
- **実画面ピクセル矩形 (`uiBounds`, 1920×1080 実座標)**:
  - `messageBox`: プレイヤー位置に応じて左右に動的移動するメッセージ欄の実矩形
  - `statusBar`, `dpad`, `shortcutPad`, `mapViewport`
  - `menuContainer`: 持ち物・装備選択・拡張コマンド検索ウィンドウの実際の外枠
  - `menuItemRects`: 表示中の各アイテム行の `accel`, `text`, `x, y, w, h`
- **マップカメラ変換 (`mapCamera`)**:
  - `originX`, `originY`, `cellWidthPx`, `cellHeightPx` から任意のマップ座標 `(gx, gy)` の実画面ピクセル矩形を 1 ピクセル誤差ゼロで算出可能。

### クローズドループ自動操作の重要ノウハウ
- **`menuHow == 1` vs `2` の厳密区別**:
  - `PICK_ONE` (`menuHow == 1`) で選択キーを押した直後に次の `menu`（例：`#loot` の「取り出す」→「中身一覧」）へ遷移する。ここで「まだメニューが開いている」と誤認して `Enter` を追送すると次メニューを誤閉じするため、`Enter` 確定は `menuHow == 2` のときのみ行う。
- **`#loot` のアイテム取得後は即 `break`**:
  - 英語版などでは取り出し完了後に自動で「Put what into...」メニューへ遷移する場合があるため、目的アイテムを取り出したら即ループを抜ける。
- **`rect_menu_item` は `accel` 付き行を優先**:
  - カテゴリ見出し（例：「宝石/石」）に誤マッチしないよう、`accel` が空でない選択可能行を優先マッチさせる。
- **物体探知・遠見モードの確実終了**:
  - `overlay == "none"` かつ `isMoreActive == False` かつ `cursorX == playerX && cursorY == playerY` になるまで `Esc` / `Space` で解除を検証する。
- **物理キーボード入力と UI クリックの使い分け**:
  - Flutter で `pyautogui.hotkey("ctrl", "d")` 等が無視される操作は、展開パネルの該当ボタンクリックで確実に実行する。

---

## 3. Debugging & Regression Testing Recipes（デバッグ転用）

動画を作らなくても、`run_all_chapters.py` と `StateAgent` は強力な E2E 自動テスト・デバッグ基盤として使える。

```powershell
# 全10チャプター高速完走リグレッションテスト（録画なし・約3分）
python sys/flutter/tools/video_automation/automation/run_all_chapters.py --lang ja --dry-run
python sys/flutter/tools/video_automation/automation/run_all_chapters.py --lang en --dry-run

# 特定チャプターだけピンポイントで再現・録画確認
python sys/flutter/tools/video_automation/automation/run_all_chapters.py --lang ja --only-chapter 7
python sys/flutter/tools/video_automation/automation/run_all_chapters.py --lang ja --from-chapter 9
```

- 不具合再現時は、失敗直後の `sys/flutter/tools/video_automation/artifacts/live_state.json` を読むだけで「どの `overlay` で止まったか」「`messages` / `ynQuestion` / `menuPrompt` に何が出ていたか」「`playerX/Y` がどこか」を即座に特定できる。

---

## 4. Audio Synthesis Best Practices（AivisSpeech / Edge-TTS）

1. **語頭欠けの防止**:
   - `ffmpeg` の `silenceremove` で `-45dB` のような強い閾値を使うと、「伝説の」の「で」など語頭子音が欠ける。
   - 必ず **`start_threshold=-60dB:start_silence=0.04`** のように緩く設定し、先頭にわずかなマージンを残す。冒頭 1 セグメントは「さあ、〜」などの前置きを入れるとさらに明瞭になる。
2. **落ち着いた解説トーンの維持（AivisSpeech）**:
   - `！`（感嘆符）が多すぎると叫ぶような読み方になり解説動画に合わない。本当に驚きが必要な数箇所（「うわっ！」「あれっ！？」「外れだ！」等）のみに限定し、説明文はすべて句点（`。`）に統一する。
   - `intonationScale` は通常 `1.00`、驚き箇所のみ `1.08` 程度に抑える。
3. **漢字の誤読対策と自動検査**:
   - 字幕（`subtitle_text`）は自然な漢字表記を保ちつつ、音声用（`tts_text`）だけひらがな補正する（例：「後ほど」→「のちほど」、「小文字」→「こもじ」、「岩の間」→「岩のあいだ」）。
   - 音声生成後は必ず `verify_audio_sync.py` を実行し、語頭立ち上がり RMS・音量・禁止用語・読み仮名・感嘆符数を全セグメント自動検証する。

---

## 5. Remotion Directing & Pre-Render QA Checklist

### 画面構成・演出ルール
- **UI 強調時は必ず `zoom: 1.0` 固定**: メッセージ欄・持ち物・装備選択・拡張コマンド・ステータス欄を囲む際にズームすると文字端が見切れる。ズーム（1.10〜1.14x）はマップ上の地形・敵・行動に注目するときのみ使う。
- **移動中のキャラ強調にはキーフレーム追従枠 (`rect_track`) を使う**: 移動中に固定枠を出すとカメラ追従で主人公が枠外へ外れる。`ses.track_player(...)` で 0.12 秒周期の `rect_track` を記録し、`FocusOverlay.tsx` で線形補間して常に主人公を中央に追従させる。
- **画面遷移・確認ダイアログ前に枠を消す**: ポータル突入や場面転換の直前に出す枠は `duration_sec` を明示指定（例：`1.3s`）し、次画面に枠が残らないようにする。
- **ダイアログ・メニューの閲覧時間を十分取る**: 一瞬で閉じず 2.5〜3.5 秒静止させて視聴者が内容を読めるようにする。
- **字幕との重なり回避**: マップ下部の要素（溶岩など）を強調する場合は、プレイヤーを 1〜2 マス近づけてカメラをスクロールさせ、強調対象が字幕領域より上に収まる構図にしてから録画する。

### レンダリング前 QA チェックリスト
1. `python sys/flutter/tools/video_automation/production/verify_audio_sync.py --lang <ja|en>` が `[OK]` であること。
2. `python sys/flutter/tools/video_automation/production/verify_storyboard_frames.py --lang <ja|en>` で全カットの枠付きコンタクトシートを生成し、目視で枠ズレ・見切れ・NVIDIA ロゴ映り込みが 0 件であることを確認する。
3. 追従枠や字幕重なりが気になる箇所は `npx remotion still src/index.ts <CompId> <out.png> --frame=<N>` で本番合成フレームを直接目視確認してからフルレンダリングを実行する。
4. フルレンダリング時は、既存ファイルロック（`EPERM`）を避けるため別名バージョン出力（`_v2.mp4` 等）またはプレイヤー終了後に書き出し、`ffprobe` で解像度・FPS・音声ストリームを最終確認する。
5. 公開リポジトリへコミットするファイルには、ローカル PC の絶対パスや OS ユーザー名、大容量バイナリ（`.mp4`, `.wav`, `node_modules/` 等）を絶対に含めない。
