# DartHack Video Automation & Closed-Loop Debug Suite

Windows 版 DartHack を対象とした **クローズドループ自動操作・UI 実画面座標テレメトリ連携・音声尺ドリブン動画制作パイプライン** の開発者専用ツール一式です。
プロモーション／解説動画の制作だけでなく、チュートリアル全 10 チャプターの自動完走テストや特定シーンのリグレッション再現・デバッグにもそのまま利用できます。

## ディレクトリ構成

- `automation/` : ウィンドウ制御、ffmpeg + WASAPI 録画、テレメトリ連携クローズドループ操作エージェント
- `production/` : AivisSpeech (JA) / Edge-TTS (EN) 音声合成、タイムライン JSON 生成、波形・コンタクトシート品質検証ツール
- `remotion_project/` : Remotion コンポジション（カメラズーム・スポットライト・キーフレーム追従枠 `rect_track`・字幕・エフェクト・自動ダッキング）
- `plans/` : チャプター構成・日英台本・絵コンテ
- `promotion/` : YouTube メタデータ・サムネイル企画書・Shorts 切り出し計画
- `artifacts/` : 実行時の出力先（録画 MP4・音声 WAV・検証画像・最終 MP4。※ `.gitignore` 除外）

## セットアップ

```powershell
# 1. Python 依存パッケージ
pip install -r sys/flutter/tools/video_automation/requirements.txt

# 2. Remotion 依存パッケージ
cd sys/flutter/tools/video_automation/remotion_project
npm install
```

- 必須外部ツール: `ffmpeg` / `ffprobe`（PATH が通っていること）、日本語音声生成時は AivisSpeech（既定 `http://127.0.0.1:10101`）
- テレメトリ有効版 Windows ビルド:
  - DartHack 本体は `--dart-define=DARTHACK_TELEMETRY=true` 指定時のみテレメトリが有効になります（通常ビルドは完全無効）。

## 主な使い方

### 1. 自動操作による高速リグレッションテスト／デバッグ（録画なし）
```powershell
python sys/flutter/tools/video_automation/automation/run_all_chapters.py --lang ja --dry-run
python sys/flutter/tools/video_automation/automation/run_all_chapters.py --lang en --dry-run
```

### 2. 音声生成と品質チェック
```powershell
python sys/flutter/tools/video_automation/production/generate_audio.py --lang ja
python sys/flutter/tools/video_automation/production/verify_audio_sync.py --lang ja
```

### 3. 本番録画（全チャプターまたは特定チャプター）
```powershell
# 全 10 チャプター連続録画
python sys/flutter/tools/video_automation/automation/run_all_chapters.py --lang ja

# Ch 01 のみ単独再録画 / Ch 10 以降のみ再録画
python sys/flutter/tools/video_automation/automation/run_all_chapters.py --lang ja --only-chapter 1
python sys/flutter/tools/video_automation/automation/run_all_chapters.py --lang ja --from-chapter 10
```

### 4. タイムライン生成 → コンタクトシート目視検証 → Remotion レンダリング
```powershell
python sys/flutter/tools/video_automation/production/build_full_timeline.py --lang ja
python sys/flutter/tools/video_automation/production/verify_storyboard_frames.py --lang ja

cd sys/flutter/tools/video_automation/remotion_project
npx remotion render src/index.ts DartHackTutorialJa ../artifacts/output/darthack_tutorial_ja.mp4 --codec=h264 --audio-codec=aac --concurrency=4
```
