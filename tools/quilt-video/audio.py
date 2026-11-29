"""Record the narration locally, create edit points, and mix an original score."""

import argparse
import json
import math
import re
import textwrap
import wave
from pathlib import Path

import numpy as np
from piper import PiperVoice, SynthesisConfig

from story import SCENES

RATE = 22_050


def envelope(t, attack, release):
    return np.minimum(1, t / attack) * np.minimum(1, (t[-1] - t) / release)


def srt_time(seconds):
    sec, ms = divmod(round(seconds * 1000), 1000)
    minutes, sec = divmod(sec, 60)
    hr, minutes = divmod(minutes, 60)
    return f"{hr:02}:{minutes:02}:{sec:02},{ms:03}"


def captions(line, start, end):
    def wrap(value):
        return textwrap.wrap(value, width=43, break_long_words=False, break_on_hyphens=False)

    groups = []
    remainder = line.split()
    while len(wrap(" ".join(remainder))) > 2:
        target = len(" ".join(remainder)) / math.ceil(len(" ".join(remainder)) / 75)
        candidates = []
        for i in range(1, len(remainder)):
            phrase = " ".join(remainder[:i])
            if len(wrap(phrase)) > 2:
                break
            punctuation = bool(re.search(r"[.!?,]$", phrase))
            bound_word = remainder[i - 1].lower() in {
                "a", "an", "the", "on", "with", "to", "of", "in", "or", "and", "at", "by",
            }
            candidates.append((abs(len(phrase) - target) - 14 * punctuation + 15 * bound_word, i))
        _, split = min(candidates)
        groups.append(remainder[:split])
        remainder = remainder[split:]
    groups.append(remainder)

    duration_per_word = (end - start) / len(line.split())
    for group in groups:
        stop = start + duration_per_word * len(group)
        yield start, stop, "\n".join(wrap(" ".join(group)))
        start = stop


def mix_score(narration, scenes):
    score = np.zeros((narration.size, 2), dtype=np.float32)

    def tone(at, length, midi, level, pan=0.0, pad=False):
        count = min(round(length * RATE), score.shape[0] - round(at * RATE))
        if count < 2:
            return
        t = np.arange(count, dtype=np.float32) / RATE
        phase = (2 * np.pi * 440 * 2 ** ((midi - 69) / 12)) * t
        if pad:
            wave = (np.sin(phase) + 0.24 * np.sin(phase * 2.005)) * envelope(t, 1.3, 2.0)
        else:
            wave = (np.sin(phase) + 0.16 * np.sin(phase * 2.001) * np.exp(-10 * t))
            wave *= np.exp(-4.6 * t) * envelope(t, 0.012, 0.24)
        start = round(at * RATE)
        score[start:start + count, 0] += wave * level * (1 - pan) ** 0.5
        score[start:start + count, 1] += wave * level * (1 + pan) ** 0.5

    chords = [(45, 52, 57, 59, 64), (41, 48, 52, 55, 62),
              (48, 55, 59, 64, 67), (43, 50, 55, 57, 62)]
    bar = 3.20
    for i in range(int(narration.size / RATE / bar) + 1):
        chord = chords[i % len(chords)]
        at = i * bar
        for note, pan in zip(chord[:4], (0, -0.35, 0.26, -0.14)):
            tone(at, 5.1, note, 0.018 if pan == 0 else 0.010, pan, pad=True)
        for beat, note in zip((0, 0.57, 1.2, 2.38), (chord[2], chord[4], chord[3], chord[4] + 12)):
            tone(at + beat, 1.55, note, 0.016, -0.31 if beat < 1 else 0.35)
    for i, scene in enumerate(scenes):
        for j, step in enumerate((0, 7, 14)):
            tone(scene["start"] + 0.07 + j * 0.103, 1.04, 69 + i % 3 - 1 + step, 0.026, (j - 1) * 0.28)
    fade = min(score.shape[0], int(2.2 * RATE))
    score[-fade:] *= np.linspace(1, 0, fade)[:, None]
    voice_peaks = np.max(np.abs(narration[:narration.size // 480 * 480].reshape(-1, 480)), axis=1)
    duck = 1 - 0.40 * np.clip(np.convolve(voice_peaks, np.ones(13) / 13, mode="same") * 8, 0, 1)
    music_gain = np.interp(np.arange(narration.size), np.arange(duck.size) * 480, duck)
    return score * music_gain[:, None] + narration[:, None]


def produce(model, config, out):
    out.mkdir(parents=True, exist_ok=True)
    voice = PiperVoice.load(model, config_path=config)
    audio = []
    timeline = []
    subtitle_cues = []
    position = 0

    def silence(duration):
        nonlocal position
        audio.append(np.zeros(round(duration * RATE), dtype=np.float32))
        position += audio[-1].size

    for name, title, beats in SCENES:
        scene = {"name": name, "title": title, "start": position / RATE, "cues": []}
        silence(1.10 if name == "intro" else 0.76)
        for caption, spoken in beats:
            signal = np.concatenate([chunk.audio_float_array for chunk in voice.synthesize(
                spoken or caption, SynthesisConfig(length_scale=1.03, noise_scale=0.55, noise_w_scale=0.65))])
            assert voice.config.sample_rate == RATE
            active = np.flatnonzero(abs(signal) > 0.009)
            signal = signal[max(0, active[0] - RATE // 24):active[-1] + RATE // 22]
            signal = np.tanh(signal * (0.105 / np.sqrt(np.mean(signal ** 2))))
            start = position / RATE
            audio.append(signal)
            position += signal.size
            end = position / RATE
            scene["cues"].append([start - scene["start"], end - scene["start"]])
            subtitle_cues.extend(captions(caption, start, end + 0.12))
            silence(0.37)
        silence(3.95 if name == "outro" else 0.68)
        scene["end"] = position / RATE
        timeline.append(scene)
        print(f"{scene['start']:6.2f}–{scene['end']:6.2f}  {title}", flush=True)

    master = mix_score(np.concatenate(audio), timeline)
    with wave.open(str(out / "mix.wav"), "wb") as target:
        target.setparams((2, 2, RATE, 0, "NONE", "not compressed"))
        target.writeframes((np.clip(master, -1, 1) * 32767).astype("<i2").tobytes())
    (out / "timeline.json").write_text(json.dumps(timeline, indent=2) + "\n")
    (out / "quilt-explained.en.srt").write_text("\n".join(
        f"{i}\n{srt_time(start)} --> {srt_time(end)}\n{line}\n"
        for i, (start, end, line) in enumerate(subtitle_cues, start=1)
    ))


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("model", type=Path)
    cli.add_argument("config", type=Path)
    cli.add_argument("--out", type=Path, default=Path("build/quilt-video"))
    args = cli.parse_args()
    produce(args.model, args.config, args.out)
