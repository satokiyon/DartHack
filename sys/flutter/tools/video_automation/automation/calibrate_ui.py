"""
1920x1080 ボーダレス表示の DartHack 画面をキャプチャし、
100px 座標グリッド付きのキャリブレーション画像を生成する補助スクリプト。
"""
from __future__ import annotations

import argparse
import time
from pathlib import Path

from PIL import Image, ImageDraw

from win_controller import DartHackController


def save_with_grid(img: Image.Image, out_path: Path, step: int = 100) -> None:
    """座標確認用の 100px 間隔グリッドと数値ラベルを重ねて保存する。"""
    canvas = img.copy()
    draw = ImageDraw.Draw(canvas)
    w, h = canvas.size

    for x in range(0, w, step):
        color = (255, 255, 0) if x % 200 == 0 else (180, 180, 0)
        draw.line([(x, 0), (x, h)], fill=color, width=1)
        draw.text((x + 4, 4), str(x), fill=(255, 255, 0))
        draw.text((x + 4, h - 20), str(x), fill=(255, 255, 0))

    for y in range(0, h, step):
        color = (0, 255, 255) if y % 200 == 0 else (0, 180, 180)
        draw.line([(0, y), (w, y)], fill=color, width=1)
        draw.text((4, y + 4), str(y), fill=(0, 255, 255))
        draw.text((w - 40, y + 4), str(y), fill=(0, 255, 255))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--name", default="screen", help="出力ファイル名プレフィックス")
    parser.add_argument("--close", action="store_true", help="キャプチャ後に DartHack を終了する")
    parser.add_argument("--wait", type=float, default=1.5, help="キャプチャ前待機秒数")
    args = parser.parse_args()

    out_dir = Path(__file__).resolve().parents[1] / "artifacts" / "calibration"
    ctrl = DartHackController()
    ctrl.launch_or_attach()
    ctrl.set_borderless_fullscreen(1920, 1080)
    time.sleep(args.wait)

    img = ctrl.grab_region((0, 0, 1920, 1080))
    raw_path = out_dir / f"{args.name}.png"
    grid_path = out_dir / f"{args.name}_grid.png"
    raw_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(raw_path)
    save_with_grid(img, grid_path)
    print(f"Saved: {raw_path} & {grid_path}")

    if args.close:
        ctrl.close()


if __name__ == "__main__":
    main()
