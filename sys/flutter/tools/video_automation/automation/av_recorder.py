"""
1920x1080 / 60fps ffmpeg 映像録画 ＋ pyaudiowpatch WASAPI ループバック音声録音 ＋
操作イベントタイムスタンプ（recording_manifest.json）記録モジュール。
"""
from __future__ import annotations

import json
import subprocess
import threading
import time
import wave
from pathlib import Path
from typing import Any, Dict, List, Optional

import pyaudiowpatch as pyaudio


class WasapiLoopbackRecorder:
    """Windows の既定スピーカー出力（ゲーム内 BGM・効果音）を WAV 録音する。"""

    def __init__(self, wav_path: Path) -> None:
        self.wav_path = wav_path
        self._stop_event = threading.Event()
        self._thread: Optional[threading.Thread] = None
        self.error: Optional[Exception] = None

    def start(self) -> None:
        self.wav_path.parent.mkdir(parents=True, exist_ok=True)
        self._stop_event.clear()
        self._thread = threading.Thread(target=self._run, daemon=True)
        self._thread.start()

    def stop(self) -> None:
        self._stop_event.set()
        if self._thread is not None:
            self._thread.join(timeout=5.0)
        if self.error is not None:
            raise RuntimeError(f"WASAPI 録音中にエラーが発生しました: {self.error}") from self.error

    def _run(self) -> None:
        pa = pyaudio.PyAudio()
        stream = None
        wf = None
        try:
            wasapi_info = pa.get_host_api_info_by_type(pyaudio.paWASAPI)
            default_speakers = pa.get_device_info_by_index(wasapi_info["defaultOutputDevice"])
            if not default_speakers["isLoopbackDevice"]:
                loopback_device = None
                for dev in pa.get_loopback_device_info_generator():
                    if default_speakers["name"] in dev["name"]:
                        loopback_device = dev
                        break
                if loopback_device is None:
                    raise RuntimeError("既定スピーカーに対応する WASAPI ループバックデバイスが見つかりません。")
                default_speakers = loopback_device

            channels = int(default_speakers["maxInputChannels"])
            rate = int(default_speakers["defaultSampleRate"])
            chunk = 1024

            wf = wave.open(str(self.wav_path), "wb")
            wf.setnchannels(channels)
            wf.setsampwidth(pa.get_sample_size(pyaudio.paInt16))
            wf.setframerate(rate)

            stream = pa.open(
                format=pyaudio.paInt16,
                channels=channels,
                rate=rate,
                frames_per_buffer=chunk,
                input=True,
                input_device_index=int(default_speakers["index"]),
            )
            while not self._stop_event.is_set():
                data = stream.read(chunk, exception_on_overflow=False)
                wf.writeframes(data)
        except Exception as exc:
            self.error = exc
        finally:
            if stream is not None:
                stream.stop_stream()
                stream.close()
            if wf is not None:
                wf.close()
            pa.terminate()


class AVChapterRecorder:
    """1 チャプター分の映像（ffmpeg gdigrab）と音声（WASAPI）を同時収録し、mux した MP4 を生成する。"""

    def __init__(
        self,
        output_mp4: Path,
        width: int = 1920,
        height: int = 1080,
        fps: int = 30,
    ) -> None:
        self.output_mp4 = Path(output_mp4)
        self.width = width
        self.height = height
        self.fps = fps
        self._raw_video = self.output_mp4.with_suffix(".video_only.mp4")
        self._raw_audio = self.output_mp4.with_suffix(".game_audio.wav")
        self._ffmpeg_proc: Optional[subprocess.Popen] = None
        self._audio_rec = WasapiLoopbackRecorder(self._raw_audio)
        self.start_time: float = 0.0
        self.events: List[Dict[str, Any]] = []
        self.segments: List[Dict[str, Any]] = []

    def start(self) -> None:
        self.output_mp4.parent.mkdir(parents=True, exist_ok=True)
        self.events.clear()
        self.segments.clear()

        cmd = [
            "ffmpeg",
            "-y",
            "-f", "gdigrab",
            "-framerate", str(self.fps),
            "-offset_x", "0",
            "-offset_y", "0",
            "-video_size", f"{self.width}x{self.height}",
            "-draw_mouse", "1",
            "-i", "desktop",
            "-c:v", "libx264",
            "-preset", "fast",
            "-crf", "16",
            "-pix_fmt", "yuv420p",
            str(self._raw_video),
        ]
        # 映像と音声をほぼ同時に開始
        self._audio_rec.start()
        self._ffmpeg_proc = subprocess.Popen(
            cmd,
            stdin=subprocess.PIPE,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        self.start_time = time.perf_counter()
        time.sleep(0.5)

    def elapsed(self) -> float:
        return round(time.perf_counter() - self.start_time, 3)

    def begin_segment(self, narration_id: str, scene_id: str) -> float:
        """1 ナレーションセグメントに対応する録画区間を開始する。"""
        t0 = self.elapsed()
        self.segments.append(
            {
                "narration_id": narration_id,
                "scene_id": scene_id,
                "video_start_sec": t0,
                "video_end_sec": t0,
            }
        )
        return t0

    def end_segment(self, narration_id: str, min_duration_sec: float) -> float:
        """実測音声尺＋ポーズ長（min_duration_sec）を満たすまで等倍待機し、終了時刻を確定する。"""
        seg = next(s for s in reversed(self.segments) if s["narration_id"] == narration_id)
        elapsed_in_seg = self.elapsed() - seg["video_start_sec"]
        remain = min_duration_sec - elapsed_in_seg
        if remain > 0:
            time.sleep(remain)
        t1 = self.elapsed()
        seg["video_end_sec"] = t1
        seg["recorded_duration_sec"] = round(t1 - seg["video_start_sec"], 3)
        return t1

    def log_event(
        self,
        scene_id: str,
        event_type: str,
        action_label: str,
        input_type: str = "key",
        input_value: str = "",
        click_pos: Optional[Dict[str, int]] = None,
        focus_rect: Optional[Dict[str, int]] = None,
        zoom: Optional[float] = None,
        hold_sec: Optional[float] = None,
        rect_track: Optional[List[Dict[str, Any]]] = None,
        duration_sec: Optional[float] = None,
        time_sec_override: Optional[float] = None,
    ) -> None:
        """操作・注目イベントを録画開始からの経過秒数で記録する。"""
        ev: Dict[str, Any] = {
            "time_sec": time_sec_override if time_sec_override is not None else self.elapsed(),
            "scene_id": scene_id,
            "event_type": event_type,
            "action_label": action_label,
            "input_type": input_type,
            "input_value": input_value,
        }
        if click_pos is not None:
            ev["click_pos"] = click_pos
        if focus_rect is not None:
            ev["focus_rect"] = focus_rect
        if zoom is not None:
            ev["zoom"] = zoom
        if hold_sec is not None:
            ev["hold_sec"] = hold_sec
        if rect_track is not None:
            ev["rect_track"] = rect_track
        if duration_sec is not None:
            ev["duration_sec"] = duration_sec
        self.events.append(ev)

    def stop_and_mux(self, keep_separate_audio: bool = True) -> float:
        """録画・録音を停止し、映像＋音声を同期 mux して最終 MP4 を生成する。"""
        duration = self.elapsed()

        if self._ffmpeg_proc is not None:
            try:
                if self._ffmpeg_proc.stdin is not None:
                    self._ffmpeg_proc.stdin.write(b"q")
                    self._ffmpeg_proc.stdin.flush()
                self._ffmpeg_proc.wait(timeout=10.0)
            except Exception:
                self._ffmpeg_proc.kill()
            self._ffmpeg_proc = None

        self._audio_rec.stop()

        mux_cmd = [
            "ffmpeg",
            "-y",
            "-i", str(self._raw_video),
            "-i", str(self._raw_audio),
            "-c:v", "copy",
            "-c:a", "aac",
            "-b:a", "192k",
            "-shortest",
            str(self.output_mp4),
        ]
        res = subprocess.run(mux_cmd, capture_output=True, text=True)
        if res.returncode != 0:
            raise RuntimeError(f"ffmpeg mux に失敗しました:\n{res.stderr}")

        # 映像のみ一時ファイルは削除（音声 WAV は Phase 3 ダッキング用に残せる）
        if self._raw_video.exists():
            self._raw_video.unlink()
        if not keep_separate_audio and self._raw_audio.exists():
            self._raw_audio.unlink()

        return round(duration, 3)


def update_recording_manifest(
    manifest_path: Path,
    lang: str,
    chapter_id: str,
    video_rel_path: str,
    audio_rel_path: str,
    duration_sec: float,
    events: List[Dict[str, Any]],
    segments: Optional[List[Dict[str, Any]]] = None,
    fps: int = 30,
) -> None:
    """recording_manifest.json の該当チャプター情報を追記・更新する。"""
    if manifest_path.exists():
        data = json.loads(manifest_path.read_text(encoding="utf-8"))
    else:
        data = {
            "resolution": {"width": 1920, "height": 1080},
            "fps": fps,
            "recordings": {"ja": [], "en": []},
        }
    data["fps"] = fps

    entries = [e for e in data["recordings"].get(lang, []) if e["chapter_id"] != chapter_id]
    entries.append(
        {
            "chapter_id": chapter_id,
            "video_path": video_rel_path,
            "game_audio_path": audio_rel_path,
            "duration_sec": duration_sec,
            "segments": segments or [],
            "events": events,
        }
    )
    data["recordings"][lang] = entries
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
