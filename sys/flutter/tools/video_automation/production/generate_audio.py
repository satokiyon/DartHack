"""
Phase 3 音声生成パイプライン:
- 日本語: AivisSpeech ローカル API (阿井田 茂 5スタイル使い分け)
- 英語: Edge-TTS (en-US-AndrewNeural) ※プロバイダ抽象化設計
生成した WAV に ffmpeg で無音トリミング＆ラウドネス正規化 (-14 LUFS) を行い、
実測尺付き audio_manifest_{lang}.json を出力する。
"""
from __future__ import annotations

import argparse
import asyncio
import hashlib
import json
import os
import subprocess
import wave
from pathlib import Path
from typing import Any, Dict, List, Optional

import requests

TOOL_ROOT = Path(__file__).resolve().parents[1]
PLAN_DIR = TOOL_ROOT / "plans"
AUDIO_ROOT = TOOL_ROOT / "artifacts" / "audio"

AIVIS_URL = os.environ.get("AIVIS_SPEECH_URL", "http://127.0.0.1:10101")


def get_wav_duration(wav_path: Path) -> float:
    with wave.open(str(wav_path), "rb") as wf:
        return round(wf.getnframes() / float(wf.getframerate()), 3)


def normalize_and_trim_wav(raw_wav: Path, out_wav: Path) -> float:
    """前後余分な無音を軽くトリムし、YouTube 基準 (-14 LUFS / -1.0 dBTP) に正規化する。"""
    out_wav.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        "ffmpeg",
        "-y",
        "-hide_banner",
        "-loglevel", "error",
        "-i", str(raw_wav),
        "-af",
        "silenceremove=start_periods=1:start_silence=0.04:start_threshold=-60dB,"
        "areverse,silenceremove=start_periods=1:start_silence=0.08:start_threshold=-55dB,areverse,"
        "loudnorm=I=-14:TP=-1.0:LRA=11",
        "-ar", "48000",
        "-ac", "2",
        "-c:a", "pcm_s16le",
        str(out_wav),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"ffmpeg 音声正規化エラー: {res.stderr}")
    return get_wav_duration(out_wav)


def synth_aivisspeech(seg: Dict[str, Any], raw_wav: Path) -> None:
    """AivisSpeech ローカル API で 1 セグメントを合成する。"""
    style_id = int(seg.get("style_id", 1310138976))
    text = seg["tts_text"]

    q_res = requests.post(
        f"{AIVIS_URL}/audio_query",
        params={"text": text, "speaker": style_id},
        timeout=30,
    )
    q_res.raise_for_status()
    query = q_res.json()
    query["speedScale"] = float(seg.get("speed_scale", 1.02))
    # 落ち着いた解説トーンを基本とし、驚きの箇所のみ抑揚をやや強める
    if seg.get("emotion") == "surprised":
        query["intonationScale"] = 1.08
    else:
        query["intonationScale"] = 1.00

    s_res = requests.post(
        f"{AIVIS_URL}/synthesis",
        params={"speaker": style_id},
        json=query,
        timeout=60,
    )
    s_res.raise_for_status()
    raw_wav.parent.mkdir(parents=True, exist_ok=True)
    raw_wav.write_bytes(s_res.content)


async def synth_edge_tts_async(seg: Dict[str, Any], voice: str, raw_mp3: Path) -> None:
    import edge_tts

    speed = float(seg.get("speed_scale", 1.02))
    rate_pct = int(round((speed - 1.0) * 100))
    rate_str = f"{rate_pct:+d}%"
    comm = edge_tts.Communicate(seg["tts_text"], voice=voice, rate=rate_str)
    raw_mp3.parent.mkdir(parents=True, exist_ok=True)
    await comm.save(str(raw_mp3))


def segment_cache_key(seg: Dict[str, Any], lang: str, voice: str) -> str:
    payload = json.dumps(
        {
            "lang": lang,
            "voice": voice,
            "tts_text": seg["tts_text"],
            "style_id": seg.get("style_id"),
            "speed_scale": seg.get("speed_scale"),
            "emotion": seg.get("emotion"),
            "trim_v": 2,
            "tone_v": 2,
        },
        ensure_ascii=False,
        sort_keys=True,
    )
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()[:16]


def generate_for_language(lang: str, scene_prefix: Optional[str] = None) -> None:
    script_path = PLAN_DIR / f"script_{lang}.json"
    script = json.loads(script_path.read_text(encoding="utf-8"))
    voice = script.get("speaker", "阿井田 茂" if lang == "ja" else "en-US-AndrewNeural")

    out_dir = AUDIO_ROOT / lang
    cache_dir = out_dir / "_raw"
    out_dir.mkdir(parents=True, exist_ok=True)
    cache_dir.mkdir(parents=True, exist_ok=True)

    manifest_path = out_dir / f"audio_manifest_{lang}.json"
    existing_map: Dict[str, Dict[str, Any]] = {}
    if manifest_path.exists():
        old = json.loads(manifest_path.read_text(encoding="utf-8"))
        for item in old.get("segments", []):
            existing_map[item["id"]] = item

    results: List[Dict[str, Any]] = []
    for seg in script["segments"]:
        if scene_prefix and not seg["scene_id"].startswith(scene_prefix):
            if seg["id"] in existing_map:
                results.append(existing_map[seg["id"]])
            continue

        key = segment_cache_key(seg, lang, voice)
        out_wav = out_dir / f"{seg['id']}.wav"

        prev = existing_map.get(seg["id"])
        if prev and prev.get("cache_key") == key and out_wav.exists():
            results.append(prev)
            print(f"[CACHE] {seg['id']} ({prev['actual_duration_sec']}s)")
            continue

        if lang == "ja":
            raw_path = cache_dir / f"{seg['id']}.raw.wav"
            synth_aivisspeech(seg, raw_path)
        else:
            raw_path = cache_dir / f"{seg['id']}.raw.mp3"
            asyncio.run(synth_edge_tts_async(seg, voice, raw_path))

        dur = normalize_and_trim_wav(raw_path, out_wav)
        item = {
            "id": seg["id"],
            "scene_id": seg["scene_id"],
            "audio_path": f"audio/{lang}/{seg['id']}.wav",
            "actual_duration_sec": dur,
            "pause_after_sec": float(seg.get("pause_after_sec", 0.4)),
            "subtitle_text": seg["subtitle_text"],
            "highlight_words": seg.get("highlight_words", []),
            "emotion": seg.get("emotion", "friendly"),
            "cache_key": key,
        }
        results.append(item)
        print(f"[GEN] {seg['id']} -> {dur:.2f}s ({seg.get('emotion')})")

    manifest_data = {
        "lang": lang,
        "speaker": voice,
        "segments": results,
    }
    manifest_path.write_text(json.dumps(manifest_data, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Saved manifest: {manifest_path} ({len(results)} segments)")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--lang", choices=["ja", "en", "both"], default="ja")
    parser.add_argument("--scene-prefix", default=None, help="例: sc01 で Chapter 1 のみ生成")
    args = parser.parse_args()

    langs = ["ja", "en"] if args.lang == "both" else [args.lang]
    for lg in langs:
        generate_for_language(lg, scene_prefix=args.scene_prefix)


if __name__ == "__main__":
    main()
