import React from "react";
import { interpolate, spring, useCurrentFrame, useVideoConfig } from "remotion";
import { TimelineNarration } from "../types";

interface SubtitleProps {
  narration?: TimelineNarration;
  lang: "ja" | "en";
}

/**
 * 重要キーワードをアクセントカラーで強調する高視認性テロップバー。
 * 下部の操作パネルやショートカットと重なりにくい中央下部帯に配置する。
 */
export const SubtitleBar: React.FC<SubtitleProps> = ({ narration, lang }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();

  if (!narration) return null;

  const startFrame = Math.round(narration.start_sec * fps);
  const endFrame = Math.round((narration.start_sec + narration.duration_sec) * fps);
  const enter = spring({
    frame: frame - startFrame,
    fps,
    config: { damping: 20, stiffness: 180 },
  });
  const fadeOut = interpolate(frame, [endFrame - 6, endFrame], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  // 重要語ハイライト分割
  const renderHighlighted = (text: string, words: string[]) => {
    if (!words.length) return text;
    const escaped = words.map((w) => w.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"));
    const regex = new RegExp(`(${escaped.join("|")})`, "g");
    const parts = text.split(regex);
    return parts.map((part, idx) => {
      const isHit = words.includes(part);
      return isHit ? (
        <span
          key={idx}
          style={{
            color: "#FFD54F",
            textShadow: "0 0 10px rgba(255, 213, 79, 0.55), 0 3px 6px #000",
          }}
        >
          {part}
        </span>
      ) : (
        <React.Fragment key={idx}>{part}</React.Fragment>
      );
    });
  };

  return (
    <div
      style={{
        position: "absolute",
        left: 260,
        right: 260,
        bottom: 122,
        display: "flex",
        justifyContent: "center",
        pointerEvents: "none",
        opacity: Math.min(enter, fadeOut),
        transform: `translateY(${(1 - enter) * 14}px)`,
      }}
    >
      <div
        style={{
          background: "linear-gradient(180deg, rgba(10, 14, 28, 0.88), rgba(16, 20, 38, 0.94))",
          border: "2px solid rgba(206, 147, 216, 0.7)",
          borderRadius: 18,
          padding: "16px 32px",
          maxWidth: 1360,
          textAlign: "center",
          boxShadow: "0 10px 30px rgba(0, 0, 0, 0.75)",
        }}
      >
        <div
          style={{
            fontSize: lang === "ja" ? 34 : 32,
            fontWeight: 800,
            lineHeight: 1.42,
            color: "#FFFFFF",
            fontFamily:
              lang === "ja"
                ? "'Yu Gothic UI', 'Meiryo', 'Noto Sans JP', sans-serif"
                : "'Segoe UI', 'Inter', sans-serif",
            textShadow: "0 3px 6px rgba(0, 0, 0, 0.95)",
          }}
        >
          {renderHighlighted(narration.subtitle_text, narration.highlight_words)}
        </div>
      </div>
    </div>
  );
};

interface ChapterBannerProps {
  title: string;
  subtitle: string;
  chapterStartSec: number;
}

/** チャプター開始直後 2.6 秒間表示されるスタイリッシュなチャプターバナー */
export const ChapterBanner: React.FC<ChapterBannerProps> = ({
  title,
  subtitle,
  chapterStartSec,
}) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const startFrame = Math.round(chapterStartSec * fps);
  const local = frame - startFrame;
  const totalFrames = Math.round(2.6 * fps);

  if (local < 0 || local > totalFrames) return null;

  const enter = spring({ frame: local, fps, config: { damping: 16, stiffness: 120 } });
  const exit = interpolate(local, [totalFrames - 18, totalFrames], [1, 0], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
  });

  return (
    <div
      style={{
        position: "absolute",
        top: 112,
        left: 44,
        opacity: Math.min(enter, exit),
        transform: `translateX(${(1 - enter) * -60}px)`,
        background: "linear-gradient(90deg, rgba(88, 28, 135, 0.94), rgba(15, 23, 42, 0.92))",
        borderLeft: "8px solid #FFD54F",
        borderRadius: "0 16px 16px 0",
        padding: "16px 32px",
        boxShadow: "0 12px 28px rgba(0,0,0,0.65)",
      }}
    >
      <div
        style={{
          fontSize: 18,
          fontWeight: 800,
          color: "#FFD54F",
          letterSpacing: 2,
          marginBottom: 4,
          fontFamily: "'Segoe UI', 'Meiryo', sans-serif",
        }}
      >
        {subtitle}
      </div>
      <div
        style={{
          fontSize: 34,
          fontWeight: 900,
          color: "#FFFFFF",
          fontFamily: "'Yu Gothic UI', 'Meiryo', sans-serif",
        }}
      >
        {title}
      </div>
    </div>
  );
};
