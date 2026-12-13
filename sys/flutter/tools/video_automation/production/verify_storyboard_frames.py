"""
品質検証補助ツール：全 focus_cues および重要カットの枠付きプレビュー画像（コンタクトシート）を自動生成する。
最終 MP4 レンダリング前に黄色枠ズレ・文字見切れ・説明と画面の不一致を 100% 目視検査するために使用する。
"""
from __future__ import annotations

import argparse
import json
import subprocess
import tempfile
from pathlib import Path
from typing import Any, Dict, List, Tuple

from PIL import Image, ImageDraw

TOOL_ROOT = Path(__file__).resolve().parents[1]
REMOTION_DIR = TOOL_ROOT / "remotion_project"
PUBLIC_DIR = REMOTION_DIR / "public"
OUT_DIR = TOOL_ROOT / "artifacts" / "verify_sheets"


def extract_frame(video_path: Path, sec: float, out_png: Path) -> bool:
    cmd = [
        "ffmpeg", "-y", "-hide_banner", "-loglevel", "error",
        "-ss", f"{max(0.0, sec):.3f}",
        "-i", str(video_path),
        "-frames:v", "1",
        str(out_png),
    ]
    res = subprocess.run(cmd, capture_output=True)
    return res.returncode == 0 and out_png.exists()


def find_video_time(clips: List[Dict[str, Any]], tl_sec: float) -> Tuple[Path, float] | None:
    for c in clips:
        s = float(c["timeline_start_sec"])
        e = s + float(c["timeline_duration_sec"])
        if s <= tl_sec <= e:
            v_sec = float(c["video_start_sec"]) + (tl_sec - s) * float(c.get("playback_rate", 1.0))
            return PUBLIC_DIR / c["video_file"], v_sec
    return None


def make_contact_sheets(lang: str = "ja") -> None:
    tl_path = REMOTION_DIR / f"src/timeline_full_{lang}.json"
    tl = json.loads(tl_path.read_text(encoding="utf-8"))
    clips = tl["clips"]
    cues = tl["focus_cues"]

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    samples: List[Tuple[str, float, Dict[str, Any] | None]] = []

    # 冒頭モンタージュ（Ch 00）の全カット中央フレーム
    for c in clips:
        if c.get("chapter_id") == "ch00_intro_hook":
            mid = float(c["timeline_start_sec"]) + float(c["timeline_duration_sec"]) * 0.5
            samples.append((f"{c['clip_id']} ({c.get('narration_id', '')})", mid, None))

    # 全 focus_cues の開始+0.6秒フレーム
    for cue in cues:
        t_sample = min(float(cue["end_sec"]) - 0.1, float(cue["start_sec"]) + 0.6)
        samples.append((f"{cue['id']} z={cue['zoom']}", t_sample, cue))

    # 最終エンディングフレーム
    if clips:
        last_c = clips[-1]
        samples.append(("FINAL_OUTRO", float(last_c["timeline_start_sec"]) + float(last_c["timeline_duration_sec"]) * 0.6, None))

    thumb_w, thumb_h = 640, 360
    cols, rows = 3, 3
    per_sheet = cols * rows

    with tempfile.TemporaryDirectory() as tmp:
        tmp_dir = Path(tmp)
        thumbs: List[Image.Image] = []
        for idx, (label, tl_sec, cue) in enumerate(samples):
            found = find_video_time(clips, tl_sec)
            if not found:
                continue
            v_path, v_sec = found
            png = tmp_dir / f"f_{idx:03d}.png"
            if not extract_frame(v_path, v_sec, png):
                continue
            img = Image.open(png).convert("RGB")
            draw = ImageDraw.Draw(img)
            if cue and cue.get("focus_rect"):
                r = cue["focus_rect"]
                draw.rectangle(
                    [r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"]],
                    outline=(255, 213, 79),
                    width=8,
                )
            draw.rectangle([0, 0, 1920, 44], fill=(0, 0, 0))
            draw.text((16, 10), f"#{idx:02d} {label} @ {tl_sec:.1f}s", fill=(255, 255, 255))
            thumbs.append(img.resize((thumb_w, thumb_h), Image.Resampling.LANCZOS))

        for s_idx in range(0, len(thumbs), per_sheet):
            chunk = thumbs[s_idx : s_idx + per_sheet]
            sheet = Image.new("RGB", (cols * thumb_w, rows * thumb_h), (18, 18, 22))
            for i, im in enumerate(chunk):
                sheet.paste(im, ((i % cols) * thumb_w, (i // cols) * thumb_h))
            out_file = OUT_DIR / f"sheet_{lang}_{s_idx // per_sheet + 1:02d}.jpg"
            sheet.save(out_file, quality=88)
            print(f"Saved verify sheet: {out_file} ({len(chunk)} frames)")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--lang", choices=["ja", "en"], default="ja")
    args = parser.parse_args()
    make_contact_sheets(args.lang)


if __name__ == "__main__":
    main()
