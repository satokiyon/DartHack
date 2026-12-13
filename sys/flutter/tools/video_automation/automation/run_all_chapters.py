"""
DartHack チュートリアル全 10 チャプター クローズドループ自動プレイ＆音声尺ドリブン同期録画ランナー（v4 完全同期・UI実座標対応版）。
- live_state.json の uiBounds / mapCamera から 1 ピクセル誤差ゼロの実画面座標を取得して focus_rect を記録
- UI（メッセージ・メニュー・拡張コマンド・ステータス）強調時は常に zoom=1.0 を指定して文字見切れゼロを実現
- 各操作・ダイアログ・強調箇所に視聴者が画面を把握できる十分な間（2〜3.5 秒）を組み込み
"""
from __future__ import annotations

import argparse
import json
import sys
import threading
import time
from contextlib import contextmanager
from pathlib import Path
from typing import Any, Dict, List, Optional, Set, Tuple

import pyautogui

sys.path.insert(0, str(Path(__file__).resolve().parent))
from av_recorder import AVChapterRecorder, update_recording_manifest
from state_agent import StateAgent, UI, WALL_CHARS

TOOL_ROOT = Path(__file__).resolve().parents[1]
ARTIFACTS_DIR = TOOL_ROOT / "artifacts"
REC_DIR = ARTIFACTS_DIR / "recordings"
MANIFEST_PATH = REC_DIR / "recording_manifest.json"
AUDIO_ROOT = ARTIFACTS_DIR / "audio"

RECT_HERE_THERE = {"x": 1690, "y": 830, "w": 168, "h": 84}
RECT_PANEL_EXPANDED = {"x": 0, "y": 730, "w": 1920, "h": 350}
RECT_20SEARCH = {"x": 96, "y": 1020, "w": 84, "h": 60}


def load_segment_durations(lang: str) -> Dict[str, float]:
    p = AUDIO_ROOT / lang / f"audio_manifest_{lang}.json"
    data = json.loads(p.read_text(encoding="utf-8"))
    return {
        s["id"]: round(float(s["actual_duration_sec"]) + float(s.get("pause_after_sec", 0.6)), 3)
        for s in data["segments"]
    }


class ChapterSession:
    """dry_run 時は録画・待機を省略し、本番時は 30fps セグメント同期録画を行うラッパー。"""

    def __init__(self, agent: StateAgent, lang: str, chapter_id: str, durs: Dict[str, float]) -> None:
        self.agent = agent
        self.lang = lang
        self.chapter_id = chapter_id
        self.durs = durs
        self.dry_run = agent.dry_run
        self.rec: Optional[AVChapterRecorder] = None

    def __enter__(self) -> "ChapterSession":
        if not self.dry_run:
            self.rec = AVChapterRecorder(REC_DIR / self.lang / f"{self.chapter_id}.mp4", fps=30)
            self.rec.start()
            time.sleep(0.8)
        print(f"\n=== START {self.chapter_id} ({self.lang}, dry_run={self.dry_run}) ===")
        return self

    def begin(self, nar_id: str, scene_id: str) -> None:
        if self.rec:
            self.rec.begin_segment(nar_id, scene_id)

    def end(self, nar_id: str) -> None:
        if self.rec:
            self.rec.end_segment(nar_id, self.durs[nar_id])

    def log(self, scene_id: str, event_type: str, label: str, **kwargs) -> None:
        if self.rec:
            self.rec.log_event(scene_id, event_type, label, **kwargs)

    def wait(self, sec: float) -> None:
        if not self.dry_run and sec > 0:
            time.sleep(sec)

    @contextmanager
    def track_player(
        self,
        scene_id: str,
        event_type: str,
        label: str,
        pad: int = 95,
        zoom: float = 1.0,
    ):
        """移動中の主人公の実画面座標を 0.12s 周期で記録し、滑らかに追従する rect_track イベントを出力する。"""
        if self.dry_run or self.rec is None:
            yield
            return
        t0 = self.rec.elapsed()
        samples: List[Dict[str, Any]] = [{"time_sec": t0, "rect": self.agent.rect_player(pad)}]
        stop_ev = threading.Event()

        def _sampler() -> None:
            while not stop_ev.is_set():
                time.sleep(0.12)
                if self.rec is not None:
                    samples.append({"time_sec": self.rec.elapsed(), "rect": self.agent.rect_player(pad)})

        th = threading.Thread(target=_sampler, daemon=True)
        th.start()
        try:
            yield
        finally:
            stop_ev.set()
            th.join(timeout=1.0)
            t1 = self.rec.elapsed()
            samples.append({"time_sec": t1, "rect": self.agent.rect_player(pad)})
            self.rec.log_event(
                scene_id,
                event_type,
                label,
                focus_rect=samples[0]["rect"],
                zoom=zoom,
                rect_track=samples,
                duration_sec=round(max(1.2, t1 - t0 + 0.3), 3),
                time_sec_override=t0,
            )

    def __exit__(self, exc_type, exc_val, exc_tb) -> None:
        st = self.agent.read_state()
        pos_str = f"tut_pos={self.agent.pos()}" if self.agent._calibrated and st else "uncalibrated"
        print(f"=== END {self.chapter_id} | {pos_str} | status={self.agent.status_joined(st)[:60]} ===")
        if not self.dry_run and self.rec is not None:
            out_img = REC_DIR / f"precheck_{self.lang}" / f"{self.chapter_id}_end.png"
            self.agent.ctrl.save_screenshot(out_img)
            duration = self.rec.stop_and_mux(keep_separate_audio=True)
            update_recording_manifest(
                MANIFEST_PATH,
                lang=self.lang,
                chapter_id=self.chapter_id,
                video_rel_path=f"artifacts/recordings/{self.lang}/{self.chapter_id}.mp4",
                audio_rel_path=f"artifacts/recordings/{self.lang}/{self.chapter_id}.game_audio.wav",
                duration_sec=duration,
                events=self.rec.events,
                segments=self.rec.segments,
                fps=30,
            )


def run_ch01(ag: StateAgent, lang: str, durs: Dict[str, float]) -> None:
    with ChapterSession(ag, lang, "ch01_basic_move_and_ui", durs) as ses:
        ses.wait(0.5)
        # nar_01_00a: 冒険を始める -> 名前入力 (Guide)
        ses.begin("nar_01_00a", "sc01_00")
        ag.ctrl.move_and_click(*UI["title_start"], move_duration=0.35, pause_after=1.0)
        ag.wait_for(lambda s: s.get("overlay") == "askname", timeout=5.0)
        ses.log(
            "sc01_00",
            "ui_click",
            "お名前ダイアログで Guide を入力",
            input_type="mouse",
            input_value="name_input",
            click_pos={"x": UI["name_input"][0], "y": UI["name_input"][1]},
            focus_rect={"x": 660, "y": 180, "w": 600, "h": 680},
            zoom=1.0,
        )
        ses.wait(0.8)
        ag.ctrl.move_and_click(*UI["name_input"], move_duration=0.25, pause_after=0.2)
        for _ in range(15):
            ag.ctrl.press_key("backspace", pause=0.015)
        for ch in "Guide":
            ag.ctrl.write_char(ch, pause=0.06 if ag.dry_run else 0.14)
        ses.wait(0.8)
        ag.ctrl.move_and_click(*UI["name_start_btn"], move_duration=0.25, pause_after=0.6)
        ses.end("nar_01_00a")

        # nar_01_00b: エルフの魔法使い選択 -> チュートリアル突入
        ses.begin("nar_01_00b", "sc01_00")
        for key in ["w", "e", "m"]:
            ag.wait_for(lambda s: s.get("overlay") == "menu", timeout=4.0)
            ses.wait(0.5)
            ag.ctrl.write_char(key, pause=0.45 if ag.dry_run else 0.85)
        ag.wait_for(lambda s: s.get("overlay") in ("text", "anykey", "yn", "menu"), timeout=6.0)
        for _ in range(12):
            st = ag.read_state()
            if not st:
                time.sleep(0.2)
                continue
            ov = st.get("overlay", "none")
            q = st.get("ynQuestion", "")
            mp = st.get("menuPrompt", "")
            if (ov == "yn" and ("チュートリアル" in q or "tutorial" in q.lower())) or (
                ov == "menu" and ("チュートリアル" in mp or "tutorial" in mp.lower())
            ):
                ses.wait(0.8)
                ag.ctrl.write_char("y", pause=1.0)
                break
            elif ov in ("text", "anykey"):
                ses.wait(0.8)
                ag.ctrl.press_key("space", pause=0.6)
            elif ov == "none" and any(k in ag.status_joined(st) for k in ("チュートリアル", "Tutorial")):
                break
            else:
                time.sleep(0.25)
        st_tut = ag.wait_for(
            lambda s: s.get("overlay") == "none"
            and any(k in ag.status_joined(s) for k in ("チュートリアル", "Tutorial")),
            timeout=10.0,
        )
        assert st_tut and any(k in ag.status_joined(st_tut) for k in ("チュートリアル", "Tutorial")), (
            f"チュートリアル突入失敗: status={ag.status_joined(st_tut)}"
        )
        ag.calibrate_origin_from_start()
        # マップを見やすく 3 ノッチズームイン
        pyautogui.moveTo(*UI["map_center_zoom"], duration=0.15)
        for _ in range(3):
            pyautogui.scroll(120)
            time.sleep(0.08)
        pyautogui.moveTo(*UI["idle_cursor"], duration=0.12)
        ses.wait(0.8)
        ses.end("nar_01_00b")

        # nar_01_01: 基本移動 (9,3) -> (6,3)（移動中も主人公を常に中央で追従する rect_track を記録！）
        ses.begin("nar_01_01", "sc01_01")
        ses.wait(0.4)
        with ses.track_player("sc01_01", "action_start", "基本移動 (h)", pad=105, zoom=1.0):
            ses.wait(0.6)
            assert ag.move_to(6, 3, step_pause=0.45), f"Ch01 (6,3) 到達失敗: {ag.pos()}"
            ses.wait(0.6)
        ses.end("nar_01_01")

        # nar_01_02: 斜め移動・方向パッド (6,3) -> (5,2) -> (3,2)
        ses.begin("nar_01_02", "sc01_01")
        ses.log("sc01_01", "action_start", "斜め移動・方向パッド強調", focus_rect=ag.rect_dpad(), zoom=1.0)
        ses.wait(1.5)
        assert ag.move_to(5, 2, step_pause=0.45)
        ses.wait(0.8)
        assert ag.move_to(3, 2, step_pause=0.45)
        ses.end("nar_01_02")

        # nar_01_03: 壁のすき間すり抜け (3,2) -> (2,3) -> (2,5)
        ses.begin("nar_01_03", "sc01_01")
        ses.log("sc01_01", "tip_action", "斜め移動で壁のすき間をすり抜け", focus_rect=ag.rect_map_tiles([(3, 2), (2, 3)], pad=70), zoom=1.12)
        ses.wait(1.2)
        assert ag.move_to(2, 5, step_pause=0.45)
        ses.end("nar_01_03")

        # nar_01_04: 閉じた扉 (2,6) を開けて確実に (2,7) へ到達
        ses.begin("nar_01_04", "sc01_02")
        ses.log("sc01_02", "action_start", "閉じた扉(2,6)を開けて通過", focus_rect=ag.rect_map_tiles([(2, 5), (2, 6), (2, 7)], pad=60), zoom=1.12)
        ses.wait(1.0)
        assert ag.move_to(2, 7, step_pause=0.45), f"Ch01 扉通過失敗: {ag.pos()}"
        ses.end("nar_01_04")

        # nar_01_05: c [閉める] ＋ [ここ] ボタン注目＆クリック
        ses.begin("nar_01_05", "sc01_02")
        ag.close_door_until_closed("k", (2, 6))
        ses.wait(0.6)
        assert ag.move_to(3, 7, step_pause=0.38)
        ses.log(
            "sc01_02",
            "ui_click",
            "[ここ]ボタンをクリック",
            input_type="mouse",
            input_value="btn_here",
            click_pos={"x": UI["btn_here"][0], "y": UI["btn_here"][1]},
            focus_rect=RECT_HERE_THERE,
            zoom=1.0,
        )
        ses.wait(1.6)
        ag.ctrl.move_and_click(*UI["btn_here"], move_duration=0.35, pause_after=0.6)
        ses.end("nar_01_05")

        # nar_01_06: コンテキストメニュー表示 → 閉じて [そこ] ボタン実演 → (5,8)
        ses.begin("nar_01_06", "sc01_02")
        ses.wait(2.5)
        ag.close_menu_or_prompt()
        assert ag.move_to(4, 8, step_pause=0.38)
        ses.log(
            "sc01_02",
            "ui_click",
            "[そこ]ボタンをクリック",
            input_type="mouse",
            input_value="btn_there",
            click_pos={"x": UI["btn_there"][0], "y": UI["btn_there"][1]},
            focus_rect=RECT_HERE_THERE,
            zoom=1.0,
        )
        ses.wait(1.2)
        ag.ctrl.move_and_click(*UI["btn_there"], move_duration=0.35, pause_after=1.6)
        ag.ctrl.move_and_click(*UI["btn_esc"], move_duration=0.2, pause_after=0.3)
        assert ag.move_to(5, 8, step_pause=0.38)
        ses.end("nar_01_06")

        # nar_01_07: パネルバー展開 → (5,9) 施錠扉の目の前へ
        ses.begin("nar_01_07", "sc01_03")
        ag.ensure_panel_expanded(True)
        ses.log(
            "sc01_03",
            "ui_click",
            "パネルバーをタップして全コマンドパネルを展開",
            input_type="mouse",
            input_value="panel_bar",
            click_pos={"x": UI["panel_bar"][0], "y": UI["panel_bar"][1]},
            focus_rect=RECT_PANEL_EXPANDED,
            zoom=1.0,
        )
        ses.wait(2.8)
        assert ag.move_to(5, 9, step_pause=0.4)
        ses.end("nar_01_07")

        # nar_01_08: 施錠扉 (5,10) が確実に砕け散るまで蹴り、南 (5,11) へ抜ける
        ses.begin("nar_01_08", "sc01_03")
        ses.log(
            "sc01_03",
            "action_start",
            "戦闘パネル[蹴る]で施錠扉を蹴り破る",
            input_type="mouse",
            input_value="btn_kick_expanded",
            click_pos={"x": UI["btn_kick_expanded"][0], "y": UI["btn_kick_expanded"][1]},
            focus_rect=ag.rect_map_tiles([(5, 9), (5, 10)], pad=70),
            zoom=1.12,
        )
        ses.wait(1.0)
        ag.kick_door_until_broken("j", (5, 10), max_tries=12)
        ses.wait(1.0)
        ag.ensure_panel_expanded(False)
        assert ag.move_to(5, 11, step_pause=0.4), f"Ch01 施錠扉突破失敗: {ag.pos()}"
        ses.end("nar_01_08")


def run_ch02(ag: StateAgent, lang: str, durs: Dict[str, float]) -> None:
    with ChapterSession(ag, lang, "ch02_look_secrets_and_traps", durs) as ses:
        # nar_02_01: (5,12) 遠見で部屋の「溶岩 (7,15)」と「水たまり (2,14)」にフォーカス！
        ses.begin("nar_02_01", "sc02_01")
        assert ag.move_to(5, 12, step_pause=0.35)
        ag.ctrl.write_char(";", pause=0.5)
        ag.dismiss_blocking_overlay()
        # 溶岩 (7,15) へカーソル移動 (dx=+2, dy=+3 -> n n j)
        ag.ctrl.move_steps("nnj", step_pause=0.25 if not ag.dry_run else 0.08)
        ses.log(
            "sc02_01",
            "action_start",
            "; [遠見] で溶岩(7,15)を確認",
            focus_rect=ag.rect_map_tiles([(7, 15)], pad=65),
            zoom=1.12,
        )
        ses.wait(2.2)
        # 水たまり (2,14) へカーソル移動 (dx=-5, dy=-1 -> y h h h h)
        ag.ctrl.move_steps("yhhhh", step_pause=0.22 if not ag.dry_run else 0.08)
        ses.log(
            "sc02_01",
            "action_start",
            "; [遠見] で水たまり(2,14)を確認",
            focus_rect=ag.rect_map_tiles([(2, 14)], pad=65),
            zoom=1.12,
        )
        ses.wait(2.2)
        ag.exit_object_detection_mode()
        assert ag.move_to(10, 13, step_pause=0.32), f"Ch02 (10,13) 失敗: {ag.pos()}"
        ses.end("nar_02_01")

        # nar_02_02: [20探索] で北 (10,12) と南 (9,15) の両方の隠し扉を確実に発見！
        ses.begin("nar_02_02", "sc02_01")
        ses.log(
            "sc02_01",
            "ui_click",
            "[20探索]ボタンで隠し扉を発見",
            input_type="mouse",
            input_value="btn_20search",
            click_pos={"x": UI["btn_20search"][0], "y": UI["btn_20search"][1]},
            focus_rect=RECT_20SEARCH,
            zoom=1.0,
        )
        ses.wait(1.2)
        ag.search_20_until(lambda s: ag.map_char_at(10, 12, s) not in WALL_CHARS, max_clicks=6)
        # 南の隠し扉 (9,15) の西隣 (8,15) へ移動し、南の隠し扉も確実に発見する！
        assert ag.move_to(8, 15, step_pause=0.32), f"Ch02 (8,15) 失敗: {ag.pos()}"
        ag.search_20_until(lambda s: ag.map_char_at(9, 15, s) not in WALL_CHARS, max_clicks=6)
        ses.wait(1.2)
        ses.end("nar_02_02")

        # nar_02_03: 南の隠し扉 (9,15) に入って (10,15)「外れだ」の刻印をじっくり読む → 北 (10,10) へ！
        ses.begin("nar_02_03", "sc02_01")
        assert ag.move_to(10, 15, step_pause=0.35), f"Ch02 南(10,15) 失敗: {ag.pos()}"
        ses.wait(0.5)
        ses.log(
            "sc02_01",
            "action_start",
            "南の隠し扉の先は『外れだ』！",
            focus_rect=ag.rect_message(),
            zoom=1.0,
        )
        ses.wait(2.8)
        assert ag.move_to(10, 10, step_pause=0.3), f"Ch02 (10,10) 失敗: {ag.pos()}"
        ses.end("nar_02_03")

        # nar_02_04: 暗い通路 (10,9)〜(15,10) を抜けて (15,11) へ
        ses.begin("nar_02_04", "sc02_02")
        ses.log("sc02_02", "action_start", "暗い通路を進む", focus_rect=ag.rect_player(110), zoom=1.0)
        assert ag.move_to(15, 11, step_pause=0.32), f"Ch02 暗い通路失敗: {ag.pos()}"
        ses.end("nar_02_04")

        # nar_02_05: (15,11) 周囲5マスの罠4つを [20探索] で全露出
        ses.begin("nar_02_05", "sc02_02")
        ses.log("sc02_02", "curse_shock", "すぐ近くに罠が4つある！[20探索]で発見", focus_rect=ag.rect_player(130), zoom=1.12)
        ses.wait(1.2)
        trap_candidates = [(14, 11), (14, 12), (15, 12), (16, 12), (16, 11)]
        ag.search_20_until(
            lambda s: sum(1 for xy in trap_candidates if ag.map_char_at(*xy, s) == "^") >= 4,
            max_clicks=6,
        )
        ses.wait(1.8)
        ses.end("nar_02_05")

        # nar_02_06: クモの巣 (15,16) に実際に引っかかり、もがいて脱出してから (17,13) へ！
        ses.begin("nar_02_06", "sc02_02")
        traps: Set[Tuple[int, int]] = {xy for xy in trap_candidates if ag.map_char_at(*xy) == "^"}
        if not ag.move_to(15, 15, extra_blocked=traps, step_pause=0.3):
            assert ag.move_to(15, 15, step_pause=0.3)
        ses.wait(0.6)
        # クモの巣 (15,16) に実際に踏み込んで引っかかる！
        ag.ctrl.write_char("j", pause=0.55)
        ag.dismiss_blocking_overlay()
        ses.log(
            "sc02_02",
            "curse_shock",
            "クモの巣に引っかかった！もがいて脱出",
            focus_rect=ag.rect_message(),
            zoom=1.0,
        )
        ses.wait(2.2)
        # 北 (k) へ何度かもがいて (15,15) へ脱出！
        for _ in range(15):
            if ag.pos() == (15, 15):
                break
            ag.ctrl.write_char("k", pause=0.25 if ag.dry_run else 0.5)
            ag.dismiss_blocking_overlay()
        ses.wait(1.0)
        assert ag.move_to(17, 13, step_pause=0.3), f"Ch02 (17,13) 失敗: {ag.pos()}"
        ses.end("nar_02_06")


def run_ch03(ag: StateAgent, lang: str, durs: Dict[str, float]) -> None:
    with ChapterSession(ag, lang, "ch03_gear_combat_and_basics_wrap", durs) as ses:
        # nar_03_01: '#' 拡張コマンド検索ウィンドウの外枠全体をじっくり見せる (zoom=1.0)
        ses.begin("nar_03_01", "sc03_01")
        ag.ctrl.move_and_click(*UI["btn_hash"], move_duration=0.3, pause_after=0.5)
        ag.wait_for(lambda s: s.get("overlay") == "menu", timeout=3.0)
        ses.wait(0.25)
        ses.log(
            "sc03_01",
            "ui_click",
            "'#' キーで拡張コマンド検索ウィンドウを表示",
            input_type="mouse",
            input_value="btn_hash",
            click_pos={"x": UI["btn_hash"][0], "y": UI["btn_hash"][1]},
            focus_rect=ag.rect_menu_container(pad=10),
            zoom=1.0,
        )
        ses.wait(3.2)
        ag.close_menu_or_prompt()
        assert ag.move_to(19, 14, step_pause=0.32), f"Ch03 (19,14) 失敗: {ag.pos()}"
        ses.end("nar_03_01")

        # nar_03_02: 革鎧を拾う → W [着る] で画面上部の革鎧行を正確に囲みじっくり見せて装備！
        ses.begin("nar_03_02", "sc03_01")
        ag.ctrl.write_char(",", pause=0.6)
        ag.dismiss_blocking_overlay()
        ses.wait(1.2)
        ag.ctrl.write_char("W", pause=0.5)
        st = ag.wait_for(lambda s: s.get("overlay") in ("menu", "yn"), timeout=3.0)
        if st and st.get("overlay") == "yn":
            ag.ctrl.write_char("?", pause=0.45)
            ag.wait_for(lambda s: s.get("overlay") == "menu", timeout=3.0)
        ses.wait(0.3)
        ses.log(
            "sc03_01",
            "tip_action",
            "W [着る] メニューから革鎧を選んで装備",
            focus_rect=ag.rect_menu_item(["革鎧", "革の鎧", "leather armor", "armor"], pad=12),
            zoom=1.0,
        )
        ses.wait(3.0)
        ag.select_menu_by_keywords(["革鎧", "革の鎧", "leather armor", "armor"])
        ses.wait(1.2)
        assert ag.move_to(20, 16, step_pause=0.35)
        ses.end("nar_03_02")

        # nar_03_03: i [持ち物] で画面上部の「革鎧(装備中)」を正確に囲み 3.5 秒じっくり見せる！
        ses.begin("nar_03_03", "sc03_01")
        ag.ctrl.move_and_click(*UI["btn_inv"], move_duration=0.3, pause_after=0.5)
        ag.wait_for(lambda s: s.get("overlay") == "menu", timeout=3.0)
        ses.wait(0.3)
        ses.log(
            "sc03_01",
            "ui_click",
            "i [持ち物] で革鎧(装備中)を確認",
            focus_rect=ag.rect_menu_item(["革鎧", "革の鎧", "leather armor", "armor"], pad=12),
            zoom=1.0,
        )
        ses.wait(3.5)
        ag.close_menu_or_prompt()
        assert ag.move_to(21, 15, step_pause=0.35)
        ses.end("nar_03_03")

        # nar_03_04: 短剣を拾って w [構える] で装備 → クモの巣 (15,15) へ戻って #untrap 実演！
        ses.begin("nar_03_04", "sc03_02")
        ag.ctrl.write_char(",", pause=0.6)
        ag.dismiss_blocking_overlay()
        ses.wait(1.0)
        ag.ctrl.write_char("w", pause=0.5)
        st = ag.wait_for(lambda s: s.get("overlay") in ("menu", "yn"), timeout=3.0)
        if st and st.get("overlay") == "yn":
            ag.ctrl.write_char("?", pause=0.45)
            ag.wait_for(lambda s: s.get("overlay") == "menu", timeout=3.0)
        ses.wait(0.3)
        ses.log(
            "sc03_02",
            "ui_click",
            "w [構える] で短剣を装備",
            focus_rect=ag.rect_menu_item(["短剣", "ダガー", "dagger"], pad=12),
            zoom=1.0,
        )
        ses.wait(2.5)
        ag.select_menu_by_keywords(["短剣", "ダガー", "dagger"])
        ses.wait(1.0)
        # クモの巣の前 (15,15) へ戻って #untrap でクモの巣 (15,16) を解除！
        assert ag.move_to(15, 15, step_pause=0.25), f"Ch03 クモの巣戻り失敗: {ag.pos()}"
        ses.log(
            "sc03_02",
            "action_start",
            "短剣装備で #untrap [罠解除] を実行しクモの巣を除去！",
            focus_rect=ag.rect_map_tiles([(15, 15), (15, 16)], pad=70),
            zoom=1.12,
        )
        for _ in range(4):
            ag.ctrl.write_char("#", pause=0.3)
            pyautogui.write("untrap", interval=0.03)
            ag.ctrl.press_key("enter", pause=0.4)
            ag.ctrl.write_char("j", pause=0.5)
            ag.dismiss_blocking_overlay()
            if ag.map_char_at(15, 16) != "^":
                break
        ses.wait(1.8)
        assert ag.move_to(23, 14, step_pause=0.25), f"Ch03 (23,14) 失敗: {ag.pos()}"
        ses.end("nar_03_04")

        # nar_03_04b: / [調べる] -> 地図上の何か -> 苔の怪物へカーソル -> メッセージをじっくり見せる！
        ses.begin("nar_03_04b", "sc03_02")
        ses.wait(0.6)
        ag.ctrl.move_and_click(*UI["btn_whatis"], move_duration=0.35, pause_after=0.6)
        ag.wait_for(lambda s: s.get("overlay") == "menu", timeout=3.0)
        ses.wait(1.2)  # 「調べる」メニューをしっかり見せる
        ag.ctrl.write_char("/", pause=0.5)  # 地図上の何か
        ag.dismiss_blocking_overlay()
        ses.wait(0.8)
        ag.ctrl.write_char("j", pause=0.6)  # 南(23,15)の苔の怪物へカーソル移動
        ses.wait(1.0)
        ag.ctrl.write_char(".", pause=0.6)  # 正体メッセージを表示！
        ses.wait(0.3)
        ses.log(
            "sc03_02",
            "ui_click",
            "/ [調べる] の結果：『苔の怪物』メッセージを確認",
            focus_rect=ag.rect_message(),
            zoom=1.0,
        )
        ses.wait(3.2)  # 「苔の怪物」メッセージをたっぷり見せる！
        ag.exit_object_detection_mode()
        ses.end("nar_03_04b")

        # nar_03_05: 一呼吸おいてから「正体は苔の怪物！」→ 体当たりで討伐！
        ses.begin("nar_03_05", "sc03_02")
        ses.log(
            "sc03_02",
            "action_start",
            "苔の怪物に体当たりして初討伐！",
            focus_rect=ag.rect_map_tiles([(23, 14), (23, 15)], pad=70),
            zoom=1.14,
        )
        ses.wait(2.2)  # 「正体は苔の怪物！」の説明が一呼吸終わってから攻撃開始！
        for _ in range(15):
            if ag.pos() == (23, 15):
                break
            ag.ctrl.write_char("j", pause=0.25 if ag.dry_run else 0.5)
            ag.dismiss_blocking_overlay()
        ses.wait(1.2)
        ses.end("nar_03_05")

        # nar_03_06: (25,16) 基本編完了メッセージを正確な枠＋zoom=1.0 で全文表示 → (25,13) 岩の前
        ses.begin("nar_03_06", "sc03_02")
        assert ag.move_to(25, 16, step_pause=0.32)
        ses.wait(0.4)
        ses.log(
            "sc03_02",
            "action_start",
            "基本編完了！ガイドブック・探索モード案内",
            focus_rect=ag.rect_message(),
            zoom=1.0,
        )
        ses.wait(3.2)
        assert ag.move_to(25, 13, step_pause=0.32)
        ses.end("nar_03_06")


def run_ch04(ag: StateAgent, lang: str, durs: Dict[str, float]) -> None:
    with ChapterSession(ag, lang, "ch04_boulder_and_curse", durs) as ses:
        # nar_04_01: 岩 (25,12) を北へ押し動かす -> (27,9)
        ses.begin("nar_04_01", "sc04_01")
        ses.log("sc04_01", "action_start", "巨大な岩を押して動かす", focus_rect=ag.rect_map_tiles([(25, 13), (25, 12)], pad=70), zoom=1.12)
        ses.wait(0.8)
        for _ in range(6):
            if ag.pos()[1] <= 11:
                break
            ag.ctrl.write_char("k", pause=0.4)
            ag.dismiss_blocking_overlay()
        assert ag.move_to(27, 9, step_pause=0.32), f"Ch04 (27,9) 失敗: {ag.pos()}"
        ses.end("nar_04_01")

        # nar_04_02: T [脱ぐ] → 呪われていて脱げないメッセージを正確な枠＋zoom=1.0で表示！
        ses.begin("nar_04_02", "sc04_01")
        ag.ctrl.write_char("T", pause=0.55)
        ag.select_menu_by_keywords(["革鎧", "革の鎧", "leather armor"])
        ses.wait(0.35)
        ses.log(
            "sc04_01",
            "curse_shock",
            "T [脱ぐ] → 呪われていて脱げない！",
            focus_rect=ag.rect_message(),
            zoom=1.0,
        )
        ses.wait(2.5)
        ses.end("nar_04_02")

        # nar_04_03: 呪い解説（メッセージをもうしばらく見せてから） -> (23,11) 解呪の巻物の上へ
        ses.begin("nar_04_03", "sc04_01")
        ses.wait(2.2)
        assert ag.move_to(23, 11, step_pause=0.32), f"Ch04 (23,11) 失敗: {ag.pos()}"
        ses.end("nar_04_03")

        # nar_04_04: 解呪の巻物を拾う
        ses.begin("nar_04_04", "sc04_02")
        ses.log("sc04_02", "action_start", "祝福された解呪の巻物を拾う", focus_rect=ag.rect_player(100), zoom=1.12)
        ses.wait(0.8)
        ag.ctrl.write_char(",", pause=0.6)
        ag.dismiss_blocking_overlay()
        ses.wait(1.2)
        ses.end("nar_04_04")

        # nar_04_05: r [読む] で解呪メッセージを正確な枠＋zoom=1.0で見せる → T [脱ぐ] → (15,5)
        ses.begin("nar_04_05", "sc04_02")
        ag.ctrl.write_char("r", pause=0.55)
        ag.select_menu_by_keywords(["解呪", "remove curse", "巻物", "scroll"])
        ag.dismiss_blocking_overlay()
        ses.wait(0.35)
        ses.log(
            "sc04_02",
            "action_start",
            "解呪の巻物を読んで呪いが解けた！",
            focus_rect=ag.rect_message(),
            zoom=1.0,
        )
        ses.wait(2.8)
        ag.ctrl.write_char("T", pause=0.55)
        ag.select_menu_by_keywords(["革鎧", "革の鎧", "leather armor"])
        ses.wait(1.2)
        assert ag.move_to(15, 5, step_pause=0.26), f"Ch04 (15,5) 失敗: {ag.pos()}"
        ses.end("nar_04_05")


def run_ch05(ag: StateAgent, lang: str, durs: Dict[str, float]) -> None:
    with ChapterSession(ag, lang, "ch05_weight_and_slider", durs) as ses:
        # nar_05_01: 石を拾って重荷確認 -> (22,4)
        ses.begin("nar_05_01", "sc05_01")
        for rx, ry in [(15, 5), (14, 5), (14, 4)]:
            ag.move_to(rx, ry, step_pause=0.28)
            ag.ctrl.write_char(",", pause=0.45)
            ag.dismiss_blocking_overlay()
            if any(k in ag.status_joined() for k in ("重荷", "Burdened", "圧迫", "Stressed")):
                break
        ses.log("sc05_01", "action_start", "ステータス欄『重荷』を確認", focus_rect=ag.rect_status(), zoom=1.0)
        ses.wait(2.2)
        assert ag.move_to(22, 4, step_pause=0.3), f"Ch05 (22,4) 失敗: {ag.pos()}"
        ses.end("nar_05_01")

        # nar_05_02: d [置く] メニューを開く
        ses.begin("nar_05_02", "sc05_01")
        ses.wait(1.0)
        ag.ctrl.write_char("d", pause=0.6)
        st = ag.wait_for(lambda s: s.get("overlay") in ("menu", "yn"), timeout=3.0)
        if st and st.get("overlay") == "yn":
            ag.ctrl.write_char("?", pause=0.45)
            ag.wait_for(lambda s: s.get("overlay") == "menu", timeout=3.0)
        ses.wait(1.5)
        ses.end("nar_05_02")

        # nar_05_03: 石の束から一部だけドロップし、10個を手元に残す！ -> (26,4) イエローモールド射線へ
        ses.begin("nar_05_03", "sc05_01")
        ses.log(
            "sc05_01",
            "ui_click",
            "個数を指定して石を一部だけドロップ（10個残す）",
            focus_rect=ag.rect_menu_item(["石", "rock"], pad=12),
            zoom=1.0,
        )
        ag.drop_partial_rocks(keep_count=10, view_pause=2.4)
        ses.wait(1.2)
        assert ag.move_to(26, 4, step_pause=0.28), f"Ch05 (26,4) 失敗: {ag.pos()}"
        ses.end("nar_05_03")


def run_ch06(ag: StateAgent, lang: str, durs: Dict[str, float]) -> None:
    with ChapterSession(ag, lang, "ch06_ranged_combat", durs) as ses:
        # nar_06_01: 部屋の中のイエローモールド (26,2) を射線 (26,4) から紹介
        ses.begin("nar_06_01", "sc06_01")
        ses.log(
            "sc06_01",
            "action_start",
            "イエローモールド(26,2)を射線上から確認",
            focus_rect=ag.rect_map_tiles([(26, 2), (26, 4)], pad=60),
            zoom=1.12,
        )
        ses.wait(2.5)
        ses.end("nar_06_01")

        # nar_06_02: t [投げる] で先ほど残した石を北 (k) のイエローモールドに投げて撃破！ -> (37,3) スリングへ
        ses.begin("nar_06_02", "sc06_01")
        ses.log(
            "sc06_01",
            "action_start",
            "t [投げる] で石をイエローモールドに命中させる！",
            focus_rect=ag.rect_map_tiles([(26, 2), (26, 4)], pad=65),
            zoom=1.12,
        )
        for _ in range(6):
            if ag.map_char_at(26, 2) in (".", " ", "`", "*"):
                break
            ag.ctrl.write_char("t", pause=0.45)
            if ag.select_menu_by_keywords(["石", "rock"], fallback_first=False):
                ag.ctrl.write_char("k", pause=0.65)
                ag.dismiss_blocking_overlay()
            else:
                ag.close_menu_or_prompt()
                break
        ses.wait(1.5)
        assert ag.move_to(37, 3, step_pause=0.25), f"Ch06 (37,3) 失敗: {ag.pos()}"
        ses.end("nar_06_02")

        # nar_06_03: スリングを拾って構え、石を矢筒(Q)へ装填 -> (33,2) 狼(29,2)の真東射線へ！
        ses.begin("nar_06_03", "sc06_02")
        ag.ctrl.write_char(",", pause=0.5)
        ag.dismiss_blocking_overlay()
        ag.ctrl.write_char("w", pause=0.5)
        ag.select_menu_by_keywords(["スリング", "投石器", "sling"])
        ses.wait(0.8)
        ag.ctrl.write_char("Q", pause=0.5)
        st = ag.wait_for(lambda s: s.get("overlay") in ("menu", "yn"), timeout=3.0)
        if st and st.get("overlay") == "yn":
            ag.ctrl.write_char("?", pause=0.45)
            ag.wait_for(lambda s: s.get("overlay") == "menu", timeout=3.0)
        ses.log(
            "sc06_02",
            "ui_click",
            "Q [矢筒] に石をセット",
            focus_rect=ag.rect_menu_item(["石", "rock"], pad=12),
            zoom=1.0,
        )
        ses.wait(2.2)
        ag.select_menu_by_keywords(["石", "rock"])
        ag.close_menu_or_prompt()
        assert ag.move_to(33, 2, step_pause=0.28), f"Ch06 (33,2) 失敗: {ag.pos()}"
        ses.end("nar_06_03")

        # nar_06_04: . [待機] で 1 ターン待つ
        ses.begin("nar_06_04", "sc06_02")
        ses.log("sc06_02", "action_start", ". [待機] で1ターン待つ", focus_rect=ag.rect_map_tiles([(29, 2), (33, 2)], pad=60), zoom=1.1)
        ses.wait(0.8)
        ag.ctrl.write_char(".", pause=0.9)
        ag.ctrl.write_char(".", pause=0.9)
        ses.end("nar_06_04")

        # nar_06_05: f [射撃] で西 (h) の狼 (29,2) に石を撃ち込んで撃退！ -> (41,6) 大箱へ
        ses.begin("nar_06_05", "sc06_02")
        ses.log(
            "sc06_02",
            "action_start",
            "f [射撃] で狼に石を撃ち込み撃退！",
            focus_rect=ag.rect_map_tiles([(29, 2), (33, 2)], pad=65),
            zoom=1.12,
        )
        for _ in range(6):
            if any(k in ag.messages_joined() for k in ("倒した", "killed", "殺した")):
                break
            ag.ctrl.move_and_click(*UI["btn_fire"], move_duration=0.22, pause_after=0.35)
            st = ag.read_state()
            if st and st.get("overlay") == "menu":
                ag.select_menu_by_keywords(["石", "rock"])
            ag.ctrl.write_char("h", pause=0.6)
            ag.dismiss_blocking_overlay()
            ag.close_menu_or_prompt()
        ses.wait(1.4)
        assert ag.move_to(41, 6, step_pause=0.24), f"Ch06 (41,6) 失敗: {ag.pos()}"
        ses.end("nar_06_05")


def run_ch07(ag: StateAgent, lang: str, durs: Dict[str, float]) -> None:
    with ChapterSession(ag, lang, "ch07_containers_wands_travel", durs) as ses:
        # nar_07_01: 大きな箱で #loot [あさる] → 隠し扉探知の杖を確実に取り出す！
        ses.begin("nar_07_01", "sc07_01")
        ses.log("sc07_01", "action_start", "#loot [あさる] で大きな箱から杖を取り出す", focus_rect=ag.rect_menu_container(pad=10), zoom=1.0)
        ok = ag.loot_item_from_container(["杖", "wand"], view_pause=2.2)
        assert ok, "Ch07 大箱からの杖取得に失敗！"
        ses.end("nar_07_01")

        # nar_07_02: #tip 紹介 -> (42,5) 部屋の隠し扉3つを見渡せる位置へ
        ses.begin("nar_07_02", "sc07_01")
        assert ag.move_to(42, 5, step_pause=0.32)
        ses.log("sc07_01", "action_start", "隠し扉探知の杖を入手", focus_rect=ag.rect_player(110), zoom=1.0)
        ses.wait(1.5)
        ses.end("nar_07_02")

        # nar_07_03: z [杖] を振って部屋の隠し扉 3 つ ((39,2), (38,8), (46,9)) が出現する瞬間を見せる！
        ses.begin("nar_07_03", "sc07_01")
        ag.ctrl.write_char("z", pause=0.55)
        ag.select_menu_by_keywords(["杖", "wand"])
        ag.dismiss_blocking_overlay()
        ses.wait(0.4)
        ses.log(
            "sc07_01",
            "action_start",
            "z [杖] 一振りで隠し扉が3つ一斉に出現！",
            focus_rect=ag.rect_map_tiles([(39, 2), (38, 8), (46, 9)], pad=45),
            zoom=1.0,
        )
        ses.wait(3.2)
        assert ag.move_to(34, 9, step_pause=0.25), f"Ch07 (34,9) 失敗: {ag.pos()}"
        ses.end("nar_07_03")

        # nar_07_04: 長い通路で g [走る] ＋途中の隠し扉 (28,13) を [20探索] で見つけて開けて部屋(27,13)に入る！
        ses.begin("nar_07_04", "sc07_02")
        ses.log("sc07_02", "action_start", "g [走る] で通路を進み途中の隠し扉を発見！", focus_rect=ag.rect_dpad(), zoom=1.0)
        ag.ctrl.write_char("g", pause=0.28)
        ag.ctrl.write_char("h", pause=0.7)
        # 長い縦通路の途中 (29,13) へ移動し、西の隠し扉 (28,13) を [20探索] で発見して中 (27,13) へ入る！
        assert ag.move_to(29, 13, step_pause=0.26), f"Ch07 (29,13) 失敗: {ag.pos()}"
        ag.search_20_until(lambda s: ag.map_char_at(28, 13, s) not in WALL_CHARS, max_clicks=6)
        ses.log(
            "sc07_02",
            "action_start",
            "通路の途中の隠し扉を開けて部屋に入る",
            focus_rect=ag.rect_map_tiles([(27, 13), (28, 13), (29, 13)], pad=70),
            zoom=1.12,
        )
        ses.wait(1.2)
        assert ag.move_to(27, 13, step_pause=0.35), f"Ch07 隠し部屋(27,13) 失敗: {ag.pos()}"
        ses.wait(1.5)
        assert ag.move_to(35, 15, step_pause=0.3), f"Ch07 (35,15) 失敗: {ag.pos()}"
        ses.end("nar_07_04")

        # nar_07_05: 横断移動 -> (50,3) 食料エリア
        ses.begin("nar_07_05", "sc07_02")
        ses.log("sc07_02", "action_start", "_ [移動]（マップタップ）で横断移動", focus_rect=ag.rect_player(120), zoom=1.0)
        assert ag.move_to(50, 3, step_pause=0.2), f"Ch07 (50,3) 失敗: {ag.pos()}"
        ses.end("nar_07_05")


def run_ch08(ag: StateAgent, lang: str, durs: Dict[str, float]) -> None:
    with ChapterSession(ag, lang, "ch08_eat_and_twoweapon", durs) as ses:
        # nar_08_01: e [食べる]
        ses.begin("nar_08_01", "sc08_01")
        ses.log("sc08_01", "action_start", "食料を e [食べる]", focus_rect=ag.rect_player(110), zoom=1.12)
        ag.ctrl.move_and_click(*UI["btn_eat"], move_duration=0.3, pause_after=0.6)
        st = ag.read_state()
        if st and st.get("overlay") == "yn":
            ses.wait(1.2)
            ag.ctrl.write_char("y", pause=0.55)
        elif st and st.get("overlay") == "menu":
            ses.wait(1.8)
            ag.select_menu_by_keywords(["リンゴ", "キャンディ", "apple", "candy"])
        ag.close_menu_or_prompt()
        ses.wait(1.2)
        ses.end("nar_08_01")

        # nar_08_02: 苔の怪物の死体豆知識 -> (43,13) ナイフの上
        ses.begin("nar_08_02", "sc08_01")
        ses.log("sc08_01", "tip_action", "苔の怪物の死体は絶対に腐らない非常食！", focus_rect=ag.rect_player(110), zoom=1.12)
        ses.wait(1.5)
        assert ag.move_to(43, 13, step_pause=0.25), f"Ch08 (43,13) 失敗: {ag.pos()}"
        ses.end("nar_08_02")

        # nar_08_03: ナイフ・短剣を拾い (43,16) で x [持ち替]
        ses.begin("nar_08_03", "sc08_02")
        ag.ctrl.write_char(",", pause=0.45)
        ag.move_to(43, 14, step_pause=0.28)
        ag.ctrl.write_char(",", pause=0.45)
        assert ag.move_to(43, 16, step_pause=0.28)
        ses.log("sc08_02", "action_start", "x [持ち替] で武器を素早くスワップ", focus_rect=ag.rect_message(), zoom=1.0)
        ag.ctrl.write_char("x", pause=0.7)
        ses.wait(1.8)
        ses.end("nar_08_03")

        # nar_08_04: 二刀流解説（実演対象なしのため黄色枠なし） -> (48,7) 浮遊の指輪の上
        ses.begin("nar_08_04", "sc08_02")
        assert ag.move_to(48, 7, step_pause=0.25), f"Ch08 (48,7) 失敗: {ag.pos()}"
        ses.end("nar_08_04")


def run_ch09(ag: StateAgent, lang: str, durs: Dict[str, float]) -> None:
    with ChapterSession(ag, lang, "ch09_lava_and_stairs", durs) as ses:
        # nar_09_01: 浮遊の指輪を拾い、溶岩の真北・隣のマス (48,12) まで進んでから強調（字幕と重ならない！）
        ses.begin("nar_09_01", "sc09_01")
        ag.ctrl.write_char(",", pause=0.55)
        ag.dismiss_blocking_overlay()
        assert ag.move_to(48, 12, step_pause=0.32), f"Ch09 (48,12) 失敗: {ag.pos()}"
        ses.wait(0.35)
        ses.log("sc09_01", "curse_shock", "目の前に真っ赤な溶岩！", focus_rect=ag.rect_map_tiles([(47, 13), (49, 14)], pad=40), zoom=1.0)
        ses.wait(2.2)
        ses.end("nar_09_01")

        # nar_09_02: P [はめる] で浮遊確認 → 溶岩横断中は主人公を常に中央で追従する rect_track を記録！
        ses.begin("nar_09_02", "sc09_01")
        ag.ctrl.write_char("P", pause=0.55)
        ag.select_menu_by_keywords(["浮遊", "levitation", "指輪", "ring"])
        ag.wait_for(lambda s: any(k in ag.status_joined(s) for k in ("浮遊", "Lev")), timeout=3.0)
        with ses.track_player("sc09_01", "action_start", "P [はめる] で浮遊し溶岩を横断！", pad=95, zoom=1.0):
            assert ag.move_to(48, 16, allow_lava=True, step_pause=0.45), f"Ch09 溶岩横断失敗: {ag.pos()}"
            ses.wait(0.6)
        ses.end("nar_09_02")

        # nar_09_03: R [外す] で着地 → 階段 (58,10) へ
        ses.begin("nar_09_03", "sc09_01")
        ses.log("sc09_01", "action_start", "R [外す] で指輪を外して安全に着地", focus_rect=ag.rect_message(), zoom=1.0)
        ag.ctrl.write_char("R", pause=0.55)
        ag.select_menu_by_keywords(["浮遊", "levitation", "指輪", "ring"])
        ses.wait(1.5)
        assert ag.move_to(58, 10, step_pause=0.24), f"Ch09 (58,10) 失敗: {ag.pos()}"
        ses.end("nar_09_03")

        # nar_09_04: > [下りる] で tut-2.lua（チュートリアル:2）へ
        ses.begin("nar_09_04", "sc09_02")
        ses.log("sc09_02", "action_start", "> [下りる] でチュートリアル2階へ移動", focus_rect=ag.rect_player(110), zoom=1.0)
        ses.wait(0.8)
        ag.ctrl.write_char(">", pause=0.9)
        ag.wait_for(lambda s: any(k in ag.status_joined(s) for k in (":2", "2")), timeout=4.0)
        ses.wait(1.5)
        ses.end("nar_09_04")

        # nar_09_05: < [上る] で tut-1.lua へ帰還 → (70,13)
        ses.begin("nar_09_05", "sc09_02")
        ses.log("sc09_02", "action_start", "< [上る] で1階へ帰還", focus_rect=ag.rect_player(110), zoom=1.0)
        ses.wait(0.8)
        ag.ctrl.write_char("<", pause=0.9)
        ag.wait_for(lambda s: any(k in ag.status_joined(s) for k in (":1", "1")), timeout=4.0)
        assert ag.move_to(70, 13, step_pause=0.22), f"Ch09 (70,13) 失敗: {ag.pos()}"
        ses.end("nar_09_05")


def run_ch10(ag: StateAgent, lang: str, durs: Dict[str, float]) -> None:
    with ChapterSession(ag, lang, "ch10_advanced_and_outro", durs) as ses:
        # nar_10_01: 狭いすき間エリア (70,13) 紹介
        ses.begin("nar_10_01", "sc10_01")
        ses.log("sc10_01", "action_start", "南東の『狭いすき間』エリア", focus_rect=ag.rect_map_tiles([(70, 13), (73, 16)], pad=70), zoom=1.1)
        ses.wait(2.2)
        ses.end("nar_10_01")

        # nar_10_02: D [複数置] メニューをじっくり見せて閉じ、そのまま北の呪文エリアへ進む！
        ses.begin("nar_10_02", "sc10_01")
        ag.ctrl.write_char("D", pause=0.6)
        ag.wait_for(lambda s: s.get("overlay") == "menu", timeout=3.0)
        ses.log(
            "sc10_01",
            "ui_click",
            "D [複数置] で複数アイテムを一気にドロップ可能",
            focus_rect=ag.rect_menu_container(pad=10),
            zoom=1.0,
        )
        ses.wait(2.8)
        ag.close_menu_or_prompt()
        ses.wait(0.8)
        ses.end("nar_10_02")

        # nar_10_03: 北の呪文エリア (57,2) へ移動 → + [呪文] で呪文一覧をじっくり表示
        ses.begin("nar_10_03", "sc10_02")
        assert ag.move_to(57, 2, step_pause=0.22), f"Ch10 (57,2) 失敗: {ag.pos()}"
        ag.ctrl.write_char("+", pause=0.55)
        ag.wait_for(lambda s: s.get("overlay") == "menu", timeout=3.0)
        ses.log("sc10_02", "ui_click", "+ [呪文] で覚えている呪文を確認", focus_rect=ag.rect_menu_container(pad=10), zoom=1.0)
        ses.wait(2.8)
        ag.close_menu_or_prompt()
        ses.end("nar_10_03")

        # nar_10_04: 光の魔法書を拾って r [読む] → (53,2) 暗い部屋へ
        ses.begin("nar_10_04", "sc10_02")
        ses.log("sc10_02", "action_start", "光の魔法書を拾って r [読む] で習得", focus_rect=ag.rect_player(110), zoom=1.12)
        ag.ctrl.write_char(",", pause=0.55)
        ag.dismiss_blocking_overlay()
        ses.wait(0.8)
        ag.ctrl.write_char("r", pause=0.55)
        ag.select_menu_by_keywords(["光", "light", "魔法書", "呪文書", "spellbook"])
        ag.dismiss_blocking_overlay()
        ses.wait(1.6)
        assert ag.move_to(53, 2, step_pause=0.32), f"Ch10 (53,2) 失敗: {ag.pos()}"
        ses.end("nar_10_04")

        # nar_10_05: Z [詠唱] で暗い部屋を一気に明るく照らす！ -> (72,2) 薬へ
        ses.begin("nar_10_05", "sc10_02")
        ses.log("sc10_02", "action_start", "Z [詠唱] で暗い部屋を一気に照らす！", focus_rect=ag.rect_map_tiles([(53, 2), (57, 2)], pad=90), zoom=1.0)
        ses.wait(0.8)
        ag.ctrl.write_char("Z", pause=0.55)
        ag.select_menu_by_keywords(["光", "light"])
        ag.dismiss_blocking_overlay()
        ses.wait(2.5)
        assert ag.move_to(72, 2, step_pause=0.22), f"Ch10 (72,2) 失敗: {ag.pos()}"
        ses.end("nar_10_05")

        # nar_10_06: 物体探知の薬を q [飲む] → マップ全体ズームアウト俯瞰 ＋ o キーでジャンプ確認 → 確実に終了！
        ses.begin("nar_10_06", "sc10_03")
        ag.ctrl.write_char(",", pause=0.55)
        ag.dismiss_blocking_overlay()
        ag.ctrl.write_char("q", pause=0.55)
        ag.select_menu_by_keywords(["物体探知", "object detection", "薬", "potion"])
        ses.wait(0.5)
        # マップ全体が見えるまで 5 ノッチズームアウト！
        pyautogui.moveTo(*UI["map_center_zoom"], duration=0.15)
        for _ in range(5):
            pyautogui.scroll(-120)
            time.sleep(0.08)
        pyautogui.moveTo(*UI["idle_cursor"], duration=0.12)
        ses.log(
            "sc10_03",
            "action_start",
            "物体探知の薬：マップ全体を俯瞰＆oキーで物体へジャンプ！",
            focus_rect={"x": 40, "y": 100, "w": 1840, "h": 760},
            zoom=1.0,
        )
        ses.wait(2.8)
        # o キーで順番に物体へジャンプして見せる！
        ag.ctrl.write_char("o", pause=1.3 if not ag.dry_run else 0.2)
        ag.ctrl.write_char("o", pause=1.3 if not ag.dry_run else 0.2)
        # 物体探知モードを確実に終了し、元の見やすいズームへ戻す
        ag.exit_object_detection_mode()
        pyautogui.moveTo(*UI["map_center_zoom"], duration=0.15)
        for _ in range(5):
            pyautogui.scroll(120)
            time.sleep(0.08)
        pyautogui.moveTo(*UI["idle_cursor"], duration=0.12)
        ses.end("nar_10_06")

        # nar_10_07: 「工事中」刻印 (65,3) → 最終ポータル (66,2) へ飛び込み通常ゲーム開始画面へ！
        ses.begin("nar_10_07", "sc10_03")
        assert ag.move_to(65, 3, step_pause=0.28), f"Ch10 (65,3) 失敗: {ag.pos()}"
        ses.wait(1.0)
        assert ag.move_to(67, 2, step_pause=0.28), f"Ch10 (67,2) 失敗: {ag.pos()}"
        ses.log("sc10_03", "action_start", "魔法のポータルへ飛び込み通常ゲーム開始！", focus_rect=ag.rect_map_tiles([(66, 2), (67, 2)], pad=80), zoom=1.12, duration_sec=1.3)
        ses.wait(0.8)
        ag.ctrl.write_char("h", pause=0.8)  # (66,2) ポータルへ飛び込む！
        # 「本当にその魔法のポータルの中へ進みますか?」に y で応答し、本編1階へ突入！
        for _ in range(8):
            st = ag.read_state()
            if not st:
                time.sleep(0.25)
                continue
            ov = st.get("overlay", "none")
            q = st.get("ynQuestion", "")
            if ov == "yn":
                ag.ctrl.write_char("y", pause=0.8)
            elif ov in ("anykey", "text"):
                ses.wait(0.8)
                ag.ctrl.press_key("space", pause=0.6)
            elif ov == "none" and any(k in ag.status_joined(st) for k in ("階層:1", "Dlvl:1")):
                break
            else:
                time.sleep(0.3)
        st_end = ag.wait_for(
            lambda s: s.get("overlay") == "none"
            and any(k in ag.status_joined(s) for k in ("階層:1", "Dlvl:1")),
            timeout=10.0,
        )
        assert st_end and any(k in ag.status_joined(st_end) for k in ("階層:1", "Dlvl:1")), (
            f"通常ゲーム1階への遷移失敗: status={ag.status_joined(st_end)}"
        )
        ses.wait(2.0)
        ses.end("nar_10_07")

        # nar_10_08: 通常ゲーム（ダンジョン1階）開始画面のままエンディング CTA！
        ses.begin("nar_10_08", "sc10_03")
        ses.wait(2.5)
        ses.end("nar_10_08")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--lang", choices=["ja", "en"], default="ja")
    parser.add_argument("--dry-run", action="store_true", help="録画なしで高速完走テストを実行")
    parser.add_argument("--from-chapter", type=int, default=1, help="指定チャプター以降のみ本番録画（手前は高速スキップ）")
    parser.add_argument("--only-chapter", type=int, default=None, help="指定チャプター1本のみ本番録画して即終了")
    args = parser.parse_args()

    durs = load_segment_durations(args.lang)
    ag = StateAgent(lang=args.lang, dry_run=args.dry_run)
    runners = [
        (1, run_ch01), (2, run_ch02), (3, run_ch03), (4, run_ch04), (5, run_ch05),
        (6, run_ch06), (7, run_ch07), (8, run_ch08), (9, run_ch09), (10, run_ch10),
    ]
    try:
        ag.launch()
        for num, fn in runners:
            if args.only_chapter is not None:
                if num > args.only_chapter:
                    break
                ag.dry_run = True if (args.dry_run or num != args.only_chapter) else False
            else:
                ag.dry_run = True if (args.dry_run or num < args.from_chapter) else False
            fn(ag, args.lang, durs)
        print(f"\n*** PASSED ({args.lang}, dry_run={args.dry_run}, from={args.from_chapter}, only={args.only_chapter}) ***")
    finally:
        ag.close()


if __name__ == "__main__":
    main()
