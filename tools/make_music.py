"""Rebuild the original recordings and their matching rhythm charts."""
from pathlib import Path
import json
import subprocess
import tempfile
import wave

import numpy as np

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "audio"
RATE = 44100
REST = -1

# Traditional Welsh tune 'Nos Galan', in C. The ending and accompaniment
# are arranged for this game. All sounds are synthesized here.
REFRAIN = [
    [(3, 67), (1, 65), (2, 64), (2, 62)],
    [(2, 60), (2, 62), (2, 64), (2, 60)],
    [(1, 62), (1, 64), (1, 65), (1, 62), (3, 64), (1, 62)],
    [(2, 60), (2, 59), (4, 60)],
]
CAROL = REFRAIN + REFRAIN[:3] + [[(2, 60), (2, 59), (2, 60), (2, REST)]] + [
    [(3, 62), (1, 64), (2, 65), (2, 62)],
    [(3, 64), (1, 65), (2, 67), (2, 62)],
    [(1, 64), (1, 66), (1, 67), (1, 69), (2, 71), (2, 72)],
    [(2, 71), (2, 69), (4, 67)],
] + REFRAIN[:2] + [
    [(1, 69), (1, 69), (1, 69), (1, 69), (3, 67), (1, 65)],
    [(2, 64), (2, 62), (2, 60), (2, REST)],
    [(8, 60)],
]
PRACTICE = [[(8, 60)], [(1, 64), (1, 67), (2, REST), (4, 65)]]
CAROL_CHORDS = [0, 0, 5, 0, 0, 0, 5, 0, 5, 0, 7, 7, 0, 0, 5, 7, 0]

# The traditional melody of J. Pierpont's Jingle Bells, arranged in C.
JINGLE_VOICE = "jingle-tone"
JINGLE_VERSE = [
    [(2, 55), (2, 64), (2, 62), (2, 60)],
    [(6, 55), (1, 55), (1, 55)],
    [(2, 55), (2, 64), (2, 62), (2, 60)],
    [(6, 57), (2, REST)],
    [(2, 69), (2, 65), (2, 64), (2, 62)],
    [(6, 59), (1, REST), (1, 59)],
    [(2, 67), (2, 67), (2, 65), (2, 62)],
    [(6, 64), (1, REST), (1, 55)],
    [(2, 55), (2, 64), (2, 62), (2, 60)],
    [(6, 55), (1, REST), (1, 55)],
    [(2, 55), (2, 64), (2, 62), (2, 60)],
    [(6, 57), (1, REST), (1, 57)],
    [(2, 69), (2, 65), (2, 64), (2, 62)],
    [(2, 67), (2, 67), (2, 67), (2, 67)],
    [(2, 69), (2, 67), (2, 65), (2, 62)],
    [(6, 60), (2, REST)],
]
JINGLE_PHRASE = [
    [(2, 64), (2, 64), (4, 64)],
    [(2, 64), (2, 64), (4, 64)],
    [(2, 64), (2, 67), (3, 60), (1, 62)],
    [(6, 64), (2, REST)],
    [(2, 65), (2, 65), (3, 65), (1, 65)],
    [(2, 65), (2, 64), (2, 64), (1, 64), (1, 64)],
]
JINGLE_ENDING = [(2, 67), (2, 67), (2, 65), (2, 62)]
JINGLE_OPENING = JINGLE_PHRASE + [JINGLE_ENDING, [(4, 60), (4, REST)]]
JINGLE_CHORUS = JINGLE_PHRASE + [
    [(2, 64), (2, 62), (2, 62), (2, 64)],
    [(4, 62), (4, 67)],
] + JINGLE_PHRASE + [JINGLE_ENDING, [(8, 60)]]
JINGLE = JINGLE_OPENING + JINGLE_VERSE + JINGLE_CHORUS
JINGLE_CLOSING_CHORDS = [0, 0, 0, 0, 5, 0, 7, 0]
JINGLE_CHORDS = (
    JINGLE_CLOSING_CHORDS + [0, 0, 0, 5, 2, 7, 7, 0, 0, 0, 0, 5, 2, 0, 7, 0]
    + [0, 0, 0, 0, 5, 0, 7, 7] + JINGLE_CLOSING_CHORDS
)


def synth(out, onset, length, midi, level, color, pan=0.0):
    start = round(onset * RATE)
    count = min(round(length * RATE), len(out) - start)
    if count <= 0:
        return
    t = np.arange(count) / RATE
    phase = 2 * np.pi * 440 * 2 ** ((midi - 69) / 12) * t
    attack = np.minimum(t / 0.008, 1)
    release = np.minimum((count / RATE - t) / 0.055, 1)
    if color == "bell":
        tone = (
            np.sin(phase)
            + 0.37 * np.exp(-5 * t) * np.sin(2.0 * phase)
            + 0.13 * np.exp(-10 * t) * np.sin(3.0 * phase)
            + 0.09 * np.exp(-15 * t) * np.sin(4.07 * phase)
        ) * np.exp(-0.54 * t)
    elif color == "lead":
        tone = (
            (0.53 + 0.30 * np.exp(-2.6 * t)) * np.sin(phase)
            + (0.12 + 0.20 * np.exp(-7 * t)) * np.sin(2 * phase)
            + 0.13 * np.exp(-12 * t) * np.sin(3 * phase)
            + 0.08 * np.exp(-20 * t) * np.sin(4.07 * phase)
        )
    elif color == "jingle":
        tone = (np.sin(2.31 * phase) + .38 * np.sin(3.43 * phase)) * np.exp(-33 * t)
    elif color == "bass":
        tone = (np.sin(phase) + 0.17 * np.sin(2 * phase)) * np.exp(-1.6 * t)
    else:
        tone = (np.sin(phase) + 0.30 * np.sin(2.6 * phase) * np.exp(-36*t)) * np.exp(-24*t)
    signal = tone * attack * release * level
    out[start:start+count, 0] += signal * np.sqrt((1.0-pan) / 2)
    out[start:start+count, 1] += signal * np.sqrt((1.0+pan) / 2)

def write_audio(name, audio):
    with tempfile.TemporaryDirectory() as directory:
        wav = Path(directory) / "original.wav"
        with wave.open(str(wav), "wb") as handle:
            handle.setnchannels(2)
            handle.setsampwidth(2)
            handle.setframerate(RATE)
            handle.writeframes((np.clip(audio, -.98, .98) * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(wav), "-c:a", "libvorbis",
                        "-q:a", "5", str(OUT / f"{name}.ogg")], check=True)

def build(name, title, bpm, measures, chords, *, melody_sample=None):
    assert all(sum(length for length, _ in m) == 8 for m in measures)
    assert len(measures) == len(chords)
    beat = 60.0 / bpm
    intro = 4
    audio = np.zeros((round((intro + 4*len(measures) + 2.5) * beat * RATE), 2))
    for j in range(intro):
        synth(audio, j*beat, .18, 83 if j == 0 else 76, .25, "tick")
    accompanied = name != "practice"
    for bar, measure in enumerate(measures):
        start = (intro + bar*4) * beat
        if melody_sample is None:
            cursor = start
            for length, pitch in measure:
                span = length * beat * .5
                if pitch >= 0:
                    synth(audio, cursor, span, pitch, .50, "bell", .06)
                    if accompanied:
                        synth(audio, cursor + .023, span*.76, pitch+12, .062, "bell", -.32)
                cursor += span
        root = chords[bar]
        sleigh_level = .054 if bar >= len(JINGLE_OPENING) + len(JINGLE_VERSE) else .036
        for j in range(4):
            onset = start + j*beat
            synth(audio, onset, .16, 79 if j == 0 else 75, .10 if accompanied else .18, "tick")
            if accompanied:
                synth(audio, onset, beat*.91, 43 + root if j % 2 else 36 + root, .19, "bass", -.24)
                third = 3 if melody_sample and root == 2 else 4
                arpeggio = [0, third, 7, third][j]
                synth(audio, onset + beat*.20, beat*.65, 60 + root + arpeggio, .084, "bell", .42)
            if melody_sample:
                synth(audio, onset + beat*.50, .14, 84, sleigh_level, "jingle", -.16 if j % 2 else .16)
    # A quiet stereo tail, kept out of the attack.
    delay = round(.105 * RATE)
    audio[delay:, :] += audio[:-delay, ::-1] * .10
    write_audio(name, audio * (.78 / max(.78, np.max(np.abs(audio)))))
    chart = {"title": title, "audio": f"res://assets/audio/{name}.ogg", "bpm": bpm,
             "intro_beats": intro, "spans": [event for bar in measures for event in bar]}
    if melody_sample:
        chart["melody_sample"] = f"res://assets/audio/{melody_sample}.ogg"
    (OUT / f"{name}.json").write_text(json.dumps(chart, ensure_ascii=False, indent=2) + "\n")

def build_jingle():
    voice = np.zeros((round(4.5 * RATE), 2))
    synth(voice, 0, 4.5, 60, .9, "lead")
    write_audio(JINGLE_VOICE, voice)
    build("jingle", "징글벨", 112, JINGLE, JINGLE_CHORDS, melody_sample=JINGLE_VOICE)

def effects():
    for name, pitches, duration, level in [
        ("tap", [76], .09, .12), ("release", [83], .13, .11),
        ("snow", [43], .17, .15), ("count", [78], .13, .18)
    ]:
        out = np.zeros((round(duration*RATE),2))
        for i,pitch in enumerate(pitches):
            delay = i * .027
            synth(out, delay, duration-delay, pitch, level, "bass" if name == "snow" else "bell")
        write_audio(name,out)

    delivery_effects()

def delivery_effects():
    for name, duration, taps in [
        ("okay", .12, [(0.0, 72, .21, "tick")]),
        ("good", .18, [(0.0, 84, .23, "bell")]),
        ("great", .25, [(0.0, 84, .24, "bell"), (.046, 91, .17, "bell")]),
        ("perfect", .32, [(0.0, 84, .28, "bell"), (.033, 91, .20, "bell"), (.076, 96, .16, "bell")]),
    ]:
        out = np.zeros((round(duration * RATE), 2))
        for onset, pitch, level, color in taps:
            synth(out, onset, duration - onset, pitch, level, color)
        write_audio(name, out)

if __name__ == "__main__":
    build("practice", "첫 배달 연습", 92, PRACTICE, [0,0])
    build_jingle()
    build("carol", "아름답게 장식하세", 108, CAROL, CAROL_CHORDS)
    effects()
