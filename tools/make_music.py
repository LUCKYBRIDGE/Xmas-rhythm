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
CAROL_VOICE = "carol-tone"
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
    elif color == "chime":
        tone = (
            (0.72 + 0.19 * np.exp(-2.7 * t)) * np.sin(phase)
            + 0.24 * np.exp(-5 * t) * np.sin(2 * phase)
            + 0.12 * np.exp(-11 * t) * np.sin(3 * phase)
            + 0.08 * np.exp(-19 * t) * np.sin(5.04 * phase)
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


def clap_sample():
    count = round(.11 * RATE)
    rng = np.random.default_rng(144)
    noise = rng.normal(0, 1, count + 9)
    bright = np.convolve(noise, np.ones(3) / 3, mode="valid")[3:3+count] - np.convolve(
        noise, np.ones(9) / 9, mode="valid")[:count]
    t = np.arange(count) / RATE
    envelope = np.zeros(count)
    for delay, decay, level in [(0, .004, .52), (.008, .005, .72), (.017, .022, .90)]:
        age = np.maximum(0, t - delay)
        envelope += level * np.minimum(age / .0018, 1) * np.exp(-age / decay)
    signal = bright * envelope * np.clip((.11 - t) / .022, 0, 1)
    signal /= np.max(np.abs(signal))
    return np.column_stack((signal, signal))


def place_clap(out, onset, sample, level):
    start = round(onset * RATE)
    end = min(len(out), start + len(sample))
    out[start:end] += sample[:end-start] * level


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

def build(name, title, bpm, measures, chords, *, melody_sample):
    assert all(sum(length for length, _ in m) == 8 for m in measures)
    assert len(measures) == len(chords)
    beat = 60.0 / bpm
    intro = 4
    audio = np.zeros((round((intro + 4*len(measures) + 2.5) * beat * RATE), 2))
    clap = clap_sample()
    for j in range(intro):
        place_clap(audio, j * beat, clap, .28 if j == 0 else .21)
    accompanied = name != "practice"
    for bar, root in enumerate(chords):
        start = (intro + bar*4) * beat
        sleigh_level = .054 if bar >= len(JINGLE_OPENING) + len(JINGLE_VERSE) else .036
        for j in range(4):
            onset = start + j*beat
            place_clap(audio, onset, clap, .22 if j == 0 else .16)
            if accompanied:
                synth(audio, onset, beat*.91, 43 + root if j % 2 else 36 + root, .19, "bass", -.24)
                third = 3 if root == 2 else 4
                arpeggio = [0, third, 7, third][j]
                synth(audio, onset + beat*.20, beat*.65, 60 + root + arpeggio, .084, "bell", .42)
            if name == "jingle":
                synth(audio, onset + beat*.50, .14, 84, sleigh_level, "jingle", -.16 if j % 2 else .16)
    # A quiet stereo tail, kept out of the attack.
    delay = round(.105 * RATE)
    audio[delay:, :] += audio[:-delay, ::-1] * .10
    write_audio(name, audio * (.78 / max(.78, np.max(np.abs(audio)))))
    chart = {"title": title, "audio": f"res://assets/audio/{name}.ogg", "bpm": bpm,
             "intro_beats": intro, "meter": [4, 4], "spans": [event for bar in measures for event in bar]}
    chart["melody_sample"] = f"res://assets/audio/{melody_sample}.ogg"
    (OUT / f"{name}.json").write_text(json.dumps(chart, ensure_ascii=False, indent=2) + "\n")

def build_voice(name, color):
    voice = np.zeros((round(4.5 * RATE), 2))
    synth(voice, 0, 4.5, 60, .9, color)
    write_audio(name, voice)


def build_songs():
    build_voice(JINGLE_VOICE, "lead")
    build_voice(CAROL_VOICE, "chime")
    build("practice", "첫 배달 연습", 92, PRACTICE, [0, 0], melody_sample=JINGLE_VOICE)
    build("jingle", "징글벨", 112, JINGLE, JINGLE_CHORDS, melody_sample=JINGLE_VOICE)
    build("carol", "아름답게 장식하세", 108, CAROL, CAROL_CHORDS, melody_sample=CAROL_VOICE)
    write_audio("count", clap_sample() * .26)

def effects():
    for name, pitches, duration, level in [
        ("tap", [76], .09, .12), ("release", [83], .13, .11),
        ("snow", [43], .17, .15)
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

def punch_effects():
    rng = np.random.default_rng(238)
    for name, duration, weight in [("punch-hit", .095, .65), ("punch-open", .265, 1.0)]:
        count = round(duration * RATE)
        t = np.arange(count) / RATE
        phase = 2 * np.pi * (108 * t + 1.36 * (1 - np.exp(-52 * t)))
        attack = np.minimum(t / .0015, 1)
        thump = (np.sin(phase) + .28 * np.sin(2.05 * phase)) * np.exp(-t / (.021 * weight))
        noise = rng.normal(0, 1, count + 4)
        snap = (noise[4:] - np.convolve(noise, np.ones(5) / 5, mode="valid")) * np.exp(-t / .006)
        signal = np.tanh(attack * (.51 * weight * thump + .16 * snap))
        signal *= np.clip((duration - t) / .012, 0, 1)
        out = np.column_stack((signal, signal))
        if name == "punch-open":
            synth(out, .022, .225, 84, .24, "bell", -.16)
            synth(out, .055, .200, 91, .19, "bell", .17)
        write_audio(name, out)

    landing = np.zeros((round(.12 * RATE), 2))
    synth(landing, 0, .12, 89, .19, "tick")
    write_audio("punch-land", landing)

if __name__ == "__main__":
    build_songs()
    effects()
    punch_effects()
