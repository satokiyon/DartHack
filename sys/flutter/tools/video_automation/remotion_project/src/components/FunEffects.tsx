import React from "react";
import { interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
import { TimelineFocusCue } from "../types";

interface Props {
  cue: TimelineFocusCue;
}

/**
 * 動画に楽しさとメリハリを加えるエフェクト群:
 * - sparkle_success: キラキラ星パーティクルが弾ける達成演出
 * - curse_shock: コミカルな赤枠フラッシュ＋「！」びっくりポップ
 * - tip_card: 右上にスライドインする豆知識・推しポイントカード
 */
export const FunEffects: React.FC<Props> = ({ cue }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const startFrame = Math.round(cue.start_sec * fps);
  const endFrame = Math.round(cue.end_sec * fps);
  const local = frame - startFrame;

  if (!cue.effect || cue.effect === "none" || local < 0) return null;

  if (cue.effect === "sparkle_success") {
    const cx = cue.focus_rect.x + cue.focus_rect.w / 2;
    const cy = cue.focus_rect.y + cue.focus_rect.h / 2;
    const dur = Math.round(1.1 * fps);
    if (local > dur) return null;

    const prog = local / dur;
    const particles = Array.from({ length: 12 }, (_, i) => {
      const angle = (i / 12) * Math.PI * 2;
      const dist = 50 + prog * 170;
      const px = cx + Math.cos(angle) * dist;
      const py = cy + Math.sin(angle) * dist;
      const scale = (1 - prog) * (i % 2 === 0 ? 1.25 : 0.85);
      return { px, py, scale, color: i % 2 === 0 ? "#FFD54F" : "#4FC3F7" };
    });

    return (
      <div style={{ position: "absolute", inset: 0, pointerEvents: "none" }}>
        {particles.map((p, idx) => (
          <div
            key={idx}
            style={{
              position: "absolute",
              left: p.px - 14,
              top: p.py - 14,
              width: 28,
              height: 28,
              opacity: 1 - prog,
              transform: `scale(${p.scale}) rotate(${prog * 180}deg)`,
            }}
          >
            <svg viewBox="0 0 24 24" fill={p.color}>
              <path d="M12 2l2.4 7.2L22 12l-7.6 2.8L12 22l-2.4-7.2L2 12l7.6-2.8z" />
            </svg>
          </div>
        ))}
      </div>
    );
  }

  if (cue.effect === "curse_shock") {
    const dur = Math.round(0.9 * fps);
    if (local > dur) return null;
    const flash = interpolate(local, [0, 6, dur], [0.45, 0.2, 0], {
      extrapolateRight: "clamp",
    });
    const pop = spring({ frame: local, fps, config: { damping: 10, stiffness: 200 } });
    return (
      <div style={{ position: "absolute", inset: 0, pointerEvents: "none" }}>
        <div
          style={{
            position: "absolute",
            inset: 0,
            border: "14px solid rgba(239, 68, 68, 0.9)",
            backgroundColor: `rgba(239, 68, 68, ${flash * 0.25})`,
            opacity: flash > 0 ? 1 : 0,
          }}
        />
        <div
          style={{
            position: "absolute",
            left: cue.focus_rect.x + cue.focus_rect.w - 20,
            top: Math.max(40, cue.focus_rect.y - 40),
            fontSize: 64,
            fontWeight: 900,
            color: "#FF5252",
            textShadow: "0 4px 14px #000",
            transform: `scale(${pop})`,
          }}
        >
          ！？
        </div>
      </div>
    );
  }

  if (cue.effect === "tip_card" && cue.tip_title) {
    const enter = spring({ frame: local, fps, config: { damping: 16, stiffness: 120 } });
    const exit = interpolate(frame, [endFrame - 15, endFrame], [1, 0], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    });
    return (
      <div
        style={{
          position: "absolute",
          top: 160,
          right: 40,
          width: 460,
          background: "linear-gradient(135deg, rgba(0, 77, 64, 0.94), rgba(15, 23, 42, 0.94))",
          border: "2px solid #80CBC4",
          borderRadius: 16,
          padding: "16px 22px",
          boxShadow: "0 10px 28px rgba(0,0,0,0.65)",
          opacity: Math.min(enter, exit),
          transform: `translateX(${(1 - enter) * 60}px)`,
          pointerEvents: "none",
        }}
      >
        <div
          style={{
            fontSize: 18,
            fontWeight: 800,
            color: "#80CBC4",
            marginBottom: 6,
            fontFamily: "'Segoe UI', 'Meiryo', sans-serif",
          }}
        >
          💡 {cue.tip_title}
        </div>
        <div
          style={{
            fontSize: 21,
            fontWeight: 600,
            lineHeight: 1.4,
            color: "#FFFFFF",
            fontFamily: "'Yu Gothic UI', 'Meiryo', sans-serif",
          }}
        >
          {cue.tip_body}
        </div>
      </div>
    );
  }

  return null;
};
