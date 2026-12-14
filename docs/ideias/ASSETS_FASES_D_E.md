# Assets visuais das fases D e E: guia de integração

> Para a sessão que vai construir as fases D (Grutas de Vidro) e E (Templo das Sentinelas) de
> `docs/ideias/NOVAS_FASES_2.md`. Os arquivos de arte já estão em `assets/sprites/` e `assets/ui/`. Este guia diz
> o que é cada um e traz os trechos de código para ligá-los. Nada em `scripts/` ou em `autoload/` foi alterado.
>
> Toda a arte é original: a parte procedural foi gerada por código, e a outra parte pelo Codex com os prompts em
> `art_src/codex/<asset>/prompt.md`. Nenhum asset do jogo original foi consultado.

## Como regerar

```powershell
python -I tools/build_cave_assets.py
```

```powershell
& "D:\Godot Global\Godot_4.8_Engine\Godot_v4.8-stable_win64_console.exe" --headless --path . --import
```

`tools/build_cave_assets.py web sandbags ...` gera só os assets pedidos. O script reaproveita por import as funções de
`process_art.py`, `build_structures.py` e `build_normals.py`, sem mexer nesses arquivos. Para trocar uma arte do
Codex, gere a folha de novo com o `prompt.md` da pasta (fundo magenta, um job por vez) e rode o script.

## O que existe

![Todos os assets novos, ampliados](img/assets_fases_d_e.png)

| Arquivo | Formato | Para quê | Fonte |
|---|---|---|---|
| `assets/sprites/sentinel.png` + `_n` | 2 quadros 56×56, de cima, olhando para a direita | aranha dormente `D`: 0 dormente, 1 acordada | Codex (`art_src/codex/sentinel/`) |
| `assets/sprites/altar.png` + `_n` | 2 quadros 48×64, 3/4 | altar `K`: 0 com cristal, 1 vazio | Codex (`art_src/codex/altar/`) |
| `assets/sprites/crystal_cluster.png` + `_n` | 3 quadros 32×40, 3/4 | decoração do `^` no tema `cave` (e no santuário do templo) | Codex (`art_src/codex/crystal/`) |
| `assets/sprites/web.png` + `_n` | 3×3 quadros 32×32, fundo transparente | teia `w`: colunas = inteira, rasgada, em farrapos (pelo nível de vida); linhas = 3 variações | procedural (desenhada em 8× e reduzida: fios finos e suavizados) |
| `assets/sprites/sandbags.png` + `_n` | atlas 256×128, layout de `walls.png` | sacos de areia montados (topo + face de 18 px) | procedural |
| `assets/sprites/ground_cave.png` | 256×256 sem emenda | chão da caverna | Codex (`art_src/codex/cave_terrain/`) |
| `assets/sprites/ground_cave_vein.png` | 256×256 sem emenda | variante `,` da caverna (veios de cristal) | Codex |
| `assets/sprites/rock_cave.png` | 256×256 sem emenda | topo das rochas `#` da caverna | Codex |
| `assets/sprites/cliff_cave.png` | 128×32, emenda na horizontal | paredão (face frontal) da caverna | Codex |
| `assets/sprites/ground_temple.png` | 256×256 sem emenda | piso `_` do templo (lajes de 64 px) | Codex (`art_src/codex/temple_terrain/`) |
| `assets/sprites/ground_temple_vein.png` | 256×256 sem emenda | variante `,` dentro do templo (veias roxas e casulos) | Codex |
| `assets/sprites/rock_temple.png` | 256×256 sem emenda | topo das paredes `#` do templo (blocos lavrados) | Codex |
| `assets/sprites/cliff_temple.png` | 128×32, emenda na horizontal | face das paredes do templo (friso entalhado) | Codex |
| `assets/ui/sandbag_icon.png` | 64×64, moldura da barra de apoio | manual, treinamento ou 5º item da barra | Codex + moldura de `support_icons.png` |
| `assets/ui/sandbag_kit.png` | 16×16 | um ícone por kit no painel do jogador | Codex |

Todos os PNG já passaram pelo `--import` do Godot (os `.import` estão ao lado).

## Trechos para colar

### `autoload/art.gd`

```gdscript
# em DEFS:
	sentinel = { h = 2, v = 1, size = Vector2i(56, 56), offset = Vector2.ZERO }, # 0 dormente, 1 acordada; olha para a direita
	altar = { h = 2, v = 1, size = Vector2i(48, 64), offset = Vector2(0, -20) }, # 0 com cristal, 1 vazio
	crystal_cluster = { h = 3, v = 1, size = Vector2i(32, 40), offset = Vector2(0, -12) }, # decoração do '^' na caverna
	web = { h = 3, v = 3, size = Vector2i(32, 32), offset = Vector2.ZERO }, # colunas: inteira, rasgada, em farrapos; linhas: 3 variações

# em TERRAIN (o construtor de terreno lê com Art.image):
const TERRAIN := ["ground_sand", "rock_top", "cliff", "creep_ground",
	"ground_cave", "ground_cave_vein", "rock_cave", "cliff_cave",
	"ground_temple", "ground_temple_vein", "rock_temple", "cliff_temple"]
```

Todos os sprites acima têm `_n.png` ao lado, então `Art.lit("sentinel")` já sai com relevo. O offset segue a
convenção dos outros: o centro do quadro em relação ao pé da peça (o altar e os cristais são vistos em 3/4 e "ficam
em pé" no tile).

### `scripts/world/ground_builder.gd` (tema por textura)

O construtor hoje carrega 4 texturas fixas. O jeito mais curto de ganhar os temas novos é escolher o conjunto pelo
tema, logo no começo de `build()`:

```gdscript
	var set := { "": ["ground_sand", "rock_top", "cliff"], "cave": ["ground_cave", "rock_cave", "cliff_cave"],
		"temple": ["ground_sand", "rock_temple", "cliff_temple"] }
	var keys: Array = set.get(theme, set[""])
	var sand := Art.image(keys[0])
	var rock := Art.image(keys[1])
	var cliff := Art.image(keys[2])
```

- **`cave`:** o chão inteiro é `ground_cave`. A variante `,` usa `ground_cave_vein` (veios de cristal) em vez da
  mancha escura da areia. Os `^` podem ganhar um `crystal_cluster` em cima (quadro sorteado com o `rnd` do construtor)
  no lugar do roxo do `alien`, com uma luz fria fraca de `lighting.gd` (cor `9fe8ff`).
- **`temple`:** fora do templo continua a areia. O piso `_` usa `ground_temple` em vez de `_metal_tile`, e a variante
  `,` dentro do templo usa `ground_temple_vein`. As paredes `#` usam `rock_temple` e `cliff_temple`.
- O tom geral dos temas novos sai das próprias texturas. Não precisam do `blend_rect` de tingimento que o `swamp` usa.

### `scripts/actors/props.gd` (sacos de areia)

`sandbags.png` tem **o mesmo layout** de `walls.png` (topo 128×128 em (0,0); face 128×18 em (128,0)), então o desenho
do muro serve sem mudança. Só troca a textura quando o tile for um saco montado:

```gdscript
	var tex := Art.lit("sandbags" if world.sandbag_cells.has(i) else "walls")
```

(`sandbag_cells` é o conjunto de casas que `place_sandbags` grava; o nome é sugestão.) As regiões do portão em
`sandbags.png` repetem o saco e não são usadas.

### Teia (`w`)

`web.png` é um tile de 32×32 com fundo transparente, desenhado **por cima do chão** (como uma decoração com vida):

- quadro pelo nível de vida: `0` acima de 2/3 da vida, `1` entre 1/3 e 2/3, `2` abaixo de 1/3. O evento `"wall"` que
  já existe (nível de vida mudou) serve para os clientes;
- os fios saem do meio e dos cantos de cada borda: duas teias lado a lado se emendam;
- sem face frontal: a teia é baixa e não tem a altura `WALL_H` dos muros. A sombra de 1 px já vem no sprite;
- depois de destruída, pode deixar um decalque de "fios no chão" (o quadro 2 com alfa 0,4) por alguns segundos.

### Sentinela (`D`)

`sentinel.png`, 2 quadros de 56×56 vistos de cima, olhando para a **direita**, como o `bug.png` (gire pelo ângulo do
alvo):

- quadro 0 = dormente (encolhida, apagada); quadro 1 = acordada (pernas abertas, saco de ácido aceso);
- dormindo, pode "respirar" com uma escala de 1,0 a 1,03 a cada 2 s (só visual);
- acordada, o cuspe usa o projétil de gosma que já existe;
- o saco de ácido brilha: com `Art.unshaded()`, dá para pôr uma luz verde fraca (`7cff5a`) quando ela acorda, pelo
  `world.lights`.

### Altar e cristal (`K`)

`altar.png`, 2 quadros de 48×64 em 3/4: `0` com o cristal, `1` vazio. Ao pegar o cristal, troca para o quadro 1. O
cristal carregado continua o mesmo de hoje (o da M6). O cristal no altar brilha: luz fixa ciano (`9fe8ff`) em
`lighting.gd` enquanto ele estiver lá.

### HUD e barra de apoio

- `assets/ui/sandbag_kit.png` (16×16): um ícone por kit, na linha das granadas do painel do jogador (o `_draw_grenade`
  do `hud.gd` desenha as granadas a cada 9 px; os kits podem ir à direita delas).
- `assets/ui/sandbag_icon.png` (64×64), no estilo de `support_icons.png`: para o manual de campo, para o treinamento
  ou para o caso de os sacos irem para a barra de apoio.

### Tanque com a cor do jogador

Não precisa de arte nova: `Art.uniform_mask("robot")` tira a máscara dos tons verde-oliva do próprio `robot.png`, como
no uniforme do comandante. Basta usar o mesmo `shaders/team_color.gdshader` no tanque quando ele tiver `pid`.

### Climas `cave` e `night`

Os presets estão prontos para colar em `scripts/world/ambience.gd`: `cave` em `NOVAS_FASES_2.md` (Fase D, item 1) e
`night` em `NOVAS_FASES.md` (Fase C, item 1).

## Conferência

- **Prévia em jogo** (sem luz; montada com `python -I docs/ideias/img/render_previews.py . docs/ideias/img`):
  o lado leste da Gruta de Vidro e o templo, com os assets nas posições dos mapas de `NOVAS_FASES_2.md`. O chão da
  caverna contrasta com a rocha; as teias leem no chão escuro e na areia; a sentinela dormindo se distingue da
  acordada e do aracnídeo comum; o friso do templo dá cara de construção.

  ![Prévia da Fase D](img/previa_fase_d.png)

  ![Prévia da Fase E](img/previa_fase_e.png)

- **Emendas:** as texturas de 256 px foram conferidas lado a lado (2×2), e os paredões de 128 px em fileira.
- **Recorte do magenta:** as raízes roxas e os casulos rosa do altar e o saco de ácido da sentinela ficaram inteiros
  (o recorte só remove o magenta ligado às bordas).
- **Falta conferir no jogo:** como tudo fica com a luz e as sombras do `Stage` (o relevo `_n` já está pronto) e com os
  climas `cave` e `night`, que ainda não existem. Depois de ligar, tire um screenshot (regra 6 do `CLAUDE.md`).
- **Para o GDD §7:** acrescentar estas linhas à lista de assets quando as fases entrarem no jogo.
