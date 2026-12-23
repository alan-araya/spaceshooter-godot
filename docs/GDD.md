# ENXAME 2199 — Game Design Document (versão Godot)

> Documento-base do projeto Godot. Serve para quem programa, para quem desenha a arte
> e para as IAs que geram assets (Codex/GPT, FAL). Idioma do jogo: **pt-BR**.
> Engine: **Godot 4.8 (GDScript)**. Origem: MVP web em Three.js (`github.com/alan-araya/shootergame.mvp`).

---

## 1. Visão em uma frase

Ação tática retrô em **tela fixa, vista de cima em 3/4**: um **comandante** e o seu pelotão
contra **enxames de aracnídeos alienígenas** num planeta desértico. A contagem de tropas
é a sua vida. Até 4 jogadores no mesmo PC (teclado + controles).

### Inspiração e regras de IP (obrigatórias)
- Inspirado na **jogabilidade** de *Triumph! War 2099* (Darksun Games, 2001, freeware).
- **Pode replicar**: mecânicas, regras, loop de jogo, estrutura de missões, esquema de controle.
- **Não pode copiar**: sprites, sons, músicas, textos, mapas, logos, nomes ("Triumph", "Kratte"),
  nem *Starship Troopers*. Toda arte, nome e texto deste projeto é **original**.
- Não extrair assets do executável original. Referência visual = **estilo de época** (pixel art
  de RTS/ação de PC do fim dos anos 90), não os sprites de um jogo específico.
- Assets de terceiros só com licença compatível (preferir CC0) e registrados em `ASSETS_LICENSES.md`.

### Evolução planejada
1. **Fase 1 (agora)**: ~90% da jogabilidade do original, visual pixel art 2D original.
2. **Fase 2**: arte moderna (estilo Terraria: pixel art com luz dinâmica, partículas, parallax)
   e elementos 3D (unidades pré-renderizadas ou Node3D com câmera ortográfica).
3. **Fase 3**: ideias próprias (novas classes, progressão, mobile).

A arquitetura separa **simulação** (regras, IA, grade) de **visual** (sprites, FX) para que
a troca de arte 2D → 3D não toque na lógica (ver §8).

---

## 2. Tela e câmera

| Item | Valor |
|---|---|
| Resolução base | **1280×720** (16:9), `stretch_mode = canvas_items`, `aspect = keep` |
| Mundo jogável | **40×20 tiles de 32 px = 1280×640** |
| HUD superior | faixa de 48 px (y 0–48) |
| Barra inferior | 32 px (y 688–720): objetivo + mensagens |
| Câmera | fixa; o mapa inteiro sempre visível; *screen shake* em explosões |
| Filtro | `nearest` (pixels nítidos) |
| Perspectiva | 3/4 de cima (estilo RPG/RTS clássico). Unidades humanas têm sprites por direção; insetos são vistos de cima e giram |
| Ordenação | Y-sort (quem está mais abaixo na tela é desenhado por cima) |

---

## 3. Fluxo de telas

Primeira vez (sem histórico de jogo): **[Quer fazer o treinamento?]** antes do menu → Fazer: Manual de campo →
[Treinamento] → Missão 1 · Pular: [Briefing da Missão 1].

Antes do menu aparece o **splash do estúdio** (3 s em fundo preto: logo da Capturados Team,
`assets/ui/studio_logo.png`, e "By Capturados Team with <3"; `scripts/ui/splash.gd`). Qualquer tecla, botão ou clique
adianta. Não aparece sem janela nem com `-- --no-intro`. A **abertura** (`assets/video/intro_game.ogv`, 15 s,
live-action como a abertura de um filme: o comandante vê o enxame pela fresta do bunker, as naves de desembarque descem
no deserto e o pelotão salta na poeira) só toca em **Créditos → Assistir à abertura**; no fim, volta aos créditos.

```
[Splash] ──→ [Menu principal] ─┬─ Jogar ─┬─ Singleplayer (dificuldade) ──→ [Seleção de missão] → [Briefing] → [Jogo]
                              │         └─ Multiplayer (dificuldade) ─┬─ Neste PC (2–4) → [Seleção de missão] ...
                              │                                       └─ Em rede → [Rede] → [Sala] → [Jogo]
                              ├─ Opções ── Gráficos / Áudio / Idioma
                              ├─ Manual de campo
                              ├─ Créditos ── links / Assistir à abertura (vídeo)
                              └─ Sair
                              [Jogo] ↔ [Pausa] → [Resultado] → Tentar de novo / Continuar (méritos) / Próxima
```

### 3.1 Menu principal
- Fundo: arte-chave (soldados contra o enxame num cânion ao entardecer), logotipo **ENXAME 2199** e, no canto
  superior direito, os **méritos** da carreira.
- Opções: **Jogar**, **Opções**, **Manual de campo**, **Créditos**, **Sair**. Esc/B volta uma tela.
- **Créditos**: logo do estúdio, "Criado por Alan Araya", "Estúdio Capturados Team", botões que abrem no navegador o
  site (capturados.dev), GitHub, LinkedIn e X, **Assistir à abertura** e a linha "Feito com a Godot Engine (licença
  MIT)". Nomes e endereços ficam em `main.CREDITS_*`; as frases, no `strings.csv`. `-- --credits` abre a tela direto
  (`--credits=watch` já começa o vídeo).
- **Jogar** → **Singleplayer** (dificuldade Recruta / Soldado / Veterano com a descrição e as tropas do nível,
  e **Escolher missão** com 1 jogador) ou **Multiplayer** (a mesma dificuldade; **Neste PC**: 2, 3 ou 4 jogadores
  e **Escolher missão**; **Em rede**: a tela de rede, online por código de sala ou por IP). A dificuldade é uma só
  (`Game.difficulty`); o número do co-op fica em `Game.local_players` (salvo).
- **Opções** → **Gráficos: Alto / Médio / Baixo**, **Áudio** (volumes), **Idioma**.
- A seleção de missões volta para a tela de onde veio (Singleplayer ou Multiplayer); a tela de rede volta para
  Multiplayer. `-- --screen=play|single|multi|options` abre a tela direto (screenshot).

### 3.1.1 Manual de campo (tutorial)
- `scripts/ui/field_manual.gd`. Abre sozinho na primeira vez que o jogador aperta COMEÇAR na missão 1
  (`Game.tutorial_seen`, salvo no progresso) e a qualquer momento pelo menu. Missões seguintes não mostram.
- 6 páginas: **Bem-vindo** (premissa, tropas = vidas, renascer, derrota, objetivo) · **Controles** (teclas
  desenhadas para teclado e controle + as 4 ordens) · **Jogando em grupo** (P1–P4 com cores e dispositivos,
  jogo em rede) · **Conheça o inimigo** (aracnídeo, cuspidor, matriarca, filhote, ninho e flor, com o sprite
  animado do jogo e como cada um ataca) · **Apoio e dicas** (6 pickups, metralhadoras, muros, avisos de horda) ·
  **Cavernas e templos** (sentinela, teia, tanque com ordens, sacos de areia).
- Navegação: setas/direcional viram a página, Enter avança, Esc pula. `-- --manual[=N]` abre direto (screenshot).
- Ilustrações das páginas 1 e 3 geradas no Codex (`art_src/codex/tutorial/prompt_*.md`) →
  `python -I tools/process_art.py tutorial` → `assets/ui/`.
- Navegação por teclado (setas/WASD + Enter) e controle (D-pad + A).

### 3.1.2 Treinamento (fase tutorial)
- **Pergunta de primeira vez**: sem histórico (`Game.first_run()`: sem missão concluída, sem mérito e sem ter
  respondido), o jogo abre em "PRIMEIRA VEZ NO CAMPO?" com **Fazer o treinamento**, **Pular — ir para a
  Missão 1** e o botão de idioma. A resposta fica salva (`tutorial_offered`).
- **Fazer**: o manual de campo (como jogar) abre antes, com o botão COMEÇAR TREINAMENTO. **Pular**: vai ao
  briefing da Missão 1 (o manual ainda aparece uma vez no COMEÇAR, como antes).
- Também na seleção de missão (**TREINAMENTO**, com ✓ quando concluído) e no menu de pausa
  (**Pular treinamento** → Missão 1). Sempre no Recruta.
- **Em grupo** (playtest de 2026-12-11): MULTIPLAYER → NESTE PC tem **TREINAMENTO EM GRUPO** ao lado de ESCOLHER
  MISSÃO, e no lobby de rede **TROCAR MISSÃO** passa pelo treinamento depois da última missão. Cada comandante
  recebe um pelotão no passo 3, e o passo conta quando qualquer um cumpre. Em rede só o host roda o roteiro; o
  snapshot leva passo, fase, "muito bem!" e marcador (protocolo 8), e o cartão do cliente mostra "ESC / START: menu".
  No fim, o host leva todos à Missão 1, repete ou volta ao lobby.
- Mapa próprio inspirado na Missão 1 (deserto ao amanhecer): `Missions.TUTORIAL`, fora de `LIST`
  (`Game.mission_index = Missions.TUTORIAL_INDEX` = -1). Sem hordas, emboscadas, flores ou itens aleatórios.
- Roteiro em `scripts/sim/tutorial.gd`: 13 passos, um elemento por vez, cada um cria o que precisa em posições
  fixas e termina quando o jogador faz o que foi pedido. Entre passos, 1,6 s de "MUITO BEM!".

| # | Passo | O que o jogador faz |
|---|---|---|
| 1 | Mova-se | anda até o marcador |
| 2 | Atire | 3 aracnídeos saem do chão; trava de mira |
| 3 | Encontre seu pelotão | vai até o acampamento (soldados em NORMAL não o seguem) |
| 4 | Ordem: Seguir | troca a ordem perto deles (anel colorido) |
| 5 | Lidere o pelotão | leva 3+ soldados até o marcador |
| 6 | Ordem: Atacar | o grupo de insetos aparece quando a ordem é dada; o pelotão avança |
| 7 | Granada | ninho de 22 de vida que não solta insetos: duas granadas |
| 8 | Itens no chão | granadas, lança-chamas e reforços (buggies) |
| 9 | Barra de apoio | recebe mérito e chama o novo esquadrão (1 / ↑) |
| 10 | Flores | pisa na flor aberta |
| 11 | Matriarca | um aracnídeo toca a outra flor e vira matriarca; derrubar ela e os filhotes |
| 12 | Relé | fica parado ao lado até religar |
| 13 | Prova final | destrói um ninho de verdade (com insetos) |

- HUD: cartão com passo, título, instrução e teclas (teclado e controle), embaixo; sobe para o topo quando o
  comandante ou o alvo está atrás dele. Marcador pulsando com seta no alvo. Rodapé: "Passo N/13: título".
- Resultado: TREINAMENTO CONCLUÍDO → **Começar a Missão 1**, Repetir, Menu (`Game.tutorial_done`).
- Depuração: `-- --tutorial` (direto na fase), `--tutorial-step=N`, `--tutorial-offer` (a pergunta).

### 3.2 Seleção de missão
- Lista das missões com nome, cenário e status (bloqueada / disponível / concluída).
- Mostra os **pontos de mérito** totais.

### 3.3 Briefing
Fundo: a ilustração da missão na tela inteira (`assets/ui/briefing/<id>.webp`, 1600×900, uma por missão; o
treinamento usa a do manual). A cena fica à direita da imagem; os textos ficam num painel de 600 px à esquerda, com
quebra de linha (`UiKit.paragraph`), e a letra diminui se o idioma ou o número de jogadores pedir. O lobby de rede usa
a mesma arte: missão à esquerda, sala e botões à direita. O teste `_test_briefing_layout` confere que tudo cabe em
1280×720 nos 7 idiomas, em todas as missões, com 1 e com 4 jogadores, e que nenhuma missão está sem arte.

- Painel com o nome da missão, 3–5 linhas de texto, o objetivo e as tropas iniciais.
- "Pressione FOGO para começar".
- **Vídeo de carregamento** (só um jogador, fora da rede): nas missões de `main.MISSION_INTROS` (m1 Queda Quente,
  me Templo das Sentinelas, mf Desembarque na Praia Ferrugem, mg O Cristal do Reator), COMEÇAR monta a missão e toca
  `assets/video/intro_<id>.ogv` por cima (10 s, desenho animado, sem texto nem fala: o objetivo contado em imagens;
  a legenda virá por chave de i18n). A partida só começa quando o vídeo acaba ou é pulado. Tentar de novo não repete
  o vídeo. Sem o arquivo, começa direto.

### 3.4 Jogo (HUD)
- **Topo esquerda**: retrato do soldado + **contagem de tropas** (número grande) + tempo de missão.
- **Topo centro**: 1 painel por jogador ativo (P1 azul, P2 amarelo, P3 vermelho, P4 verde): linha 1 com arma e
  munição; linha 2 com **um ícone por granada** e a **ordem atual** (Normal / Atacar / Defender / Seguir) à direita.
- **Topo direita**: méritos da missão.
- **Rodapé**: texto do objetivo e progresso (ex.: "Ninhos 1/3 · Insetos 42").
- **Barra de apoio** (topo direita, à esquerda do mérito): só ícone + número (o número é a tecla 1–4; no controle,
  direcional ↑ → ↓ ←). Pronto = borda âmbar; recarga = varredura escura com os segundos; sem mérito = apagado e
  número vermelho. Nada fica por cima do mapa (um primeiro conceito no rodapé foi descartado no playtest de
  2026-11-22; está em `art_src/codex/support_bar/`).
- Mensagens (*toasts*) logo abaixo da faixa superior (no máximo 3): "REFORÇOS!", "HORDA SE APROXIMANDO!".
- Marcador colorido "P1..P4" acima de cada comandante; nos pés, o anel na cor do jogador e, logo abaixo, a
  **vida em segmentos** (um por ponto de vida, 3×2 px cada): verde acima da metade, âmbar, vermelho no fim
  (`WorldLayer._feet_hp`, só leitura do estado).
- **Uniforme na cor do jogador**: o tecido do uniforme do comandante (tons verde-oliva do sprite) troca para a cor
  do P# (`shaders/team_color.gdshader` + `Art.uniform_mask`, calculada do próprio sprite); pele, botas e arma ficam
  iguais. Soldados da IA continuam verde-oliva.

### 3.5 Pausa
- Continuar, Reiniciar missão, **Áudio**, Menu principal (no treinamento, também Pular treinamento).
- Em rede a partida não pausa: o menu por cima também tem **Áudio**.
- **ESC / START de novo fecha** a pausa e o menu de rede (do ÁUDIO, volta para ele); o B do controle também fecha.

### 3.5.1 Áudio
- Menu **ÁUDIO** no menu principal e na pausa (ESC / START): **Volume geral**, **Música**, **Efeitos** e
  **Interface**, de 0 a 100% em passos de 5 (salvo em `[audio]` do progresso). Cada ajuste toca uma amostra.
- Canais (`AudioServer`): Music, SFX e UI, todos no Master (`Sfx._make_buses`); curva quadrática no volume.
- Música do menu: loop de 22,9 s em lá menor, 84 BPM (colchão, baixo em colcheias, arpejo com eco, bumbo e
  chimbal), sintetizado por `tools/build_music.py` e normalizado no SoundCraft (ArtCraft) →
  `assets/audio/music_menu.wav`. Toca nas telas de menu, seleção, briefing, rede e lobby; some com fade na partida.
- O tiro do comandante ficou ~40% mais baixo (playtest de 2026-12-07: "o som do tiro está muito alto").

### 3.6 Resultado
- Vitória/derrota, motivo, estatísticas (abates, matriarcas, ninhos, flores, tropas perdidas, tempo),
  méritos ganhos. Na derrota: **Continuar (custa 150 méritos)**, Tentar de novo, Menu. Continuar repõe as
  tropas, traz os comandantes de volta na hora e pousa um esquadrão de apoio (5 soldados) junto de cada um.

---

## 4. Regras do jogo

### 4.1 Tropas = vidas
- Contagem compartilhada pelos jogadores. Começa em 10 (Soldado).
- **−1** quando morre um soldado aliado ou um comandante.
- Comandante morto renasce em **10 s** na zona de pouso se a contagem for > 0 (com 2 s de invulnerabilidade
  e uma cápsula de pouso que esmaga insetos próximos).
- **Derrota**: contagem 0 e nenhum comandante vivo, ou falha do objetivo (ex.: gerador destruído).

### 4.2 Comandante (jogador)
- Mesmas stats de um soldado (um pouco mais de vida). Move em **8 direções**, atira para onde está virado.
- Segurar **Travar mira** mantém a direção do tiro enquanto anda (para recuar atirando).
- **Ordem**: cicla Normal → Atacar → Defender → Seguir (só afeta os soldados dele).
- **Granada**: arremesso em arco na direção do olhar.
- Só o comandante coleta pickups. Qualquer humano pisa e arranca flores.

### 4.3 Ordens dos soldados (IA)

A ordem só alcança os soldados do jogador num raio de ~5 casas em volta do comandante (`Bal.SOLDIER.order_radius`;
um anel colorido mostra o alcance). Cada soldado guarda a última ordem que ouviu: quem está numa metralhadora longe
continua lá quando o comandante manda SEGUIR.
| Ordem | Comportamento |
|---|---|
| Normal | patrulha perto de onde estava, atira no inimigo mais próximo, recua se encostarem |
| Atacar | avança pelo campo de fluxo até insetos e ninhos; para a ~1,5 tile e atira |
| Defender | volta ao ponto onde recebeu a ordem e segura a posição |
| Seguir | fileiras de 4 atrás do comandante; se esse ponto não está à vista dele (caverna: cairia do outro lado da rocha), fila indiana pelo **rastro** do comandante (`Commander.trail`, um ponto a cada 12 px), no mesmo corredor |

Reforço que pousa perto do comandante (buggies, esquadrão da barra de apoio, Continuar) chega **com a ordem dele**:
em Seguir já vem atrás (antes ficava em Normal no ponto do pouso e parecia que "não seguia").

O **tanque** (apoio "Blindado", item 3 e o `R` das fases de cristal; 55 PV e canhão a cada 0,3 s desde o playtest
de 2026-12-08, com 90 PV era apelão) tem dono e obedece às mesmas ordens, no mesmo
raio (`Bal.TANK`; cor do dono no casco, anel e barra de vida): **Seguir** vai ao ponto do **rastro** do comandante a ~2 casas (sempre no corredor por onde ele passou; o ponto
"em linha reta" caía do outro lado da rocha nas Grutas e o tanque ia parar num beco) e atira
andando (a torre gira à parte); o caminho dele só passa por trechos de **2 casas de largura**
(`Grid.tank_path_next`: busca sobre blocos 2×2 livres, andando pelo meio do corredor; a busca antiga por casas
encostava nas quinas e empacava nas saídas da boca da caverna): diante
de um vão de 1 casa, ou travado por 1,5 s, ele avisa (`TOAST_TANK_BLOCKED`), mostra um "!" e segura a posição até o
comandante voltar ou dar outra ordem. **Defender** segura o ponto da ordem; **Atacar** caça pelo campo de fluxo (o
comportamento antigo); **Normal** patrulha em volta. Chega sempre em Seguir com quem pegou o item ou chamou o apoio.
Esmaga filhotes e aracnídeos, empurra teias (4 PV/s) e atira nelas.

Melhorias de IA desta versão (o MVP tinha IA fraca):
- **Escolha de alvo por ameaça**: prioriza matriarca e insetos perto do comandante, depois o mais próximo.
- **Fogo distribuído**: soldados evitam focar todos no mesmo inseto já "condenado" (dano previsto).
- **Linha de tiro**: não atira se um aliado está na frente; reposiciona para o lado.
- **Kiting**: em Normal/Defender recuam um passo quando um inseto chega a < 1 tile.
- **Insetos com papéis**: corredores (cercam pelos flancos), cuspidores (mantêm distância),
  coletores (buscam flores). Flanqueio via deslocamento lateral no campo de fluxo.
- **Enxame coordenado**: insetos se agrupam antes de atacar (pequenos bandos) e evitam fila indiana.
- **Esquiva**: parte dos aracnídeos ("espertos", proporção cresce com a dificuldade) foge do ponto onde uma granada vai cair.
- **Frenesi**: aracnídeos perto de uma matriarca ficam mais rápidos e mordem mais rápido (levemente avermelhados).
- **Metralhadoras de ponto**: soldados em Normal/Defender assumem sozinhos as metralhadoras livres por perto.
- **Perigo de área**: soldados saem de poças de ácido e do ponto marcado onde a bolota da matriarca vai cair.

IA da **matriarca** (aranha grande):
- não entra na linha de tiro: mantém ~150 px dos humanos e circula atrás da ninhada;
- **morteiro de ácido** a cada ~6 s, em arco por cima dos muros, mirando o maior grupo de humanos; um anel verde
  marca o impacto (1,1 s de aviso) e fica uma poça que fere quem ficar em cima;
- **investida** com empurrão quando alguém chega a ~58 px;
- abaixo de 35% de vida **recua** para o ninho mais próximo; pare mais rápido quando ameaçada;
- ao perder 1/3 e 2/3 da vida solta uma **ninhada de emergência** (3 filhotes);
- no máximo 3 matriarcas vivas (com o teto atingido, a flor é só comida).

### 4.4 Inimigos
| Inimigo | Papel |
|---|---|
| Aracnídeo (comum) | rápido, em bando, mordida corpo a corpo; 30% cospem ácido a distância |
| Filhote | pequeno e rápido, 1 PV; sai da matriarca |
| Matriarca | surge quando um aracnídeo toca uma **flor aberta**; lenta, muito resistente, pare um aracnídeo a cada 4 s e explode em 7 filhotes |
| Ninho | monte orgânico que gera aracnídeos sem parar, com taxa crescente por minuto |
| Coração da colmeia | ninho gigante da missão final; ao morrer libera o cristal |
| Flor | broto que abre em 7 s (as do mapa, em ~14 s); se um aracnídeo tocar, vira matriarca. Humanos pisam para arrancar |
| Emboscada | após 75 s, grupos brotam do chão perto dos humanos (aviso de 1 s com poeira) |
| Horda | grupo que chega por uma borda do mapa (anel vermelho de aviso). Em defesas vem até o fim; nas outras missões, enquanto houver ninhos (ou, com `after_crystal`, até a extração). Cresce com o tempo e pode trazer uma matriarca |
| Sentinela (`D`) | aranha grande que **dorme** até um humano chegar a ~3 casas (ela sente através das paredes), levar dano, uma explosão cair perto, uma vizinha acordar (cadeia de ~3 casas) ou soar o alarme. Acordada, não anda: rajadas de 3 cuspes a cada 2,2 s, alcance de ~8 casas, e o cuspe **atravessa paredes, muros, sacos e teias**. Dormindo leva **dano dobrado** (uma granada, que vai em arco por cima do muro, a mata) e só é alvo de soldado/tanque em **Atacar**. 14 PV, 6 de mérito (`Bal.SENTINEL`) |
| Teia (`w`) | tile das aranhas: humanos e o tanque não passam, insetos sim; a bala para nela e a fere (20 PV), chamas ×3, granada e plasma em área, o buggy rasga; tapa a visão dos soldados (o cuspe passa). Com `webs_regrow`, volta em 45 s sem humano a 3 casas (`Bal.WEB`) |

### 4.5 Pickups
| Pickup | Efeito |
|---|---|
| Reforço terrestre | buggies entram pela borda, atropelam insetos e desembarcam 6 soldados (+6 tropas) |
| Ataque aéreo | nave solta 4 soldados na linha do comandante; 2ª passagem bombardeia a faixa com mais insetos |
| Apoio blindado | tanque aliado com canhão (90 PV), já em Seguir com quem pegou; obedece às ordens (§4.3) |
| Lança-chamas | 260 de combustível; cone curto, atravessa |
| Canhão de plasma | 30 tiros perfurantes com explosão |
| Granadas | +3 granadas (máx. 9) |

### 4.5.1 Barra de apoio (mérito)
O esquadrão gasta o **mérito da missão** (o mesmo do canto superior direito; o que sobra vai para a carreira no
fim) para chamar ajuda a qualquer momento. Recarga compartilhada pelo esquadrão. Números em `Bal.SUPPORT`.

| Apoio | Custo | Recarga | Efeito (o mesmo do item do mapa) |
|---|---|---|---|
| Novo esquadrão | 80 | 30 s | buggies trazem 6 soldados até quem chamou |
| Blindado | 120 | 60 s | tanque aliado com canhão, em Seguir com quem chamou |
| Granadas | 25 | 8 s | +3 granadas para quem chamou |
| Ataque aéreo | 100 | 45 s | nave solta 4 soldados e bombardeia a faixa com mais insetos |

Em rede, o pedido vai no comando do jogador (`CmdInput.support_set/support_n`) e a recarga volta no snapshot.

### 4.6 Tipos de missão (data-driven)
`eliminate` (limpar ninhos e insetos), `nests` (destruir ninhos), `switches` (religar relés ficando
2 s parado em cima), `survive` (proteger o gerador até a evacuação), `hold` (proteger o gerador até abater
uma cota de inimigos, como a defesa de base do original), `retrieve` (destruir o Coração, pegar o cristal,
levar à extração), `escort` (levar o gerador pela estrada até a saída, ver abaixo). Defesas usam muros/portões
destrutíveis (40/32 PV), metralhadoras de ponto e hordas.

**Escolta (`escort`, Travessia Rubra).** O gerador vai num transporte de esteiras (desenhado por código embaixo do
gerador) pela estrada `:` de `G` até `E` (`Missions.road_path`: busca em largura só por `:`, `=` e `E`; o
`validate` exige a ligação). Regras (`Bal.CONVOY`):
- anda a 26 px/s **só com escolta**: um humano a até 112 px; sem ninguém, para e avisa;
- para com **3 ou mais insetos** encostados (um sozinho não segura um blindado);
- diante de uma barricada `=` da estrada, **empurra** a 3 PV/s (~13 s) mesmo cercado; granadas e plasma derrubam
  bem mais rápido (`settings.explosives_break_walls`, ×1,7 no muro; só nesta missão, para não derrubar a muralha
  do jogador nas defesas);
- **blindado**: 300 PV e mordidas a 40% do dano; se cair, a missão falha (`END_CONVOY_LOST`);
- conta como defesa: hordas até o fim (`after_nests` mais leve, recompensa por desviar e limpar ninhos);
- o comandante **renasce junto do transporte** (renascer no começo da estrada deixava o comboio sozinho);
- setas âmbar mostram o trecho que falta e um anel marca as barricadas ainda de pé (`WorldLayer`).
- Rede: a posição do gerador vai no snapshot (protocolo 6).
Rede de segurança: uma defesa sem hordas, sem ninhos e sem insetos por 3 s termina em vitória ("área segura").

**Fases de cristal (Grutas de Vidro e Templo das Sentinelas).** Saíram de `docs/ideias/NOVAS_FASES_2.md` (sessão de
ideias de 2026-12-08), com a arte de `docs/ideias/ASSETS_FASES_D_E.md`. Mecânicas:
- `retrieve` aceita o cristal solto num **altar** (`K`) no lugar do coração (`H`). Pegar o cristal pela 1ª vez soa o
  **alarme**: todas as sentinelas acordam em cascata a partir do altar e `settings.hordes.after_crystal` substitui as
  hordas (o `start` conta a partir dali; seguem até a extração mesmo sem ninhos).
- `after_crystal.waves = { on, off }`: ondas de 25 s com 8 s de calma (`TOAST_WAVE` / `TOAST_WAVE_CALM`).
- `hordes.always`: hordas a missão inteira, mesmo sem ninhos. `hordes.spots` + `spot_share`: tocas dentro do mapa
  (no Templo, quatro em volta do cristal, de onde sai metade das hordas). `hordes.mothers`: uma matriarca com
  escolta pelas bordas a cada N s (no Templo, pelas laterais norte e sul; mais rápido depois do alarme).
- Hordas pelas bordas só nascem onde o campo de fluxo dos insetos alcança os humanos (o Templo tinha um bolsão
  fechado na borda sul onde as hordas ficavam presas; o bolsão também foi aberto no mapa).
- `settings.extraction_wait`: levar o cristal à zona de `E` (raio de 3 casas, `Bal.EXTRACTION.zone`) chama a nave,
  que chega em 45 s; o relógio só corre com o portador na zona (anel com o tempo em volta de `E`; a nave passa por
  cima no fim).
- Playtest de 2026-12-08 ("fácil demais"): Grutas e Templo sem tropas extras e com metade dos itens soltos
  (`pickup_interval 1,8`); as Grutas perderam o reforço e o 2º tanque do mapa e ganharam hordas mais pesadas no
  Soldado/Veterano (pressão 1,3/1,55) e matriarcas pelas tocas; a Travessia ganhou hordas de 2 grupos a cada ~9 s
  desde os 30 s, matriarcas pelo norte e pelo sul e o transporte com blindagem menor (`bite_k 0,5`).
- **Sacos de areia** (`settings.sandbags`; estreiam nas Grutas desde o playtest de 2026-12-12 e valem no Templo, no
  Desembarque e no Coração): tecla própria (R / ponto e vírgula / Y no controle).
  O comandante monta uma linha de 3 casas de muro fraco (24 PV) uma casa à frente, perpendicular ao olhar (diagonal
  no olhar diagonal). Leva 1,2 s parado (andar cancela; não atira enquanto monta); não monta em casa ocupada nem com
  inseto acordado a 1,5 casa. 2 kits no início, até 3, um volta a cada 30 s; no máximo 9 casas por comandante (o
  conjunto mais antigo se desfaz). Insetos roem como muro (matriarca ×3). Ícones de kit no painel do jogador.
- Hordas em mapas quase todos de rocha: `_edge_spawn_point` sorteia só entre as casas de borda caminháveis (as
  "tocas"), senão ~1 horda em 5 não achava lugar.
- Rede: protocolo 7 (comando com 11 bytes: contador de sacos; snapshot com dono/ordem do tanque, sentinela
  acordada, kits e montagem do comandante; eventos `sandbag` e `web`; queda da teia pelo evento `wall`).
- Playtest de 2026-12-11:
  - **Grutas:** o mapa tinha gargalos de 1 casa (cristais `^` no meio de corredores de 2 e uma quina diagonal) que
    deixavam 2/3 do mapa, inclusive o coração, fora do alcance do tanque. Os cristais foram para a parede e o
    tanque alcança 294 de 295 blocos. Na volta de teste (`-- --test --probe-follow=md`: sem inimigos, o comandante
    dá a volta no mapa com pelotão e tanque em Seguir), o tanque desistia 12 vezes e passou a 0, e nenhum soldado
    em Seguir fica para trás.
  - **Templo, "super simples mesmo no Soldado":** depois do alarme o templo se defende. O **teto desaba**
    (`settings.collapse.from_col`, `Bal.COLLAPSE`): uma pedra a cada ~1,2 s cai perto de quem está dentro do
    templo, com sombra e anel de aviso de 1,25 s, 2 de dano em humanos e 5 em insetos; soldados fogem do anel.
    As **sentinelas brotam de novo** (`settings.sentinel_regrow`, `Bal.SENTINEL_REGROW`): a cada ~12 s, uma
    sentinela morta volta acordada num nicho vazio longe dos humanos (150 px). A pressão sobe para
    0,8 / 1,2 / 1,5 e a calmaria das ondas cai para 7 s.
  - **Sacos de areia no controle:** o painel do jogador mostra o botão ao lado dos kits (**Y** amarelo com
    controle ligado, senão R ou ;). Aos 5 s de missão aparece o aviso "SACOS DE AREIA: R (P1), ; (P2) OU Y NO
    CONTROLE", e a calmaria repete as teclas. O texto do treinamento ainda dizia "LB (ou X / Y)" para as ordens,
    mas o Y é dos sacos desde 2026-12-08; corrigido.
  - Rede: protocolo 8 (pedra do teto no snapshot das granadas, bit 4; treinamento).

### 4.6.1 Campanha

**Desembarque na Praia Ferrugem (M10, `mf`).** Plano e planta em `docs/ideias/FASE_DESEMBARQUE.md`. Mecânicas:
- tile `o` (`Grid.WATER`): ninguém anda, tiro e cuspe passam; o chão desenha mar, espuma e areia molhada;
- `settings.bug_difficulty = "dificil"`: insetos sempre com as regras do Veterano; tropas e lanchas seguem a
  dificuldade escolhida;
- `settings.landings` (por dificuldade):
  - `first` soldados em 2 lanchas no começo;
  - enquanto houver poleiro de pé, uma lancha de `beach_size` (3) a cada `beach_interval` s (7/8/9), sem gastar o
    navio (playtest de 2026-12-12: "mais fluxo de soldados, constante, até matar os poleiros");
  - com os poleiros no chão, `size` a cada `interval` s tirados da `reserve` do navio (rodapé: NAVIO: N), com o
    aviso "PRAIA LIMPA";
  - um tanque a cada `tank_every` s para quem está sem. Sem tropa em campo, o
  comandante renasce tirando 1 do navio; a derrota só vem com o navio vazio. Lancha = `Vehicle` "boat" (entra pela
  borda esquerda, baixa a rampa na areia); quem pousa longe do comandante vem em Atacar;
- **arqueira** (`Bal.ARCHER`): fixa, rajada de 3 cuspes mirados à frente de quem corre, com brilho de aviso de 0,4 s;
  linha livre obrigatória (rocha, muros, portões e ouriços param o cuspe);
- **poleiro** `P` (`Bal.PERCH`): 2 arqueiras; enquanto de pé repõe a morta em 12 s; derrubá-lo leva as dele;
- **cobertura** (`Unit.armor`): bala e chamas fazem 50% na arqueira, 30% no poleiro e 10% na casamata; granada,
  canhão, plasma, bomba e pedra fazem dano cheio;
- **pressão da praia** (`settings.beach_pressure`): hordas × (0,5 + 0,8 × poleiros de pé / total);
- **bandeira** `B`: um relé (parado em cima até fincar); fincada, o pouso passa para ela e as lanchas viram tropa
  caindo do céu ali;
- objetivo `demolish`: derrubar a casamata `Q` (`Bal.BUNKER`, 400 PV, não solta insetos);
- ouriço: muro `=` solto no tema `beach` desenhado como vigas cruzadas (cobertura contra o cuspe).
- Rede: protocolo 9 (arqueira com aviso, poleiro, casamata, lancha, reserva do navio).
- Sonda (`--probe-assault=mf`, 2 sementes, 2026-12-12):
  - antes do fluxo constante: o bot derrubava os 4 poleiros do penhasco em ~2 min e perdia por volta dos 185 s;
  - depois: derruba os 6 em 2,5 a 6,5 min e aguenta de 280 a 479 s nas três dificuldades;
  - ainda perde, porque não usa sacos, não finca a bandeira e não vai na casamata.
- Arte (2026-12-12, "a arqueira parece um meme"): arqueira, poleiro, casamata e lancha saíram do Codex com a folha da
  sentinela, dos ninhos e dos veículos como referência de estilo (`art_src/codex/<nome>/`); a arqueira é da mesma
  espécie da sentinela, magra, com bulbo de veneno e um "cano" na cabeça que brilha no aviso. As arqueiras ficam de
  guarda NA FRENTE do poleiro (em cima dele viravam um borrão). A bandeira continua desenhada por código.

**O Cristal do Reator (M11, `mg`) e os mapas com rolagem.** Plano em `docs/ideias/MAPAS_COM_ROLAGEM.md` e
`docs/ideias/FASE_G_CRISTAL_DO_REATOR.md`. Primeira versão, 2026-12-12:
- **Mapa de qualquer tamanho:** a grade, os hashes e o chão saem do mapa (`world.map_w/map_h`). O `validate` aceita
  mapas maiores que 40×20, nunca menores.
- **Câmera:** o palco desenha o mundo deslocado (`Stage.set_camera`). Segue o centro dos comandantes deste PC (em
  rede, o próprio), presa às bordas do mapa. Ainda sem zoom.
- **Trava do co-op local** (`world.leash`): ninguém sai da tela compartilhada; só o passo para fora é barrado.
- **Névoa** (`settings.fog`, `reveal`): três estados. Nunca vista = preta; já vista = escurecida e sem insetos; à
  vista = normal.
  - Visão: comandante 10 casas, tanque 8, soldado 6 (`Bal.FOG`), sem bloqueio por parede por enquanto.
  - O desenho (`FogLayer`) calcula a própria visão, inclusive no cliente de rede. A simulação tem a dela
    (`world.seen`), e ninho em casa nunca vista dorme.
- **HUD:** minimapa no canto de baixo à direita (terreno visto, tela atual, comandantes, cristal e reator) e uma seta
  na borda para o objetivo fora da tela.
- **Objetivo `reactor`:** pegar o `K`, entregar a até 48 px do `G` e segurar a contagem (`objective.time`, 120 s).
  - O reator (300 PV, `settings.reactor_hp`) só vira alvo dos insetos depois da entrega.
  - Hordas em três etapas: a busca, `after_crystal` e `siege`. O `spot_share` do cerco é por dificuldade
    (Recruta 0,25, Soldado 0,4, Veterano 0,75 das hordas saindo de tocas coladas na muralha), com matriarcas
    também ali.
  - Rede: protocolo 10, com a contagem no snapshot.
- **Sonda do cerco** (`--probe-siege=mg`, 2 sementes, ninhos limpos):
  - Recruta: vence com 81% da base tomada, ou perde aos 101 s.
  - Soldado: vence com 96% da base tomada, ou perde aos 101 s.
  - Veterano: perde por volta dos 40 s.
  - Desempenho: 100+ FPS no pior momento do cerco, com 200 insetos.

Linha de Trincheiras (M4): enxame contínuo por norte, leste e oeste desde os 10 s (2 grupos por onda, crescendo);
sem ninhos, 3 grupos e mais rápido. Cota de 650 abates (× taxa de spawn da dificuldade). Recruta com pressão 0,7.
As **metralhadoras de ponto não miram ninhos** (só insetos): os ninhos têm de ser destruídos por soldados e jogadores.

Posto Avançado Eco (M3): quando o último ninho cai, **a colmeia se enfurece** (`hordes.after_nests`): hordas
contínuas, 2 grupos por onda por bordas sorteadas, crescendo até a evacuação. Sem isso, com os ninhos limpos e
muito mérito e soldados, o resto da defesa ficava fácil (playtest de 2026-11-23).

| # | Missão | Tipo | Destaque |
|---|---|---|---|
| 1 | Queda Quente | eliminate | tutorial de fato; hordas pelo leste/norte enquanto houver ninhos |
| 2 | Brejo das Rainhas | nests | brejo (`swamp`), 5 ninhos ao lado de 7 canteiros, flores abrem no dobro do tempo (`bloom_rate 0.5`), ácido que bloqueia passos mas não tiros; a primeira luta séria contra matriarcas |
| 3 | Sinal Perdido | switches | cânion, 3 ninhos, hordas por todos os lados |
| 4 | Posto Avançado Eco | survive 210 s | dois anéis (sacos de areia + muralha), hordas a partir de 40 s |
| 5 | Travessia Rubra | escort | o gerador do Posto Eco vai de transporte pelo cânion até as Trincheiras; 3 barricadas, 4 ninhos, hordas pelo norte e pelo sul |
| 6 | Linha de Trincheiras | hold 400 abates | duas trincheiras com metralhadoras de ponto, hordas pelo norte e pelos flancos |
| 7 | Grutas de Vidro | retrieve (coração) | caverna (`cave`) em labirinto: corredores de 2 casas para o tanque e vãos de 1 só para a infantaria, 15 teias que voltam a crescer, coração com 4 entradas; começa com um tanque em Seguir; estreia dos sacos de areia; nada nasce perto do pouso (sem emboscadas): até o cristal só os ninhos, e com ele na mão as hordas e as matriarcas sobem pela toca de baixo (playtest de 2026-12-12) |
| 8 | Fortaleza Bastião | survive 240 s | muralhas concêntricas, portões desalinhados, fosso de ácido, 8 metralhadoras; faixa larga fora da muralha e enxame quase contínuo (grupos de 2–3 a cada ~2 s, crescendo +42%/min) |
| 9 | Templo das Sentinelas | retrieve (altar) | noite (`night`), templo (`temple`) com 12 sentinelas dormindo, salão fechado por 5 teias, cristal no altar; o alarme traz ondas com calmaria, o teto desabando em quem fica dentro e sentinelas brotando de novo; sacos de areia liberados; espera de 45 s pela nave na extração |
| 10 | Desembarque na Praia Ferrugem | demolish | praia (`beach`, mar `o`) em manhã nublada (`overcast`); difícil por padrão (insetos sempre do Veterano, a dificuldade escolhida só muda o apoio); lanchas trazem o desembarque e reforço da reserva do navio, e um tanque de tempos em tempos; 6 poleiros com 2 arqueiras cada (a "pressão da praia" cai a cada poleiro); bandeira que leva a cabeça de praia ao planalto; casamata da colmeia que só cai com explosivos. Ver abaixo |
| 11 | O Cristal do Reator | reactor | **primeiro mapa com rolagem** (80×40): base em 3 anéis de muro com portões de 2 casas na primeira tela, névoa (só a base começa vista; ninho no escuro dorme), 8 ninhos no caminho, cristal num altar no canto oposto com sentinelas; entregar o cristal ao reator liga 2 min de cerco no ritmo do Bastião. Ver abaixo |
| 12 | Coração da Colmeia | retrieve | final: interior da colmeia (chão de caverna tingido de roxo-carne, com trepadeiras; era piso metálico), cristal e extração (sacos de areia valem aqui também) |

Os mapas das defesas (Posto Eco, Trincheiras, Fortaleza) são gerados por `tools/build_maps.py`. Brejo e Travessia
saíram de `docs/ideias/NOVAS_FASES.md` (2026-12-08). A ordem de `Missions.LIST` é a da campanha; o progresso salvo
usa o **id** da missão (`Game.completed`, `Game.unlocked_ids`, formato 2): saves antigos (índice na ordem de 6) são
convertidos, e uma missão nova no meio abre sozinha para quem já concluiu a anterior.

Sonda da Travessia (bot que acompanha o transporte com o pelotão em SEGUIR, 3 sementes): Recruta vence as 3 (gerador
96%); Soldado perde com 63–92% do caminho; Veterano com 38–50%. O bot não usa granadas nas barricadas nem a barra de
apoio.

Sonda das fases de cristal (`-- --test --probe-retrieve=md,me`; bot com o pelotão e o tanque em SEGUIR, granadas nas
sentinelas dormindo, barra de apoio e sacos na extração; 3 sementes, 2026-12-08): Templo no Soldado vence as 3
(80–144 s, 5–15 tropas perdidas); Grutas no Recruta vence 1 de 3 e no Soldado perde as 3 (258–295 s). O mesmo bot
perde a M6 no Recruta e no Soldado (~100–130 s): ele é fraco em missões com coração, então a régua das Grutas é o
playtest. Depois da sonda, as hordas das Grutas ficaram 10% mais leves.

### 4.7 Dificuldades
| | Recruta | Soldado | Veterano |
|---|---|---|---|
| Tropas iniciais | 11 | 9 | 8 |
| Velocidade dos insetos | ×0,95 | ×1,05 | ×1,1 |
| Taxa de spawn (ninhos, hordas, cota) | ×0,93 | ×1,15 | ×1,3 |
| Vida dos insetos | ×1,0 | ×1,0 | ×1,25 |
| Agressividade da IA (cuspe, bote, investida, morteiro, esquiva) | ×0,9 | ×1,1 | ×1,25 |

Recruta = o antigo Soldado ~7% mais fácil. Soldado ficou mais pressionado. Veterano mantido (playtest de 2026-11-11).

**Pressão por missão** (`settings.pressure` em `missions.gd`): multiplica a frequência das hordas desde o início, o
crescimento por minuto e o menor intervalo, por dificuldade. Fortaleza Bastião (M5): Soldado ×1,3, Veterano ×1,5,
Recruta sem mudança (playtest de 2026-11-20: a missão estava fácil nas duas dificuldades).

**Alívio por missão** (`settings.ease` em `missions.gd`): multiplica o ritmo de nascimento (ninhos, hordas,
matriarcas e cota de abates) e a escalada, e espaça as emboscadas, num nível de dificuldade. Missões 4, 5 e 6 no
Veterano: ×0,85 (playtest de 2026-12-07: "muito hard"). Na sonda (bot parado no gerador, 3 sementes), a M4 passou
de 46–51 s para 51–68 s de resistência e a M5 de 109–119 s para 127–139 s.

**Escala por jogador** (`Bal.PLAYER_SCALE`): cada comandante a mais soma 1× ao enxame (ninhos, hordas e cota de
abates) e ao limite de matriarcas vivas (3 por jogador) e à chance de matriarca nas hordas. Com 2 jogadores o enxame
é ×2; com 3, ×3. As tropas são do esquadrão e não multiplicam. O briefing mostra a escala quando há mais de 1
jogador.

---

## 5. Controles

Controles são presos ao aparelho real, na ordem em que conectaram, e refeitos ao ligar/desligar (`InputSetup`).
Sozinho no PC (local ou em rede) o jogador usa teclado e qualquer controle. Com mais gente: P1 = WASD, P2 = setas,
P3/P4 = controles; os controles que sobram vão para P1 e depois P2; se faltar controle para todos, o P1 pega o
primeiro. O briefing mostra quem ficou com o quê.
 (remapeáveis via `InputMap`, ações `pN_*`)

| Jogador | Mover | Fogo | Ordem | Granada | Travar mira | Apoio |
|---|---|---|---|---|---|---|
| P1 | W A S D | Espaço / J | Q / K | E / L | Shift esq. | 1 2 3 4 |
| P2 | Setas | Numpad 0 | Numpad 1 | Numpad 2 | Numpad 3 | Numpad 4–7 |
| P3 | Controle 1 (analógico) | A / RT | LB (ou X) | RB (ou B) | LT | direcional ↑ → ↓ ← |
| P4 | Controle 2 (analógico) | A / RT | LB (ou X) | RB (ou B) | LT | direcional ↑ → ↓ ← |

Sacos de areia (só nas missões que os liberam): **R** ou **I** (P1), **Numpad 8** ou **ponto e vírgula** (P2), **Y** no
controle (o Y deixou de ser atalho de ordem).

Nos menus, o analógico/direcional navega, **A** confirma e **B** volta. Com 1 jogador, o controle 1 também comanda o P1. F1–F4 escolhem a ordem direto (1–4 são a barra de apoio). Esc/Start pausa.

---

## 6. Direção de arte (Fase 1)

**Estilo**: pixel art de PC do fim dos anos 90, vista 3/4 de cima, cores quentes e saturadas,
contorno escuro de 1 px nas unidades, sombras projetadas para baixo-direita, sem anti-aliasing.

**Paleta-guia**
- Deserto: areia amarelo-alaranjada (#E8B860, #D9A24A, #C98C3A) com granulado pontilhado.
- Platôs: topo cinza-amarronzado (#8C7E6E, #A39582); paredão laranja-marrom em "escamas" (#B9773A, #8E5427).
- Território alienígena: veias e trepadeiras **roxas** (#6B3A8C, #8E4FB0), casulos **rosa-magenta** (#E05AC8).
- Humanos: farda **verde-oliva** (#4E6B2E, #6C8A3C), colete verde-escuro, botas cor de areia, pele variada.
- Aracnídeos: quitina **bege/areia** (#E8D2A6, #C9A97A, #8A6A44) com olhos e juntas rosa-magenta.
- Interface: metal cinza-azulado com rebites, texto branco/amarelo, faixas por jogador.

**Legibilidade**: o jogador acha o próprio comandante em menos de 1 s (marcador colorido + braçadeira).

---

## 7. Lista de assets (contrato com o código)

Todos os PNG com fundo **transparente** (a IA gera sobre magenta #FF00FF e o pipeline remove).
Tamanhos são o tamanho final no jogo (o pipeline reduz e quantiza a paleta).

| Arquivo | Conteúdo | Frames | Tamanho final por frame |
|---|---|---|---|
| `soldier.png` | soldado, 5 direções (S, SE, E, NE, N) × 4 passos de caminhada; W/SW/NW = espelho | 20 | 32×40 |
| `commander.png` | igual ao soldado + braçadeira/insígnia colorida (tingida por jogador) | 20 | 32×40 |
| `bug.png` | aracnídeo visto de cima, olhando para a **direita**: 4 passos + bote (2) + morte (2) | 8 | 42×42 |
| `larva.png` | filhote, de cima, direita | 2 | 20×20 |
| `mother.png` | matriarca inchada, de cima, direita, pulsando | 2 | 72×72 |
| `nest.png` | ninho/monte orgânico, 3/4, pulsando | 2 | 56×48 |
| `heart.png` | coração da colmeia (ninho gigante) | 2 | 96×80 |
| `flower.png` | broto fechado + flor aberta (rosa/roxa) | 2 | 20×20 |
| `pickups.png` | reforço, ataque aéreo, blindado, lança-chamas, plasma, granadas | 6 | 37×37 |
| `buggy.png` | buggy militar aberto, de cima, direita | 1 | 64×40 |
| `dropship.png` | nave de transporte, de cima, direita | 1 | 112×72 |
| `robot.png` | robô/tanque de apoio, de cima: base + torre | 2 | 48×48 |
| `ground_sand.png` | textura de areia **sem emenda** | 1 | 256×256 |
| `rock_top.png` | topo de platô **sem emenda** | 1 | 128×128 |
| `cliff.png` | paredão de rocha em escamas, faixa horizontal sem emenda | 1 | 128×32 |
| `creep.png` | decalques de trepadeira roxa e casulos rosa | 4 | 64×64 |
| `title_bg.png` | arte-chave do menu, 16:9, sem texto | 1 | 1280×720 |
| `sentinel.png` | sentinela de cima, olhando para a direita: dormente, acordada | 2 | 56×56 |
| `altar.png` | altar em 3/4: com o cristal, vazio | 2 | 48×64 |
| `crystal_cluster.png` | aglomerado de cristal em 3/4 (decoração do `^` na caverna e no templo) | 3 | 32×40 |
| `web.png` | teia orbital rente ao chão (fios finos suavizados, véu, orvalho, sombra suave): colunas = inteira, rasgada, em farrapos; linhas = 3 variações (cada casa usa uma) | 9 | 32×32 |
| `sandbags.png` | sacos de areia montados, mesmo layout de `walls.png` | — | 256×128 |
| `ground_cave.png`, `ground_cave_vein.png`, `rock_cave.png`, `cliff_cave.png` | chão, veios, topo de rocha e paredão da caverna | 1 | 256×256 / 128×32 |
| `ground_temple.png`, `ground_temple_vein.png`, `rock_temple.png`, `cliff_temple.png` | lajes, veias, blocos lavrados e friso do templo | 1 | 256×256 / 128×32 |
| `ui/sandbag_icon.png`, `ui/sandbag_kit.png` | ícone dos sacos (manual) e de cada kit (painel) | 1 | 64×64 / 16×16 |

Os assets das fases de cristal saem de `tools/build_cave_assets.py` (prompts do Codex em `art_src/codex/<asset>/`).

FX (tiros, faíscas, gosma, explosões, fumaça) e marcadores de UI ficam **procedurais** no código.

---

## 8. Arquitetura (Godot)

```
res://
  autoload/        Balance (números), Game (estado global), InputSetup (ações pN_*), Sfx (áudio), Art (atlas)
  scripts/sim/     Grid (tiles/colisão/linha de visão), FlowField (Dijkstra multi-fonte), SpatialHash, Missions (dados)
  scripts/world/   World (loop da missão), GroundRenderer (terreno 3/4), Fx (partículas/decalques), Projectiles
  scripts/actors/  Commander, Soldier, Robot, Bug (comum/filhote/matriarca), Nest, Flower, Pickup, Buggy, Dropship
  scripts/ui/      Main (máquina de estados), Menu, MissionSelect, Briefing, Hud, Pause, Result
  scenes/          main.tscn + cenas de UI
  assets/          sprites/, audio/, fonts/
  tools/           pipeline de sprites (Python), gerador de SFX
  tests/           testes headless da simulação
```

Princípios:
1. **Balanceamento só em `autoload/balance.gd`.** Nada de número mágico na lógica.
2. **Missões são dados** (`scripts/sim/missions.gd`, mapa ASCII 40×20). Nada de `if mission.id == ...`.
3. **Simulação sem física do Godot**: colisão círculo × grade e hash espacial (centenas de unidades a 60 Hz).
   Atores são `Node2D` leves; o `World` chama `tick(dt)` em ordem determinística.
4. **Visual desacoplado**: cada ator tem um nó `Visual` trocável (hoje `Sprite2D`; amanhã um `Node3D`
   num `SubViewport` ou sprite pré-renderizado), sem tocar na lógica.
5. **Arte por contrato de nomes** (§7). Sem o PNG, o jogo usa um placeholder procedural.

### Câmera
Tela fixa, como no original: o `GameRoot` fica em (0, 48) e mostra o mapa inteiro; o *screen shake* só desloca esse nó.
Para a Fase 2 (mapas maiores ou 3D), basta trocar por uma `Camera2D`/`Camera3D` ortográfica seguindo o centro dos
comandantes vivos — a simulação não depende da câmera.

---

## 9. Multiplayer em rede

**Modelo**: o host é autoritativo (o PC de quem hospeda roda a simulação). Clientes mandam só comandos e
recebem estado. Transporte ENet/UDP pela API de multiplayer do Godot (`autoload/net.gd`), porta 24565.

| Peça | Arquivo | O que faz |
|---|---|---|
| Comandos | `scripts/net/cmd_input.gd` | 8 bytes por quadro: número de sequência, direção (8 + parado), força, tiro, travar mira e **contadores** de granada/ordem (um pacote perdido não perde o aperto). Cada pacote leva os 4 últimos comandos |
| Fila no host | `Net.apply_remote` | o host aplica **um comando por quadro, na ordem**; fila vazia repete o último; fila longa descarta os velhos |
| Estado | `scripts/net/snapshot.gd` | 30×/s, não confiável: comandantes (com `ack` = último comando aplicado), entidades com `uid` (posição em meio pixel, ângulo em 1/256 de volta, vida 0–255), torretas, relés, gerador, cristal, poças, avisos, projéteis (com dono) e granadas. ~0,4 KB na Fortaleza com poucos insetos |
| Eventos | `World.record()` | som, partículas, decalques, mensagens, tremor e **muros** (`"wall"`: só quando o nível de vida muda ou o muro cai); lista confiável junto com cada snapshot |
| Réplica | `scripts/net/replica.gd` | o cliente monta a mesma missão com a mesma semente (mesmos `uid` iniciais), desenha no passado interpolando entre snapshots e dispara os eventos no quadro certo. A folga (83–267 ms) se ajusta à variação medida de chegada |
| Previsão | `scripts/net/predictor.gd` | o **próprio** comandante anda e atira na hora no cliente (mesma regra de movimento do host, `Commander.step_move`); a cada snapshot volta à posição do host e refaz os comandos ainda não aplicados; a diferença some em ~0,1 s. Os tiros dele (som, clarão, balas) são locais; as balas do host com dono = ele não são desenhadas |
| Tabela de rede | `scripts/ui/net_table.gd` | segurar **Tab** (ou View/Back): jogadores, host, ping (ping próprio a cada 0,5 s) e perda (ENet; no WebRTC, pings sem resposta); no cliente, folga de desenho, variação, estados perdidos e correção da previsão |
| Lobby | `scripts/ui/main.gd` | hospedar/entrar por IP **ou online por código de sala**, slots P1–P4, host escolhe missão e dificuldade; resultado e "próxima missão" decididos pelo host |
| Online | `scripts/net/room_client.gd` | WebRTC (`WebRTCMultiplayerPeer`, extensão webrtc-native): o servidor de salas (`server/worker`, Cloudflare Worker + Durable Object) dá o código e repassa offer/answer/candidatos por WebSocket; servidores ICE de `GET /ice` (STUN e TURN da Cloudflare, credencial de 24 h). Canais extras do WebRTC = os `transfer_channel` das @rpc (`Net.RTC_CHANNELS`); perda medida pelos pings |

**ENet**: o descarte automático de pacotes não confiáveis quando o ping oscila vem desligado
(`throttle_configure(5000, 32, 0)`), senão os snapshots somem numa VPN.

**Simulador**: `-- --net-lag=MS --net-jitter=MS --net-loss=0.03` numa instância simula rede ruim (metade do atraso
na saída, metade na chegada; perda só em pacotes não confiáveis). `-- --nettable` deixa a tabela aberta.

**Versão**: ao conectar, o cliente manda `Net.version` (protocolo + impressão digital de `Missions.LIST`); o host
recusa versões diferentes com uma mensagem, porque o cliente monta o mapa com o próprio `missions.gd` (com mapas
diferentes, muros e unidades não batem). `-- --net-port=N` e `-- --net-version=X` servem para testar.

Regras: a simulação nunca chama `Sfx`, `Fx`, decalques ou o HUD direto — usa `world.sfx()`, `world.fx.*`,
`world.decal_layer.*`, `world.toast()` e `world.shake()`, que gravam o evento. Jogador que cai sai de campo sem
custar tropa; o pelotão dele passa para o P1. Em rede a partida não pausa.

**Fases**: 0 (eventos, comandos, estado, réplica — feito, validado por `--loopback` e testes) ·
1 (LAN — feito, validado com 2 instâncias) · 2 (previsão do próprio comandante, fila de comandos, muros por
evento, folga adaptativa, tabela de ping — feito; falta reconexão e compressão por diferença) ·
3 (internet sem VPN por **código de sala** — feito: primeiro com o noray, depois trocado por WebRTC com o servidor de
salas na Cloudflare, grátis e já publicado; conexão direta ou relay TURN, testados de ponta a ponta).

---

## 10. Visual: luz, sombra e pós-processamento

Referência de técnica: jogos 2D de pixel art com luz dinâmica (ambiente frio por hora do dia, luzes quentes locais,
sombras longas, brilho). Só a técnica — a arte continua original (§1). Tudo aqui é aparência: lê o estado da
simulação e os eventos de efeito, nunca escreve neles e não usa `world.rng`; por isso vale igual no host e no cliente
e não entra nos snapshots. O teste `_test_visuals` confere que ligar a parte visual não muda a simulação.

| Peça | Arquivo | O que faz |
|---|---|---|
| Palco | `scripts/world/stage.gd` | O mundo é desenhado num `SubViewport` fixo de 1280×640 e composto na tela por `shaders/composite.gdshader` (ampliação nítida, brilho, cor, vinheta). O HUD fica fora, na resolução da janela |
| Clima | `scripts/world/ambience.gd` | Predefinições por hora do dia: luz ambiente, sol, sombras, postes, saturação do chão e cor final. A missão escolhe com `ambience = "..."`. A campanha é um dia: Queda Quente e Brejo das Rainhas amanhecer (`dawn`) · Sinal Perdido meio-dia (`noon`) · Posto Eco e Travessia Rubra tarde (`afternoon`) · Trincheiras céu encoberto de poeira (`storm`, sem névoa nem rajadas: atrapalhavam a leitura) · Grutas sem sol (`cave`: lanternas, ácido, ninhos e cristais) · Fortaleza entardecer (`dusk`) · Templo à noite (`night`, lua fria e vaga-lumes) · Coração interior escuro (`hive`) |
| Gosma | `Fx.hit`, `Fx.goo` | Tiro que acerta um inseto solta um estalo e poucas gotas no sentido do tiro (2 no filhote, 3 na aranha, 7 e maiores na matriarca); as gotas saltam, caem e deixam um respingo que some. De propósito discreto, para não poluir com dezenas de aranhas levando tiro. Luz própria, sem halo |
| Luz | `scripts/world/lighting.gd` | `CanvasModulate` (ambiente) + `DirectionalLight2D` (sol) + luzes pontuais: fixas (gerador, postes nos cantos dos muros, portões, ácido, ninhos, relés), seguidoras (plasma, chamas, pickups, poças) e clarões (tiros, explosões), que nascem das chamadas de `Fx` |
| Relevo | `tools/build_normals.py`, `Art.lit()` | Mapa de relevo (normal map) por sprite, gerado da silhueta e do brilho; o do terreno sai do brilho da textura em tempo de carga. Desenhos sem relevo usam `Art.flat_material()` para receber a mesma luz que o chão |
| Sombra | `scripts/world/shadows.gd` | Silhuetas inclinadas das unidades e prismas dos muros/rochas na direção do sol, num `CanvasGroup` (sombras sobrepostas não escurecem em dobro). O chão sai em duas imagens (base e platôs) e as sombras ficam entre elas |
| Muros | `tools/build_structures.py`, `Prop._draw_wall` | Topo (deslocado 18 px) + face frontal, texturas procedurais com relevo, amostradas pela posição no mundo |
| Estruturas 3D | `tools/build_props.py`, `tools/blender/props_scene.py` | Gerador, metralhadora de ponto (base + arma que gira) e relé modelados por código no Blender e renderizados na mesma projeção dos muros, em três passes: cor, normais e máscara de luz própria. Viram `<nome>.png`, `<nome>_n.png` e `<nome>_e.png` (somado por cima, sem sofrer com a escuridão) |
| Atmosfera | `scripts/world/atmosphere.gd`, `shaders/clouds.gdshader`, `shaders/fog.gdshader` | Por clima: sombras de nuvens passando (multiplicam o que está embaixo), poeira/névoa em duas camadas que andam com o vento, rajadas de areia na tempestade, partículas soltas (poeira de dia, vaga-lumes ao entardecer, esporos na colmeia) e esporos subindo dos ninhos vivos. Ao meio-dia a imagem ondula de leve (ar quente). As flores balançam |
| Impacto | `Fx`, `Stage.add_shock`, `Stage.add_hurt` | Explosão: anel de luz, torrões de terra, faíscas em risco que caem, fumaça macia que cresce e recebe a luz do cenário e uma onda de choque que distorce a tela em volta (até 4 ao mesmo tempo). Tiro: clarão em cone na boca da arma e cápsula de latão ejetada. Quando o comandante do jogador perde vida, a borda da tela pulsa em vermelho e as cores se separam por um instante (lido do estado, sem mexer na simulação) |
| Dunas | `GroundBuilder.add_dunes` | Ondulação larga somada ao relevo fino da areia: faixas suaves de luz e sombra com o sol baixo |
| Brilho | `Stage` | Itens emissivos (tiros, partículas de fogo, lâmpadas, ácido) usam material sem luz e a camada de visibilidade 2; um segundo viewport desenha só eles em meia resolução, dois passes de desfoque e a composição somam o halo |

**Qualidade** (menu → GRÁFICOS, ou `--gfx=`): `alto` = tudo; `médio` = menos clarões e luzes seguidoras;
`baixo` = sem luzes dinâmicas, sem brilho e sombras simples (para aparelhos fracos).

**Limite do motor**: 16 luzes por item desenhado. Por isso o chão é cortado em blocos de 128 px e os clarões
próximos do mesmo tipo se fundem num só.

**Custo medido** (RTX 4060 de notebook, Fortaleza Bastião, sem V-Sync): ~3,6 ms por quadro no alto contra ~2,7 ms
antes da reforma. O renderizador continua o Compatibility (não foi preciso trocar para ter brilho).

**Etapas**: 0 base técnica, 1 missão-piloto (Fortaleza Bastião ao entardecer), 2 clima e luz em todas as
missões, 3 estruturas em 3D (Blender) e relevo de dunas, 4 atmosfera e 5 impacto — feitas. Comparação em `docs/shots/before` e `docs/shots/after`
(`-- --shot-all=PASTA` tira as seis numa janela só).

---

## 11. Estado atual (2026-11-12) e próximos passos

**Feito**: 5 missões do MVP portadas (limpar, ninhos, relés, defesa do posto, coração + cristal); co-op local até 4
(teclado WASD, setas, 2 controles); 4 ordens; IA melhorada (§4.3); flor → matriarca, filhotes, emboscadas, bandos nos
ninhos; 6 pickups com buggies, nave e robô; muros/portões destrutíveis; méritos e *continue*; menu, seleção, briefing,
pausa e resultado; som sintetizado; arte original gerada pelo Codex e processada por `tools/process_art.py`.
Testes headless: 32 verificações. Simulação: 0,4–1,5 ms/frame por missão; ~11 ms/frame no estresse com
200 insetos vivos amontoados. Frame renderizado no pior caso (`--stress`): ~13 ms (física 8,9 + render 4,3).
Revisão externa do Codex (gpt-6-sol) aplicada: cuspe barrado por muros/portões, relé exige ficar parado,
Defender/Seguir contornam obstáculos por BFS, soldado não atira através de aliado, reforço não se perde no limite
de 50 em campo, percepção dos insetos escalonada, decalques em blocos, campos de fluxo sob demanda.
Pendente da revisão: desacoplar o visual (estado → adaptador 2D/3D) — entra na Fase 2.

**Próximos passos sugeridos**
1. Playtest com teclado e controle; ajustar `bal.gd` (missões 1 e 2 estão fáceis para bots com 2 jogadores).
2. Missões 6–9 no estilo do original: hangar interno, corredores com insetos de duto, caverna, câmara do cristal (proteger objeto).
3. Canhões fixos ocupáveis e cota de abates na defesa; terminais que abrem portas.
4. Animação de tiro do soldado e de morte (folhas novas no Codex), sombra de nave, partículas de areia.
5. Fonte pixel com acentos (ex.: Silkscreen, OFL) e vozes/efeitos gravados.
6. Reforma visual (§10): etapas 2 a 5; depois parallax e unidades 3D num `SubViewport` mantendo o mesmo
   `tick`/`sync_visual`.
