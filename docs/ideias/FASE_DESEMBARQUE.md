# Ideia: fase F, "Desembarque na Praia Ferrugem"

> **Primeira versão jogável em 2026-12-12** (missão 10, `mf`), com as recomendações das 4 decisões abaixo (regras do
> Veterano para os insetos, reserva finita, antes do Coração, bandeira que não é retomada). Arte do Codex para
> arqueira, poleiro, casamata e lancha (`art_src/codex/`, processada por `tools/build_landing_assets.py`). Mudou na implementação: a bandeira é `B` (o `F` já era flor), as chamas
> contam como bala na cobertura, e sem tropa em campo o comandante renasce tirando do navio. Números finais em
> `scripts/core/bal.gd` (ARCHER, PERCH, BUNKER, LANDING) e `missions.gd`. Playtest de 2026-12-12: enquanto houver
> poleiro de pé, chega uma lancha pequena a cada 7–9 s sem gastar o navio (fluxo constante de soldados até a praia
> ficar limpa).
>
> **Proposta original de 2026-12-12.** Pedido do playtest: uma fase de desembarque difícil por
> padrão. O pelotão chega em massa pelo mar e as aranhas estão em pontos altos, com arqueiras atirando o tempo todo
> e outras descendo para atacar. Há uma zona de pouso pequena e meio protegida, mas o foco é avançar e demolir uma
> posição. Um tanque de apoio chega com frequência e soldados não param de chegar à praia. A vantagem do inimigo é
> muito maior no começo do mapa.
>
> **IP:** um desembarque sob fogo de posições elevadas é situação de gênero (filmes e jogos de guerra em geral).
> Nomes, textos, mapa e arte deste documento são novos; nenhum asset de outro jogo é usado nem consultado.
>
> Base: `scripts/sim/missions.gd`, `scripts/core/bal.gd`, `scripts/world/world.gd`, `scripts/actors/*` como
> estavam em 2026-12-12 (depois do playtest de Grutas e Templo).

## Resumo

| | |
|---|---|
| **Nome** | Desembarque na Praia Ferrugem (`mf`) |
| **Objetivo** | `demolish` (**novo**): pôr abaixo a **Casamata da Colmeia** (`Q`) no fundo do mapa |
| **Tema / clima** | `beach` (**novo**: areia molhada, mar e espuma) / `overcast` (**novo**: manhã nublada, fumaça) |
| **Entra depois de** | Templo das Sentinelas (vira a missão 10; o Coração da Colmeia passa a 11) |
| **Dificuldade** | difícil por padrão (ver a decisão 1) |
| **Mecânicas novas** | ondas de desembarque, tanque periódico, aranha arqueira, poleiros, cabeça de praia que avança, pressão que cai com o avanço, mar |
| **Reaproveita** | muros como cobertura (o cuspe para em `=`), teias como arame farpado, sacos de areia, tanque com ordens, relés (a bandeira), ninhos, hordas com `spots`, barra de apoio |

Campanha:

```text
… → M8 Fortaleza Bastião → M9 Templo das Sentinelas → M10 Desembarque na Praia Ferrugem → M11 Coração da Colmeia
```

Encaixa antes do final por três motivos. Usa o tanque (das Grutas em diante) e os sacos de areia (do Templo em
diante). É o assalto à defesa externa da colmeia, então prepara o Coração. E é a primeira missão em que o jogador
ataca uma posição fortificada em vez de defender a própria.

---

## O mapa (rascunho)

Coordenadas `(coluna, linha)` a partir do canto superior esquerdo. O rascunho foi conferido por script (o mesmo do
`_test_tank_map_coverage` proposto abaixo): 40×20, e o tanque alcança todos os 381 blocos de 2×2 a partir da zona de
pouso, inclusive a casamata.

![Planta baixa da fase F](img/fase_f_desembarque.png)

Fonte da planta: os blocos `mapa` e `planta` abaixo. Gere a imagem com
`python -I tools/render_plan.py docs/ideias/FASE_DESEMBARQUE.md`.

```mapa
oo..............########################
oo.........w....#####..........###.....#
oo........=w....P####.N........###.....#
oo.........w..=.#####..#.......###.#...#
oo.....................#.......###.#...#
oo..........=..w.......#....N..........#
oo.=====.......w#####..#...............#
oo..s..=...w....P####..........P##.....#
oo.s.s.=...w....#####.....##...###.....#
oo..CR.......=.w.........B.....###..Q..#
oo.............w#####..........###.....#
oo.s.s.=...w....P####.....##...###.....#
oo..s..=...w....#####..........P##.....#
oo.=====....=..w#####..#...............#
oo.............w.......#....N..........#
oo.......=.............#.......###.#...#
oo.........w..=.#####..#.......###.#...#
oo........=w....P####.N........###.....#
oo..............#####..........###.....#
oo..............########################
```

```planta
{
  "titulo": "Fase F · Desembarque na Praia Ferrugem",
  "subtitulo": "objetivo: demolish (casamata Q) · tema beach e clima overcast (novos) · depois da M9",
  "tema": "beach",
  "saida": "fase_f_desembarque.png",
  "pontos": [
    [4, 9, "Pouso: muro baixo em U, aberto para o mar", [0, -4]],
    [1, 12, "Lanchas chegam pelo mar (reforço e tanque)", [2, 4]],
    [5, 9, "Tanque do P1, já em Seguir", [1, 4]],
    [7, 10, "Saída do pouso: 2 casas (o tanque passa)", [1, 4]],
    [11, 7, "Teias: o arame farpado das aranhas", [1, -3]],
    [13, 9, "Ouriços: o cuspe das arqueiras para neles", [1, 3]],
    [16, 7, "4 poleiros no penhasco, 2 arqueiras cada", [-2, -2]],
    [18, 4, "Subida norte: 2 casas (tanque)", [2, -3]],
    [18, 9, "Ravina: 1 casa, só infantaria", [1, 3]],
    [18, 14, "Subida sul: 2 casas (tanque)", [2, 3]],
    [25, 9, "Bandeira: a cabeça de praia avança para cá", [0, 3]],
    [28, 5, "Ninhos do planalto", [2, -3]],
    [31, 7, "2 poleiros na segunda linha", [-2, -3]],
    [32, 13, "Passagens de 2 casas", [0, 3]],
    [36, 9, "Casamata: só explosivos derrubam", [1, 4]]
  ],
  "notas": [
    ["vermelho", "Pressão da praia: com os 6 poleiros de pé as hordas vêm a ×1,5; cada poleiro derrubado alivia (sem nenhum, ×0,5)."],
    ["azul", "Lanchas: reforço a cada 16–24 s (por dificuldade) e um tanque a cada ~70 s. Depois da bandeira, chegam no planalto."],
    ["cinza", "Arqueira: rajada de 3 cuspes a cada 1,6 s, com aviso. Bala faz 50% nela; explosivo, 100%."],
    ["roxo", "Casamata: 400 PV. Granada, canhão, plasma e ataque aéreo fazem dano cheio; bala, 10%."]
  ],
  "hordas": "",
  "setas": [[22, 0, "n"], [22, 19, "s"], [38, 6, "e"], [38, 13, "e"]],
  "zonas": [
    [2, 6, 7, 13, "verde", "zona de pouso"],
    [9, 1, 15, 18, "vermelho", "faixa da morte"],
    [34, 1, 38, 18, "roxo", "casamata", true]
  ],
  "rotas": [
    [[5, 10], [8, 10], [12, 7], [15, 4], [21, 4], [25, 8], [30, 6], [34, 6], [36, 8]],
    [[8, 10], [14, 10], [17, 9], [21, 9], [25, 9]]
  ]
}
```

| Faixa | Colunas | O que tem |
|---|---|---|
| **Mar** | 0–1 | `o` (**novo** tile `WATER`): ninguém anda, tiro passa. As lanchas chegam pela borda esquerda |
| **Praia** | 2–8 | Zona de pouso `C` dentro de um muro baixo em U, aberto para o mar e com saída de 2 casas para a praia (o tanque passa). É a área "meio protegida" |
| **Faixa da morte** | 9–15 | Areia aberta com **ouriços** (`=`, cobertura) e duas linhas quebradas de **teia** (`w`, o arame farpado das aranhas). Daqui os poleiros acertam tudo |
| **Penhasco** | 16–20 | Rocha com 4 **poleiros** (`P`) virados para a praia. Duas subidas de 2 casas (linhas 4–5 e 14–15, para o tanque) e uma ravina de 1 casa no meio (linha 9, só infantaria) |
| **Planalto** | 21–30 | Trincheiras da colmeia, 4 ninhos (`N`) e a **bandeira de avanço** `B` (25, 9) |
| **Segunda linha** | 31–33 | Muralha de rocha com 2 passagens de 2 casas e mais 2 poleiros no meio |
| **Casamata** | 34–38 | A **Casamata da Colmeia** `Q` (36, 9), o alvo |

---

## Como a fase joga (3 atos)

1. **A praia (0–90 s).** O pelotão desembarca em massa: o comandante e cerca de 14 soldados em 3 lanchas. É a
   "horda inicial" do nosso lado. Os 4 poleiros do penhasco despejam rajadas na faixa da morte, uma onda grande
   desce pelas subidas e a ravina, e matriarcas cospem morteiro do alto. Quem fica parado na areia morre. É preciso
   correr de ouriço em ouriço (o cuspe para nos muros), queimar as teias e subir.
2. **O penhasco (90–200 s).** Cada poleiro derrubado tira uma parte da vantagem do inimigo (ver "Pressão da praia").
   Plantar a bandeira `B` no planalto (3 s parado, como um relé) leva a zona de pouso para lá: lanchas, renascimento
   e o tanque passam a chegar perto da frente. Antes da bandeira, cada reforço tem de atravessar a praia inteira.
3. **A casamata (200 s em diante).** A segunda linha tem 2 poleiros e passagens estreitas. A casamata só cai com
   explosivos: granadas, canhão do tanque, plasma e ataque aéreo. Fuzil e metralhadora mal a arranham, então o
   tanque e as granadas precisam chegar inteiros até ela. Quando ela cai, é vitória.

---

## Mecânicas novas

### 1. Ondas de desembarque (aliados)

- **Desembarque inicial:** 3 lanchas com o comandante e cerca de 14 soldados (Recruta 16, Soldado 14,
  Veterano 12). Os soldados já pousam em **Atacar**: no desembarque, a ordem é avançar.
- **Lanchas de reforço:** a cada `interval` segundos, uma lancha traz `size` soldados (Recruta 4 a cada 16 s,
  Soldado 4 a cada 20 s, Veterano 3 a cada 24 s). Elas descem na **cabeça de praia atual**: a zona `C` e, depois da
  bandeira, o planalto. Quem pousa perto do comandante recebe a ordem dele (a regra nova do `drop_soldier`); quem
  pousa longe vem em Atacar.
- **Reserva do navio:** as lanchas tiram soldados de uma reserva (ex.: 40). As tropas do HUD continuam valendo para
  renascer, como nas outras missões. A reserva aparece no HUD ("NAVIO: 28") e as lanchas param quando ela acaba.
  A missão não tem soldado infinito (ver a decisão 2).
- **Código:** `Vehicle.setup_boat` (novo), parecido com o buggy do reforço (`setup_buggy`). A lancha entra pela
  borda esquerda (ou pela estrada do planalto, depois da bandeira), para, baixa a rampa e solta a tropa
  (`drop_soldier`). Em `settings.landings = { first, interval, size, reserve }` por dificuldade.

### 2. Tanque de apoio periódico

- A cada ~70 s (Recruta 55, Veterano 85) uma lancha traz **1 tanque** para quem não tem tanque vivo, já em Seguir
  com o comandante. Usa o `spawn_robot` de hoje.
- Ele é a ferramenta principal contra os poleiros e a casamata. O canhão faz dano cheio neles; o fuzil não.
- `settings.landings.tank_every`.

### 3. Aranha arqueira (inimigo novo)

- **Fixa** num poleiro, nunca anda. Atira **o tempo todo** no humano mais perto a até ~420 px, com linha de tiro
  livre. A rocha bloqueia o tiro dela; ela não atravessa paredes como a sentinela.
- **Rajada mirada:** 3 cuspes rápidos (1 de dano cada) a cada ~1,6 s, com um brilho de aviso de 0,4 s antes. Dá
  para ler o aviso e se jogar atrás de um ouriço.
- **Mira à frente:** mira onde o alvo vai estar, então correr em linha reta na areia é perigoso e zigue-zague
  funciona.
- **Cobertura do poleiro:** bala comum faz 50% nela; granada, canhão, plasma e chamas fazem 100%.
- **Vida:** 10. **Mérito:** 5. **Arte:** folha nova (Codex, fundo magenta). Uma aranha magra de abdômen longo,
  agachada, com uma glândula de cuspe que brilha antes da rajada.
- **Rede:** `T.ARCHER` no snapshot (posição fixa, mira e aviso).

### 4. Poleiros (pontos de vantagem)

- Estrutura do tipo ninho (`P`), cravada no penhasco. Tem 60 PV, cai com explosivos e com fuzil a 30%, e abriga
  **2 arqueiras**.
- **Enquanto o poleiro está de pé, uma arqueira morta volta em 12 s.** Matar só as arqueiras compra tempo;
  derrubar o poleiro resolve.
- Derrubar um poleiro dá mérito (20), um aviso (`TOAST_PERCH_DOWN`) e **baixa a pressão da praia**.

### 5. Pressão da praia (vantagem maior no começo)

- A pressão começa alta e cai a cada poleiro derrubado: `k = vivos / total` e `multiplicador = 0,5 + 1,0 × k`.
  Com os 6 poleiros de pé, as hordas vêm a ×1,5; sem nenhum, a ×0,5.
- O primeiro minuto traz uma **onda de abertura**: duas levas grandes descem pelas subidas e pela ravina quando as
  lanchas tocam a areia.
- Depois da bandeira, as hordas trocam a praia pelo planalto e pela segunda linha (`hordes.spots` atrás da
  muralha), como o santuário do Templo.
- Implementação: um fator novo `_beach_pressure()` multiplicado no `boost` de `_update_hordes`, sem mexer na
  `pressure` da missão.

### 6. Cabeça de praia que avança (bandeira `B`)

- Reaproveita o relé (`switches`). Ficar 3 s parado em cima finca a bandeira, e o progresso cai se o comandante
  sair. Com a bandeira:
  - o `lz` passa a ser a bandeira: renascimento, lanchas e tanque chegam ali;
  - aviso `TOAST_BEACHHEAD` e mérito.
- Os insetos podem **retomar** a bandeira? Proposta: não. Retomar dobraria a complexidade e a missão já é dura.

### 7. Objetivo `demolish` e a Casamata da Colmeia

- Tipo de objetivo novo: derrubar as estruturas `Q`. A Casamata é um ninho grande que **não solta insetos** e
  tem 400 PV. Leva dano cheio de explosivos e 10% de bala e chamas.
- Fica atrás da segunda linha. Ao cair, há uma explosão grande e vitória.
- `Missions.validate`: o tipo `demolish` exige pelo menos 1 `Q`.

### 8. Mar (`o`) e tema `beach`

- Tile novo `WATER`: bloqueia o movimento de humanos e insetos e não bloqueia tiro. Entra em `blocks_move` e no
  campo de fluxo. A lancha é desenhada por cima dele.
- `GroundBuilder.THEME_TEX.beach`: areia seca, areia molhada perto do mar e espuma animada na borda. Os ouriços
  `=` ganham sprite de praia (cruz de vigas enferrujadas) no lugar do muro de sacos.
- Clima `overcast`: luz fria e baixa, fumaça subindo dos poleiros derrubados e névoa leve no mar.

---

## Decisões em aberto (preciso da sua escolha)

1. **"Difícil por padrão"**, três jeitos:
   - **(a, recomendado)** A missão roda **sempre com as regras do Veterano** para os insetos (velocidade, vida,
     agressividade). A dificuldade escolhida só muda o apoio (lanchas, reserva do navio, tanque). O briefing mostra
     a etiqueta "MISSÃO DIFÍCIL".
   - (b) Ela usa a dificuldade escolhida, com pressão bem alta em todas (como `settings.pressure`).
   - (c) Ela troca a dificuldade para Veterano ao entrar, e o jogador pode voltar no briefing.
2. **Soldados chegando sem parar:** reserva do navio finita (ex.: 40, recomendado), ou infinita com o desafio
   todo na vida do comandante?
3. **Posição na campanha:** antes do Coração (recomendado), ou como missão extra fora da campanha?
4. **A bandeira pode ser retomada pelos insetos?** Proposta: não.

---

## Assets (Codex, originais, fundo magenta → `tools/process_art.py`)

| Asset | Folha | Observação |
|---|---|---|
| Aranha arqueira | 5 direções × 4 quadros + quadro de aviso | agachada, glândula que brilha |
| Poleiro | 1 + destruído | ninho de resina e osso cravado na rocha, com aberturas de tiro |
| Casamata da Colmeia | 1 + 2 estágios de dano + escombros | estrutura grande (3×3 casas) |
| Lancha de desembarque | vista de cima, rampa fechada/aberta | casco cinza-azulado, número pintado |
| Ouriço de praia | 3 variações | vigas cruzadas enferrujadas |
| Chão `beach` | areia seca, areia molhada, espuma (tile 64 px) | mais o mapa de relevo (`build_normals.py`) |
| Ícone do navio no HUD | 64 px | para a reserva |

---

## Testes e sondas (o que precisa existir)

- `_test_missions_valid`: o mapa novo, `demolish` com `Q` e `WATER` nas bordas.
- `_test_tank_map_coverage` (**novo, vale para todas as missões**): o tanque alcança a partir da zona de pouso os
  alvos da missão (ninhos, coração, altar, extração, casamata). A checagem desta sessão achou M3, M4 e M5 com o
  tanque preso dentro da base: os portões têm 1 casa.
- `_test_landings`: lanchas chegam no intervalo, tiram da reserva e param quando ela acaba; depois da bandeira
  descem no planalto.
- `_test_archers`: rajada só com linha livre; o ouriço bloqueia; o poleiro de pé repõe a arqueira; o poleiro caído
  não repõe.
- `_test_demolish`: bala quase não fere a casamata, explosivo fere, e a queda dá vitória.
- `_test_loopback`: arqueira, poleiro, lancha e casamata aparecem no cliente (protocolo 8 → 9).
- Sonda `--probe-assault=mf` (bot que avança de cobertura em cobertura com o pelotão em Atacar e joga granadas nos
  poleiros): mede o tempo até cada poleiro cair e a taxa de vitória por dificuldade.

## Estimativa

Duas sessões grandes. A primeira faz a simulação: tiles, arqueira, poleiro, lanchas, bandeira, `demolish`,
pressão, testes e a sonda. A segunda faz a arte no Codex, em sequência: tema, lancha, ouriço, casamata e arqueira.
Depois vêm um playtest e o ajuste fino.
