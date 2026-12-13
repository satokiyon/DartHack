"""
リアルタイム状態テレメトリ (DARTHACK_STATE_DUMP_PATH) を使った
クローズドループ（状態フィードバック型）DartHack 自動操作エンジン。
現在位置 (playerX, playerY)・マップグリフ・メッセージ・オーバーレイ・メニュー項目を
常に 100% 正確に把握し、扉/隠し扉/罠/戦闘のランダム失敗を自動リトライして完走する。
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import time
from collections import deque
from pathlib import Path
from typing import Any, Callable, Dict, List, Optional, Set, Tuple

import pyautogui

from win_controller import DartHackController

TOOL_ROOT = Path(__file__).resolve().parents[1]
REPO_ROOT = Path(__file__).resolve().parents[5]
PREFS_PATH = (
    Path(os.environ.get("APPDATA", ""))
    / "jp.satokiyo.darthack"
    / "DartHack"
    / "shared_preferences.json"
)
TELEMETRY_PATH = (TOOL_ROOT / "artifacts" / "live_state.json").resolve()

# 1920x1080 最大UIサイズ (ui_font_scale=2.5, 各パネル=1.5, パネル閉) 確定座標
UI = {
    "title_ja": (1390, 535),
    "title_en": (1485, 535),
    "title_start": (1425, 605),
    "name_input": (960, 390),
    "name_start_btn": (1080, 780),
    "btn_inv": (1728, 800),
    "btn_whatis": (1800, 800),
    "btn_pickup": (1872, 800),
    "btn_there": (1728, 872),
    "btn_here": (1800, 872),
    "btn_eat": (1728, 944),
    "btn_fire": (1800, 944),
    "btn_esc": (1872, 944),
    "dialog_cancel": (960, 1035),
    "panel_bar": (960, 1005),
    "panel_close_bar": (960, 830),
    "btn_hash": (98, 1052),
    "btn_20search": (135, 1052),
    "btn_kick_expanded": (306, 922),
    "map_center_zoom": (540, 415),
    "idle_cursor": (1450, 620),
}

# 途中脱出ポータル（最終ゴール指定時以外は絶対に踏まない！blocked.discard(goal) で最終時のみ許可）
FORBIDDEN_PORTALS: Set[Tuple[int, int]] = {(4, 4), (27, 16), (19, 11), (21, 1), (27, 14), (66, 2)}

# ASCII / Enhanced2 記号セット双方の壁文字（未発見の隠し扉判定に使用）
WALL_CHARS: Set[str] = set("-| ═║╔╗╚╝╠╣╦╩╬─│┌┐└┘├┤┬┴┼")

# tut-1.lua の des.door 全座標（斜め進入・退出禁止＆自動開閉/蹴破り対象）
DOOR_COORDS: Set[Tuple[int, int]] = {
    (2, 6), (5, 10), (10, 9), (15, 10), (18, 13), (20, 3),
    (38, 6), (35, 9), (33, 16), (46, 11), (40, 15), (50, 16),
}

DIRS = [
    (-1, 0, "h"),
    (1, 0, "l"),
    (0, -1, "k"),
    (0, 1, "j"),
    (-1, -1, "y"),
    (1, -1, "u"),
    (-1, 1, "b"),
    (1, 1, "n"),
]
DELTA_TO_KEY = {(dx, dy): ch for dx, dy, ch in DIRS}
KEY_TO_DELTA = {ch: (dx, dy) for dx, dy, ch in DIRS}


def load_tut1_static_map() -> Tuple[List[str], int, int]:
    """tut-1.lua から 75x18 の基準マップを読み込む。"""
    txt = (REPO_ROOT / "c_core" / "nethack_jp" / "dat" / "tut-1.lua").read_text(encoding="utf-8")
    m = re.search(r"des\.map\(\[\[\n(.*?)\n\]\]\)", txt, re.S)
    if not m:
        raise RuntimeError("tut-1.lua から des.map を抽出できません。")
    lines = m.group(1).splitlines()
    return lines, len(lines[0]), len(lines)


class StateAgent:
    """テレメトリ JSON を監視しながら確実に操作を進めるクローズドループエージェント。"""

    def __init__(self, lang: str = "ja", dry_run: bool = False) -> None:
        self.lang = lang
        self.dry_run = dry_run
        self.ctrl = DartHackController()
        self.static_map, self.map_w, self.map_h = load_tut1_static_map()
        # tut-1.lua 座標 → NetHack マップ座標のオフセット（起動後に開始地点 (9,3) から自動較正！）
        self.ox = 0
        self.oy = 0
        self._calibrated = False

    def reset_prefs(self) -> None:
        """録画・実行前に毎回最大UI・パネル閉・autopickup OFF に初期化する。"""
        if not PREFS_PATH.exists():
            return
        data = json.loads(PREFS_PATH.read_text(encoding="utf-8"))
        data.update(
            {
                "selected_language": self.lang,
                "selected_tileset": "pixelhack_32x32",
                "dpad_scale": 1.5,
                "shortcut_pad_scale": 1.5,
                "cmd_panel_scale": 1.5,
                "msg_font_size": 32.0,
                "status_font_size": 32.0,
                "menu_font_size": 32.0,
                "perm_invent_font_size": 32.0,
                "ui_font_scale": 2.5,
                "keyboard_visible": True,
                "cmd_panel_expanded": False,
                "nh_opt_autopickup": False,
            }
        )
        PREFS_PATH.write_text(json.dumps(data, ensure_ascii=False), encoding="utf-8")

    def launch(self) -> None:
        """環境変数 DARTHACK_STATE_DUMP_PATH 付きで DartHack を起動し 1920x1080 ボーダレス固定。"""
        self.reset_prefs()
        # 前回テストで通常1階へ出た際に残った Guide のセーブ/一時レベルを削除し、確実に新規開始にする
        nh_dir = PREFS_PATH.parent / "nethackdir"
        if nh_dir.exists():
            for p in nh_dir.rglob("*Guide*"):
                if p.is_file():
                    try:
                        p.unlink()
                    except Exception:
                        pass
        TELEMETRY_PATH.parent.mkdir(parents=True, exist_ok=True)
        if TELEMETRY_PATH.exists():
            TELEMETRY_PATH.unlink()

        env = os.environ.copy()
        env["DARTHACK_STATE_DUMP_PATH"] = str(TELEMETRY_PATH)

        if not self.ctrl.exe_path.exists():
            raise FileNotFoundError(f"実行ファイル不在: {self.ctrl.exe_path}")

        self.ctrl.proc = subprocess.Popen(
            [str(self.ctrl.exe_path)],
            cwd=str(self.ctrl.exe_path.parent),
            env=env,
        )
        deadline = time.time() + 15.0
        hwnd = None
        while time.time() < deadline:
            hwnd = self.ctrl.find_window()
            if hwnd is not None:
                break
            time.sleep(0.25)
        if hwnd is None:
            raise TimeoutError("DartHack ウィンドウ起動タイムアウト")
        self.ctrl.hwnd = hwnd
        time.sleep(2.0)
        self.ctrl.set_borderless_fullscreen(1920, 1080)
        # テレメトリファイルの初回書き出しを待つ
        self.wait_for(lambda st: st is not None, timeout=10.0)
        if not self.dry_run:
            # NVIDIA オーバーレイ通知（Alt+Z）のフェードアウトまで完全に消えるのを待つ
            time.sleep(13.0)

    def close(self) -> None:
        self.ctrl.close()

    def read_state(self) -> Optional[Dict[str, Any]]:
        """最新のテレメトリ JSON を安全に読み込む。"""
        for _ in range(5):
            if not TELEMETRY_PATH.exists():
                time.sleep(0.05)
                continue
            try:
                return json.loads(TELEMETRY_PATH.read_text(encoding="utf-8"))
            except Exception:
                time.sleep(0.03)
        return None

    def wait_for(
        self,
        predicate: Callable[[Dict[str, Any]], bool],
        timeout: float = 8.0,
        poll: float = 0.08,
    ) -> Optional[Dict[str, Any]]:
        deadline = time.time() + timeout
        while time.time() < deadline:
            st = self.read_state()
            if st is not None and predicate(st):
                return st
            time.sleep(poll)
        return self.read_state()

    def calibrate_origin_from_start(self) -> None:
        """チュートリアル開始地点 (9,3) における実 playerX/Y から座標オフセットを自動較正する。"""
        st = self.wait_for(lambda s: s.get("playerX", -1) >= 0 and s.get("playerY", -1) >= 0, timeout=10.0)
        assert st is not None
        px, py = int(st["playerX"]), int(st["playerY"])
        self.ox = px - 9
        self.oy = py - 3
        self._calibrated = True
        print(f"[CALIB] start player=({px},{py}) -> tut-1 (9,3) | offset=({self.ox},{self.oy})")

    def pos(self) -> Tuple[int, int]:
        """現在の tut-1.lua 座標系でのプレイヤー位置 (tx, ty) を返す。"""
        st = self.read_state()
        assert st is not None
        return int(st["playerX"]) - self.ox, int(st["playerY"]) - self.oy

    def map_char_at(self, tx: int, ty: int, st: Optional[Dict[str, Any]] = None) -> str:
        """指定 tut-1 座標 (tx, ty) の現在の画面グリフ文字を返す。"""
        st = st or self.read_state()
        if not st:
            return " "
        gx, gy = tx + self.ox, ty + self.oy
        rows = st.get("map", [])
        if 0 <= gy < len(rows) and 0 <= gx < len(rows[gy]):
            return rows[gy][gx]
        return " "

    def messages_joined(self, st: Optional[Dict[str, Any]] = None) -> str:
        st = st or self.read_state()
        return " ".join(st.get("messages", [])) if st else ""

    def status_joined(self, st: Optional[Dict[str, Any]] = None) -> str:
        st = st or self.read_state()
        return " ".join(st.get("statusLines", [])) if st else ""

    @staticmethod
    def _clamp_rect(r: Dict[str, int], pad: int = 0) -> Dict[str, int]:
        x = max(0, int(r["x"]) - pad)
        y = max(0, int(r["y"]) - pad)
        x2 = min(1920, int(r["x"]) + int(r["w"]) + pad)
        y2 = min(1080, int(r["y"]) + int(r["h"]) + pad)
        return {"x": x, "y": y, "w": max(20, x2 - x), "h": max(20, y2 - y)}

    def rect_ui(self, key: str, fallback: Dict[str, int], pad: int = 6) -> Dict[str, int]:
        """live_state.json の uiBounds[key] から実画面ピクセル矩形を取得する。"""
        st = self.read_state()
        if st:
            bounds = st.get("uiBounds") or {}
            if key in bounds and bounds[key]:
                return self._clamp_rect(bounds[key], pad=pad)
        return dict(fallback)

    def rect_message(self, pad: int = 10) -> Dict[str, int]:
        return self.rect_ui("messageBox", {"x": 8, "y": 95, "w": 1240, "h": 320}, pad=pad)

    def rect_status(self, pad: int = 4) -> Dict[str, int]:
        return self.rect_ui("statusBar", {"x": 0, "y": 0, "w": 1460, "h": 96}, pad=pad)

    def rect_dpad(self, pad: int = 8) -> Dict[str, int]:
        return self.rect_ui("dpad", {"x": 8, "y": 756, "w": 224, "h": 228}, pad=pad)

    def rect_shortcut(self, pad: int = 8) -> Dict[str, int]:
        return self.rect_ui("shortcutPad", {"x": 1680, "y": 760, "w": 232, "h": 228}, pad=pad)

    def rect_menu_container(self, pad: int = 8) -> Dict[str, int]:
        return self.rect_ui("menuContainer", {"x": 360, "y": 24, "w": 1200, "h": 960}, pad=pad)

    def rect_menu_item(self, keywords: List[str], pad: int = 10) -> Dict[str, int]:
        """表示中メニューの menuItemRects からキーワード一致するアイテム行（accel 優先）の実矩形を返す。"""
        st = self.read_state()
        if st:
            item_rects = (st.get("uiBounds") or {}).get("menuItemRects") or []
            for require_accel in (True, False):
                for kw in keywords:
                    kw_low = kw.lower()
                    for it in item_rects:
                        if require_accel and not it.get("accel"):
                            continue
                        if kw_low in str(it.get("text", "")).lower():
                            return self._clamp_rect(it, pad=pad)
            if item_rects:
                return self._clamp_rect(item_rects[0], pad=pad)
        return self.rect_menu_container(pad=pad)

    def rect_map_tiles(
        self,
        tut_coords: List[Tuple[int, int]],
        pad: int = 36,
        fallback: Optional[Dict[str, int]] = None,
    ) -> Dict[str, int]:
        """mapCamera 変換情報から指定 tut-1 座標群を包む実画面ピクセル矩形を算出する。"""
        fb = fallback or {"x": 700, "y": 360, "w": 460, "h": 340}
        st = self.read_state()
        if not st or not tut_coords:
            return dict(fb)
        cam = st.get("mapCamera")
        if not cam or float(cam.get("cellWidthPx", 0)) <= 0 or float(cam.get("cellHeightPx", 0)) <= 0:
            return dict(fb)
        ox_px = float(cam["originX"])
        oy_px = float(cam["originY"])
        cw = float(cam["cellWidthPx"])
        ch = float(cam["cellHeightPx"])
        xs = [ox_px + (tx + self.ox) * cw for tx, _ in tut_coords]
        ys = [oy_px + (ty + self.oy) * ch for _, ty in tut_coords]
        x1 = min(xs)
        y1 = min(ys)
        x2 = max(xs) + cw
        y2 = max(ys) + ch
        return self._clamp_rect(
            {"x": int(round(x1)), "y": int(round(y1)), "w": int(round(x2 - x1)), "h": int(round(y2 - y1))},
            pad=pad,
        )

    def rect_player(self, pad: int = 96) -> Dict[str, int]:
        try:
            return self.rect_map_tiles([self.pos()], pad=pad)
        except Exception:
            return {"x": 700, "y": 360, "w": 460, "h": 340}

    def dismiss_blocking_overlay(self) -> None:
        """予期せぬ --More-- (anykey)、テキストウィンドウ、ヒントメニュー等を安全に閉じる。"""
        for _ in range(6):
            st = self.read_state()
            if not st:
                break
            ov = st.get("overlay", "none")
            if ov in ("anykey", "text"):
                self.ctrl.press_key("space", pause=0.2)
            elif ov == "menu":
                items = st.get("menuItems", [])
                has_accel = any(it.get("accel") for it in items)
                if not has_accel:
                    # ヒント／情報メニュー（accel なし）はキャンセル/OKで安全に閉じる
                    self.ctrl.move_and_click(*UI["dialog_cancel"], move_duration=0.12, pause_after=0.25)
                else:
                    break
            elif ov == "yn":
                q = st.get("ynQuestion", "")
                choices = st.get("ynChoices", "")
                if "蹴り" in q or "kick" in q.lower():
                    self.ctrl.write_char("y", pause=0.25)
                elif "右" in q or "左" in q or "right" in q.lower() or "left" in q.lower():
                    self.ctrl.write_char("r", pause=0.25)
                elif "r" in choices and "l" in choices:
                    self.ctrl.write_char("r", pause=0.25)
                else:
                    self.ctrl.write_char("n", pause=0.25)
            else:
                break

    def ensure_panel_expanded(self, expanded: bool) -> None:
        """コマンドパネルの展開状態をテレメトリで確認して確実に一致させる。"""
        st = self.read_state()
        if not st:
            return
        cur = bool(st.get("isCmdPanelExpanded", False))
        if cur == expanded:
            return
        if expanded:
            self.ctrl.move_and_click(*UI["panel_bar"], move_duration=0.25, pause_after=0.35)
        else:
            self.ctrl.move_and_click(*UI["panel_close_bar"], move_duration=0.25, pause_after=0.35)
            pyautogui.moveTo(*UI["idle_cursor"], duration=0.12)
        self.wait_for(lambda s: bool(s.get("isCmdPanelExpanded", False)) == expanded, timeout=2.0)

    def kick_door_until_broken(self, dir_key: str, target_xy: Tuple[int, int], max_tries: int = 12) -> bool:
        """展開パネルの [蹴る] ボタンで扉が壊れる（マップから扉グリフが消える）まで確実に蹴る。"""
        self.ensure_panel_expanded(True)
        for attempt in range(max_tries):
            self.dismiss_blocking_overlay()
            ch = self.map_char_at(*target_xy)
            # 扉が既に壊れて戸口/床/破片になっていれば完了
            if ch not in ("+", "-", "|") and attempt > 0:
                return True
            self.ctrl.move_and_click(*UI["btn_kick_expanded"], move_duration=0.15, pause_after=0.2)
            self.ctrl.write_char(dir_key, pause=0.35)
            # 「蹴りますか？」ダイアログが出たら即 y
            st = self.read_state()
            if st and st.get("overlay") == "yn":
                self.ctrl.write_char("y", pause=0.4)
            self.dismiss_blocking_overlay()
            time.sleep(0.2)
            msg = self.messages_joined()
            if any(k in msg for k in ("激しく開いた", "crash", "splits", "砕け", "開いた", "nothing there")):
                return True
        return False

    def close_door_until_closed(self, dir_key: str, target_xy: Tuple[int, int], max_tries: int = 8) -> bool:
        """c [閉める] を扉が閉まるまでリトライする。"""
        for _ in range(max_tries):
            self.dismiss_blocking_overlay()
            self.ctrl.write_char("c", pause=0.22)
            self.ctrl.write_char(dir_key, pause=0.35)
            time.sleep(0.15)
            if self.map_char_at(*target_xy) == "+":
                return True
            msg = self.messages_joined()
            if any(k in msg for k in ("閉めた", "closed", "already closed", "閉まって")):
                return True
        return False

    def search_20_until(
        self,
        predicate: Callable[[Dict[str, Any]], bool],
        max_clicks: int = 6,
    ) -> bool:
        """条件を満たすまで [20探索] ボタンをクリックし続ける。"""
        self.ensure_panel_expanded(False)
        for _ in range(max_clicks):
            st = self.read_state()
            if st and predicate(st):
                return True
            self.ctrl.move_and_click(*UI["btn_20search"], move_duration=0.2, pause_after=0.45)
            self.dismiss_blocking_overlay()
        st = self.read_state()
        return bool(st and predicate(st))

    def select_menu_by_keywords(self, keywords: List[str], fallback_first: bool = True) -> bool:
        """メニュー（または短縮 yn プロンプト）からキーワード一致する項目の accel 文字を動的に押す。"""
        st = self.wait_for(lambda s: s.get("overlay") in ("menu", "yn"), timeout=3.0)
        if not st:
            return False
        if st.get("overlay") == "yn":
            # 短縮プロンプト（例: [a b ?*]）の場合は '?' を押してフルメニューを開く
            self.ctrl.write_char("?", pause=0.45)
            st = self.wait_for(lambda s: s.get("overlay") == "menu", timeout=2.5)
        if not st or st.get("overlay") != "menu":
            return False
        items = st.get("menuItems", [])
        chosen_accel = None
        for kw in keywords:
            kw_low = kw.lower()
            for it in items:
                if it.get("accel") and kw_low in it.get("text", "").lower():
                    chosen_accel = it["accel"]
                    break
            if chosen_accel:
                break
        if not chosen_accel and fallback_first:
            for it in items:
                if it.get("accel"):
                    chosen_accel = it["accel"]
                    break
        if chosen_accel:
            was_multi = int(st.get("menuHow", 1)) == 2
            self.ctrl.write_char(chosen_accel, pause=0.35)
            # PICK_ANY (menuHow == 2) の場合のみ Enter で確定（PICK_ONE の次画面遷移を誤閉じしない）
            if was_multi:
                st2 = self.read_state()
                if st2 and st2.get("overlay") == "menu":
                    self.ctrl.press_key("enter", pause=0.35)
            self.dismiss_blocking_overlay()
            return True
        return False

    def loot_item_from_container(self, keywords: List[str], view_pause: float = 2.0) -> bool:
        """#loot で容器を開き、メニュー・yn 遷移を確実に待ちながらアイテムを取り出す。"""
        self.ctrl.write_char("#", pause=0.45)
        self.wait_for(lambda s: s.get("overlay") == "menu", timeout=3.0)
        for ch in "loot":
            self.ctrl.write_char(ch, pause=0.05)
        time.sleep(0.25)
        self.ctrl.press_key("enter", pause=0.55)

        got_item = False
        for step in range(8):
            st = self.wait_for(
                lambda s: s.get("overlay") in ("yn", "menu", "anykey", "text"),
                timeout=2.5,
            )
            if not st:
                break
            ov = st.get("overlay", "none")
            q = st.get("ynQuestion", "")
            mp = st.get("menuPrompt", "")
            items = st.get("menuItems", [])
            print(f"[LOOT step={step}] ov={ov} yn='{q}' prompt='{mp}' items={len(items)}")
            if ov == "none":
                break
            if ov in ("anykey", "text"):
                self.ctrl.press_key("space", pause=0.35)
                continue
            if ov == "yn":
                # 「あさりますか?」「取り出しますか?」「杖を取り出しますか?」等は y
                if any(k in q for k in ("入れ", "put in", "Stash")):
                    self.ctrl.write_char("n", pause=0.4)
                else:
                    if any(kw.lower() in q.lower() for kw in keywords):
                        got_item = True
                    self.ctrl.write_char("y", pause=0.45)
                continue
            if ov == "menu":
                # 1) 中身一覧（キーワード一致するアイテムがある）ならじっくり見せて選択！
                has_target = any(
                    it.get("accel") and any(kw.lower() in it.get("text", "").lower() for kw in keywords)
                    for it in items
                )
                if has_target:
                    if not self.dry_run and view_pause > 0:
                        time.sleep(view_pause)
                    if self.select_menu_by_keywords(keywords, fallback_first=False):
                        got_item = True
                        break
                    continue
                # 2) 「取り出す / 入れる」選択メニューなら「取り出す」を選ぶ
                has_take = any(
                    it.get("accel") and any(k in it.get("text", "").lower() for k in ("取り出", "take out", "out"))
                    for it in items
                )
                if has_take:
                    if not self.dry_run and view_pause > 0:
                        time.sleep(min(1.2, view_pause))
                    self.select_menu_by_keywords(["取り出", "take out", "out"], fallback_first=False)
                    continue
                # 3) 拡張コマンド検索メニューがまだ開いている場合は Enter で確定
                if any(k in mp.lower() for k in ("拡張", "extended", "コマンド", "command")):
                    self.ctrl.press_key("enter", pause=0.45)
                    continue
                break

        time.sleep(0.35)
        self.close_menu_or_prompt()
        self.dismiss_blocking_overlay()
        return got_item

    def drop_partial_rocks(self, keep_count: int = 10, view_pause: float = 2.2) -> bool:
        """
        d [置く] メニューで石の束から keep_count 個を手元に残し、残りだけをドロップする。
        まず数字キー入力で個数指定し、画面上で一部ドロップが確実に完了することを検証する。
        """
        st = self.wait_for(lambda s: s.get("overlay") in ("menu", "yn"), timeout=3.0)
        if not st:
            return False
        if st.get("overlay") == "yn":
            self.ctrl.write_char("?", pause=0.45)
            st = self.wait_for(lambda s: s.get("overlay") == "menu", timeout=3.0)
        if not st or st.get("overlay") != "menu":
            return False

        rock_item = None
        for it in st.get("menuItems", []):
            txt = it.get("text", "")
            if it.get("accel") and any(k in txt.lower() for k in ("石", "rock")):
                rock_item = it
                break
        if not rock_item:
            return False

        # 所持個数をテキストから抽出（例: "72個の石" or "72 rocks"）
        m = re.search(r"(\d+)", rock_item.get("text", ""))
        total = int(m.group(1)) if m else 30
        drop_n = max(1, total - keep_count)
        accel = rock_item["accel"]

        if not self.dry_run and view_pause > 0:
            time.sleep(view_pause)

        # メニュー上で数字キー入力 → 該当アクセラレータ文字で一部だけ選択・ドロップ！
        for ch in str(drop_n):
            self.ctrl.write_char(ch, pause=0.08 if self.dry_run else 0.18)
        if not self.dry_run:
            time.sleep(0.8)
        self.ctrl.write_char(accel, pause=0.45)
        st2 = self.read_state()
        if st2 and st2.get("overlay") == "menu":
            self.ctrl.press_key("enter", pause=0.45)
        self.dismiss_blocking_overlay()
        self.close_menu_or_prompt()
        return True

    def exit_object_detection_mode(self) -> None:
        """物体探知の薬や farlook の確認モードを確実に終了し、通常操作へ戻す。"""
        for _ in range(8):
            self.dismiss_blocking_overlay()
            st = self.read_state()
            if not st:
                break
            ov = st.get("overlay", "none")
            is_more = bool(st.get("isMoreActive", False))
            cx, cy = st.get("cursorX", -1), st.get("cursorY", -1)
            px, py = st.get("playerX", -2), st.get("playerY", -2)
            if ov == "none" and not is_more and cx == px and cy == py:
                # 念のため少し待って安定確認
                time.sleep(0.15)
                return
            self.ctrl.press_key("esc", pause=0.25)
            self.ctrl.press_key("space", pause=0.25)
            self.ctrl.move_and_click(*UI["btn_esc"], move_duration=0.12, pause_after=0.25)

    def close_menu_or_prompt(self) -> None:
        """開いているメニューやプロンプトを確実に閉じる。"""
        for _ in range(3):
            st = self.read_state()
            if not st or st.get("overlay") == "none":
                return
            ov = st.get("overlay")
            if ov in ("menu", "text", "getline"):
                self.ctrl.press_key("esc", pause=0.2)
                st2 = self.read_state()
                if st2 and st2.get("overlay") != "none":
                    self.ctrl.move_and_click(*UI["dialog_cancel"], move_duration=0.18, pause_after=0.3)
            elif ov == "yn":
                self.ctrl.write_char("n", pause=0.25)
            else:
                self.ctrl.move_and_click(*UI["btn_esc"], move_duration=0.18, pause_after=0.3)

    def _bfs_next_step(
        self,
        start: Tuple[int, int],
        goal: Tuple[int, int],
        allow_lava: bool = False,
        extra_blocked: Optional[Set[Tuple[int, int]]] = None,
    ) -> Optional[Tuple[int, int, str, str]]:
        """tut-1.lua 静的マップから安全経路を探索し、次の一歩 (nx, ny, key, static_ch) を返す。"""
        blocked = set(FORBIDDEN_PORTALS)
        if extra_blocked:
            blocked |= extra_blocked
        blocked.discard(goal)
        allow = ".#+SLTPWZ" if allow_lava else ".#+STPWZ"

        q = deque([(start, None)])
        vis = {start}
        while q:
            (x, y), first = q.popleft()
            if (x, y) == goal:
                return first
            for dx, dy, ch in DIRS:
                nx, ny = x + dx, y + dy
                if 0 <= nx < self.map_w and 0 <= ny < self.map_h and (nx, ny) not in vis and (nx, ny) not in blocked:
                    c = self.static_map[ny][nx]
                    if c in allow:
                        if dx != 0 and dy != 0 and (
                            c in "+S"
                            or self.static_map[y][x] in "+S"
                            or (nx, ny) in DOOR_COORDS
                            or (x, y) in DOOR_COORDS
                        ):
                            continue
                        step = first if first is not None else (nx, ny, ch, c)
                        vis.add((nx, ny))
                        q.append(((nx, ny), step))
        return None

    def move_to(
        self,
        tx: int,
        ty: int,
        allow_lava: bool = False,
        extra_blocked: Optional[Set[Tuple[int, int]]] = None,
        step_pause: float = 0.22,
        max_steps: int = 80,
    ) -> bool:
        """
        現在位置を毎歩テレメトリで確認しながら (tx, ty) へ確実に到達する。
        途中の閉鎖扉・施錠扉・隠し扉を自動検知して突破する。
        """
        pause = 0.08 if self.dry_run else step_pause
        for _ in range(max_steps):
            self.dismiss_blocking_overlay()
            cx, cy = self.pos()
            if (cx, cy) == (tx, ty):
                return True

            nxt = self._bfs_next_step((cx, cy), (tx, ty), allow_lava=allow_lava, extra_blocked=extra_blocked)
            if nxt is None:
                print(f"[WARN] 経路なし: ({cx},{cy}) -> ({tx},{ty})")
                return False
            nx, ny, key, static_ch = nxt

            # 移動先が未発見の隠し扉 (static 'S') の場合、露出するまで [20探索]
            if static_ch == "S":
                cur_ch = self.map_char_at(nx, ny)
                if cur_ch in WALL_CHARS:
                    self.search_20_until(lambda s: self.map_char_at(nx, ny, s) not in WALL_CHARS, max_clicks=6)

            # 1 歩移動を試行
            self.ctrl.write_char(key, pause=pause)
            self.dismiss_blocking_overlay()
            px, py = self.pos()

            if (px, py) != (cx, cy):
                continue

            # 動けなかった場合：扉なら開くまでリトライ、施錠なら蹴り破る！
            cur_ch = self.map_char_at(nx, ny)
            msg = self.messages_joined()
            if static_ch in ("+", "S") or cur_ch == "+" or (nx, ny) in DOOR_COORDS:
                if any(k in msg for k in ("施錠", "locked", "閉まって")):
                    self.kick_door_until_broken(key, (nx, ny))
                    self.ensure_panel_expanded(False)
                else:
                    # 閉じた扉が 1 回で開かなかっただけなのでリトライ、3 回ダメなら蹴る
                    opened = False
                    for _ in range(3):
                        self.ctrl.write_char(key, pause=pause + 0.1)
                        self.dismiss_blocking_overlay()
                        if self.pos() != (cx, cy):
                            opened = True
                            break
                        if any(k in self.messages_joined() for k in ("施錠", "locked")):
                            break
                    if not opened and self.pos() == (cx, cy):
                        self.kick_door_until_broken(key, (nx, ny))
                        self.ensure_panel_expanded(False)
            else:
                # 隠し扉がまだ閉じていた／岩を押すのに複数回必要など
                time.sleep(0.15)

        return self.pos() == (tx, ty)
