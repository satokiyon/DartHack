import React from "react";
import { interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
import { FocusRect, TimelineFocusCue } from "../types";

interface Props {
  activeCue?: TimelineFocusCue;
  children: React.ReactNode;
}

/**
 * 注目領域 (focus_rect) へ向かってスプリング物理で滑らかにズーム＆パンするカメラコンテナ。
 * 非注目時は 1.0x フル表示に戻る。
 */
export const DynamicCamera: React.FC<Props> = ({ activeCue, children }) => {
  const frame = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();

  let scale = 1.0;
  let tx = 0;
  let ty = 0;

  if (activeCue && activeCue.zoom > 1.01) {
    const startFrame = Math.round(activeCue.start_sec * fps);
    const endFrame = Math.round(activeCue.end_sec * fps);
    const enterProg = spring({
      frame: frame - startFrame,
      fps,
      config: { damping: 18, stiffness: 90, mass: 0.9 },
    });
    const exitFrames = Math.max(1, Math.round(0.45 * fps));
    const exitProg = interpolate(
      frame,
      [endFrame - exitFrames, endFrame],
      [1, 0],
      { extrapolateLeft: "clamp", extrapolateRight: "clamp" }
    );
    const amount = Math.min(enterProg, exitProg);

    // ズーム倍率の上限を画面がはみ出さない範囲に安全クランプ
    const targetZoom = Math.min(activeCue.zoom, 1.55);
    scale = 1 + (targetZoom - 1) * amount;

    const r: FocusRect = activeCue.focus_rect;
    const cx = r.x + r.w / 2;
    const cy = r.y + r.h / 2;

    // 注目領域の中心が画面中央寄り（テロップ回避のためやや上 45%）に来るようオフセット計算
    const desiredTx = (width / 2 - cx) * (scale - 1) * 0.7;
    const desiredTy = (height * 0.45 - cy) * (scale - 1) * 0.7;

    // 画面端が黒く抜けないように最大移動量をクランプ
    const maxTx = ((scale - 1) * width) / 2;
    const maxTy = ((scale - 1) * height) / 2;
    tx = Math.max(-maxTx, Math.min(maxTx, desiredTx)) * amount;
    ty = Math.max(-maxTy, Math.min(maxTy, desiredTy)) * amount;
  }

  return (
    <div
      style={{
        width,
        height,
        position: "relative",
        overflow: "hidden",
        backgroundColor: "#000",
      }}
    >
      <div
        style={{
          width,
          height,
          transform: `translate(${tx}px, ${ty}px) scale(${scale})`,
          transformOrigin: "center center",
          willChange: "transform",
        }}
      >
        {children}
      </div>
    </div>
  );
};
