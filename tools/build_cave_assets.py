"""Assets visuais das fases D (Grutas de Vidro) e E (Templo das Sentinelas): docs/ideias/NOVAS_FASES_2.md.

Uso:  python -I tools/build_cave_assets.py            (tudo o que tiver fonte)
      python -I tools/build_cave_assets.py web sandbags sentinel ...

Procedural (sem arte de terceiros, mesmo estilo de tools/build_structures.py):
  web        assets/sprites/web.png + web_n.png          3x3 quadros 32x32: colunas = inteira, rasgada, em farrapos;
                                                         linhas = 3 variações (fios finos suavizados, desenho em 8x)
  sandbags   assets/sprites/sandbags.png + _n.png        atlas 256x128 no MESMO layout de walls.png
                                                         (topo 128x128 em (0,0); face 128x18 em (128,0);
                                                         as regiões do portão repetem o saco)
Do Codex (art_src/codex/<nome>/, fundo magenta; prompts em prompt.md ao lado):
  sentinel   assets/sprites/sentinel.png + _n.png        2 quadros 56x56, de cima, olhando para a DIREITA:
                                                         0 = dormente (encolhida), 1 = acordada
  altar      assets/sprites/altar.png + _n.png           2 quadros 48x64, 3/4: 0 = com cristal, 1 = vazio
  crystal    assets/sprites/crystal_cluster.png + _n.png 3 quadros 32x40, 3/4: variações de cristal (decoração)
  cave_terrain    ground_cave, ground_cave_vein, rock_cave (256x256 sem emenda) e cliff_cave (128x32)
  temple_terrain  ground_temple, ground_temple_vein, rock_temple (256x256 sem emenda) e cliff_temple (128x32)
  sandbag_icon    assets/ui/sandbag_icon.png (64x64, com a moldura da barra de apoio) e assets/ui/sandbag_kit.png (16x16, HUD)

Reaproveita por import as funções de tools/process_art.py, tools/build_structures.py e tools/build_normals.py
(sem mexer neles). Depois de gerar: godot --headless --path . --import
"""
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
sys.dont_write_bytecode = True  # não deixa tools/__pycache__ ao importar os outros scripts
sys.path.insert(0, str(TOOLS))  # -I não põe a pasta do script no sys.path

import numpy as np  # noqa: E402
from PIL import Image, ImageDraw, ImageFilter  # noqa: E402

import build_normals as bn  # noqa: E402
import build_structures as bs  # noqa: E402
import process_art as pa  # noqa: E402

ROOT = TOOLS.parent
SPR = ROOT / "assets" / "sprites"
UI = ROOT / "assets" / "ui"
SRC = ROOT / "art_src" / "codex"
rng = np.random.default_rng(2199)


def save_rgba(arr_u8, path):
    Image.fromarray(arr_u8, "RGBA").save(path)
    print(f"  -> {path.relative_to(ROOT).as_posix()} {arr_u8.shape[1]}x{arr_u8.shape[0]}")


def sheet_normals(name, cols, rows, radius, detail):
    """Mesmo cálculo de tools/build_normals.py, para sprites que ele não lista."""
    img = np.array(Image.open(SPR / f"{name}.png").convert("RGBA")).astype(np.float64)
    H, W = img.shape[:2]
    fw, fh = W // cols, H // rows
    out = np.zeros((H, W, 3))
    out[..., 2] = 1.0
    for r in range(rows):
        for c in range(cols):
            ys, xs = slice(r * fh, (r + 1) * fh), slice(c * fw, (c + 1) * fw)
            out[ys, xs] = bn.frame_normals(img[ys, xs], radius, detail)
    save_rgba(bn.encode(out), SPR / f"{name}_n.png")


# ============================================================================= teia (procedural)

WEB_SILK = np.array((250, 250, 255))  # seda: branco levemente azulado
WEB_DIM = np.array((196, 198, 216))  # fio que não pega luz
WEB_SHADOW = np.array((18, 14, 26))
WEB_S = 8  # desenha em 8x e reduz por média: fios de menos de 1 px, com borda suave (sem serrilhado)
WEB_VARIANTS = 3  # linhas da folha: teias vizinhas não ficam iguais


def _ray_to_box(c, ang, lo, hi):
    """Ponto onde o raio de c no ângulo `ang` sai da caixa [lo, hi]^2."""
    d = np.array((np.cos(ang), np.sin(ang)))
    ts = []
    for k in range(2):
        if abs(d[k]) > 1e-9:
            for edge in (lo, hi):
                t = (edge - c[k]) / d[k]
                if t > 0:
                    ts.append(t)
    return c + d * min(ts)


def _seg_hits_box(p, q, lo, hi):
    return lo <= p[0] <= hi and lo <= p[1] <= hi and lo <= q[0] <= hi and lo <= q[1] <= hi


def _web_frame(stage, seed):
    """Teia orbital de 32x32 vista de cima: moldura presa nas bordas (as vizinhas se emendam), raios irregulares,
    espiral de captura com barriga entre os raios, miolo, orvalho e sombra suave. stage 0..2 = cada vez mais rasgada."""
    S = WEB_S
    N = 32 * S
    r = np.random.default_rng(seed)
    cov = Image.new("L", (N, N), 0)  # quanto do pixel o fio cobre
    veil = Image.new("L", (N, N), 0)  # véu leitoso entre os fios (lê como barreira no chão escuro)
    dv = ImageDraw.Draw(veil)
    lit = Image.new("L", (N, N), 0)  # quanto ele brilha (seda pega luz conforme o ângulo)
    dc = ImageDraw.Draw(cov)
    dl = ImageDraw.Draw(lit)
    light = r.uniform(-0.4, 0.4) - np.pi / 4  # luz vindo de cima-esquerda

    def strand(pts, width=0.55, glow=None):
        w = max(1, int(round(width * S)))
        for i in range(len(pts) - 1):
            p, q = pts[i], pts[i + 1]
            a = np.arctan2(q[1] - p[1], q[0] - p[0])
            g = glow if glow is not None else 0.45 + 0.55 * abs(np.sin(a - light)) ** 1.5
            dc.line([tuple(p), tuple(q)], fill=255, width=w)
            dl.line([tuple(p), tuple(q)], fill=int(255 * g), width=w)

    def sag(p, q, toward, k, n=6):
        """Fio de p a q com barriga puxada para `toward` (catenária aproximada)."""
        mid = (p + q) / 2
        pull = (toward - mid) * k
        return [p + (q - p) * t + pull * 4.0 * t * (1.0 - t) for t in np.linspace(0, 1, n)]

    hub = np.array((16.0 + r.uniform(-3.5, 3.5), 16.0 + r.uniform(-3.5, 3.5))) * S
    lo, hi = 0.8 * S, 31.2 * S
    # moldura: 5 a 7 pontos perto das bordas, ligados entre si e às âncoras das bordas (meio e cantos)
    n_frame = int(r.integers(5, 8))
    base = r.uniform(0, 2 * np.pi)
    fangs = sorted((base + 2 * np.pi * i / n_frame + r.uniform(-0.25, 0.25)) % (2 * np.pi) for i in range(n_frame))
    frame = [_ray_to_box(hub, a, lo + r.uniform(0, 1.6 * S), hi - r.uniform(0, 1.6 * S)) for a in fangs]
    anchors = [np.array(a, float) * S for a in [(0, 0), (16, 0), (32, 0), (32, 16), (32, 32), (16, 32), (0, 32), (0, 16)]]
    keep_frame = [1.0, 0.85, 0.6][stage]
    for i, fp in enumerate(frame):
        q = frame[(i + 1) % n_frame]
        if r.random() < keep_frame:
            strand(sag(fp, q, hub, 0.05), 0.5)
        # cada ponto da moldura se prende às duas âncoras mais próximas: a teia vai de parede a parede
        for near in sorted(anchors, key=lambda a: np.linalg.norm(a - fp))[:2]:
            if r.random() < keep_frame:
                strand(sag(fp, near, hub, 0.03, 4), 0.5)
    if stage < 2:
        dv.polygon([tuple(p) for p in frame], fill=[34, 16][stage])
    # raios: 9 a 12, do miolo até a moldura
    n_rad = int(r.integers(9, 13))
    rangs = sorted((base + 2 * np.pi * i / n_rad + r.uniform(-0.12, 0.12)) % (2 * np.pi) for i in range(n_rad))

    def frame_hit(a):
        d = np.array((np.cos(a), np.sin(a)))
        best = None
        for i, p in enumerate(frame):
            q = frame[(i + 1) % n_frame]
            m = np.array([[d[0], p[0] - q[0]], [d[1], p[1] - q[1]]])
            if abs(np.linalg.det(m)) < 1e-9:
                continue
            t, u = np.linalg.solve(m, p - hub)
            if t > 0 and 0.0 <= u <= 1.0 and (best is None or t < best):
                best = t
        return hub + d * (best if best is not None else 12 * S)

    ends = [frame_hit(a) for a in rangs]
    # rasgo: um setor sem fios (estágio 1) ou quase tudo solto (estágio 2)
    tear_a = r.uniform(0, 2 * np.pi)
    tear_w = [0.0, 1.9, 4.2][stage]

    def torn(a):
        dd = (a - tear_a + np.pi) % (2 * np.pi) - np.pi
        return abs(dd) < tear_w / 2

    keep_rad = [1.0, 0.85, 0.35][stage]
    rad_ok = [not torn(a) and r.random() < keep_rad for a in rangs]
    for a, e, ok in zip(rangs, ends, rad_ok):
        if ok:
            strand([hub, e], 0.48)
        elif stage > 0 and r.random() < 0.7:  # raio partido: ponta solta enrolada
            cut = hub + (e - hub) * r.uniform(0.35, 0.8)
            curl = cut + np.array((np.cos(a + r.uniform(1.0, 2.2)), np.sin(a + r.uniform(1.0, 2.2)))) * r.uniform(2, 4) * S
            strand(sag(e, cut, hub, 0.0, 3) + sag(cut, curl, e, 0.25, 4)[1:], 0.5)
    # espiral de captura: de fora para dentro, espaçamento menor perto do miolo, barriga entre os raios
    turns = r.uniform(4.5, 5.5) # em 32 px, mais voltas que isso viram uma mancha
    steps = int(turns * n_rad)
    pts_prev = None
    keep_sp = [1.0, 0.75, 0.25][stage]
    dew = []
    for s in range(steps):
        i = s % n_rad
        f = 1.0 - (s / steps) ** 0.85  # fração do raio: 1 = moldura
        f = 0.24 + 0.7 * f + r.uniform(-0.02, 0.02)
        p = hub + (ends[i] - hub) * f
        if pts_prev is not None:
            j = (s - 1) % n_rad
            ok = rad_ok[i] and rad_ok[j] and r.random() < keep_sp
            if ok and _seg_hits_box(pts_prev, p, 0.5 * S, 31.5 * S):
                seg = sag(pts_prev, p, hub, 0.07, 5)
                strand(seg, 0.36)
                if r.random() < 0.07:
                    dew.append(seg[int(r.integers(1, 4))])
        pts_prev = p
    # miolo: malha curta e irregular (estágio 0 e 1)
    if stage < 2:
        for k in range(5):
            a1, a2 = r.uniform(0, 2 * np.pi, 2)
            p = hub + np.array((np.cos(a1), np.sin(a1))) * r.uniform(0.5, 2.0) * S
            q = hub + np.array((np.cos(a2), np.sin(a2))) * r.uniform(0.5, 2.0) * S
            strand([p, q], 0.35, 0.9)
    # farrapos: bolinhas de seda embolada e fios soltos
    if stage > 0:
        for k in range(2 + stage * 2):
            c = np.array(r.uniform(5, 27, 2)) * S
            for _ in range(5):
                a = r.uniform(0, 2 * np.pi)
                strand(sag(c, c + np.array((np.cos(a), np.sin(a))) * r.uniform(1.5, 4.5) * S, c, 0.3, 4), 0.4, 0.8)
    for d in dew:  # gotinhas de orvalho/cola: pontos claros nos fios
        rr = r.uniform(0.4, 0.6) * S
        dc.ellipse((d[0] - rr, d[1] - rr, d[0] + rr, d[1] + rr), fill=255)
        dl.ellipse((d[0] - rr, d[1] - rr, d[0] + rr, d[1] + rr), fill=255)
    if stage == 0 and r.random() < 0.6:  # um casulo enrolado preso perto do miolo
        cc = hub + np.array(r.uniform(-6, 6, 2)) * S
        dc.ellipse((cc[0] - 1.6 * S, cc[1] - 2.4 * S, cc[0] + 1.6 * S, cc[1] + 2.4 * S), fill=235)
        dl.ellipse((cc[0] - 1.6 * S, cc[1] - 2.4 * S, cc[0] + 1.6 * S, cc[1] + 2.4 * S), fill=150)
        for k in range(4):
            y = cc[1] - 1.8 * S + k * 1.2 * S
            dl.line([(cc[0] - 1.4 * S, y), (cc[0] + 1.4 * S, y + 0.5 * S)], fill=230, width=max(1, S // 3))
    # reduz por média (anti-aliasing) e compõe seda sobre a sombra
    cv = np.asarray(cov.resize((32, 32), Image.BOX)).astype(np.float64) / 255.0
    lt = np.asarray(lit.resize((32, 32), Image.BOX)).astype(np.float64) / 255.0
    glint = np.where(cv > 1e-3, lt / np.maximum(cv, 1e-3), 0.0).clip(0, 1)
    a_silk = np.clip(cv * 1.5, 0, 1) * (0.62 + 0.38 * glint)
    vl = np.asarray(veil.resize((32, 32), Image.BOX)).astype(np.float64) / 255.0
    a_silk = a_silk + vl * (1.0 - a_silk)  # o véu fica embaixo dos fios  # fio fino fica translúcido; onde brilha, mais visível
    rgb_silk = WEB_DIM[None, None, :] + (WEB_SILK - WEB_DIM)[None, None, :] * glint[..., None]
    shadow = Image.fromarray((cv * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.9))
    sh = np.zeros((32, 32))
    sh[2:, 2:] = np.asarray(shadow).astype(np.float64)[:-2, :-2] / 255.0  # sombra 2 px para baixo-direita
    a_sh = np.clip(sh * 0.6, 0, 0.3)
    a_out = a_silk + a_sh * (1.0 - a_silk)
    rgb = (rgb_silk * a_silk[..., None] + WEB_SHADOW[None, None, :] * (a_sh * (1.0 - a_silk))[..., None]) / np.maximum(a_out, 1e-6)[..., None]
    rgba = np.zeros((32, 32, 4))
    rgba[..., :3] = rgb
    rgba[..., 3] = a_out * 255
    return rgba.round().clip(0, 255).astype(np.uint8)


def do_web():
    """Folha 96x96: colunas = estágio (inteira, rasgada, em farrapos), linhas = variação (Prop escolhe pela casa)."""
    rows = []
    for v in range(WEB_VARIANTS):
        rows.append(np.concatenate([_web_frame(s, 400 + v * 10 + s) for s in range(3)], axis=1))
    sheet_ = np.concatenate(rows, axis=0)
    save_rgba(sheet_, SPR / "web.png")
    # relevo plano: fio fino não tem volume que valha sombrear; a luz do jogo cai por igual na seda
    flat = np.zeros(sheet_.shape[:2] + (4,), np.uint8)
    flat[..., 0] = 128
    flat[..., 1] = 128
    flat[..., 2] = 255
    flat[..., 3] = 255
    save_rgba(flat, SPR / "web_n.png")


# ============================================================================= sacos de areia (procedural)

BAG = (186, 158, 104)


def _bags(w, h, row_h, lo, hi, seed, wrap_y=True):
    """Fileiras desencontradas de sacos: superelipse (almofada), borda escura, ponta amarrada, junta funda."""
    r = np.random.default_rng(seed)
    height = np.zeros((h, w))
    tone = np.full((h, w), 0.42)  # fundo das juntas
    tie = np.zeros((h, w), bool)
    y = 0
    while y < h:
        rh = min(row_h, h - y)
        x = int(r.integers(0, hi))
        end = x + w
        while x < end:
            bw = int(r.integers(lo, hi + 1))
            bw = min(bw, end - x) if end - x - bw < lo else bw
            jit = 1.0 + r.uniform(-0.07, 0.07)
            for yy in range(rh):
                for xx in range(bw):
                    u = (xx + 0.5) / bw * 2 - 1
                    v = (yy + 0.5) / rh * 2 - 1
                    rr = (abs(u) ** 3 + abs(v) ** 3) ** (1 / 3)
                    if rr >= 1.0:
                        continue
                    px, py = (x + xx) % w, (y + yy) % h if wrap_y else y + yy
                    hv = np.sqrt(1 - rr * rr)
                    height[py, px] = hv
                    tone[py, px] = jit * (0.6 + 0.48 * hv) * (1 - 0.18 * max(0.0, -v))  # luz de cima
                    if 0.72 < u < 0.82 and abs(v) < 0.75:
                        tie[py, px] = True
            x += bw
        y += rh
    yy, xx = np.mgrid[0:h, 0:w]
    tone *= 1.0 + 0.035 * np.sin(xx * 1.3 + yy * 0.7)  # trama da lona
    tone[tie] *= 0.72
    return height, bs.weather(tone, 60)


def _bags_top():
    height, tone = _bags(128, 128, 11, 15, 22, 7)
    col = bs.colorize(tone, BAG)
    return col, bs.normals(height, 2.6)


def _bags_front():
    w, h = 128, 18
    height = np.zeros((h, w))
    tone = np.full((h, w), 0.42)
    bh, bt = _bags(w, 16, 8, 14, 20, 11, wrap_y=False)
    height[0:16] = bh
    tone[0:16] = bt
    tone[16:] = 0.45
    for y in range(11, 18):
        tone[y, :] *= 1.0 - 0.04 * (y - 10)
    col = bs.colorize(tone, (172, 146, 96))
    return col, bs.face_normals(bs.normals(height, 2.6, True, False))


def do_sandbags():
    atlas = np.zeros((128, 256, 4), np.uint8)
    atlas_n = np.zeros((128, 256, 4), np.uint8)
    atlas_n[..., :3] = (128, 128, 255)
    atlas_n[..., 3] = 255
    top, top_n = _bags_top()
    front, front_n = _bags_front()
    parts = [((top, top_n), (0, 0)), ((front, front_n), (128, 0)),
             ((top[0:32, 0:32], top_n[0:32, 0:32]), (128, 24)),       # "portão": mesmo saco (não usado)
             ((front[:, 0:32], front_n[:, 0:32]), (160, 24))]
    for (col, n), (x, y) in parts:
        hh, ww = col.shape[:2]
        atlas[y:y + hh, x:x + ww, :3] = col
        atlas[y:y + hh, x:x + ww, 3] = 255
        atlas_n[y:y + hh, x:x + ww, :3] = bs.encode(n)
    save_rgba(atlas, SPR / "sandbags.png")
    save_rgba(atlas_n, SPR / "sandbags_n.png")


# ============================================================================= Codex -> sprites

def _halves(a, n):
    """Caixas de n sprites lado a lado: corta nos n-1 maiores vãos de colunas vazias (pernas podem passar do meio)."""
    H, W = a.shape[:2]
    occ = a[..., 3].max(axis=0) > 0.5
    gaps, x = [], 0
    while x < W:
        if not occ[x]:
            x0 = x
            while x < W and not occ[x]:
                x += 1
            if x0 > 0 and x < W:  # só vãos internos
                gaps.append((x - x0, (x0 + x) // 2))
        x += 1
    cuts = sorted(c for _, c in sorted(gaps, reverse=True)[:n - 1])
    if len(cuts) < n - 1:  # sem vãos: colunas iguais
        cuts = [int(i * W / n) for i in range(1, n)]
    edges = [0] + cuts + [W]
    return [(edges[i], 0, edges[i + 1], H) for i in range(n)]


def _src(name, file):
    p = SRC / name / file
    if not p.exists():
        print(f"  (sem {p.relative_to(ROOT).as_posix()}, pulando)")
        return None
    return pa.load_rgba(p)


def do_sentinel():
    a = _src("sentinel", "sentinel_sheet.png")
    if a is None:
        return
    a = pa.chroma_key(a)
    fr = pa.region_frames(a, _halves(a, 2))
    pa.save(pa.sheet(pa.build_frames(fr, (56, 56), colors=48, scale_from=fr[1]), 2), "sentinel")
    sheet_normals("sentinel", 2, 1, 6.0, 3.5)


def do_altar():
    a = _src("altar", "altar_sheet.png")
    if a is None:
        return
    a = pa.chroma_key(a)
    fr = pa.region_frames(a, _halves(a, 2))
    pa.save(pa.sheet(pa.build_frames(fr, (48, 64), anchor="bottom", colors=40, scale_from=fr[0]), 2), "altar")
    sheet_normals("altar", 2, 1, 5.0, 3.0)


def do_crystal():
    a = _src("crystal", "crystal_sheet.png")
    if a is None:
        return
    a = pa.chroma_key(a)
    fr = pa.region_frames(a, _halves(a, 3))
    # a escala comum é a do quadro que mais precisa encolher (nenhum sai cortado)
    ref = min(fr, key=lambda f: min(30 / f.shape[1], 38 / f.shape[0]))
    pa.save(pa.sheet(pa.build_frames(fr, (32, 40), anchor="bottom", colors=32, scale_from=ref), 3), "crystal_cluster")
    sheet_normals("crystal_cluster", 3, 1, 3.0, 3.0)


def _terrain(name, file, prefix, colors, band=None):
    a = _src(name, file)
    if a is None:
        return
    H, W = a.shape[:2]
    hw, hh = W // 2, H // 2
    q = {"ground": a[0:hh, 0:hw], "rock": a[0:hh, hw:W], "cliff": a[hh:H, 0:hw], "vein": a[hh:H, hw:W]}
    for key, out in (("ground", f"ground_{prefix}"), ("rock", f"rock_{prefix}"), ("vein", f"ground_{prefix}_vein")):
        t = pa.tex_resize(q[key], (256, 256))
        pa.save(pa.quant_tex(pa.seamless(t), colors + (32 if key == "vein" else 0)), out)  # veio fino precisa de cor
    if band is None:  # topo da face (borda das camadas), como o cliff do deserto
        c = pa.tex_resize(q["cliff"], (192, 192))
        c = pa.seamless_x(c)[0:40, 0:192]
    else:  # uma faixa escolhida da face (ex.: o friso entalhado do templo), repetida 2x na horizontal
        ch = q["cliff"].shape[0]
        c = pa.seamless_x(q["cliff"])[int(band[0] * ch):int(band[1] * ch)]
        c = np.concatenate([c, c], axis=1)
    c = pa.tex_resize(c, (128, 32))
    pa.save(pa.quant_tex(c, 32), f"cliff_{prefix}")


def do_cave_terrain():
    _terrain("cave_terrain", "cave_terrain_sheet.png", "cave", 40)


def do_temple_terrain():
    _terrain("temple_terrain", "temple_terrain_sheet.png", "temple", 44, band=(0.27, 0.66))


def do_sandbag_icon():
    a = _src("sandbag_icon", "sandbag_icon.png")
    if a is None:
        return
    a = pa.chroma_key(a)
    b = pa.bbox(a[..., 3])
    crop = a[b[1]:b[3], b[0]:b[2]]
    side = max(crop.shape[:2])
    sq = np.zeros((side, side, 4), np.float32)
    y0, x0 = (side - crop.shape[0]) // 2, (side - crop.shape[1]) // 2
    sq[y0:y0 + crop.shape[0], x0:x0 + crop.shape[1]] = crop
    UI.mkdir(parents=True, exist_ok=True)
    # HUD: só o desenho, 16 px (um por kit, ao lado das granadas)
    f, _ = pa.fit(sq, (16, 16), pad=0)
    save_rgba((np.clip(pa.crisp(f, outline=True, colors=24), 0, 1) * 255).astype(np.uint8), UI / "sandbag_kit.png")
    # Barra de apoio: a moldura do 1º ícone de assets/ui/support_icons.png, miolo verde-oliva com a faixa
    # diagonal clara dos outros ícones, e o desenho por cima (combina com squad/tank/grenades/airstrike)
    bar = Image.open(UI / "support_icons.png").convert("RGBA").crop((0, 0, 64, 64))
    d = ImageDraw.Draw(bar)
    d.rounded_rectangle((5, 5, 58, 58), radius=5, fill=(92, 90, 50, 255))
    for k in range(0, 12):  # faixa clara em diagonal no canto de cima à direita
        d.line((38 + k, 6, 57, 25 - k), fill=(106, 104, 58, 255))
    f, _ = pa.fit(sq, (52, 52), pad=1)
    f = pa.crisp(f, outline=True, colors=24)
    art = Image.fromarray((np.clip(f, 0, 1) * 255).astype(np.uint8), "RGBA")
    bar.alpha_composite(art, (6, 8))
    save_rgba(np.asarray(bar), UI / "sandbag_icon.png")


TASKS = {
    "web": do_web, "sandbags": do_sandbags, "sentinel": do_sentinel, "altar": do_altar, "crystal": do_crystal,
    "cave_terrain": do_cave_terrain, "temple_terrain": do_temple_terrain, "sandbag_icon": do_sandbag_icon,
}

if __name__ == "__main__":
    for name in sys.argv[1:] or list(TASKS):
        print(f"[{name}]")
        TASKS[name]()
