"""
DartHack Windows 版のウィンドウ制御・自動操作・画面変化検知モジュール。
1920x1080 ボーダレス全画面固定、滑らかなマウス操作、物理キー送信、mss 画面監視を提供する。
"""
from __future__ import annotations

import ctypes
import ctypes.wintypes as wt
import subprocess
import time
from pathlib import Path
from typing import Optional, Tuple

import mss
import numpy as np
import pyautogui
from PIL import Image

# 緊急停止: マウスを画面左上 (0, 0) へ動かすと即座に中断
pyautogui.FAILSAFE = True
pyautogui.PAUSE = 0.02

user32 = ctypes.windll.user32

# Win32 定数
GWL_STYLE = -16
WS_CAPTION = 0x00C00000
WS_THICKFRAME = 0x00040000
WS_MINIMIZEBOX = 0x00020000
WS_MAXIMIZEBOX = 0x00010000
WS_SYSMENU = 0x00080000
SW_RESTORE = 9
HWND_TOP = 0
SWP_SHOWWINDOW = 0x0040
SWP_FRAMECHANGED = 0x0020


class DartHackController:
    """DartHack Windows ウィンドウの起動・配置・操作を司るコントローラ。"""

    def __init__(
        self,
        exe_path: Path | str = Path("sys/flutter/build/windows/x64/runner/Release/darthack.exe"),
        window_title: str = "DartHack",
    ) -> None:
        self.exe_path = Path(exe_path).resolve()
        self.window_title = window_title
        self.hwnd: Optional[int] = None
        self.proc: Optional[subprocess.Popen] = None
        self._sct = mss.mss()

    def find_window(self) -> Optional[int]:
        """タイトルが一致する DartHack ウィンドウの HWND を検索する。"""
        found: list[int] = []

        @ctypes.WINFUNCTYPE(wt.BOOL, wt.HWND, wt.LPARAM)
        def enum_cb(hwnd: int, _lparam: int) -> bool:
            if not user32.IsWindowVisible(hwnd):
                return True
            length = user32.GetWindowTextLengthW(hwnd)
            if length > 0:
                buf = ctypes.create_unicode_buffer(length + 1)
                user32.GetWindowTextW(hwnd, buf, length + 1)
                if buf.value == self.window_title:
                    found.append(hwnd)
                    return False
            return True

        user32.EnumWindows(enum_cb, 0)
        return found[0] if found else None

    def launch_or_attach(self, wait_sec: float = 15.0) -> int:
        """DartHack を起動（または既存ウィンドウへ接続）し、HWND を返す。"""
        hwnd = self.find_window()
        if hwnd is None:
            if not self.exe_path.exists():
                raise FileNotFoundError(f"DartHack 実行ファイルが見つかりません: {self.exe_path}")
            self.proc = subprocess.Popen(
                [str(self.exe_path)],
                cwd=str(self.exe_path.parent),
            )
            deadline = time.time() + wait_sec
            while time.time() < deadline:
                hwnd = self.find_window()
                if hwnd is not None:
                    break
                time.sleep(0.25)
            if hwnd is None:
                raise TimeoutError("DartHack ウィンドウの起動を検知できませんでした。")
            # Flutter 描画初期化待ち
            time.sleep(2.0)

        self.hwnd = hwnd
        return hwnd

    def set_borderless_fullscreen(self, width: int = 1920, height: int = 1080) -> None:
        """ウィンドウを厳密な 1920x1080 ボーダレス全画面へ配置し、最前面フォーカスする。"""
        if self.hwnd is None:
            raise RuntimeError("ウィンドウに接続されていません。")

        user32.ShowWindow(self.hwnd, SW_RESTORE)
        style = user32.GetWindowLongW(self.hwnd, GWL_STYLE)
        borderless_style = style & ~(
            WS_CAPTION | WS_THICKFRAME | WS_MINIMIZEBOX | WS_MAXIMIZEBOX | WS_SYSMENU
        )
        user32.SetWindowLongW(self.hwnd, GWL_STYLE, borderless_style)
        user32.SetWindowPos(
            self.hwnd,
            HWND_TOP,
            0,
            0,
            width,
            height,
            SWP_FRAMECHANGED | SWP_SHOWWINDOW,
        )
        self.focus()
        time.sleep(0.6)

    def focus(self) -> None:
        """DartHack ウィンドウをアクティブにする。"""
        if self.hwnd is not None:
            user32.SetForegroundWindow(self.hwnd)
            time.sleep(0.15)

    def close(self) -> None:
        """自分が起動したプロセスを終了する。"""
        if self.proc is not None and self.proc.poll() is None:
            self.proc.terminate()
            try:
                self.proc.wait(timeout=5.0)
            except subprocess.TimeoutExpired:
                self.proc.kill()
        self.proc = None
        self.hwnd = None

    # --- 画面キャプチャ・変化検知 ---

    def grab_region(self, rect: Tuple[int, int, int, int] = (0, 0, 1920, 1080)) -> Image.Image:
        """指定領域 (x, y, w, h) を PIL Image として高速取得する。"""
        x, y, w, h = rect
        mon = {"left": x, "top": y, "width": w, "height": h}
        shot = self._sct.grab(mon)
        return Image.frombytes("RGB", shot.size, shot.rgb)

    def save_screenshot(
        self, path: Path | str, rect: Tuple[int, int, int, int] = (0, 0, 1920, 1080)
    ) -> Path:
        """スクリーンショットを PNG で保存する。"""
        out = Path(path)
        out.parent.mkdir(parents=True, exist_ok=True)
        img = self.grab_region(rect)
        img.save(out)
        return out

    def region_diff(self, img_a: Image.Image, img_b: Image.Image) -> float:
        """2 枚の画像の平均絶対輝度差（0.0〜255.0）を返す。"""
        a = np.asarray(img_a, dtype=np.float32)
        b = np.asarray(img_b, dtype=np.float32)
        return float(np.mean(np.abs(a - b)))

    # --- 入力アクション ---

    def press_key(self, key: str, pause: float = 0.25) -> None:
        """単一キーを送信する（例: 'h', 'j', 'k', 'l', 'enter', 'esc', 'space'）。"""
        pyautogui.press(key)
        if pause > 0:
            time.sleep(pause)

    def write_char(self, ch: str, pause: float = 0.25) -> None:
        """大文字・記号を含む 1 文字を送信する（例: 'W', 'T', ';', '#', ',', '>'）。"""
        pyautogui.write(ch, interval=0.04)
        if pause > 0:
            time.sleep(pause)

    def hotkey(self, *keys: str, pause: float = 0.30) -> None:
        """修飾キー組み合わせを送信する（例: hotkey('ctrl', 'd')）。"""
        pyautogui.hotkey(*keys)
        if pause > 0:
            time.sleep(pause)

    def move_and_click(
        self,
        x: int,
        y: int,
        move_duration: float = 0.35,
        pause_after: float = 0.35,
        click: bool = True,
    ) -> None:
        """視聴者に見やすい滑らかな動きでカーソルを移動しクリックする。"""
        pyautogui.moveTo(x, y, duration=move_duration, tween=pyautogui.easeOutQuad)
        if click:
            time.sleep(0.08)
            pyautogui.click(x, y)
        if pause_after > 0:
            time.sleep(pause_after)

    def move_steps(self, keys: str, step_pause: float = 0.22) -> None:
        """連続移動キー文字列（例: 'hhhhyy'）を人間らしいテンポで順番に送信する。"""
        for ch in keys:
            self.write_char(ch, pause=step_pause)

    def press_until_region_changes(
        self,
        action_fn,
        watch_rect: Tuple[int, int, int, int],
        max_tries: int = 8,
        threshold: float = 1.5,
        wait_between: float = 0.35,
    ) -> bool:
        """ランダム要素（扉が開くまで蹴る等）向けに、指定領域が変化するまでリトライする。"""
        before = self.grab_region(watch_rect)
        for _ in range(max_tries):
            action_fn()
            time.sleep(wait_between)
            after = self.grab_region(watch_rect)
            if self.region_diff(before, after) >= threshold:
                return True
        return False
