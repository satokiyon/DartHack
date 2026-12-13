export interface FocusRect {
  x: number;
  y: number;
  w: number;
  h: number;
}

export interface TimelineNarration {
  id: string;
  scene_id: string;
  audio_file: string; // public/ からの相対パス
  start_sec: number;
  duration_sec: number;
  subtitle_text: string;
  highlight_words: string[];
  emotion: string;
}

export interface TimelineFocusCue {
  id: string;
  scene_id: string;
  start_sec: number;
  end_sec: number;
  zoom: number;
  focus_rect: FocusRect;
  rect_track?: { time_sec: number; rect: FocusRect }[];
  label?: string;
  arrow_direction?: "top" | "bottom" | "left" | "right";
  click_pos?: { x: number; y: number };
  effect?: "none" | "key_badge_pop" | "sparkle_success" | "curse_shock" | "tip_card";
  key_badge?: string;
  tip_title?: string;
  tip_body?: string;
}

export interface TimelineVideoClip {
  clip_id: string;
  narration_id?: string;
  chapter_id: string;
  video_file: string; // public/ からの相対パス
  video_start_sec: number;
  video_end_sec: number;
  timeline_start_sec: number;
  timeline_duration_sec: number;
  playback_rate: number;
}

export interface TimelineChapter {
  chapter_id: string;
  title: string;
  subtitle: string;
  timeline_start_sec: number;
  timeline_duration_sec: number;
}

export interface VideoTimeline {
  lang: "ja" | "en";
  fps: number;
  width: number;
  height: number;
  total_duration_sec: number;
  chapters: TimelineChapter[];
  clips: TimelineVideoClip[];
  narrations: TimelineNarration[];
  focus_cues: TimelineFocusCue[];
}
