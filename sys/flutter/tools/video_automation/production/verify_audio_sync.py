"""
音声品質・語頭欠け自動検証ツール。
生成済み WAV の冒頭立ち上がり・最大振幅・実測尺・台本用語チェックを一括検証する。
"""
from __future__ import annotations

import argparse
import array
import json
import math
import wave
from pathlib import Path
from typing import List

TOOL_ROOT = Path(__file__).resolve().parents[1]
PLAN_DIR = TOOL_ROOT / "plans"
ARTIFACTS_DIR = TOOL_ROOT / "artifacts"
AUDIO_ROOT = ARTIFACTS_DIR / "audio"

FORBIDDEN_TERMS_JA = [
    ("ライケン", "苔の怪物"),
    ("イエロームールド", "イエローモールド"),
    ("光の呪文書", "光の魔法書"),
]

FORBIDDEN_TTS_JA = [
    ("後ほど", "のちほど"),
    ("小文字", "こもじ"),
    ("岩の間", "岩のあいだ"),
]


def inspect_wav(wav_path: Path) -> tuple[float, float, float]:
    """(duration_sec, head_15ms_rms_db, peak_db) を返す。"""
    with wave.open(str(wav_path), "rb") as wf:
        n_channels = wf.getnchannels()
        fr = wf.getframerate()
        n_frames = wf.getnframes()
        raw = wf.readframes(n_frames)
    samples = array.array("h")
    samples.frombytes(raw)
    dur = n_frames / float(fr)
    if not samples:
        return dur, -120.0, -120.0

    peak = max(abs(s) for s in samples) / 32768.0
    peak_db = 20.0 * math.log10(max(peak, 1e-6))

    # 先頭 15ms の RMS：これが -18dB より大きい場合は語頭が急激に切れている恐れあり
    head_count = min(len(samples), int(fr * 0.015) * n_channels)
    head_sq = sum((samples[i] / 32768.0) ** 2 for i in range(head_count))
    head_rms = math.sqrt(head_sq / max(1, head_count))
    head_db = 20.0 * math.log10(max(head_rms, 1e-6))
    return dur, head_db, peak_db


def verify_language(lang: str) -> int:
    script = json.loads((PLAN_DIR / f"script_{lang}.json").read_text(encoding="utf-8"))
    manifest_path = AUDIO_ROOT / lang / f"audio_manifest_{lang}.json"
    if not manifest_path.exists():
        print(f"[NG] マニフェスト未存在: {manifest_path}")
        return 1
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    m_map = {s["id"]: s for s in manifest["segments"]}

    issues: List[str] = []
    excl_count = 0
    for seg in script["segments"]:
        sid = seg["id"]
        sub = seg.get("subtitle_text", "")
        tts = seg.get("tts_text", "")

        if lang == "ja":
            if "！" in tts or "!" in tts:
                excl_count += 1
            for bad, good in FORBIDDEN_TERMS_JA:
                if bad in sub or bad in tts:
                    issues.append(f"[{sid}] 用語NG: '{bad}' -> '{good}' に修正必要")
            for bad, good in FORBIDDEN_TTS_JA:
                if bad in tts:
                    issues.append(f"[{sid}] 読み仮名NG: tts_text 内の '{bad}' -> '{good}' に修正必要")

        if sid not in m_map:
            issues.append(f"[{sid}] audio_manifest に未登録")
            continue
        wav_path = ARTIFACTS_DIR / m_map[sid]["audio_path"]
        if not wav_path.exists():
            issues.append(f"[{sid}] WAV ファイル欠落: {wav_path}")
            continue
        dur, head_db, peak_db = inspect_wav(wav_path)
        if dur < 1.0:
            issues.append(f"[{sid}] 音声が極端に短い ({dur:.2f}s)")
        if head_db > -18.0:
            issues.append(f"[{sid}] 語頭クリッピング/切り欠けの疑い (head 15ms RMS = {head_db:.1f} dB)")
        if peak_db < -25.0:
            issues.append(f"[{sid}] 音量が極端に小さい (peak = {peak_db:.1f} dB)")

    if lang == "ja" and excl_count > 6:
        issues.append(f"感嘆符(!/！)を含むセグメントが多すぎます ({excl_count} 件 > 上限 6 件)")

    print(f"=== Audio Verify ({lang}): {len(script['segments'])} segments checked (excl={excl_count}) ===")
    if issues:
        for msg in issues:
            print(f"  [WARN/NG] {msg}")
        return 1
    print("  [OK] 全セグメントの用語・読み仮名・語頭立ち上がり・音量・尺に問題なし！")
    return 0


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--lang", choices=["ja", "en"], default="ja")
    args = parser.parse_args()
    raise SystemExit(verify_language(args.lang))


if __name__ == "__main__":
    main()
