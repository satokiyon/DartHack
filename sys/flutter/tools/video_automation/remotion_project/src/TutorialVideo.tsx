import React from "react";
import {
  AbsoluteFill,
  Audio,
  OffthreadVideo,
  Sequence,
  staticFile,
  useCurrentFrame,
  useVideoConfig,
} from "remotion";
import { DynamicCamera } from "./components/DynamicCamera";
import { FocusOverlay, KeyBadgeOverlay } from "./components/FocusOverlay";
import { FunEffects } from "./components/FunEffects";
import { ChapterBanner, SubtitleBar } from "./components/SubtitleBar";
import { VideoTimeline } from "./types";

interface Props {
  timeline: VideoTimeline;
}

/**
 * DartHack チュートリアル動画のメインコンポジション（セグメント単位 1.0x 等倍完全同期版）。
 * 各ナレーションセグメントと 1 対 1 で対応する独立ビデオクリップを等倍再生することで、
 * 映像と解説のズレが構造的に 0.00 秒に保たれる。
 */
export const TutorialVideo: React.FC<Props> = ({ timeline }) => {
  const frame = useCurrentFrame();
  const { fps } = useVideoConfig();
  const currentSec = frame / fps;

  const activeNarration = timeline.narrations.find(
    (n) => currentSec >= n.start_sec && currentSec <= n.start_sec + n.duration_sec
  );

  const activeCue = timeline.focus_cues.find(
    (c) => currentSec >= c.start_sec && currentSec <= c.end_sec
  );

  const activeChapter = timeline.chapters.find(
    (ch) =>
      currentSec >= ch.timeline_start_sec &&
      currentSec <= ch.timeline_start_sec + ch.timeline_duration_sec
  );

  // 自動ダッキング：ナレーション発話中のみゲーム音を下げる
  const getGameVolume = (f: number) => {
    const sec = f / fps;
    const speaking = timeline.narrations.some(
      (n) => sec >= n.start_sec - 0.12 && sec <= n.start_sec + n.duration_sec + 0.15
    );
    return speaking ? 0.28 : 0.82;
  };

  return (
    <AbsoluteFill style={{ backgroundColor: "#000" }}>
      <DynamicCamera activeCue={activeCue}>
        {timeline.clips.map((clip) => {
          const from = Math.round(clip.timeline_start_sec * fps);
          const dur = Math.max(1, Math.round(clip.timeline_duration_sec * fps));
          const startFrom = Math.max(0, Math.round(clip.video_start_sec * fps));
          const endAt = Math.max(startFrom + 1, Math.round(clip.video_end_sec * fps));
          return (
            <Sequence key={clip.clip_id} from={from} durationInFrames={dur}>
              <OffthreadVideo
                src={staticFile(clip.video_file)}
                startFrom={startFrom}
                endAt={endAt}
                playbackRate={clip.playback_rate}
                volume={(localFrame) => getGameVolume(from + localFrame)}
                style={{ width: "100%", height: "100%", objectFit: "cover" }}
              />
            </Sequence>
          );
        })}

        {activeCue && <FocusOverlay cue={activeCue} />}
        {activeCue && <FunEffects cue={activeCue} />}
      </DynamicCamera>

      {/* ナレーション音声トラック（各セグメントクリップの先頭と完全一致） */}
      {timeline.narrations.map((nar) => {
        const from = Math.round(nar.start_sec * fps);
        const dur = Math.max(1, Math.round((nar.duration_sec + 0.1) * fps));
        return (
          <Sequence key={nar.id} from={from} durationInFrames={dur}>
            <Audio src={staticFile(nar.audio_file)} volume={1.0} />
          </Sequence>
        );
      })}

      {activeChapter && (
        <ChapterBanner
          title={activeChapter.title}
          subtitle={activeChapter.subtitle}
          chapterStartSec={activeChapter.timeline_start_sec}
        />
      )}

      {/* 画面固定の操作バッジ（ズーム時も見切れない） */}
      <KeyBadgeOverlay cue={activeCue} />

      <SubtitleBar narration={activeNarration} lang={timeline.lang} />
    </AbsoluteFill>
  );
};
