"""Leva o vídeo de uma intro (art_src/intros/<nome>/video.mp4, saído do tools/fal_video.py) para o jogo:
assets/video/intro_<nome>.ogv (Theora + Vorbis, o formato que o Godot toca), 1280×720.

Uso: python -I tools/build_intro_video.py <nome> [<nome> ...]     (depois: godot --headless --path . --import)

Retoques: o som sai do MP4 e é normalizado no SoundCraft (ArtCraft, pico em -0,1 dBFS); o vídeo ganha fade de
entrada (0,4 s) e de saída (0,6 s), e o som também. O ffmpeg só extrai quadros e som; quem grava o .ogv é o Movie
Maker do próprio Godot (projeto mínimo em tools/movie), porque o Theora do ffmpeg 8.1 sai corrompido (o Godot e o
próprio ffmpeg mostram blocos). Precisa do ffmpeg no PATH e do Godot 4.8 (GODOT ou o caminho padrão).
"""
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOUNDCRAFT = Path("D:/Program Files/artcraft/SoundCraft/soundcraft-cli.exe")
GODOT = os.environ.get("GODOT", "D:/Godot Global/Godot_4.8_Engine/Godot_v4.8-stable_win64_console.exe")


def run(cmd, timeout=900):
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    if r.returncode != 0:
        sys.exit(f"falhou: {' '.join(map(str, cmd))}\n{r.stderr[-1500:]}")
    return r.stdout


def record(cmd, out: Path, max_mb=300, max_s=180):
    """Roda o Movie Maker vigiando o arquivo: se passar de max_mb ou de max_s, mata o Godot e apaga a saída (o
    gravador de .ogv já entrou em laço e encheu o disco quando a taxa do som não dividia pelos quadros)."""
    p = subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    t0 = time.time()
    while p.poll() is None:
        time.sleep(1)
        big = out.exists() and out.stat().st_size > max_mb * 1024 * 1024
        if big or time.time() - t0 > max_s:
            p.kill()
            p.wait()
            out.unlink(missing_ok=True)
            sys.exit(f"gravação abortada ({'arquivo passou de %d MB' % max_mb if big else 'demorou demais'})")
    if not out.exists() or out.stat().st_size < 10000:
        sys.exit("o Movie Maker não gravou o vídeo")


def duration(path: Path) -> float:
    out = run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "json", str(path)])
    return float(json.loads(out)["format"]["duration"])


def build(name: str) -> None:
    src = ROOT / "art_src" / "intros" / name / "video.mp4"
    if not src.exists():
        print(f"  (sem {src.relative_to(ROOT).as_posix()}, pulando)")
        return
    work = src.parent
    raw = work / "_audio_raw.wav"
    norm = work / "_audio_norm.wav"
    run(["ffmpeg", "-y", "-v", "error", "-i", str(src), "-vn", "-ac", "2", "-ar", "48000", str(raw)])
    has_audio = raw.exists() and raw.stat().st_size > 1000
    if has_audio and SOUNDCRAFT.exists():
        run([str(SOUNDCRAFT), "convert", str(raw), str(norm), "--bit-depth", "16", "--rate", "48000", "--normalize"])
    elif has_audio:
        norm = raw
    d = duration(src)
    out = ROOT / "assets" / "video" / f"intro_{name}.ogv"
    out.parent.mkdir(parents=True, exist_ok=True)
    frames = work / "_frames"
    shutil.rmtree(frames, ignore_errors=True)
    frames.mkdir()
    # cobre 1280x720 e corta o que sobrar (o H3 sai em 1344x768, um pouco mais alto que 16:9: nada de esticar)
    vf = ("scale=1280:720:force_original_aspect_ratio=increase:flags=lanczos,crop=1280:720,"
          f"fade=t=in:st=0:d=0.4,fade=t=out:st={d - 0.6:.2f}:d=0.6")
    run(["ffmpeg", "-y", "-v", "error", "-i", str(src), "-vf", vf, "-r", "24", "-q:v", "2", str(frames / "%04d.jpg")])
    faded = work / "_audio_final.wav"
    if has_audio:
        run(["ffmpeg", "-y", "-v", "error", "-i", str(norm), "-af",
             f"afade=t=in:st=0:d=0.3,afade=t=out:st={d - 0.8:.2f}:d=0.8", "-ar", "48000", "-c:a", "pcm_s16le", str(faded)])
    movie = ROOT / "tools" / "movie"
    if not (movie / ".godot").exists(): # primeira vez: sem a importação o Godot fica parado
        run([GODOT, "--headless", "--path", str(movie), "--import"], timeout=300)
    cmd = [GODOT, "--path", str(movie), "--write-movie", str(out), "--fixed-fps", "24",
           "--", f"--frames={frames.as_posix()}"]
    if has_audio:
        cmd.append(f"--audio={faded.as_posix()}")
    record(cmd, out, max_s=int(120 + d * 8)) # 30 s de vídeo = 720 quadros
    shutil.rmtree(frames, ignore_errors=True)
    for f in (work / "_audio_raw.wav", work / "_audio_norm.wav", faded):
        if f.exists():
            f.unlink()
    print(f"  -> {out.relative_to(ROOT).as_posix()} ({out.stat().st_size // 1024} KB, {d:.1f} s, som: {'sim' if has_audio else 'não'})")


for n in sys.argv[1:]:
    build(n)
