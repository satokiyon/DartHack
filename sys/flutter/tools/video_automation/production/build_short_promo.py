"""
YouTube Shorts (9:16 / 1080x1920) 宣伝トレーラー用ビルダー。
- 専用ナレーション音声を AivisSpeech (JA) / Edge-TTS (EN) で合成・-14 LUFS 正規化
- 本編完成動画 (artifacts/output/darthack_tutorial_{lang}.mp4) から各ハイライト区間を
  軽量クリップとして ffmpeg で切り出し（二重ナレーション防止のため音声トラック除去）
- DartHack 公式ダンジョン BGM を動的解決して Remotion public/ へコピー
- remotion_project/src/timeline_short_promo_{lang}.json を生成
"""
from __future__ import annotations

import argparse
import asyncio
import json
import os
import shutil
import subprocess
import wave
from pathlib import Path
from typing import Any, Dict, List, Optional

import requests

TOOL_ROOT = Path(__file__).resolve().parents[1]
REPO_ROOT = Path(__file__).resolve().parents[5]
PLAN_DIR = TOOL_ROOT / "plans"
ARTIFACTS_DIR = TOOL_ROOT / "artifacts"
REMOTION_DIR = TOOL_ROOT / "remotion_project"
PUBLIC_DIR = REMOTION_DIR / "public"
AIVIS_URL = os.environ.get("AIVIS_SPEECH_URL", "http://127.0.0.1:10101")


def get_wav_duration(wav_path: Path) -> float:
    with wave.open(str(wav_path), "rb") as wf:
        return round(wf.getnframes() / float(wf.getframerate()), 3)


def normalize_and_trim_wav(raw_wav: Path, out_wav: Path) -> float:
    out_wav.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-i", str(raw_wav),
        "-af",
        "silenceremove=start_periods=1:start_silence=0.04:start_threshold=-60dB,"
        "areverse,silenceremove=start_periods=1:start_silence=0.08:start_threshold=-55dB,areverse,"
        "loudnorm=I=-14:TP=-1.0:LRA=11",
        "-ar", "48000", "-ac", "2", "-c:a", "pcm_s16le",
        str(out_wav),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"ffmpeg 音声正規化エラー: {res.stderr}")
    return get_wav_duration(out_wav)


def synth_aivisspeech(cut: Dict[str, Any], raw_wav: Path) -> None:
    style_id = int(cut.get("style_id", 1310138976))
    q_res = requests.post(
        f"{AIVIS_URL}/audio_query",
        params={"text": cut["tts_text"], "speaker": style_id},
        timeout=30,
    )
    q_res.raise_for_status()
    query = q_res.json()
    query["speedScale"] = float(cut.get("speed_scale", 1.03))
    query["intonationScale"] = 1.08 if cut.get("emotion") == "surprised" else 1.00
    s_res = requests.post(
        f"{AIVIS_URL}/synthesis",
        params={"speaker": style_id},
        json=query,
        timeout=60,
    )
    s_res.raise_for_status()
    raw_wav.parent.mkdir(parents=True, exist_ok=True)
    raw_wav.write_bytes(s_res.content)


async def synth_edge_tts_async(cut: Dict[str, Any], voice: str, raw_mp3: Path) -> None:
    import edge_tts

    speed = float(cut.get("speed_scale", 1.02))
    rate_str = f"{int(round((speed - 1.0) * 100)):+d}%"
    comm = edge_tts.Communicate(cut["tts_text"], voice=voice, rate=rate_str)
    raw_mp3.parent.mkdir(parents=True, exist_ok=True)
    await comm.save(str(raw_mp3))


def find_bgm_file() -> Optional[Path]:
    """DartHack_private またはリポジトリ内のダンジョン BGM ファイルを動的に探す。"""
    candidates = [
        REPO_ROOT.parent / "DartHack_private" / "sys" / "flutter" / "assets" / "sounds",
        REPO_ROOT / "sys" / "flutter" / "assets" / "sounds",
    ]
    preferred_names = [
        "amb_title.mp3",
        "amb_dungeon.mp3",
        "bgm_dungeon_01.mp3",
        "bgm_main.mp3",
        "bgm_title.mp3",
    ]
    for base in candidates:
        if not base.exists():
            continue
        for name in preferred_names:
            p = base / name
            if p.exists():
                return p
        for p in sorted(base.glob("bgm*.mp3")):
            return p
    return None


def cut_video_clip(src_mp4: Path, start_sec: float, duration_sec: float, out_mp4: Path) -> None:
    """本編 MP4 から指定区間を映像のみ（無音）で高精度切り出しする。"""
    out_mp4.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-ss", f"{max(0.0, start_sec):.3f}",
        "-i", str(src_mp4),
        "-t", f"{max(0.5, duration_sec + 0.35):.3f}",
        "-an",
        "-c:v", "libx264", "-preset", "fast", "-crf", "16", "-pix_fmt", "yuv420p",
        str(out_mp4),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        raise RuntimeError(f"ffmpeg クリップ切り出しエラー: {res.stderr}")


def build_short(lang: str = "ja", skip_tts: bool = False, recut_clips: bool = False) -> None:
    plan_path = PLAN_DIR / f"shorts_promo_{lang}.json"
    plan = json.loads(plan_path.read_text(encoding="utf-8"))
    src_video = ARTIFACTS_DIR / "output" / f"darthack_tutorial_{lang}.mp4"
    if not src_video.exists():
        raise FileNotFoundError(f"本編完成動画が見つかりません: {src_video}")

    audio_out_dir = ARTIFACTS_DIR / "audio" / f"shorts_{lang}"
    raw_dir = audio_out_dir / "_raw"
    pub_short_dir = PUBLIC_DIR / "shorts" / lang
    pub_short_dir.mkdir(parents=True, exist_ok=True)

    bgm_rel: Optional[str] = None
    bgm_src = find_bgm_file()
    if bgm_src is not None:
        bgm_dst = pub_short_dir / bgm_src.name
        shutil.copy2(bgm_src, bgm_dst)
        bgm_rel = f"shorts/{lang}/{bgm_src.name}"
        print(f"[BGM] {bgm_src.name} -> {bgm_rel}")

    voice = plan.get("speaker", "阿井田 茂" if lang == "ja" else "en-US-AndrewNeural")
    t = 0.0
    cuts_out: List[Dict[str, Any]] = []

    for cut in plan["cuts"]:
        cid = cut["id"]
        wav_out = audio_out_dir / f"{cid}.wav"
        if skip_tts and wav_out.exists():
            dur = get_wav_duration(wav_out)
        else:
            if lang == "ja":
                raw_path = raw_dir / f"{cid}.raw.wav"
                synth_aivisspeech(cut, raw_path)
            else:
                raw_path = raw_dir / f"{cid}.raw.mp3"
                asyncio.run(synth_edge_tts_async(cut, voice, raw_path))
            dur = normalize_and_trim_wav(raw_path, wav_out)

        pub_wav_rel = f"shorts/{lang}/{cid}.wav"
        shutil.copy2(wav_out, PUBLIC_DIR / pub_wav_rel)

        slot_dur = round(dur + float(cut.get("pause_after_sec", 0.35)), 3)
        sub_clips_out: List[Dict[str, Any]] = []
        local_t = 0.0
        for s_idx, sc in enumerate(cut["source_clips"]):
            part_dur = round(slot_dur * float(sc.get("ratio", 1.0)), 3)
            if s_idx == len(cut["source_clips"]) - 1:
                part_dur = round(max(0.4, slot_dur - local_t), 3)
            clip_rel = f"shorts/{lang}/{cid}_c{s_idx}.mp4"
            clip_dst = PUBLIC_DIR / clip_rel
            playback_rate = float(sc.get("playback_rate", 1.0))
            need_src_dur = round(part_dur * playback_rate, 3)
            if recut_clips or not (skip_tts and clip_dst.exists()):
                cut_video_clip(src_video, float(sc["start_sec"]), need_src_dur, clip_dst)
            clip_entry: Dict[str, Any] = {
                "video_file": clip_rel,
                "offset_sec": round(local_t, 3),
                "duration_sec": part_dur,
                "playback_rate": playback_rate,
            }
            if "crop" in sc:
                clip_entry["crop"] = sc["crop"]
            sub_clips_out.append(clip_entry)
            local_t += part_dur

        cuts_out.append(
            {
                "id": cid,
                "start_sec": round(t, 3),
                "duration_sec": slot_dur,
                "audio_duration_sec": dur,
                "audio_file": pub_wav_rel,
                "headline": cut["headline"],
                "subtitle_text": cut["subtitle_text"],
                "highlight_words": cut.get("highlight_words", []),
                "clips": sub_clips_out,
            }
        )
        print(f"[CUT] {cid}: {dur:.2f}s (slot {slot_dur:.2f}s) | {cut['headline'].replace(chr(10), ' ')}")
        t += slot_dur

    timeline = {
        "lang": lang,
        "fps": 30,
        "width": 1080,
        "height": 1920,
        "total_duration_sec": round(t, 3),
        "brand_tag": plan.get("brand_tag", "DARTHACK"),
        "cta_badge": plan.get("cta_badge", ""),
        "bgm_file": bgm_rel,
        "cuts": cuts_out,
    }
    out_json = REMOTION_DIR / f"src/timeline_short_promo_{lang}.json"
    out_json.write_text(json.dumps(timeline, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Saved Shorts timeline: {out_json} (total={t:.2f}s, {len(cuts_out)} cuts)")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--lang", choices=["ja", "en"], default="ja")
    parser.add_argument("--skip-tts", action="store_true", help="既存WAVがあれば再合成をスキップ")
    parser.add_argument("--recut-clips", action="store_true", help="--skip-tts 時でも動画クリップを再切り出しする")
    args = parser.parse_args()
    build_short(args.lang, skip_tts=args.skip_tts, recut_clips=args.recut_clips)


if __name__ == "__main__":
    main()
