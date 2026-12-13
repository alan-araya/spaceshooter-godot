# Ideias: três novas fases para o Enxame 2199

> Documento de design. Nada aqui está implementado. Serve para escolher quais fases entram no jogo.
> Base: `docs/GDD.md` (§4), `scripts/sim/missions.gd`, `scripts/core/bal.gd` e `scripts/world/ambience.gd`
> como estavam em 2026-12-07.
>
> **IP:** as três fases usam mecânicas do gênero (escolta, colheita de ninhos, defesa de vários pontos), que podem
> ser inspiradas no original. Nomes, textos e mapas são novos. Nenhum asset ou mapa do jogo original foi consultado.

## Resumo

| Fase | Nome | Tipo | Clima | Entra depois de | Habilidade principal |
|---|---|---|---|---|---|
| A | **Brejo das Rainhas** | `nests` (já existe) | `dawn` | M1 | flores, matriarcas, tiro e granada por cima do ácido |
| B | **Travessia Rubra** | `escort` (**novo**) | `afternoon` | M3 | ordem Seguir, mover a defesa, granadas em barricadas |
| C | **Vigília das Antenas** | `uplink` (**novo**) | `night` (**clima novo**) | M5 | ordem Defender dividida em 3 pontos, metralhadoras, barra de apoio |

Nenhuma repete as 6 atuais: a A é a primeira missão com o tipo `nests` (hoje ele existe no código, mas nenhuma missão
o usa) e gira em torno de flores; a B é a primeira em que a defesa **anda**; a C é a primeira defesa com **três
pontos** em vez de um gerador.

Coordenadas no texto são `(coluna, linha)`, contando de 0 a partir do canto superior esquerdo. As imagens das plantas
(`img/`) usam os sprites do jogo, têm régua de coordenadas, rótulos numerados e setas vermelhas nas bordas de onde vêm
as hordas. Elas saem dos blocos ASCII: depois de mudar um mapa, rode `python -I docs/ideias/render_plans.py .`.

Proposta de campanha com as três (detalhes no fim de cada fase):

```
M1 Queda Quente → A Brejo das Rainhas → M2 Sinal Perdido → M3 Posto Avançado Eco
   → B Travessia Rubra → M4 Linha de Trincheiras → M5 Fortaleza Bastião → C Vigília das Antenas → M6 Coração da Colmeia
```

A campanha continua sendo "um dia": amanhecer (M1, A), meio-dia (M2), tarde (M3, B), tempestade (M4), entardecer (M5),
noite (C) e o interior da colmeia (M6).

---

## Fase A: Brejo das Rainhas

### 1. Nome, tema e clima

- **Nome:** Brejo das Rainhas (chave `MA_NAME`).
- **Tema:** `swamp`. O `ground_builder.gd` já tem esse tema (areia com um véu esverdeado), mas nenhuma missão o usa.
  Um baixio úmido no deserto: canais de ácido, solo fértil por toda parte e cinco ninhos plantados ao lado de
  canteiros de flores.
- **Clima:** `dawn` (já existe). A névoa rosada do amanhecer combina com o brejo e mantém a manhã da campanha.
- **Briefing (ideia):** "As flores do brejo estão abrindo. Cada uma que um aracnídeo tocar vira uma matriarca.
  Destrua os cinco ninhos antes que a colmeia tenha rainhas demais."

### 2. Planta baixa

![Planta da Fase A, Brejo das Rainhas](img/fase_a_brejo_das_rainhas.png)

Mapa no formato de `missions.gd` (é o que vai para o código; a imagem acima é gerada dele):

```
~~~~~~~..........................~~~~~~~
~~~~~~~..........................~~~~~~~
...fff........~~~~~::~~~~~........fff...
...fFf...N....~~........~~....N...fFf...
...fff........~~...N....~~........fff...
..............~~..fff...~~..............
......~~~~....~~..fFf...~~....~~~~......
......~~~~,.......fff........,~~~~......
...................:....................
..N.......fff.~~...:^...~~.fff.......N..
..........fFf.~~...:....~~.fFf..........
..........fff.~....:.....~.fff..........
.....~~~~..........:...........~~~~.....
.....~~~~........~~::~~........~~~~.....
..fff...............:..............fff..
..fFf...4..^^.......:...,,^^...5...fFf..
..fff.......^..,,.s.:.s...^........fff..
...............,....C...6...............
~~~~~.............s.:.s............~~~~~
~~~~~...............:..............~~~~~
```

**Pontos importantes**

- `C` (20,17): pouso no sul, com 4 soldados em volta. A trilha `:` sobe pelo meio até a bacia central.
- **Ninhos (5):** (19,4) na bacia central, cercada de ácido; (9,3) e (30,3) no norte; (2,9) e (37,9) nas laterais.
- **Flores (7 `F`):** cada ninho tem um canteiro perto: (19,6) logo abaixo do ninho central, (4,3) e (35,3) no
  norte, (11,10) e (28,10) nas margens da bacia, (3,15) e (36,15) nos cantos do sul.
- **Ácido `~`:** a bacia central (colunas 14–15 e 24–25, linhas 2–11) só tem entradas pelo norte (passarela em
  19–20), pelas laterais (linhas 7–8) e pelo sul. Os canais de (17–22,13) e as poças laterais quebram as rotas.
  O ácido bloqueia quem anda, mas **não bloqueia tiros**: dá para atirar no ninho central de fora da bacia.
- **Itens:** `6` granadas (24,17) no pouso; `4` lança-chamas (8,15) no sudoeste, contra a ninhada de filhotes;
  `5` plasma (31,15) no sudeste, que perfura e alcança ninhos do outro lado do ácido.

### 3. Objetivo

`nests`: destruir os 5 ninhos (`MA_OBJ`, progresso com `OBJ_NESTS_DESTROYED`). Insetos que sobrarem não importam:
a diferença para a M1 (`eliminate`) é que aqui o jogador pode ignorar a ninhada e correr para o ninho.

Mecânica nova opcional (pequena): `settings.bloom_rate`, multiplicador do tempo de abertura das flores do mapa
(`Bal.FLOWER.initial_bloom` e `bloom_time`). Com o valor padrão, as 7 flores abrem juntas aos 14 s, o que vira uma
loteria de matriarcas. Com `bloom_rate = 0.5` (abrem em ~28 s), o jogador tem uma janela para arrancar as do caminho.
Código: ler o valor em `world.gd` onde as flores nascem e somar o caso em `validate` (número > 0).

### 4. Como a fase se joga

| Tempo | O que acontece |
|---|---|
| 0–30 s | O pelotão sobe pela trilha. A prioridade é a flor (19,6), colada no ninho central: se ela abrir, a primeira matriarca nasce dentro da bacia. Quem for rápido também arranca (11,10) ou (28,10) |
| ~28 s | As flores que sobraram abrem (com `bloom_rate = 0.5`). Os ninhos do norte e das laterais começam a soltar bandos que passam pelos canteiros: a 1ª matriarca costuma surgir entre 30 e 50 s |
| 45 s | Primeira horda, pequena, pelo leste ou oeste. Hordas só enquanto houver ninhos (regra atual) |
| 60–150 s | Fase das rainhas: até 3 matriarcas vivas (por jogador) disparam morteiro de ácido por cima dos canais. O jogador escolhe a ordem dos ninhos: os do norte têm flor ao lado, os laterais ficam longe do pouso. Plasma e granadas resolvem ninhos do outro lado do ácido sem entrar no corredor |
| 150 s em diante | Flores renascem no solo fértil a cada ~12 s. Quem demora enfrenta matriarcas em série. Com o último ninho caindo, as hordas param e a missão termina |

- **Por que os itens estão onde estão:** granadas no pouso, porque o primeiro alvo (ninho central) é cercado de ácido e
  a granada cai por cima. O lança-chamas fica no lado oeste, onde os ninhos (9,3) e (2,9) mandam mais filhotes para o
  pouso. O plasma fica no leste, longe, como recompensa para quem vai limpar (30,3) e (37,9).
- **Habilidade testada:** ler o mapa e decidir o que arrancar primeiro (flores × ninhos); combater a matriarca
  (fugir do anel verde, manter distância, não deixar o pelotão em bolo); usar o ácido como escudo (tiro passa,
  inseto não). Ordem **Atacar** para o pelotão limpar um ninho enquanto o comandante corre atrás de flores.

### 5. Configuração sugerida

```gdscript
{
	id = "ma", name = "MA_NAME", theme = "swamp", ambience = "dawn",
	briefing = ["MA_BRIEF_1", "MA_BRIEF_2", "MA_BRIEF_3", "MA_BRIEF_4"],
	objective = { type = "nests", text = "MA_OBJ" },
	settings = { max_flowers = 7, ambush = false, pickup_interval = 1.0, nest_rate = 0.85,
		bloom_rate = 0.5, # NOVO (opcional): flores do mapa abrem em ~28 s em vez de 14 s
		# hordas leves: a pressão aqui vem das matriarcas, não das bordas
		hordes = { start = 45.0, interval = 18.0, size_min = 2, size_max = 4, edges = "ew", mother_chance = 0.0 },
		pressure = { facil = 0.85 } },
	map = [ ... planta acima ... ],
}
```

- `nest_rate = 0.85`: cinco ninhos é muito para a 2ª missão; a taxa menor compensa.
- `ambush = false`: o brejo já é caótico com as matriarcas; emboscadas ficam para depois.
- `max_flowers = 7`: acima do padrão de `Bal.FLOWER.max_on_map` (6). Se o limite do Bal precisar valer também para a
  missão, use 6 e tire o `F` de (36,15).

### 6. Onde entra na campanha

**Depois da M1, como nova Missão 2.** A M1 mostra flor e matriarca de passagem (3 flores); a M2 atual já cobra
relés, cânion e hordas pelos 4 lados. O Brejo fica entre as duas: sem emboscadas, hordas leves, mas com a primeira luta
séria contra matriarcas. Assim, quando a M3 trouxer matriarcas nas hordas, o jogador já sabe lidar com o morteiro.
Dificuldade esperada: um pouco acima da M1, abaixo da M2.

---

## Fase B: Travessia Rubra

### 1. Nome, tema e clima

- **Nome:** Travessia Rubra (chave `MB_NAME`).
- **Tema:** `canyon` (já existe, o mesmo da M2).
- **Clima:** `afternoon` (já existe). É o fim da tarde do Posto Avançado Eco: o comboio sai de lá.
- **História:** o Posto Eco foi evacuado e o gerador precisa chegar à Linha de Trincheiras (M4). Ele vai montado num
  transporte de esteiras que só anda com escolta. O cânion está cheio de ninhos e barricadas que o enxame derrubou na
  estrada.

### 2. Planta baixa

![Planta da Fase B, Travessia Rubra](img/fase_b_travessia_rubra.png)

Mapa no formato de `missions.gd` (é o que vai para o código; a imagem acima é gerada dele):

```
########....#######...####...###########
######........####.....##......#########
####...........##...............###..###
###..........N......,,..........^.....##
##...N...................x.....^^......#
#........::::=::::................N.....
.........:.......:...fff5...............
......,,.:..###1.:...fFf................
..Cs..,..:.####..:...fff...::::::::::E..
.s.......:.###...:..###....:..3.........
..G:::::::.......:..####...=............
.s..s............=..####...:..####ff....
......6..........:......,,.:..####fF....
.......xx........:.........:...###......
....^^...........:::::::::::............
##..^^^........................,,......#
###...................N......x.......###
####..........##........###........#####
#####.......#####......#####......######
#######....#######....########...#######
```

**Pontos importantes**

- `G` (2,10): o **transporte com o gerador**, parado no início da estrada. `C` (2,8): pouso, com 4 soldados de escolta.
- **Estrada `:`** (54 tiles): sai de (3,10) para o leste, sobe em (9,·) até a linha 5, segue para o leste até (17,5),
  desce o corredor central até (17,14), vai para o leste pela linha 14, sobe em (27,·) até a linha 8 e termina em `E`
  (37,8), a **entrada da Linha de Trincheiras**.
- **Barricadas `=` na estrada:** (13,5), (17,11) e (27,10). O transporte para diante delas até serem derrubadas.
- **Ninhos (4):** (5,4) e (13,3) no primeiro trecho, (22,16) no trecho sul, (34,5) perto da chegada.
- **Flores:** (22,7) no meio, entre as duas pernas da estrada; (35,12) a quatro tiles da linha de chegada.
- **Itens:** `6` granadas (6,12) no começo, para a primeira barricada; `1` reforço (15,7) na primeira curva; `5`
  plasma (24,6) entre as pernas da estrada; `3` blindado (30,9) na reta final, para escoltar o último trecho.
- Rochas `#` e formações `^` fazem do cânion um funil: as bordas norte e sul só têm algumas aberturas.

### 3. Objetivo

**Tipo novo: `escort`.** Levar o transporte de `G` até `E` (`MB_OBJ`, progresso "Comboio 63% · Transporte 100%").

Regras:

1. O transporte segue as casas `:` de `G` até `E`, em velocidade fixa (`Bal.CONVOY.speed`, sugestão 26 px/s; sem
   paradas, a estrada leva ~65 s).
2. **Só anda com escolta:** precisa de pelo menos um humano (comandante ou soldado) a até `escort_radius` (~3,5 tiles).
   Sem escolta, para e pisca.
3. **Para se houver inseto encostado** (`block_radius`, ~1,2 tile): os insetos mordem o transporte. Ele tem a vida do
   gerador (`generator_hp = 160`). Se chegar a 0, a missão falha (`END_CONVOY_LOST`).
4. **Barricadas:** um `=` na estrada segura o transporte. Ele empurra a barricada devagar (`ram_dps`, sugestão 3 PV/s,
   ~13 s para um muro de 40 PV), para a missão nunca travar. Granadas e plasma derrubam bem mais rápido: precisa de
   uma regra nova, `settings.explosives_break_walls = true`, que faz explosões de humanos ferirem `=`. Ela fica
   **por missão** para não deixar o jogador derrubar a própria muralha na M3 e na M5.
5. **Hordas até o fim**, como nas defesas (hoje, fora de `survive`/`hold`, elas param quando os ninhos acabam).
   `after_nests` aqui é **mais leve**: limpar os ninhos é a recompensa por desviar da estrada.

O que mudaria no código (sem implementar):

- `missions.gd` → `validate`: `escort` exige 1 `G`, 1 `E` e uma estrada `:` contínua ligando os dois (BFS só em `:`,
  aceitando `=` no caminho).
- Ator novo (ou o gerador atual com movimento) que segue a lista de casas da estrada, com `tick(dt)` chamado pelo
  `World`; `Unit.ok` antes de usar.
- `world.gd` → `_objective_update` / `objective_parts`: caso `escort` (feito quando o transporte chega a `E`; falha se
  morrer). Hordas: tratar `escort` como defesa.
- `world.gd` (explosões): com `explosives_break_walls`, granada e plasma chamam `grid.damage_tile` nos muros do raio.
- Rede: posição, vida e estado (andando/parado/sem escolta) do transporte em `Snapshot.encode/decode` e
  `Replica._create/_apply_ent`.
- `bal.gd`: `const CONVOY := { speed = 26.0, escort_radius = 112.0, block_radius = 40.0, ram_dps = 3.0 }`.
- Testes: transporte anda com escolta e para sem ela; barricada para e depois cede; explosão só quebra muro com a
  opção ligada; loopback com o transporte em movimento.
- i18n: `MB_*`, `OBJ_CONVOY`, `END_CONVOY_LOST`, avisos `CONVOY_NO_ESCORT` e `CONVOY_BLOCKED` (via `world.toast`).
- Visual: sprite do transporte de esteiras com o gerador em cima (Codex, fundo magenta) ou o gerador 3D do
  `build_props.py` sobre uma base nova.

### 4. Como a fase se joga

| Tempo | O que acontece |
|---|---|
| 0–25 s | O pelotão cerca o transporte e a fila começa a andar. Dá para mandar **Seguir** e caminhar ao lado, ou deixar 2 soldados em **Defender** em volta e ir na frente |
| ~25 s | 1ª curva. A barricada (13,5) está a dois tiles do ninho (13,3): o grupo tem de lutar ali. Granadas de (6,12) ou o empurrão lento do transporte |
| 35 s | Começam as hordas pelo norte e pelo sul (as bordas que têm aberturas no cânion) |
| 60–110 s | Descida pelo corredor central (coluna 17), apertado entre rochas. A barricada (17,11) para o transporte no meio do corredor: é a primeira pinça, com insetos vindo pelos dois lados. O reforço (15,7) chega a tempo se alguém o pegar na curva |
| 110–160 s | Trecho sul (linha 14). O ninho (22,16) fica a dois tiles da estrada. A flor (22,7), no meio das duas pernas, vira matriarca se ninguém a arrancar, e a matriarca bombardeia a estrada por cima das rochas |
| 160–200 s | Subida na coluna 27 com a barricada (27,10). O blindado (30,9) está logo depois: quem o pega tem escolta extra para a reta final |
| 200 s em diante | Reta final pela linha 8. O ninho (34,5) e a flor (35,12) ficam dos dois lados da chegada. Fim quando o transporte toca `E`. Tempo esperado: 3,5 a 4,5 min |

- **De onde vêm as hordas:** `edges = "ns"`, porque o cânion só abre em cima e embaixo; a entrada oeste fica livre
  (é de onde o comboio veio) e o leste é a linha amiga.
- **Por que os itens estão onde estão:** granadas no começo, porque a primeira barricada é a primeira decisão. O
  reforço na curva repõe as perdas do primeiro combate. O plasma fica fora da estrada, como risco: buscar o plasma
  deixa o transporte com menos escolta. O blindado antes da reta final dá um escolta "de graça" ao transporte.
- **Habilidade testada:** ordens em movimento (Seguir para levar o pelotão; Defender perto do transporte para segurá-lo
  enquanto o comandante limpa a barricada adiante); decidir quando sair da estrada para matar um ninho; granadas como
  ferramenta de terreno; barra de apoio (o ataque aéreo varre a faixa com mais insetos, ótimo no corredor).

### 5. Configuração sugerida

```gdscript
{
	id = "mb", name = "MB_NAME", theme = "canyon", ambience = "afternoon",
	briefing = ["MB_BRIEF_1", "MB_BRIEF_2", "MB_BRIEF_3", "MB_BRIEF_4"],
	objective = { type = "escort", text = "MB_OBJ" }, # NOVO tipo
	settings = { max_flowers = 2, ambush = true, pickup_interval = 0.9, nest_rate = 1.1,
		explosives_break_walls = true, # NOVO: granada/plasma ferem '=' (só nesta missão)
		# escolta = defesa: hordas até o fim; sem ninhos ficam MAIS leves (recompensa por desviar da estrada)
		hordes = { start = 35.0, interval = 11.0, min_interval = 3.5, size_min = 3, size_max = 5, edges = "ns",
			mother_chance = 0.05, growth = 0.22,
			after_nests = { interval = 16.0, size_min = 2, size_max = 4, growth = 0.12, mother_chance = 0.0 } },
		pressure = { facil = 0.8, dificil = 1.15 } },
	map = [ ... planta acima ... ],
}
```

### 6. Onde entra na campanha

**Depois da M3, antes da M4.** A M3 ensina a defender um gerador parado; a B pede o mesmo cuidado com o gerador em
movimento, e a história liga as duas (o gerador do Posto Eco vai para as Trincheiras). A M4 é a primeira missão de
cota de abates com enxame contínuo; a B fica no meio da subida, mais difícil que a M3 (o jogador não tem muralha) e
menos que a M4 (hordas só por duas bordas e só alguns grupos de cada vez).

---

## Fase C: Vigília das Antenas

### 1. Nome, tema e clima

- **Nome:** Vigília das Antenas (chave `MC_NAME`).
- **Tema:** `desert`.
- **Clima: `night` — NOVO.** Não existe em `ambience.gd`. A campanha vai do entardecer (M5) direto ao interior da
  colmeia (M6); a noite fecha o dia antes da descida. Sugestão de preset (só aparência, regra 11):

```gdscript
# noite: lua fria e alta, chão quase sem cor, postes e lanternas fazem a leitura do campo
night = {
	ambient = Color(0.24, 0.26, 0.40), sun = Color(0.62, 0.72, 1.0), sun_energy = 0.26, sun_height = 0.62,
	sun_dir = Vector2(-0.40, 0.92), shadow_len = 0.8, shadow_alpha = 0.30, lamps = 1.0, glow = 1.4,
	ground_sat = 0.58, unit_boost = 1.35,
	grade = { bloom = 1.0, saturation = 0.86, contrast = 1.08, shadow_tint = Color(0.88, 0.92, 1.18),
		light_tint = Color(1.02, 1.0, 0.96), vignette = 0.55 },
	atmo = { fog = 0.10, fog_color = Color(0.30, 0.34, 0.50), wind = Vector2(4, 1), motes = 30,
		mote_color = Color(0.85, 1.0, 0.45, 0.8), mote_glow = true },
},
```

  Cuidado: conferir a legibilidade com `--gfx=baixo` (sem luzes dinâmicas, só `Ambience.flat_light`) e com 4
  jogadores. Se ficar escuro demais, subir o `ambient`.

- **História:** três antenas de sinal precisam transmitir as coordenadas da colmeia para a frota em órbita. A
  transmissão leva três minutos e o enxame sabe onde estão os cabos.

### 2. Planta baixa

![Planta da Fase C, Vigília das Antenas](img/fase_c_vigilia_das_antenas.png)

Mapa no formato de `missions.gd` (é o que vai para o código; a imagem acima é gerada dele):

```
###...............####...............###
###........x................x........###
....=======.........N........=======....
....=T____=..................=T____=....
....=__S__+:::::::....:::::::+__S__=....
....=_____=......:....:......=_____=....
....=======......:..s.:......=======....
...........6......____........4.........
............##...s_C__s...##............
............###...____....###...........
..................ss:s..................
........fff.........:...2.....fff.......
........fFf.........:.........fFf.......
........fff......===+===......fff.......
.................=T____=................
..............x..=__S__=.x..............
..N..............=_____=.............N..
.....^^..........=======........^^......
##....................................##
##....................................##
```

**Pontos importantes**

- `C` (19,8): posto de comando no centro, com 6 soldados.
- **Três antenas (relés `S`), cada uma num abrigo de sacos de areia `=` com piso metálico e uma metralhadora `T`:**
  - noroeste: relé (7,4), metralhadora (5,3), portão `+` (10,4) virado para o centro;
  - nordeste: relé (32,4), metralhadora (30,3), portão (29,4);
  - sul: relé (20,15), metralhadora (18,14), portão (20,13).
- **Trilhas `:`** ligam o posto aos três portões (~10 a 15 tiles cada; ~6 a 8 s correndo).
- **Ninhos (3):** (20,2) entre os dois abrigos do norte; (2,16) e (37,16) nos cantos do sul.
- **Flores:** (9,12) e (31,12), entre o abrigo sul e os do norte; um aracnídeo que passa de um abrigo a outro cruza o canteiro.
- **Cobertura:** rochas (12–14, 8–9) e (26–28, 8–9) dos lados do posto: barram tiros e quebram a linha reta entre os abrigos.
- **Itens:** `6` granadas (11,7) a caminho do noroeste; `4` lança-chamas (30,7) a caminho do nordeste; `2` ataque
  aéreo (24,11) a caminho do sul. Cada abrigo tem "o seu" item na trilha.

### 3. Objetivo

**Tipo novo: `uplink`.** Ligar as 3 antenas e mantê-las transmitindo por `time` segundos (`MC_OBJ`,
progresso "Transmissão 1:42 · Antenas 2/3").

Regras:

1. **Fase 1, ligar:** igual a `switches` (ficar 2 s parado ao lado do relé). A transmissão começa quando as três
   estiverem ligadas pela primeira vez.
2. **Fase 2, transmitir:** o relógio corre só com **pelo menos 2 antenas ligadas** (`Bal.UPLINK.need_on`). Com as 3, ele
   corre um pouco mais rápido (`all_on_rate`, sugestão ×1,25), o que premia quem segura tudo.
3. **Sabotagem:** um aracnídeo que fica `sabotage_time` (sugestão 3 s) encostado numa antena ligada a desliga
   ("roeu os cabos"). Matriarcas desligam na hora. Religar = 2 s parado, como no começo.
4. **Derrota:** todas as antenas desligadas por `dark_fail` segundos seguidos (sugestão 20 s) durante a fase 2
   (`END_UPLINK_LOST`), ou falta de tropas.
5. Hordas até o fim (é uma defesa). `after_nests` aqui **piora** as hordas, como na M3: limpar os ninhos tira a fonte
   do meio do mapa, mas a colmeia se enfurece.

O que mudaria no código (sem implementar):

- O relé de hoje só liga. Ele ganharia o caminho de volta (`active = false`) e um contador de sabotagem lido dos
  insetos próximos (via `SpatialHash`).
- `world.gd` → `_objective_update` / `objective_parts`: caso `uplink` com o relógio próprio (não o `time` da missão,
  porque ele para com menos de 2 antenas) e o contador de "tudo apagado".
- `missions.gd` → `validate`: `uplink` exige pelo menos 3 `S` e `time > 0`.
- Hordas: tratar `uplink` como defesa (vêm até o fim).
- Rede: o snapshot já leva os relés; falta o progresso da sabotagem (para o cliente ver o relé piscando) e o relógio
  da transmissão.
- `bal.gd`: `const UPLINK := { need_on = 2, all_on_rate = 1.25, sabotage_time = 3.0, dark_fail = 20.0 }`.
- Testes: relé desliga com inseto parado ao lado; relógio para com 1 antena; derrota com todas apagadas; loopback.
- i18n: `MC_*`, `OBJ_UPLINK_ARM`, `OBJ_UPLINK`, `END_UPLINK_LOST`, aviso `UPLINK_RELAY_DOWN` com o nome da antena.
- `ambience.gd`: o preset `night` acima (rede: nada, porque o clima não entra na simulação).

### 4. Como a fase se joga

| Tempo | O que acontece |
|---|---|
| 0–30 s | O pelotão sai do posto. Com 1 jogador, o comandante leva o grupo em **Seguir** a cada abrigo, liga a antena e deixa 2 soldados em **Defender** (eles assumem a metralhadora sozinhos). Com 3 jogadores, cada um pega um abrigo |
| 25 s | Primeiras hordas (2 grupos por onda, bordas sorteadas). Elas chegam antes de tudo estar ligado de propósito: quem demora já começa a transmissão sob ataque |
| ~35 s | Terceira antena ligada: começa a transmissão de 3 min |
| 35–90 s | Ninho (20,2) solta bandos entre os dois abrigos do norte; os dos cantos atacam o abrigo sul. Os soldados nas metralhadoras seguram grupos pequenos; o comandante faz a ronda e religa o que cair |
| 90–150 s | O crescimento das hordas obriga a escolher: manter 3 antenas (relógio ×1,25) ou abandonar uma e reforçar as outras duas. As flores do meio viram matriarcas se ninguém passar por elas, e a matriarca desliga antena na hora |
| 150–215 s | Final. Barra de apoio: o blindado vai para o abrigo mais ameaçado; o novo esquadrão repõe os soldados das metralhadoras; o ataque aéreo limpa a trilha entre dois abrigos. Fim quando o relógio da transmissão chega a 0 |

- **De onde vêm as hordas:** todas as bordas, 2 grupos por onda. Os abrigos do norte estão a 2 tiles da borda; o sul
  fica no meio, mas é o mais exposto às bordas leste e oeste.
- **Por que os itens estão onde estão:** cada abrigo tem um item no caminho, para que a primeira ronda reabasteça o
  grupo que fica lá. O lança-chamas no nordeste é bom contra a ninhada que sai do ninho (20,2).
- **Habilidade testada:** a ordem **Defender** dividida em três lugares (o raio de ordem de ~5 casas obriga o
  comandante a ir a cada abrigo); metralhadoras de ponto; relés; prioridades sob pressão; a barra de apoio no momento
  certo. É a missão que mais premia o co-op: cada jogador cuida de uma antena.

### 5. Configuração sugerida

```gdscript
{
	id = "mc", name = "MC_NAME", theme = "desert", ambience = "night", # NOVO clima
	briefing = ["MC_BRIEF_1", "MC_BRIEF_2", "MC_BRIEF_3", "MC_BRIEF_4", "MC_BRIEF_5"],
	objective = { type = "uplink", time = 180.0, text = "MC_OBJ" }, # NOVO tipo
	settings = { max_flowers = 2, ambush = true, pickup_interval = 0.75, troops_bonus = 2,
		# defesa espalhada: grupos médios por todas as bordas; sem ninhos, a colmeia se enfurece (como na M3)
		hordes = { start = 25.0, interval = 6.0, min_interval = 1.4, size_min = 3, size_max = 5, groups = 2,
			edges = "nsew", mother_chance = 0.06, growth = 0.30,
			after_nests = { interval = 3.5, min_interval = 1.0, groups = 3, growth = 0.36 } },
		pressure = { facil = 0.75, dificil = 1.2 } },
	map = [ ... planta acima ... ],
}
```

- `troops_bonus = 2`: são três frentes, e cada abrigo precisa de pelo menos 2 soldados.
- `pressure` do Recruta mais baixa que a da M4 (0,7 lá contra 0,75 aqui) porque a sabotagem cobra atenção extra;
  calibrar com `-- --test --probe` adaptado para o tipo novo (bot parado num abrigo).

### 6. Onde entra na campanha

**Depois da M5, antes da M6.** É a última defesa e a mais exigente em decisão: a M3 e a M5 têm um ponto só; aqui são três,
e o jogador precisa já dominar ordens, metralhadoras e barra de apoio. O clima noturno fecha o "dia" da campanha entre o
entardecer da M5 e a escuridão da colmeia na M6, e a história leva direto ao final (as coordenadas transmitidas são as
da colmeia). Dificuldade esperada: no nível da M5, com outra natureza (espalhada em vez de concentrada).

---

## Custo de implementação (estimativa)

| Fase | Código novo | Arte nova | Esforço |
|---|---|---|---|
| A Brejo das Rainhas | só dados + `bloom_rate` (opcional) | nenhuma (tema `swamp` já existe) | baixo |
| B Travessia Rubra | tipo `escort`, ator do transporte, `explosives_break_walls`, rede | sprite do transporte | alto |
| C Vigília das Antenas | tipo `uplink`, relé que desliga, preset `night`, rede | nenhuma (relé e metralhadora 3D já existem) | médio |

Se for para escolher uma primeiro: a **A** entra quase sem código e reforça um ponto fraco da curva (matriarcas
antes da M3); a **C** é a que mais acrescenta ao co-op; a **B** é a mais diferente, e também a mais cara.

Toda fase nova também mexe em `Net.version` (a impressão digital de `Missions.LIST` muda) e no progresso salvo
(`Game.completed` e `Game.unlocked` guardam o **índice** da missão): inserir no meio da lista desloca os índices de quem já jogou, então vale migrar o progresso para o `id` da missão antes.
