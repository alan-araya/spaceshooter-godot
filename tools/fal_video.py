"""Vídeo das intros no fal.ai (Seedance 2.5, reference-to-video): as imagens vão como referências (@Image1,
@Image2, ... no prompt, na ordem do nome do arquivo) e o prompt conta a cena com marcação de tempo.

Uso (a chave NUNCA vai para arquivo: só na variável de ambiente FAL_KEY, na linha de comando):
    FAL_KEY=... python -I tools/fal_video.py <pasta da intro> [--duration 10] [--resolution 720p]
        [--bitrate standard|high] [--seed N] [--dry]

A pasta tem `video_prompt.md` (o prompt do vídeo) e as imagens: `refs/ref_*` se existir (referências de desenho,
uma por elemento: a abertura realista usa assim), senão os quadros `panel_*` (desenho animado das missões). Sai
`video.mp4` e `video.json` (pedido, semente e URL; sem a chave); um `video.mp4` anterior vai para
`variantes/video_<data>.mp4`. `--dry` só mostra o que seria enviado.

Parâmetros do Seedance 2.5 (documentação do fal, 2026-12): duration é TEXTO ("4" a "30" ou "auto"); resolution
480p/720p/1080p/4k; aspect_ratio; generate_audio (não muda o preço); bitrate_mode standard/high; seed. Não há
negative_prompt nem campo de papel das referências: o papel de cada @ImageN e o que NÃO copiar dela vão no prompt
("@Image1 defines only ... Do not copy its art style, background ..."). Não escreva "@Image1 is the first frame" nem
"use as keyframes" quando a referência for só de desenho: isso prende o vídeo ao visual da imagem.
Preço: ~US$ 0,473/s em 720p (10 s ≈ US$ 4,73; 30 s ≈ US$ 14,19), US$ 1,164/s em 1080p.
"""
import base64
import io
import json
import os
import sys
import time
import urllib.request
from pathlib import Path

from PIL import Image

ENDPOINT = "bytedance/seedance-2.5/reference-to-video"
QUEUE = "https://queue.fal.run/"


def data_uri(path: Path, max_side=1280) -> str:
    im = Image.open(path).convert("RGB")
    k = max_side / max(im.size)
    if k < 1:
        im = im.resize((round(im.width * k), round(im.height * k)), Image.LANCZOS)
    buf = io.BytesIO()
    im.save(buf, "JPEG", quality=88)
    return "data:image/jpeg;base64," + base64.b64encode(buf.getvalue()).decode()


def call(method, url, key, body=None):
    req = urllib.request.Request(url, method=method, headers={
        "Authorization": "Key " + key, "Content-Type": "application/json"})
    if body is not None:
        req.data = json.dumps(body).encode()
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(r.read().decode())


def main():
    folder = Path(sys.argv[1])
    args = sys.argv[2:]
    opt = lambda name, default: args[args.index(name) + 1] if name in args else default
    duration = opt("--duration", "10")
    resolution = opt("--resolution", "720p")
    images = lambda pattern: sorted(p for p in folder.glob(pattern) if p.suffix.lower() in (".png", ".jpg", ".jpeg", ".webp"))
    panels = images("refs/ref_*") or images("panel_*")
    prompt = (folder / "video_prompt.md").read_text(encoding="utf-8").strip()
    body = {
        "prompt": prompt,
        "image_urls": [data_uri(p) for p in panels],
        "task": "reference",
        "duration": str(duration),
        "resolution": resolution,
        "aspect_ratio": "16:9",
        "generate_audio": True,
        "bitrate_mode": opt("--bitrate", "standard"),
    }
    if "--seed" in args:
        body["seed"] = int(opt("--seed", "0"))
    print(f"{folder.name}: {len(panels)} imagens ({', '.join(p.name for p in panels)}), {duration} s, {resolution}, "
          f"prompt {len(prompt)} caracteres")
    if "--dry" in args:
        print(json.dumps({k: v for k, v in body.items() if k not in ("prompt", "image_urls")}))
        print(prompt)
        return
    key = os.environ.get("FAL_KEY", "")
    if not key:
        sys.exit("defina FAL_KEY no ambiente (nunca em arquivo)")
    sub = call("POST", QUEUE + ENDPOINT, key, body)
    rid = sub["request_id"]
    status_url = sub.get("status_url") or f"{QUEUE}{ENDPOINT}/requests/{rid}/status"
    result_url = sub.get("response_url") or f"{QUEUE}{ENDPOINT}/requests/{rid}"
    print("pedido", rid)
    t0 = time.time()
    while True:
        time.sleep(10)
        st = call("GET", status_url, key)
        s = st.get("status")
        print(f"  {int(time.time() - t0)} s: {s}", flush=True)
        if s == "COMPLETED":
            break
        if s not in ("IN_QUEUE", "IN_PROGRESS"):
            sys.exit(f"falhou: {json.dumps(st)[:600]}")
        if time.time() - t0 > 1800:
            sys.exit("passou de 30 min na fila")
    res = call("GET", result_url, key)
    url = res["video"]["url"]
    out = folder / "video.mp4"
    if out.exists(): # guarda a versão anterior
        (folder / "variantes").mkdir(exist_ok=True)
        stamp = time.strftime("%Y%m%d_%H%M", time.localtime(out.stat().st_mtime))
        out.rename(folder / "variantes" / f"video_{stamp}.mp4")
    urllib.request.urlretrieve(url, out)
    (folder / "video.json").write_text(json.dumps({"endpoint": ENDPOINT, "request_id": rid, "seed": res.get("seed"),
        "duration": duration, "resolution": resolution, "panels": [p.name for p in panels], "video_url": url},
        indent=1), encoding="utf-8")
    print(f"ok {out} ({out.stat().st_size // 1024} KB)")


main()
