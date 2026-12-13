"""
全 11 チャプター（Ch 00 冒頭プロモフック自動モンタージュ ＋ Ch 01〜10 完全攻略）の
Remotion 全編タイムライン JSON (src/timeline_full_{lang}.json) を生成するビルダー。
- Ch 00（冒頭 30 秒フック）：本編録画（溶岩浮遊・光の呪文・パネル展開・戦闘等）から
  ベストショットを 1.8〜3.0 秒ずつ自動抽出し、プロモーション導入モンタージュを構成する。
- Ch 01〜10：各ナレーションセグメントと 1 対 1 の 1.0x 等倍クリップで完全同期配置する。
"""
from __future__ import annotations

import argparse
import json
import shutil
from pathlib import Path
from typing import Any, Dict, List

WORKSPACE = Path(__file__).resolve().parents[1]
PLAN_PATH = WORKSPACE / "plans/tutorial_plan.json"
REC_MANIFEST_PATH = WORKSPACE / "artifacts/recordings/recording_manifest.json"
PROD_DIR = WORKSPACE / "artifacts"
REMOTION_DIR = WORKSPACE / "remotion_project"
PUBLIC_DIR = REMOTION_DIR / "public"


def build_full_timeline(lang: str = "ja") -> None:
    plan = json.loads(PLAN_PATH.read_text(encoding="utf-8"))
    rec_manifest = json.loads(REC_MANIFEST_PATH.read_text(encoding="utf-8"))
    audio_manifest = json.loads(
        (PROD_DIR / f"audio/{lang}/audio_manifest_{lang}.json").read_text(encoding="utf-8")
    )

    fps = int(rec_manifest.get("fps", 30))
    rec_map = {r["chapter_id"]: r for r in rec_manifest["recordings"].get(lang, [])}
    audio_map = {s["id"]: s for s in audio_manifest["segments"]}

    # 録画ファイルを public/videos/{lang}/ へコピー
    pub_videos: Dict[str, str] = {}
    for ch_id, rec_entry in rec_map.items():
        src_video = WORKSPACE / rec_entry["video_path"]
        if src_video.exists():
            pub_rel = f"videos/{lang}/{ch_id}.mp4"
            dst = PUBLIC_DIR / pub_rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src_video, dst)
            pub_videos[ch_id] = pub_rel

    chapters_out: List[Dict[str, Any]] = []
    clips_out: List[Dict[str, Any]] = []
    narrations_out: List[Dict[str, Any]] = []
    focus_cues_out: List[Dict[str, Any]] = []

    t = 0.0

    # --- Chapter 00: 冒頭プロモフック（本編の該当セグメントからピンポイント同期抽出） ---
    ch00 = plan["chapters"][0]
    ch00_start = t
    ch00_nars = ch00["scenes"][0]["narration_ids"]

    def find_seg_window(ch_id: str, seg_id: str, offset_ratio: float, dur_sec: float) -> tuple[str, float, float] | None:
        if ch_id not in rec_map or ch_id not in pub_videos:
            return None
        segs = {s["narration_id"]: s for s in rec_map[ch_id].get("segments", [])}
        if seg_id not in segs:
            return None
        s_start = float(segs[seg_id]["video_start_sec"])
        s_end = float(segs[seg_id]["video_end_sec"])
        s_len = max(0.5, s_end - s_start)
        v_start = round(s_start + max(0.0, (s_len - dur_sec) * offset_ratio), 3)
        v_end = round(min(s_end, v_start + dur_sec), 3)
        if v_end <= v_start + 0.3:
            v_start = s_start
            v_end = min(s_end, s_start + dur_sec)
        return (pub_videos[ch_id], v_start, v_end)

    # 各冒頭ナレーションの前半/後半に対応するピンポイント映像ソース
    intro_cut_plan = {
        "nar_00_01": [
            ("ch01_basic_move_and_ui", "nar_01_07", 0.3),  # パネル展開＆美麗UI
            ("ch01_basic_move_and_ui", "nar_01_08", 0.4),  # 施錠扉を蹴り破る
        ],
        "nar_00_02": [
            ("ch09_lava_and_stairs", "nar_09_02", 0.35),   # 溶岩の上を浮遊横断中！
            ("ch10_advanced_and_outro", "nar_10_04", 0.35),  # 光の魔法書を読むシーン！
        ],
        "nar_00_03": [
            ("ch03_gear_combat_and_basics_wrap", "nar_03_05", 0.45),  # 苔の怪物戦闘
            ("ch10_advanced_and_outro", "nar_10_05", 0.3),  # 光の呪文で部屋が明るくなる！
        ],
    }

    for n_idx, nid in enumerate(ch00_nars):
        seg_audio = audio_map[nid]
        src_wav = PROD_DIR / seg_audio["audio_path"]
        pub_audio_rel = f"audio/{lang}/{nid}.wav"
        dst_wav = PUBLIC_DIR / pub_audio_rel
        dst_wav.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src_wav, dst_wav)

        slot_dur = round(float(seg_audio["actual_duration_sec"]) + float(seg_audio.get("pause_after_sec", 0.4)), 3)
        narrations_out.append(
            {
                "id": nid,
                "scene_id": "sc00_01",
                "audio_file": pub_audio_rel,
                "start_sec": round(t, 3),
                "duration_sec": float(seg_audio["actual_duration_sec"]),
                "subtitle_text": seg_audio["subtitle_text"],
                "highlight_words": seg_audio["highlight_words"],
                "emotion": seg_audio["emotion"],
            }
        )

        planned_cuts = intro_cut_plan.get(nid, [("ch01_basic_move_and_ui", "nar_01_01", 0.2)])
        sub_cuts = len(planned_cuts)
        cut_dur = round(slot_dur / sub_cuts, 3)
        for c_i, (src_cid, src_seg_id, ratio) in enumerate(planned_cuts):
            win = find_seg_window(src_cid, src_seg_id, ratio, cut_dur)
            if win is None and pub_videos:
                first_cid = next(iter(pub_videos))
                win = (pub_videos[first_cid], 0.5, round(0.5 + cut_dur, 3))
            if win is None:
                continue
            v_file, v_start, v_end = win
            clips_out.append(
                {
                    "clip_id": f"clip_intro_{n_idx}_{c_i}",
                    "narration_id": nid,
                    "chapter_id": "ch00_intro_hook",
                    "video_file": v_file,
                    "video_start_sec": v_start,
                    "video_end_sec": v_end,
                    "timeline_start_sec": round(t + c_i * cut_dur, 3),
                    "timeline_duration_sec": round(max(0.4, v_end - v_start), 3),
                    "playback_rate": 1.0,
                }
            )
        t += slot_dur

    chapters_out.append(
        {
            "chapter_id": "ch00_intro_hook",
            "title": ch00[f"title_{lang}"],
            "subtitle": "DARTHACK OFFICIAL GUIDE" if lang == "en" else "DARTHACK 公式チュートリアル完全ガイド",
            "timeline_start_sec": round(ch00_start, 3),
            "timeline_duration_sec": round(t - ch00_start, 3),
        }
    )

    # --- Chapter 01〜10: 各セグメント 1 対 1 等倍完全同期 ---
    for ch_idx, plan_ch in enumerate(plan["chapters"][1:], start=1):
        ch_id = plan_ch["chapter_id"]
        if ch_id not in rec_map or ch_id not in pub_videos:
            print(f"[SKIP] 録画未存在のためスキップ: {ch_id} ({lang})")
            continue

        rec_entry = rec_map[ch_id]
        pub_video_rel = pub_videos[ch_id]
        rec_segs = {s["narration_id"]: s for s in rec_entry.get("segments", [])}
        raw_events = rec_entry.get("events", [])
        scene_map = {sc["scene_id"]: sc for sc in plan_ch["scenes"]}

        ch_start = t
        # チャプター冒頭の短いタイトル余白 (0.8s)
        intro_pad = 0.8
        clips_out.append(
            {
                "clip_id": f"{ch_id}_pad",
                "chapter_id": ch_id,
                "video_file": pub_video_rel,
                "video_start_sec": 0.0,
                "video_end_sec": intro_pad,
                "timeline_start_sec": round(t, 3),
                "timeline_duration_sec": intro_pad,
                "playback_rate": 1.0,
            }
        )
        t += intro_pad

        for sc in plan_ch["scenes"]:
            for nid in sc["narration_ids"]:
                if nid not in rec_segs or nid not in audio_map:
                    continue
                seg_audio = audio_map[nid]
                seg_rec = rec_segs[nid]

                src_wav = PROD_DIR / seg_audio["audio_path"]
                pub_audio_rel = f"audio/{lang}/{nid}.wav"
                dst_wav = PUBLIC_DIR / pub_audio_rel
                dst_wav.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(src_wav, dst_wav)

                v_start = float(seg_rec["video_start_sec"])
                v_end = float(seg_rec["video_end_sec"])
                audio_dur = float(seg_audio["actual_duration_sec"])
                ch_total = float(rec_entry.get("duration_sec", v_end))
                min_needed_end = min(ch_total, v_start + audio_dur + 0.25)
                if min_needed_end > v_end:
                    v_end = round(min_needed_end, 3)
                clip_dur = round(max(0.5, v_end - v_start, audio_dur + 0.2), 3)

                clips_out.append(
                    {
                        "clip_id": f"clip_{nid}",
                        "narration_id": nid,
                        "chapter_id": ch_id,
                        "video_file": pub_video_rel,
                        "video_start_sec": v_start,
                        "video_end_sec": v_end,
                        "timeline_start_sec": round(t, 3),
                        "timeline_duration_sec": clip_dur,
                        "playback_rate": 1.0,
                    }
                )

                narrations_out.append(
                    {
                        "id": nid,
                        "scene_id": sc["scene_id"],
                        "audio_file": pub_audio_rel,
                        "start_sec": round(t, 3),
                        "duration_sec": float(seg_audio["actual_duration_sec"]),
                        "subtitle_text": seg_audio["subtitle_text"],
                        "highlight_words": seg_audio["highlight_words"],
                        "emotion": seg_audio["emotion"],
                    }
                )

                seg_events = [
                    ev for ev in raw_events if v_start <= float(ev["time_sec"]) < v_end
                ]
                vd = scene_map.get(sc["scene_id"], {}).get("visual_directives", {})

                for e_idx, ev in enumerate(seg_events):
                    if not ev.get("focus_rect"):
                        continue
                    # 二刀流解説は画面上の強調対象がないため黄色枠を出さない
                    if nid == "nar_08_04":
                        continue
                    rel_offset = float(ev["time_sec"]) - v_start
                    cue_start = round(t + rel_offset, 3)
                    default_len = 5.2 if nid in ("nar_03_04b", "nar_03_03", "nar_03_02", "nar_07_03", "nar_10_06") else 4.2
                    if ev.get("duration_sec") is not None:
                        default_len = float(ev["duration_sec"])
                    # 最終ポータル枠は確認ダイアログが出る直前で確実に消す
                    if nid == "nar_10_07":
                        default_len = min(default_len, 1.3)
                    cue_end = round(min(t + clip_dur - 0.15, cue_start + default_len), 3)
                    if cue_end <= cue_start + 0.6:
                        continue

                    ev_type = ev["event_type"]
                    frect = dict(ev["focus_rect"])
                    # コンタクトシート目視検証で検出した 3 点の軽微な枠補正
                    if nid in ("nar_01_02", "nar_07_04") and e_idx == 0:
                        frect = {"x": 4, "y": 730, "w": 236, "h": 260}
                    elif nid in ("nar_05_03", "nar_06_03") and frect.get("h", 0) < 90:
                        frect["y"] = int(frect["y"]) + 48
                    elif nid == "nar_10_03":
                        frect = {"x": 4, "y": 95, "w": 1150, "h": 280}
                    zoom = 1.0
                    effect = "none"
                    tip_title = None
                    tip_body = None

                    if ev_type == "ui_click":
                        zoom = 1.12 if ev.get("input_value") not in ("panel_bar", "btn_hash") else 1.0
                        effect = "key_badge_pop"
                    elif ev_type == "curse_shock":
                        zoom = 1.15
                        effect = "curse_shock"
                    elif ev_type == "tip_action":
                        zoom = 1.14
                        effect = "tip_card"
                        if nid == "nar_01_03":
                            tip_title = "NetHack 豆知識：職業ごとの分岐" if lang == "ja" else "NetHack Tip: Role Perks"
                            tip_body = (
                                "騎士（Knight）で始めると『跳躍 (#jump)』専用の案内刻印も出現します！"
                                if lang == "ja"
                                else "Start as a Knight to reveal an exclusive #jump engraving!"
                            )
                        elif nid == "nar_03_02":
                            tip_title = "NetHack 豆知識：モンクの装備" if lang == "ja" else "NetHack Tip: Monk Gear"
                            tip_body = (
                                "武闘家（Monk）では鎧の代わりに『革手袋』が配置されます！"
                                if lang == "ja"
                                else "For Monks, this armor becomes leather gloves instead!"
                            )
                        else:
                            tip_title = "NetHack 豆知識：最強の非常食" if lang == "ja" else "NetHack Tip: Best Ration"
                            tip_body = (
                                "苔の怪物の死体は絶対に腐らない唯一の非常食です！"
                                if lang == "ja"
                                else "Lichen corpses never rot—keep them as emergency rations!"
                            )
                    elif ev_type == "action_start":
                        zoom = 1.0 if nid in ("nar_01_01", "nar_01_02", "nar_05_01") else 1.12
                        effect = "sparkle_success" if vd.get("effect") == "sparkle_success" else "key_badge_pop"

                    # イベント側で明示的な zoom（例: UI強調時の 1.0）が指定されていれば最優先で使用
                    if ev.get("zoom") is not None:
                        zoom = float(ev["zoom"])

                    cue: Dict[str, Any] = {
                        "id": f"cue_{nid}_{e_idx}",
                        "scene_id": sc["scene_id"],
                        "start_sec": cue_start,
                        "end_sec": cue_end,
                        "zoom": zoom,
                        "focus_rect": frect,
                        "key_badge": vd.get(f"key_badge_{lang}"),
                        "effect": effect,
                    }
                    if ev.get("rect_track"):
                        cue["rect_track"] = [
                            {
                                "time_sec": round(t + (float(pt["time_sec"]) - v_start), 3),
                                "rect": pt["rect"],
                            }
                            for pt in ev["rect_track"]
                        ]
                    if ev.get("click_pos"):
                        cue["click_pos"] = ev["click_pos"]
                    if tip_title:
                        cue["tip_title"] = tip_title
                        cue["tip_body"] = tip_body
                    focus_cues_out.append(cue)

                t += clip_dur

        chapters_out.append(
            {
                "chapter_id": ch_id,
                "title": plan_ch[f"title_{lang}"],
                "subtitle": f"CHAPTER {ch_idx:02d}",
                "timeline_start_sec": round(ch_start, 3),
                "timeline_duration_sec": round(t - ch_start, 3),
            }
        )

    total_duration_sec = round(t, 3)
    timeline = {
        "lang": lang,
        "fps": fps,
        "width": 1920,
        "height": 1080,
        "total_duration_sec": total_duration_sec,
        "chapters": chapters_out,
        "clips": clips_out,
        "narrations": narrations_out,
        "focus_cues": focus_cues_out,
    }

    out_json = REMOTION_DIR / f"src/timeline_full_{lang}.json"
    out_json.write_text(json.dumps(timeline, ensure_ascii=False, indent=2), encoding="utf-8")
    print(
        f"Built FULL timeline ({lang}, {fps}fps): {out_json} | total={total_duration_sec:.1f}s "
        f"({total_duration_sec/60:.2f} min) | chapters={len(chapters_out)} | clips={len(clips_out)} | cues={len(focus_cues_out)}"
    )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--lang", choices=["ja", "en", "both"], default="ja")
    args = parser.parse_args()
    langs = ["ja", "en"] if args.lang == "both" else [args.lang]
    for lg in langs:
        build_full_timeline(lang=lg)


if __name__ == "__main__":
    main()
