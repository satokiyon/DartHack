import React from "react";
import { interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
import { TimelineFocusCue } from "../types";

interface Props {
  cue: TimelineFocusCue;
}

/**
 * 画面上の注視して欲しい場所へのスポットライト暗転、発光強調枠、
 * バウンス矢印、クリックリップル、操作バッジを描画する。
 */
export const FocusOverlay: React.FC<Props> = ({ cue }) => {
  const frame = useCurrentFrame();
  const { fps, width, height } = useVideoConfig();

  const startFrame = Math.round(cue.start_sec * fps);
  const endFrame = Math.round(cue.end_sec * fps);
  const localFrame = frame - startFrame;

  const enter = spring({
    frame: localFrame,
    fps,
    config: { damping: 16, stiffness: 120 },
  });
  const exitFrames = Math.max(1, Math.round(0.35 * fps));
  const exit = interpolate(
    frame,
    [endFrame - exitFrames, endFrame],
    [1, 0],
    { extrapolateLeft: "clamp", extrapolateRight: "clamp" }
  );
  const opacity = Math.min(enter, exit);

  let { x, y, w, h } = cue.focus_rect;
  // キーフレーム追従 (rect_track) がある場合は現在時刻に応じて滑らかに線形補間
  if (cue.rect_track && cue.rect_track.length > 0) {
    const curSec = frame / fps;
    const track = cue.rect_track;
    if (curSec <= track[0].time_sec) {
      ({ x, y, w, h } = track[0].rect);
    } else if (curSec >= track[track.length - 1].time_sec) {
      ({ x, y, w, h } = track[track.length - 1].rect);
    } else {
      for (let i = 0; i < track.length - 1; i++) {
        const a = track[i];
        const b = track[i + 1];
        if (curSec >= a.time_sec && curSec <= b.time_sec) {
          const span = Math.max(0.001, b.time_sec - a.time_sec);
          const ratio = (curSec - a.time_sec) / span;
          x = a.rect.x + (b.rect.x - a.rect.x) * ratio;
          y = a.rect.y + (b.rect.y - a.rect.y) * ratio;
          w = a.rect.w + (b.rect.w - a.rect.w) * ratio;
          h = a.rect.h + (b.rect.h - a.rect.h) * ratio;
          break;
        }
      }
    }
  }
  const bounce = Math.sin(localFrame * 0.22) * 8;
  const maskId = `spotlight-${cue.id}`;

  // 矢印位置（枠が画面下半分なら上から指し、上半分なら下から指す）
  const arrowFromTop = y > height * 0.52;
  const arrowX = Math.max(80, Math.min(width - 80, x + w / 2));
  const arrowY = arrowFromTop ? Math.max(60, y - 54 + bounce) : Math.min(height - 60, y + h + 16 - bounce);

  // クリックリップル（開始直後 0.9 秒間）
  const rippleProg = interpolate(localFrame, [0, Math.round(0.9 * fps)], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  return (
    <div
      style={{
        position: "absolute",
        inset: 0,
        pointerEvents: "none",
        opacity,
      }}
    >
      {/* スポットライト暗転マスク＋発光枠 */}
      <svg width={width} height={height} style={{ position: "absolute", inset: 0 }}>
        <defs>
          <mask id={maskId}>
            <rect x={0} y={0} width={width} height={height} fill="white" />
            <rect x={x} y={y} width={w} height={h} rx={16} ry={16} fill="black" />
          </mask>
        </defs>
        <rect
          x={0}
          y={0}
          width={width}
          height={height}
          fill="rgba(4, 8, 18, 0.45)"
          mask={`url(#${maskId})`}
        />
        <rect
          x={x}
          y={y}
          width={w}
          height={h}
          rx={16}
          ry={16}
          fill="none"
          stroke="#FFD54F"
          strokeWidth={5}
          style={{
            filter: "drop-shadow(0 0 12px rgba(255, 213, 79, 0.85))",
          }}
        />
      </svg>

      {/* バウンス矢印ポインター */}
      <div
        style={{
          position: "absolute",
          left: arrowX - 24,
          top: arrowY,
          width: 48,
          height: 48,
          display: "flex",
          alignItems: "center",
          justifyContent: "center",
          transform: arrowFromTop ? "rotate(0deg)" : "rotate(180deg)",
          filter: "drop-shadow(0 4px 10px rgba(0,0,0,0.8))",
        }}
      >
        <svg width={44} height={44} viewBox="0 0 24 24" fill="#FFD54F">
          <path d="M12 21l-8-9h5V3h6v9h5l-8 9z" stroke="#1A1200" strokeWidth="1.2" />
        </svg>
      </div>

      {/* クリック位置リップル */}
      {cue.click_pos && rippleProg < 1 && (
        <div
          style={{
            position: "absolute",
            left: cue.click_pos.x - 45 * rippleProg,
            top: cue.click_pos.y - 45 * rippleProg,
            width: 90 * rippleProg,
            height: 90 * rippleProg,
            borderRadius: "50%",
            border: "5px solid #4FC3F7",
            opacity: 1 - rippleProg,
            boxShadow: "0 0 16px rgba(79, 195, 247, 0.9)",
          }}
        />
      )}
    </div>
  );
};

/** ズームカメラの外側（画面固定座標）に描画される操作バッジ。絶対に見切れない。 */
export const KeyBadgeOverlay: React.FC<{ cue?: TimelineFocusCue }> = ({ cue }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  if (!cue || !cue.key_badge) return null;

  const startFrame = Math.round(cue.start_sec * fps);
  const endFrame = Math.round(cue.end_sec * fps);
  const enter = spring({
    frame: frame - startFrame,
    fps,
    config: { damping: 16, stiffness: 120 },
  });
  const exitFrames = Math.max(1, Math.round(0.35 * fps));
  const exit = interpolate(
    frame,
    [endFrame - exitFrames, endFrame],
    [1, 0],
    { extrapolateLeft: "clamp", extrapolateRight: "clamp" }
  );

  return (
    <div
      style={{
        position: "absolute",
        top: 30,
        right: 36,
        opacity: Math.min(enter, exit),
        background: "linear-gradient(135deg, rgba(20, 28, 52, 0.95), rgba(45, 24, 72, 0.95))",
        border: "2.5px solid #CE93D8",
        borderRadius: 16,
        padding: "12px 24px",
        boxShadow: "0 10px 28px rgba(0, 0, 0, 0.7)",
        transform: `translateY(${(1 - enter) * -18}px)`,
        pointerEvents: "none",
      }}
    >
      <div
        style={{
          fontSize: 15,
          fontWeight: 700,
          color: "#CE93D8",
          letterSpacing: 1.5,
          marginBottom: 4,
          fontFamily: "'Segoe UI', 'Meiryo', sans-serif",
        }}
      >
        COMMAND / OPERATION
      </div>
      <div
        style={{
          fontSize: 26,
          fontWeight: 900,
          color: "#FFFFFF",
          fontFamily: "'Segoe UI', 'Meiryo', sans-serif",
        }}
      >
        {cue.key_badge}
      </div>
    </div>
  );
};
