"""Vídeo das intros no fal.ai. Dois modelos:

- `seedance` (padrão): ByteDance Seedance 2.5, `bytedance/seedance-2.5/reference-to-video`. Referências citadas no
  prompt como @Image1, @Image2... duration é TEXTO ("4" a "30"); resolution 480p/720p/1080p/4k; bitrate_mode.
  ~US$ 0,473/s em 720p (30 s ≈ US$ 14,19), US$ 1,164/s em 1080p.
- `h3`: MiniMax H3 Max, `minimax/h3-max/reference-to-video`. Referências em `reference_image_urls`, citadas no prompt
  como "Image 1", "Image 2"... duration é NÚMERO (até 15); resolution 480P/768P/1080P (MAIÚSCULO);
  prompt_expansion_mode disabled|balanced|quality (o MiniMax reescreve o prompt; "disabled" mantém o roteiro exato);
  som sempre gerado. ~US$ 0,16/s em 1080P (15 s ≈ US$ 2,40; 4.096 "tokens" de referência inclusos por pedido).

Nenhum dos dois tem negative_prompt nem campo de papel das referências: o papel de cada imagem e o que NÃO copiar
dela vão no prompt ("Image 1 defines only ... do not copy its painted rendering ..."). Não escreva "é o primeiro
quadro" nem "use como keyframes" quando a imagem for só referência de desenho: isso prende o vídeo ao visual dela.

Uso (a chave NUNCA vai para arquivo: só na variável de ambiente FAL_KEY, na linha de comando):
    FAL_KEY=... python -I tools/fal_video.py <pasta> [--model seedance|h3] [--prompt video_prompt.md]
        [--images a.png,b.png] [--out video] [--duration N] [--resolution R] [--expand disabled|balanced|quality]
        [--bitrate standard|high] [--seed N] [--dry]

Sem --images: `refs/ref_*` se existir, senão `panel_*` (em ordem de nome). Sai `<out>.mp4` e `<out>.json` (pedido,
semente, URL e, no H3, o prompt expandido; sem a chave). Um `<out>.mp4` anterior vai para `variantes/`.
"""
import base64
import io
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

from PIL import Image

QUEUE = "https://queue.fal.run/"
ENDPOINTS = {"seedance": "bytedance/seedance-2.5/reference-to-video", "h3": "minimax/h3-max/reference-to-video"}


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
    model = opt("--model", "seedance")
    endpoint = ENDPOINTS[model]
    find = lambda pattern: sorted(p for p in folder.glob(pattern) if p.suffix.lower() in (".png", ".jpg", ".jpeg", ".webp"))
    if "--images" in args:
        images = [folder / s.strip() for s in opt("--images", "").split(",") if s.strip()]
    else:
        images = find("refs/ref_*") or find("panel_*")
    prompt = (folder / opt("--prompt", "video_prompt.md")).read_text(encoding="utf-8").strip()
    out_name = opt("--out", "video")
    if model == "h3":
        body = {
            "prompt": prompt,
            "reference_image_urls": [data_uri(p) for p in images],
            "duration": float(opt("--duration", "15")),
            "resolution": opt("--resolution", "1080P"),
            "aspect_ratio": "16:9",
            "prompt_expansion_mode": opt("--expand", "balanced"),
        }
    else:
        body = {
            "prompt": prompt,
            "image_urls": [data_uri(p) for p in images],
            "task": "reference",
            "duration": str(opt("--duration", "10")),
            "resolution": opt("--resolution", "720p"),
            "aspect_ratio": "16:9",
            "generate_audio": True,
            "bitrate_mode": opt("--bitrate", "standard"),
        }
    if "--seed" in args:
        body["seed"] = int(opt("--seed", "0"))
    params = {k: v for k, v in body.items() if k not in ("prompt", "image_urls", "reference_image_urls")}
    print(f"{folder.name}/{out_name}: {model}, {len(images)} imagens ({', '.join(p.name for p in images)}), "
          f"prompt {len(prompt)} caracteres\n  {json.dumps(params)}")
    if "--dry" in args:
        print(prompt)
        return
    key = os.environ.get("FAL_KEY", "")
    if not key:
        sys.exit("defina FAL_KEY no ambiente (nunca em arquivo)")
    sub = call("POST", QUEUE + endpoint, key, body)
    rid = sub["request_id"]
    status_url = sub.get("status_url") or f"{QUEUE}{endpoint}/requests/{rid}/status"
    result_url = sub.get("response_url") or f"{QUEUE}{endpoint}/requests/{rid}"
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
    try:
        res = call("GET", result_url, key)
    except urllib.error.HTTPError as e: # (o erro do modelo vem no corpo: validação, filtro de conteúdo...)
        sys.exit(f"falhou: HTTP {e.code} {e.read().decode()[:800]}")
    url = res["video"]["url"]
    out = folder / f"{out_name}.mp4"
    if out.exists(): # guarda a versão anterior
        (folder / "variantes").mkdir(exist_ok=True)
        stamp = time.strftime("%Y%m%d_%H%M", time.localtime(out.stat().st_mtime))
        out.rename(folder / "variantes" / f"{out_name}_{stamp}.mp4")
    urllib.request.urlretrieve(url, out)
    info = {"endpoint": endpoint, "request_id": rid, "seed": res.get("seed"), "params": params,
            "images": [p.name for p in images], "video_url": url}
    if res.get("expanded_prompt"):
        info["expanded_prompt"] = res["expanded_prompt"]
    (folder / f"{out_name}.json").write_text(json.dumps(info, indent=1, ensure_ascii=False), encoding="utf-8")
    print(f"ok {out} ({out.stat().st_size // 1024} KB)")


main()
