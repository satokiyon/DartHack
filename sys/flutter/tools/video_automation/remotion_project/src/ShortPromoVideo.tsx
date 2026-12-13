import React from "react";
import {
  AbsoluteFill,
  Audio,
  Easing,
  OffthreadVideo,
  Sequence,
  interpolate,
  spring,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";

export interface ShortClipCrop {
  /** 元動画(1920x1080)上で切り出す幅 (9:16 比率を推奨。例: 450) */
  w: number;
  /** 元動画(1920x1080)上で切り出す高さ (例: 800) */
  h: number;
  x_start: number;
  y_start: number;
  x_end: number;
  y_end: number;
  /** パン開始前に開始座標で停止する割合 (0.0〜0.8) */
  hold_start?: number;
  /** パン終了後に終了座標で停止する割合 (0.0〜0.8) */
  hold_end?: number;
}

export interface ShortSubClip {
  video_file: string;
  offset_sec: number;
  duration_sec: number;
  playback_rate?: number;
  crop?: ShortClipCrop;
}

export interface ShortPromoCut {
  id: string;
  start_sec: number;
  duration_sec: number;
  audio_duration_sec: number;
  audio_file: string;
  headline: string;
  subtitle_text: string;
  highlight_words: string[];
  clips: ShortSubClip[];
}

export interface ShortPromoTimeline {
  lang: "ja" | "en";
  fps: number;
  width: number;
  height: number;
  total_duration_sec: number;
  brand_tag: string;
  cta_badge: string;
  bgm_file?: string | null;
  cuts: ShortPromoCut[];
}

const DEFAULT_CROP: ShortClipCrop = {
  w: 450,
  h: 800,
  x_start: 735,
  y_start: 15,
  x_end: 735,
  y_end: 15,
};

const renderHighlighted = (text: string, words: string[]) => {
  if (!words || words.length === 0) return text;
  const escaped = words.map((w) => w.replace(/[.*+?^${}()|[\]\\]/g, "\\$&"));
  const re = new RegExp(`(${escaped.join("|")})`, "g");
  return text.split(re).map((part, idx) =>
    words.includes(part) ? (
      <span key={idx} style={{ color: "#FFD54F", fontWeight: 900 }}>
        {part}
      </span>
    ) : (
      <React.Fragment key={idx}>{part}</React.Fragment>
    )
  );
};

/**
 * 1920x1080 の元動画から指定の 9:16 領域をクリッピング＆滑らかパンして
 * 1080x1920 全画面いっぱいに表示するサブクリップ描画コンポーネント。
 */
const CroppedFullScreenClip: React.FC<{
  clip: ShortSubClip;
  durationInFrames: number;
}> = ({ clip, durationInFrames }) => {
  const localFrame = useCurrentFrame();
  const crop = clip.crop ?? DEFAULT_CROP;
  const holdStart = Math.max(0, Math.min(0.8, crop.hold_start ?? 0));
  const holdEnd = Math.max(0, Math.min(0.8 - holdStart, crop.hold_end ?? 0));

  const maxFrame = Math.max(1, durationInFrames - 1);
  const rawProgress = localFrame / maxFrame;
  const moveStart = holdStart;
  const moveEnd = Math.max(moveStart + 0.001, 1 - holdEnd);

  const easedT = interpolate(rawProgress, [moveStart, moveEnd], [0, 1], {
    extrapolateLeft: "clamp",
    extrapolateRight: "clamp",
    easing: Easing.inOut(Easing.cubic),
  });

  const cropX = interpolate(easedT, [0, 1], [crop.x_start, crop.x_end]);
  const cropY = interpolate(easedT, [0, 1], [crop.y_start, crop.y_end]);

  // 元動画の crop.w × crop.h を 1080 × 1920 に全面フィットさせる倍率
  const scaleX = 1080 / crop.w;
  const scaleY = 1920 / crop.h;
  const scale = Math.max(scaleX, scaleY);

  return (
    <AbsoluteFill style={{ overflow: "hidden", backgroundColor: "#000" }}>
      <OffthreadVideo
        src={staticFile(clip.video_file)}
        volume={0}
        playbackRate={clip.playback_rate ?? 1.0}
        style={{
          position: "absolute",
          top: 0,
          left: 0,
          width: 1920,
          height: 1080,
          transformOrigin: "0 0",
          transform: `scale(${scale}) translate(${-cropX}px, ${-cropY}px)`,
        }}
      />
    </AbsoluteFill>
  );
};

/**
 * YouTube Shorts 専用（9:16 / 1080x1920）全画面クリッピング宣伝トレーラー。
 * - 映像: 本編 1920x1080 から各シーンの見せ場を 9:16 でクリッピングし 1080x1920 全面表示（下部字幕帯を完全除外）
 * - オーバーレイ: 上下端のみ薄い暗グラデーション（中央 20%〜66% は完全クリア）
 * - 上部: コンパクトなブランドバッジ＋見出し
 * - 下部安全領域: コンパクトな半透明字幕＋関連動画誘導バー（YouTube Shorts UI と非干渉）
 */
export const ShortPromoVideo: React.FC<{ timeline: ShortPromoTimeline }> = ({ timeline }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const currentSec = frame / fps;

  const activeCut =
    timeline.cuts.find(
      (c) => currentSec >= c.start_sec && currentSec < c.start_sec + c.duration_sec
    ) || timeline.cuts[timeline.cuts.length - 1];

  const cutLocalFrame = activeCut ? Math.max(0, frame - Math.round(activeCut.start_sec * fps)) : 0;
  const headlinePop = spring({
    frame: cutLocalFrame,
    fps,
    config: { damping: 16, stiffness: 150 },
  });

  const bgmVolume = (f: number) => {
    const sec = f / fps;
    const total = timeline.total_duration_sec;
    const fadeOut = interpolate(sec, [Math.max(0, total - 1.2), total], [1, 0], {
      extrapolateLeft: "clamp",
      extrapolateRight: "clamp",
    });
    const speaking = timeline.cuts.some(
      (c) => sec >= c.start_sec - 0.05 && sec <= c.start_sec + c.audio_duration_sec + 0.08
    );
    return (speaking ? 0.14 : 0.30) * fadeOut;
  };

  return (
    <AbsoluteFill
      style={{
        backgroundColor: "#000000",
        fontFamily: "'Yu Gothic UI', 'Meiryo', 'Segoe UI', sans-serif",
      }}
    >
      {/* 1. 全面 9:16 クリッピング・ゲーム映像レイヤー */}
      {timeline.cuts.map((cut) =>
        cut.clips.map((sc, idx) => {
          const from = Math.round((cut.start_sec + sc.offset_sec) * fps);
          const dur = Math.max(1, Math.round(sc.duration_sec * fps));
          return (
            <Sequence key={`clip_${cut.id}_${idx}`} from={from} durationInFrames={dur}>
              <CroppedFullScreenClip clip={sc} durationInFrames={dur} />
            </Sequence>
          );
        })
      )}

      {/* 2. 上下端のみ薄い暗グラデーション（中央 20%〜66% は完全クリアでゲーム画面を最優先） */}
      <AbsoluteFill
        style={{
          pointerEvents: "none",
          background:
            "linear-gradient(180deg, rgba(6,10,20,0.82) 0%, rgba(6,10,20,0.38) 14%, rgba(6,10,20,0.0) 24%, rgba(6,10,20,0.0) 64%, rgba(6,10,20,0.52) 76%, rgba(6,10,20,0.88) 100%)",
        }}
      />

      {/* 3. 上部：コンパクトなブランドバッジ＋見出し */}
      <div
        style={{
          position: "absolute",
          top: 86,
          left: 36,
          right: 36,
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          textAlign: "center",
        }}
      >
        <div
          style={{
            padding: "6px 20px",
            borderRadius: 999,
            background: "linear-gradient(90deg, rgba(123, 31, 162, 0.88), rgba(40, 53, 147, 0.88))",
            border: "1.5px solid #CE93D8",
            color: "#F3E5F5",
            fontSize: 18,
            fontWeight: 800,
            letterSpacing: 2.0,
            marginBottom: 14,
            boxShadow: "0 4px 16px rgba(0,0,0,0.6)",
          }}
        >
          {timeline.brand_tag}
        </div>
        {activeCut && (
          <div
            style={{
              fontSize: 54,
              fontWeight: 900,
              lineHeight: 1.22,
              color: "#FFFFFF",
              whiteSpace: "pre-line",
              WebkitTextStroke: "1.5px rgba(0,0,0,0.75)",
              textShadow:
                "0 4px 16px rgba(0,0,0,0.98), 0 0 14px rgba(0,0,0,0.9), 0 0 18px rgba(255, 213, 79, 0.3)",
              transform: `scale(${0.94 + 0.06 * headlinePop})`,
              opacity: headlinePop,
            }}
          >
            {activeCut.headline}
          </div>
        )}
      </div>

      {/* 4. 下部安全領域：コンパクトな半透明字幕＋関連動画への誘導バー（YouTube Shorts UI 回避） */}
      <div
        style={{
          position: "absolute",
          top: 1435,
          left: 52,
          right: 52,
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          gap: 14,
        }}
      >
        {activeCut && (
          <div
            style={{
              width: "100%",
              backgroundColor: "rgba(8, 12, 24, 0.74)",
              border: "2px solid rgba(206, 147, 216, 0.75)",
              borderRadius: 18,
              padding: "18px 22px",
              boxShadow: "0 8px 24px rgba(0,0,0,0.65)",
              textAlign: "center",
            }}
          >
            <div
              style={{
                fontSize: 34,
                fontWeight: 800,
                lineHeight: 1.42,
                color: "#FFFFFF",
                textShadow: "0 2px 8px rgba(0,0,0,0.9)",
              }}
            >
              {renderHighlighted(activeCut.subtitle_text, activeCut.highlight_words)}
            </div>
          </div>
        )}

        <div
          style={{
            padding: "12px 22px",
            borderRadius: 14,
            background: "linear-gradient(90deg, rgba(0, 77, 64, 0.92), rgba(0, 105, 92, 0.92))",
            border: "2px solid #80CBC4",
            color: "#FFFFFF",
            fontSize: 24,
            fontWeight: 900,
            boxShadow: "0 8px 22px rgba(0,0,0,0.65)",
            textAlign: "center",
          }}
        >
          {timeline.cta_badge}
        </div>
      </div>

      {/* 5. ナレーション音声トラック */}
      {timeline.cuts.map((cut) => {
        const from = Math.round(cut.start_sec * fps);
        const dur = Math.max(1, Math.round((cut.audio_duration_sec + 0.1) * fps));
        return (
          <Sequence key={`aud_${cut.id}`} from={from} durationInFrames={dur}>
            <Audio src={staticFile(cut.audio_file)} volume={1.0} />
          </Sequence>
        );
      })}

      {/* 6. DartHack 公式 BGM（自動ダッキング付き） */}
      {timeline.bgm_file && (
        <Audio src={staticFile(timeline.bgm_file)} volume={bgmVolume} loop />
      )}
    </AbsoluteFill>
  );
};
