# Ideias: fases D e E (cavernas e templos de cristal)

> **Implementado em 2026-12-08** (branch `cave-missions`): as duas fases (D = missão 7, E = missão 9) e as quatro
> mecânicas. O jogo vale mais que este texto; o que mudou na implementação:
> - sacos de areia numa **tecla própria** (R ou I no P1, Numpad 8 ou ponto e vírgula no P2, Y no controle, que
>   deixou de ser atalho de ordem), sem o "segurar Ordem"; andar cancela a montagem;
> - sentinela: cadeia de 104 px (com 160 o salão acordava o santuário inteiro), rajada a cada 2,2 s, raio 14;
> - tanque a 84 px/s (acelera ×1,35 quando fica longe); o caminho dele só usa trechos de 2 casas (`Grid.MODE_TANK`);
> - hordas do Templo depois do alarme mais leves que a proposta (intervalo 4 s, grupos de 2–4, +25%/min);
> - +3 tropas nas Grutas e +4 no Templo; os sacos valem também na M6.
>
> Documento de design original abaixo. Continua `docs/ideias/NOVAS_FASES.md`: lá as fases A e B foram
> aprovadas e a C foi descartada. Base: `scripts/sim/missions.gd`, `scripts/core/bal.gd`,
> `scripts/world/world.gd` (objetivo `retrieve`, barra de apoio) e `scripts/actors/robot.gd`, como estavam em
> 2026-12-07.
>
> **IP:** invadir uma toca, pegar um objeto e sair é uma mecânica de gênero. Os nomes, os textos e os mapas
> deste documento são novos, e nenhum asset do jogo original foi consultado.

## Resumo

| Fase | Nome | Objetivo | Tema / clima | Entra depois de | Mecânicas novas |
|---|---|---|---|---|---|
| D | **Grutas de Vidro** (labirinto) | `retrieve` com coração (`H`), como a M6 | `cave` (**novo**) / `cave` (**novo**) | M4 | **tanque que segue o esquadrão**, **teias de aranha** |
| E | **Templo das Sentinelas** | `retrieve` com o cristal num altar (`K`, **novo**) e espera da nave na extração | `temple` (**novo**) / `night` (**novo**) | M5 | **aranhas dormentes**, **sacos de areia montáveis** |

O tanque estreia na D e continua na E (as duas começam com um `R`). As teias aparecem nas duas. A D ensina a mover o
time com o tanque por túneis estreitos; a E pede que o jogador escolha quando acordar as sentinelas e monte o próprio
perímetro na volta.

Campanha com as fases aprovadas (A e B) e estas duas:

```text
M1 → A Brejo das Rainhas → M2 → M3 → B Travessia Rubra → M4 → D Grutas de Vidro → M5 → E Templo das Sentinelas → M6
```

Coordenadas são `(coluna, linha)`, contando de 0 a partir do canto superior esquerdo. As imagens (`img/`) saem dos
blocos ASCII deste arquivo: `python -I docs/ideias/img/render_plans_2.py .`.

### Caracteres novos no mapa

Os mapas abaixo usam 4 caracteres que **não existem** na legenda de `missions.gd`. Para valerem, entram na string
`allowed` de `Missions.validate` e no cabeçalho da legenda:

| Caractere | O que é | Fase |
|---|---|---|
| `w` | teia de aranha (tile; bloqueia humanos e o tanque, insetos passam) | D, E |
| `D` | aranha dormente (sentinela fixa que acorda) | E |
| `R` | tanque aliado que já começa em campo, do lado dos humanos | D, E |
| `K` | cristal solto num altar (o `retrieve` sem coração) | E |

---

## As quatro mecânicas novas

### 1. Tanque que segue o esquadrão

**Hoje:** o "blindado" é o `Robot` (`scripts/actors/robot.gd`). `World.call_robot(c)` o faz entrar pela borda
mais próxima do comandante (`edge_path`) e ele é **autônomo**: sem alvo a menos de 180 px, anda pelo campo de fluxo
`ff_enemy` atrás do inseto mais próximo, atira com o canhão (`Bal.WEAPONS.cannon`) e esmaga filhotes. Ele não tem dono
(`pid`) nem ordem, e `World.set_order` só percorre `soldiers`.

**Regra proposta:**

- O tanque passa a ter **dono e ordem**, como um soldado. Quem o chamou pela barra de apoio é o dono; o `R` do mapa
  pertence ao P1 (com mais jogadores, nasce um tanque por comandante em volta do `R`).
- A troca de ordem do comandante alcança o tanque no mesmo raio dos soldados (`Bal.SOLDIER.order_radius`, ~5 casas).
- **Seguir:** acompanha o comandante a ~2 tiles, atrás da formação, e atira andando (a torre gira à parte do casco). Se
  o comandante passar por um vão de 1 tile, o tanque (raio 18 px, não cabe) para na entrada, avisa
  (`TOAST_TANK_BLOCKED`) e segura a posição até o comandante voltar ao alcance.
- **Defender:** volta ao ponto onde recebeu a ordem e segura ali (âncora), atirando em tudo no alcance.
- **Atacar:** o comportamento de hoje (caça pelo `ff_enemy`).
- **Normal:** patrulha curta em volta da âncora.
- Com uma teia no caminho em Seguir, o tanque atira nela e a empurra (ver mecânica 3).
- Mais tanques: o item `3` do mapa e o apoio "Blindado" da barra (120 de mérito, 60 s, sem mudança) chegam já em
  Seguir com quem pegou ou chamou.

**O que muda no código:**

- `robot.gd`: campos `pid`, `order` e `anchor`; `tick` com um `match order`. O Seguir reaproveita o caminho que os
  soldados já usam para Seguir/Defender (BFS em volta de obstáculos) com o raio do tanque, e um "lugar" na formação
  depois dos soldados (`World._reslot`). Sem campo de fluxo novo por quadro (regra 8).
- `world.gd`: `set_order` também percorre `robots` com o mesmo `pid`; `call_robot` passa `pid`, `order = "seguir"` e
  a âncora; a carga do mapa cria o tanque do `R`.
- `bal.gd`: `VEHICLES.tank = { follow_dist = 64.0, leash = 260.0, wait_blocked = 1.5 }`.
- Rede: o `Robot` já está no snapshot; falta o `pid` (para pintar o tanque na cor do jogador, como o uniforme do
  comandante) e a `order` (para o anel da ordem).
- HUD: um ícone pequeno de tanque com a vida ao lado do painel do jogador. i18n: `TOAST_TANK_BLOCKED`.
- Testes: segue o dono por um túnel de 2 tiles; não obedece a ordem de outro jogador; para diante de um vão de 1 tile;
  Defender segura a âncora; loopback com o `pid` replicado.

### 2. Aranhas dormentes (sentinelas)

**Regra proposta:** `D` no mapa é uma **sentinela**, uma aranha grande encolhida no chão, que não anda.

- **Dormindo:** não vê ninguém e leva **dano dobrado** (pega de surpresa). Uma granada bem colocada a mata antes de
  acordar (12 × 2 = 24 contra 14 PV; no Veterano, 17,5 PV).
- **Acorda quando:** um humano chega a `wake_radius` (~4 tiles); ela leva dano; uma explosão cai a ~3 tiles dela; uma
  vizinha acorda a até ~5 tiles (acordam em cadeia); ou soa o **alarme** da missão (na E, quando o cristal sai do altar).
- **Acordada:** vira uma metralhadora inimiga fixa. Rajadas de 3 cusparadas de gosma a cada 1,6 s, alcance de ~8 tiles,
  com o mesmo projétil e a mesma regra do cuspe de hoje (muros, portões e rochas barram). Nunca volta a dormir.
- **IA aliada:** soldados em Normal, Defender e Seguir **ignoram** sentinelas dormindo (não as acordam sozinhos); em
  Atacar vão para cima delas. As metralhadoras de ponto só miram sentinelas acordadas. É o jogador quem decide quando
  acordar cada grupo.
- Abater uma sentinela dá mérito (6).

**O que muda no código:**

- Ator novo (`Sentinel`, ou o `Bug` com `kind = "sentinel"` e sem movimento) na lista de inimigos, para contar abates
  e receber dano pelo caminho de sempre (`damage_enemy`).
- `world.gd`: carga do `D`; `pick_target` ignora sentinelas dormindo, a não ser na ordem Atacar; o `damage_enemy`
  aplica o dano dobrado e acorda; o alarme acorda todas.
- `bal.gd`: `const SENTINEL := { hp = 14.0, radius = 12.0, wake_radius = 128.0, wake_chain = 160.0,
  wake_blast = 96.0, sleep_damage = 2.0, burst = 3, burst_gap = 0.18, burst_cd = 1.6, reach = 260.0,
  spit_damage = 1.0, spit_speed = 260.0 }`, mais `MERIT.sentinel = 6`. Vida × dificuldade como os outros insetos.
- Rede: campo `awake` no snapshot (sprite diferente) e o cuspe pelo caminho de projéteis que já existe.
- Arte: sprite novo em dois estados (encolhida e de pé com a boca aberta), no Codex, fundo magenta.
- Testes: acorda por proximidade e não de longe; cadeia; dano dobrado dormindo; cuspe barrado por muro; soldado em
  Normal não acorda; alarme acorda todas.

### 3. Teias de aranha

**Comparação com o que existe:**

| Tile | De quem é | Humanos | Insetos | Tiros | Quem quebra |
|---|---|---|---|---|---|
| `=` muro | humanos | bloqueia | bloqueia | passam | insetos roem (40 PV) |
| `+` portão | humanos | passam | bloqueia | passam | insetos roem (32 PV) |
| `w` teia (**nova**) | aranhas | **bloqueia** | **passam** | **param nela e a ferem** | humanos atiram, queimam ou empurram (20 PV) |

A teia é o portão ao contrário: as aranhas atravessam e o esquadrão precisa abrir caminho.

**Regra proposta:**

- 20 PV (`Bal.STRUCTURES.web_hp`). Tiro: 1 por bala (a bala para nela). Lança-chamas: dano ×3 (a teia pega fogo).
  Granada e plasma: o dano normal em área. Tanque em Seguir encostado: 4 PV/s, mais o canhão.
- **Tapa a visão dos soldados:** quem está atrás de uma teia não é alvo automático dos soldados. As aranhas, porém,
  atiram e cospem através dela (o cuspe passa). Por isso é melhor derrubar a teia de longe do que discutir com o que há
  atrás.
- **Regrow (opcional, só na D):** `settings.webs_regrow = 45.0`. Uma teia derrubada volta depois de 45 s se nenhum
  humano estiver a 3 tiles. Isso pesa na volta com o cristal.

**O que muda no código:**

- `grid.gd`: novo `kind` `WEB`; `blocks_move(WEB, MODE_HUMAN) = true` e `MODE_BUG = false`; `damage_tile` aceita
  `WEB`; o caractere `w` no carregamento do mapa.
- Projéteis de humanos param em `WEB` e chamam `damage_tile` (hoje só a rocha para tiros). A linha de visão dos soldados
  passa a contar a teia como bloqueio.
- Campos de fluxo: para humanos, a teia conta como passável com custo alto, para que Atacar e Seguir apontem para ela e
  a quebrem em vez de achar que não há caminho.
- Rede: o evento `"wall"` que já existe (nível de vida mudou ou caiu) serve para as teias.
- Visual: textura nova de teia no `build_structures.py`, com um "rasgado" por nível de vida.
- Testes: inseto atravessa, humano não; bala para e fere; lança-chamas ×3; tanque empurra; loopback com teia
  derrubada; regrow só sem humano perto.

### 4. Sacos de areia montáveis

**Regra proposta:** o comandante monta, na hora, uma linha de **3 tiles de sacos de areia** (`=`, 24 PV, mais fracos
que os 40 PV do muro de base) a 1 tile à frente, perpendicular ao olhar.

- Montar leva 1,2 s parado (o comandante fica exposto). Não dá para montar sobre rocha, ácido, unidade ou estrutura,
  nem com um inseto a menos de 1,5 tile.
- **Kits:** 2 no início, até 3. Um kit volta a cada 30 s. No máximo 9 tiles de sacos vivos por comandante; montar o
  4º conjunto desfaz o mais antigo.
- Os insetos roem os sacos como os muros. As matriarcas, como hoje, fazem dano triplo.
- Liberado a partir da E (`settings.sandbags = true`); daí em diante pode valer na campanha toda.

**Barra de apoio ou tecla própria?** Recomendo **tecla própria com kits por comandante**, e não um 5º item da barra:

1. A barra usa as teclas 1–4 e, no controle, as 4 direções do direcional. Não há uma 5ª direção livre.
2. A barra gasta o mérito do esquadrão e tem recarga compartilhada. Os sacos são de uso pessoal, frequente e de
   posição: cada jogador monta o próprio trecho do perímetro.
3. Na mesma lógica das granadas (que são por comandante), o jogador entende os kits na hora.

**Entrada:** segurar o botão de **Ordem** por 0,5 s monta (o toque curto continua trocando a ordem). Assim não é
preciso um botão novo no controle. No teclado do P1 dá para ter também uma tecla direta (ex.: `R`).

Se o Alan preferir a barra: item "Sacos de areia", custo 30 de mérito, recarga 12 s, no lugar do item "Granadas"
nas fases em que os sacos estão liberados (as granadas continuam vindo dos itens do mapa).

**O que muda no código:**

- `commander.gd`: `sandbag_kits` e a recarga; a leitura do toque longo de Ordem.
- `CmdInput`: um contador de "montar" (como os de granada e ordem), para um pacote perdido não perder o pedido.
- `world.gd`: `place_sandbags(c)` valida as 3 casas, grava `WALL` com `hp = Bal.SANDBAG.hp` e chama `grid.version`
  (os campos de fluxo já se refazem quando a grade muda); evento `"wall"` para os clientes; a fila dos 9 tiles por dono.
- `bal.gd`: `const SANDBAG := { hp = 24.0, line = 3, build_time = 1.2, start_kits = 2, max_kits = 3,
  recharge = 30.0, max_tiles = 9, no_bug_radius = 48.0 }`.
- HUD: ícones de kit na linha das granadas. i18n: `HUD_SANDBAGS`, `TOAST_SANDBAG_BLOCKED`; manual de campo e um
  passo novo no treinamento (só se a mecânica valer na campanha toda).
- Testes: monta 3 casas; recusa com inseto perto; limite de 9 tiles; o inseto rói; loopback mostra os sacos.

---

## Fase D: Grutas de Vidro

### 1. Nome, tema e clima

- **Nome:** Grutas de Vidro (`MD_NAME`).
- **Tema: `cave` — NOVO.** O chão é de pedra escura, não de areia; as rochas `#` são a massa da caverna; as formações
  `^` viram aglomerados de cristal azulado. Muda o `ground_builder.gd` (base de pedra e cristais). Não mexe na
  simulação.
- **Clima: `cave` — NOVO.** Sem sol, ambiente escuro e frio. A luz vem das lanternas dos comandantes, do ácido, dos
  ninhos e dos cristais. Sugestão para `ambience.gd`:

```gdscript
# caverna: sem sol; lanternas, ácido e cristais fazem a leitura
cave = {
	ambient = Color(0.26, 0.28, 0.40), sun = Color(0.55, 0.75, 1.0), sun_energy = 0.15, sun_height = 1.0,
	sun_dir = Vector2(0.20, 0.98), shadow_len = 0.35, shadow_alpha = 0.26, lamps = 1.0, glow = 1.5,
	ground_sat = 0.80, unit_boost = 1.35,
	grade = { bloom = 1.1, saturation = 0.95, contrast = 1.08, shadow_tint = Color(0.88, 0.94, 1.16),
		light_tint = Color(1.02, 1.0, 0.98), vignette = 0.55 },
	atmo = { fog = 0.12, fog_color = Color(0.30, 0.38, 0.55), wind = Vector2(2, 1), motes = 36,
		mote_color = Color(0.6, 0.9, 1.0, 0.7), mote_glow = true },
},
```

- **História:** a colmeia guarda os cristais nas grutas debaixo do platô. O esquadrão desce com um tanque, rompe as
  teias, mata o coração da gruta e volta com o cristal pela boca da caverna.

### 2. Planta baixa

![Planta da Fase D, Grutas de Vidro](img/fase_d_grutas_de_vidro.png)

Mapa no formato de `missions.gd` (a imagem acima é gerada dele). É um **labirinto**: corredores de 2 tiles (o tanque
passa) separados por paredes de 1 tile, com becos sem saída, laços e vãos de 1 tile só para infantaria. Tem 508 casas
navegáveis (63% do mapa); a primeira versão tinha 337.

```
#########################..#############
#^....#...........#...^...^............#
#...,.#.........,.#....................#
#..#..#..####..#..#..#..N..##########..#
#.....#...,.#ww#.....#...........,.....#
#.....#...6.#..#.....#.3...............#
#..#..#ww####..################w#####ww#
.........#...^..fF#w..........#.......^#
..s..s...#..,...Nf#w..........#........#
......####..#.....#..##########^.......#
...C..#.......~~4.#.....#...5.#....H...#
.....s#.......~~..#.....#.....#........#
.E....#..####..#..####..#..####.....,..#
...R......w.#..#....,......#,.w..N.....#
....s.....w.#..#...........#..w.......^#
#..##########..#..####.....#..#######ww#
#.......,......#........N..#~~....fFf..#
#^.............#....1.^...^#.......f...#
#########################..#############
#########################..#############
```

**Pontos importantes**

- **Boca da caverna** (oeste, colunas 0–5, linhas 7–14, aberta para a borda): pouso `C` (3,10), extração `E` (1,12),
  tanque `R` (3,13) e 4 soldados. Reforços e o apoio da barra entram por aqui.
- **Três saídas da boca:** para o norte pelas colunas 1–2 e 4–5; para o nordeste pela passagem (7–8,6), fechada por
  uma teia dupla; para o leste pelo corredor das linhas 13–14, fechado pela teia dupla (10,13–14).
- **Câmara 1** (colunas 13–17, linhas 7–11): ninho (16,8), flor (17,7), lança-chamas (16,10) e uma poça de ácido no
  meio (14–15,10–11). A teia dupla (19,7–8) leva ao **corredor central** (linhas 7–8), que parece ir direto ao coração,
  mas termina numa parede na coluna 30: é a armadilha do labirinto.
- **Câmara norte** (colunas 22–26, linhas 1–5): ninho (24,3), 2º tanque `3` (23,5) e a **toca norte** (25–26,0). Uma
  teia dupla em (13–14,4) fecha o corredor que vem do oeste.
- **Câmara sul** (colunas 22–26, linhas 13–17): ninho (24,16), reforço `1` (20,17) e a **toca sul** (25–26,18–19).
- **Becos com prêmio:** granadas (10,5), num bolsão ao norte da boca; plasma (28,10), num bolsão entre a câmara sul e
  o coração.
- **Câmara do coração** (colunas 31–38, linhas 7–14): coração `H` (35,10) e ninho (33,13). Tem quatro entradas, todas
  com teia: norte (37–38,6) e sul (37–38,15), duplas; oeste (30,13–14), dupla; e o vão de 1 tile (31,6), só para
  infantaria. Uma flor (35,16) fica no corredor de baixo.
- **Distâncias:** do pouso ao coração, 52 casas a pé e 59 de tanque (pelo norte, passando por 2 teias).

### 3. Objetivo

`retrieve`, igual à M6: destruir o coração, pegar o cristal que ele solta e levá-lo até `E`. O portador anda a 80%
(`carry_slow`) e não atira.

Duas regras novas, pequenas:

- **`settings.hordes.after_crystal`** (como o `after_nests`): quando o cristal é pego, esses valores substituem os das
  hordas. Precisa também que as hordas sigam ativas enquanto o cristal não chega (hoje, fora das defesas, elas param
  quando os ninhos acabam).
- **Bocas de toca:** em mapas quase todo de rocha, `_edge_spawn_point` sorteia 30 casas de borda e só aceita chão.
  Com só 4 casas abertas no norte e no sul, ~1 em cada 5 hordas não acharia lugar. Correção: montar a lista só com as
  casas de borda caminháveis.

### 4. Como a fase se joga

| Tempo | O que acontece |
|---|---|
| 0–20 s | O esquadrão e o tanque saem da boca e escolhem uma das três saídas. Cada uma tem uma teia: é o primeiro contato com a mecânica (atirar, queimar ou deixar o tanque em Seguir empurrando) |
| 20–60 s | Câmara 1: ninho, flor e o lança-chamas. Hordas a partir de 30 s pelas duas tocas. Num labirinto elas chegam por corredores diferentes do que o jogador espera, e o tanque em Seguir protege a retaguarda |
| 60–150 s | Exploração. O corredor central engana (termina em parede). Os becos guardam as granadas e o plasma, e as câmaras norte e sul têm um ninho e um prêmio cada (o 2º tanque e o reforço). Quem se perde gasta tempo enquanto as hordas crescem |
| 150–210 s | Câmara do coração: quatro entradas com teia, um ninho dentro e o coração com 320 PV gerando insetos. Duas entradas ao mesmo tempo (tanque por uma, infantaria pelo vão de 1 tile) dividem o fogo do enxame |
| Cristal pego | `after_crystal`: hordas maiores e mais frequentes, também pela boca da caverna (`w`). Com `webs_regrow`, as teias derrubadas voltam e o caminho da volta fecha de novo. O portador anda devagar e sem atirar: o tanque em **Seguir** junto dele é a escolta. A boca fica a 52 casas. Tempo esperado: 6 a 7 min |

- **Por que os itens estão onde estão:** no labirinto, os itens são o motivo para entrar nos becos. As granadas ficam
  perto da boca (um desvio curto); o lança-chamas, na câmara 1, que tem teias nas duas saídas; o 2º tanque, na câmara
  norte, que é o caminho do tanque; o reforço, na câmara sul, perto da toca; o plasma, no bolsão mais perto do
  coração, como prêmio para quem já leu o mapa.
- **Habilidade testada:** ler um mapa com becos e laços; comandar o tanque (Seguir para escoltar, Defender para guardar
  um cruzamento na volta); quebrar teias com a arma certa; dividir o esquadrão nas várias entradas do coração; escoltar
  o portador do cristal.

### 5. Configuração sugerida

```gdscript
{
	id = "md", name = "MD_NAME", theme = "cave", ambience = "cave", # NOVOS tema e clima
	briefing = ["MD_BRIEF_1", "MD_BRIEF_2", "MD_BRIEF_3", "MD_BRIEF_4"],
	objective = { type = "retrieve", text = "MD_OBJ" },
	settings = { max_flowers = 2, ambush = true, pickup_interval = 0.9, nest_rate = 0.9,
		webs_regrow = 45.0, # NOVO (opcional): teia derrubada volta em 45 s sem humano a 3 tiles
		# só as duas tocas (norte e sul) até o cristal; depois, também pela boca da caverna
		hordes = { start = 30.0, interval = 12.0, size_min = 3, size_max = 5, edges = "ns", mother_chance = 0.03,
			after_crystal = { start = 0.0, interval = 6.0, min_interval = 2.0, size_min = 3, size_max = 5, # NOVO
				groups = 2, edges = "nsw", growth = 0.25, mother_chance = 0.05 } },
		pressure = { facil = 0.8, dificil = 1.15 } },
	map = [ ... planta acima ... ],
}
```

### 6. Onde entra na campanha

**Depois da M4, antes da M5.** A M4 é a defesa mais longa até ali; a D muda de ritmo (avançar e explorar) e ensina o
tanque e as teias antes da Fortaleza Bastião. Dificuldade esperada: entre a M4 e a M5. Ela é mais difícil de navegar,
mas a pressão das hordas é menor até o cristal sair.

---

## Fase E: Templo das Sentinelas

### 1. Nome, tema e clima

- **Nome:** Templo das Sentinelas (`ME_NAME`).
- **Tema: `temple` — NOVO.** Areia clara do lado de fora; dentro, o piso `_` vira lajes de pedra e as rochas `#` viram
  blocos lavrados (paredes e colunas). Muda o `ground_builder.gd`.
- **Clima: `night` — NOVO.** É o mesmo preset sugerido para a fase C em `NOVAS_FASES.md`; a C saiu, mas o clima pode ficar
  para esta fase. Fica entre o entardecer da M5 e o interior da colmeia na M6.
- **História:** os aracnídeos ergueram um templo em volta de um cristal antigo, guardado por sentinelas adormecidas.
  O esquadrão entra de noite, tira o cristal do altar e precisa segurá-lo na zona de extração até a nave chegar.

### 2. Planta baixa

![Planta da Fase E, Templo das Sentinelas](img/fase_e_templo_das_sentinelas.png)

Mapa no formato de `missions.gd` (a imagem acima é gerada dele):

```
^^^.....................................
^^^.......##..N...######################
......R...##......#___D___##############
..s.C.xx.........._____________w___#####
.....s.........,,.#__#___#__######_____#
...s..s...........#_________######_D___#
...##...6..fxx....#D________######_____#
...##.....fFf.....#__#___#__#D##D#_____#
...........f......#_________w________D_#
.....,,...........__5_______w________^_#
......:,::::::::::__________w_______K^_#
......:...........__________w________^_#
...:::...x...##...#_________w________D_#
...:.........##.4.#__#___#__#D##D#_____#
...:...1..........#D________######_____#
...:.x.....,,.....#_________######_D___#
...E..........xx..#__#___#__######_____#
........##........#_____D______w___#####
........##..N..^^^######################
...............^^^......................
```

**Pontos importantes**

- **Pouso** `C` (4,3) no noroeste, com o tanque `R` (6,2) e 4 soldados. **Extração** `E` (3,16) no sudoeste.
- **Templo** (colunas 18–39, linhas 1–18):
  - **portão principal** (18, 9–11), 3 tiles: o tanque passa;
  - **brecha** (18,3), 1 tile: só infantaria;
  - **pátio** (colunas 19–27) com colunas de pedra e 4 sentinelas: (22,2), (24,17), (19,6) e (19,14), as duas
    últimas de frente para o portão;
  - **salão** (colunas 28–33, linhas 8–12), fechado por uma parede de 5 teias na coluna 28, com 4 sentinelas
    em nichos: (29,7), (32,7), (29,13) e (32,13). Entrar ali acorda as quatro de uma vez: é um corredor de fogo cruzado;
  - **passagens laterais** (linhas 3 e 17, 1 tile, só infantaria), cada uma com uma teia em (31,3) e (31,17), que
    contornam o salão;
  - **santuário** (colunas 34–38): altar com o cristal `K` (36,10) e 4 sentinelas: (35,5), (35,15), (37,8) e (37,12).
- **Lado de fora:** ninhos em (14,1) e (12,18), uma flor (11,7) e ruínas para se cobrir.
- **Itens:** granadas (8,6) no caminho do templo, para matar sentinelas dormindo; plasma (20,9) logo depois do portão;
  lança-chamas (16,13), perto da porta, para as teias; reforço (7,14), perto da extração, para a defesa final.

### 3. Objetivo

`retrieve` com duas variações (código novo):

- **Cristal no altar (`K`)**, sem coração: o cristal já está no mapa. `validate` passa a aceitar `retrieve` com 1 `E`
  e exatamente um `H` **ou** um `K`.
- **Alarme:** tirar o cristal do altar acorda todas as sentinelas que restam e liga o `after_crystal` das hordas.
- **Espera da nave (`settings.extraction_wait = 40.0`):** levar o cristal até `E` chama a nave, que chega em 40 s.
  O portador tem de estar a até 3 tiles de `E` quando ela pousar; fora da zona, o relógio para. É aqui que os sacos de
  areia entram.
- **Ondas com pausa (`hordes.waves = { on = 20.0, off = 12.0 }`):** depois do alarme, as hordas vêm em ondas de 20 s
  com 12 s de calma, que é o tempo de montar sacos.

### 4. Como a fase se joga

| Tempo | O que acontece |
|---|---|
| 0–40 s | Aproximação. Os ninhos de fora mandam hordas leves pelo norte e pelo oeste a partir de 40 s. Pegar as granadas (8,6) é o recado: uma granada mata a sentinela que ainda dorme |
| 40–90 s | **Pátio.** As duas sentinelas do portão acordam quando alguém chega a ~4 tiles. Opções: granadas de fora do alcance (a granada vai a 6 tiles e a sentinela acorda a 4), o tanque na frente absorvendo a gosma (90 PV) ou a brecha (18,3), só para infantaria |
| 90–150 s | **Salão ou laterais.** Pelo salão: lança-chamas nas 5 teias, o tanque em Seguir na frente e 4 sentinelas cruzando fogo. Pelas laterais (1 tile): o tanque fica no pátio em **Defender** e a infantaria entra em fila, com uma sentinela no fim de cada passagem |
| ~150 s | **Santuário e alarme.** O cristal sai do altar: as sentinelas que restam acordam e as hordas passam para o `after_crystal`, em ondas, pelo norte, pelo sul e pelo oeste |
| 150–230 s | **Volta** de ~30 tiles com o portador lento. O tanque em Seguir colado no portador; nas pausas entre as ondas, os sacos de areia fecham o caminho atrás do grupo |
| 230–270 s | **Extração.** 40 s esperando a nave em `E`. Os kits guardados (até 3 por comandante) viram um perímetro em volta da zona; o reforço (7,14) e a barra de apoio seguram o final. Tempo esperado: ~4,5 min |

- **De onde vêm as hordas:** antes do alarme, pelo norte e pelo oeste, leves, saindo dos dois ninhos de fora. Depois,
  pelo norte, pelo sul e pelo oeste, em volta da extração.
- **Habilidade testada:** escolher quando acordar cada grupo de sentinelas (granada antes, tanque na frente, soldados
  em Normal para não acordar sem querer); teias; escolta do portador; montar o perímetro nos intervalos.

### 5. Configuração sugerida

```gdscript
{
	id = "me", name = "ME_NAME", theme = "temple", ambience = "night", # NOVOS tema e clima
	briefing = ["ME_BRIEF_1", "ME_BRIEF_2", "ME_BRIEF_3", "ME_BRIEF_4", "ME_BRIEF_5"],
	objective = { type = "retrieve", text = "ME_OBJ" }, # com 'K' no mapa: cristal no altar, sem coração
	settings = { max_flowers = 2, ambush = false, pickup_interval = 0.85,
		sandbags = true, # NOVO: libera os sacos de areia montáveis
		extraction_wait = 40.0, # NOVO: nave chega 40 s depois de o cristal entrar na zona de E
		hordes = { start = 40.0, interval = 16.0, size_min = 2, size_max = 4, edges = "nw", mother_chance = 0.0,
			after_crystal = { start = 0.0, interval = 3.0, min_interval = 1.2, size_min = 3, size_max = 5, # NOVO
				groups = 2, edges = "nsw", growth = 0.30, mother_chance = 0.06,
				waves = { on = 20.0, off = 12.0 } } }, # NOVO: ondas com pausa para montar sacos
		pressure = { facil = 0.8, dificil = 1.2 } },
	map = [ ... planta acima ... ],
}
```

### 6. Onde entra na campanha

**Depois da M5, antes da M6.** É a última missão antes do final e junta tudo: o tanque, as teias, as sentinelas e o
perímetro com sacos de areia. A M6 também é um `retrieve`: a E serve de ensaio com a mesma estrutura (entrar, pegar,
sair), mas com outra pressão. Os sacos liberados aqui continuam valendo na M6. Dificuldade esperada: a da M5 ou um
pouco acima, por causa da volta com o portador lento.

---

## Custo de implementação

> **Arte pronta:** todos os assets visuais destas fases (sentinela, altar, cristais, teias, sacos de areia, texturas de
> caverna e de templo, ícones) já estão em `assets/`. Veja o guia de integração em `docs/ideias/ASSETS_FASES_D_E.md`.
> A coluna "Arte nova" abaixo fica como referência.

| Item | Onde mexe | Arte nova | Esforço |
|---|---|---|---|
| Tanque com ordens (mecânica 1) | `robot.gd`, `world.gd` (`set_order`, `call_robot`, carga do `R`), snapshot (`pid`, `order`), HUD | cor do jogador no tanque (máscara, como o uniforme) | médio |
| Teias (mecânica 3) | `grid.gd` (`WEB`), projéteis, linha de visão, campos de fluxo, evento `"wall"` | textura de teia em `build_structures.py` | médio |
| Sentinelas (mecânica 2) | ator novo, `pick_target`, `damage_enemy`, alarme, snapshot (`awake`) | sprite novo em 2 estados (Codex) | médio |
| Sacos de areia (mecânica 4) | `commander.gd`, `CmdInput` (contador), `world.gd` (`place_sandbags`), HUD, manual | ícone de kit; os sacos reusam o muro | médio |
| `retrieve` com `K`, `after_crystal`, `extraction_wait`, `waves` | `missions.gd` (`validate`), `world.gd` (objetivo e hordas) | altar (pode ser procedural) | baixo |
| Tema `cave` + clima `cave` | `ground_builder.gd`, `ambience.gd` | base de pedra e cristais | baixo a médio |
| Tema `temple` + clima `night` | `ground_builder.gd`, `ambience.gd` | lajes e blocos lavrados | baixo a médio |
| **Fase D** completa | mecânicas 1 e 3, tema e clima `cave`, `after_crystal` | | **alto** |
| **Fase E** completa (com a D pronta) | mecânicas 2 e 4, `K`, `extraction_wait`, `waves`, tema `temple`, `night` | | **alto** |

**Ordem sugerida:** primeiro o tanque com ordens, que vale em todas as missões a partir da D e já melhora o apoio
"Blindado" de hoje. Depois as teias e a D. Por último as sentinelas, os sacos e a E. Como nas fases A e B, inserir
missões no meio da lista desloca os índices de `Game.completed`/`Game.unlocked` (progresso salvo por índice) e muda o
`Net.version`.
