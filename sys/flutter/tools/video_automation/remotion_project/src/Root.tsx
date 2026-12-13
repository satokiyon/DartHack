import React from "react";
import { Composition } from "remotion";
import { TutorialVideo } from "./TutorialVideo";
import fullJaTimeline from "./timeline_full_ja.json";
import fullEnTimeline from "./timeline_full_en.json";
import { VideoTimeline } from "./types";

const fullJa = fullJaTimeline as VideoTimeline;
const fullEn = fullEnTimeline as VideoTimeline;

export const RemotionRoot: React.FC = () => {
  return (
    <>
      <Composition
        id="DartHackTutorialJa"
        component={TutorialVideo}
        durationInFrames={Math.max(60, Math.round(fullJa.total_duration_sec * fullJa.fps))}
        fps={fullJa.fps}
        width={fullJa.width}
        height={fullJa.height}
        defaultProps={{ timeline: fullJa }}
      />
      <Composition
        id="DartHackTutorialEn"
        component={TutorialVideo}
        durationInFrames={Math.max(60, Math.round(fullEn.total_duration_sec * fullEn.fps))}
        fps={fullEn.fps}
        width={fullEn.width}
        height={fullEn.height}
        defaultProps={{ timeline: fullEn }}
      />
    </>
  );
};
