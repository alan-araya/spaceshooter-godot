"""Música do menu (loop), sintetizada por código: nada de amostras de terceiros.

    python -I tools/build_music.py

Gera art_src/audio/music_menu_raw.wav (32 kHz, mono, 16 bits). Depois normalize no SoundCraft (ArtCraft):

    "D:/Program Files/artcraft/SoundCraft/soundcraft-cli.exe" convert art_src/audio/music_menu_raw.wav \
        assets/audio/music_menu.wav --bit-depth 16 --rate 32000 --normalize

e rode `godot --headless --path . --import`. O jogo toca em loop (Sfx.set_music).

Clima: marcha lenta e tensa em lá menor, 84 BPM, 8 compassos (Am · F · Dm · E, dois compassos cada):
colchão de serras desafinadas, baixo pulsando em colcheias, arpejo agudo com eco, bumbo abafado e chimbal.
O final que passaria do loop (eco e solturas) é somado ao começo, para emendar sem estalo.
"""
import math
import os
import random
import struct
import wave

RATE = 32000
BPM = 84.0
BEAT = 60.0 / BPM
BARS = 8
LOOP = int(BARS * 4 * BEAT * RATE)
TAIL = int(2.5 * RATE)
N = LOOP + TAIL
OUT = os.path.join(os.path.dirname(__file__), "..", "art_src", "audio", "music_menu_raw.wav")

# acordes (MIDI) e fundamental do baixo, dois compassos cada
CHORDS = [
    ((57, 60, 64), 45),  # Am
    ((53, 57, 60), 41),  # F
    ((50, 53, 57), 38),  # Dm
    ((52, 56, 59), 40),  # E (sensível: tensão para voltar ao Am)
]


def hz(m):
    return 440.0 * 2.0 ** ((m - 69) / 12.0)


def at(beat):
    return int(beat * BEAT * RATE)


mix = [0.0] * N


def add(buf, start, amp):
    for i, v in enumerate(buf):
        j = start + i
        if j >= N:
            break
        mix[j] += v * amp


def pad():
    """Colchão: duas serras desafinadas por nota, filtro passa-baixa lento, ataque e soltura longos."""
    for ci, (notes, _) in enumerate(CHORDS):
        start = at(ci * 8)
        length = at(8) + int(1.2 * RATE)
        for m in notes:
            for det in (-0.12, 0.11):
                f = hz(m + det)
                ph = random.random()
                lp = 0.0
                buf = [0.0] * length
                for i in range(length):
                    t = i / RATE
                    ph = (ph + f / RATE) % 1.0
                    s = ph * 2.0 - 1.0
                    cut = 0.035 + 0.02 * math.sin(t * 0.9)  # filtro "respirando"
                    lp += (s - lp) * cut
                    env = min(1.0, t / 1.4) * min(1.0, max(0.0, (length - i) / (1.2 * RATE)))
                    buf[i] = lp * env
                add(buf, start, 0.10)


def bass():
    """Baixo: quadrada filtrada em colcheias, acento no tempo forte."""
    for ci, (_, root) in enumerate(CHORDS):
        for k in range(16):
            start = at(ci * 8 + k * 0.5)
            length = int(0.42 * BEAT * RATE)
            f = hz(root)
            ph = 0.0
            lp = 0.0
            buf = [0.0] * length
            for i in range(length):
                ph = (ph + f / RATE) % 1.0
                s = 1.0 if ph < 0.5 else -1.0
                lp += (s - lp) * 0.06
                x = i / length
                buf[i] = lp * min(1.0, x * 60.0) * (1.0 - x) ** 1.5
            add(buf, start, 0.34 if k % 2 == 0 else 0.22)


def arp():
    """Arpejo em semicolcheias, duas oitavas acima, com eco de 3/8."""
    pattern = [0, 1, 2, 1, 0, 2, 1, 2]
    dry = [0.0] * N
    for ci, (notes, _) in enumerate(CHORDS):
        tones = [notes[0] + 12, notes[1] + 12, notes[2] + 12]
        for k in range(32):
            if ci == len(CHORDS) - 1 and k >= 28:
                continue  # respiro antes de voltar
            m = tones[pattern[k % 8]] + (12 if k % 16 >= 8 else 0)
            start = at(ci * 8 + k * 0.25)
            length = int(0.22 * BEAT * RATE)
            f = hz(m)
            ph = 0.0
            for i in range(length):
                j = start + i
                if j >= N:
                    break
                ph = (ph + f / RATE) % 1.0
                tri = 4.0 * abs(ph - 0.5) - 1.0
                x = i / length
                dry[j] += tri * min(1.0, x * 40.0) * (1.0 - x) ** 2
    delay = int(0.75 * BEAT * RATE)
    wet = dry[:]
    for j in range(delay, N):
        wet[j] += wet[j - delay] * 0.38
    for j in range(N):
        mix[j] += wet[j] * 0.06


def drums():
    """Bumbo abafado nos tempos 1 e 3; chimbal fechado nos contratempos; rufo no fim do ciclo."""
    rnd = random.Random(7)
    for b in range(BARS * 4):
        if b % 2 == 0:
            start = at(b)
            length = int(0.35 * RATE)
            ph = 0.0
            buf = [0.0] * length
            for i in range(length):
                t = i / RATE
                f = 45.0 + 90.0 * math.exp(-t * 28.0)
                ph += f / RATE
                buf[i] = math.sin(ph * 2 * math.pi) * math.exp(-t * 9.0)
            add(buf, start, 0.42)
        start = at(b + 0.5)
        length = int(0.05 * RATE)
        hp = 0.0
        prev = 0.0
        buf = [0.0] * length
        for i in range(length):
            n = rnd.uniform(-1, 1)
            hp = 0.85 * (hp + n - prev)
            prev = n
            buf[i] = hp * (1.0 - i / length) ** 3
        add(buf, start, 0.05)
    # rufo de caixa (militar) no último tempo
    for k in range(8):
        start = at(BARS * 4 - 1 + k * 0.125)
        length = int(0.08 * RATE)
        buf = [rnd.uniform(-1, 1) * (1.0 - i / length) ** 2 for i in range(length)]
        add(buf, start, 0.05 + 0.012 * k)


def main():
    random.seed(2199)
    pad()
    bass()
    arp()
    drums()
    # emenda do loop: o que passou do fim volta para o começo
    for j in range(LOOP, N):
        mix[j - LOOP] += mix[j]
    out = mix[:LOOP]
    peak = max(abs(v) for v in out) or 1.0
    k = 0.9 / peak
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with wave.open(OUT, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1.0, min(1.0, v * k)) * 32767)) for v in out))
    print("ok", os.path.normpath(OUT), "%.1f s" % (LOOP / RATE))


if __name__ == "__main__":
    main()
