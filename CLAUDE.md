# CLAUDE.md — Enxame 2199 (Godot 4.8, GDScript)

Leia `docs/GDD.md` antes de mudar regras, telas ou assets.

## Comandos
- Godot 4.8 stable: `D:\Godot Global\Godot_4.8_Engine\Godot_v4.8-stable_win64_console.exe` (editor:
  `Godot_v4.8-stable_win64.exe`, na mesma pasta; o MCP `godot` usa esse). O 4.8 beta3 não é mais usado.
- Depois de criar/renomear um script com `class_name`: `godot --headless --path . --import` (regera o cache de classes).
- Testes: `godot --headless --path . -- --test` (precisa terminar com `0 falhas`). Só alguns: `-- --test --only=webs,sentinels`
  (nomes de `_test_<nome>` em `tests/sim_tests.gd`).
- Screenshot de uma missão: `godot --path . -- --mission=4 --autostart --shot=<png> --shot-after=6 --quit-after-shot`
  (`--mission=N` é a posição na campanha de 12: 2 = Brejo das Rainhas, 5 = Travessia Rubra, 7 = Grutas de Vidro,
  9 = Templo das Sentinelas, 10 = Desembarque na Praia Ferrugem, 11 = O Cristal do Reator (mapa 80×40 com rolagem);
  nos testes use o id, `_idx("m3")`).
- Desempenho: os testes imprimem o perfil por seção do `World.update`; `-- --mission=1 --autostart --stress` mede um frame renderizado.
- Balanceamento das defesas: `-- --test --probe` (bot parado no gerador, 1 jogador, Soldado; `--probe-diff=dificil`,
  `--probe-players=3`, `--probe-seeds=3`; `--probe=mb` = escolta: o bot acompanha o transporte, `--probe-trace`
  imprime o comboio a cada 2 s) e
  `-- --test --timeline=m3` (estado da missão segundo a segundo). Fases de cristal: `-- --test --probe-retrieve=md,me`
  (bot vai ao coração/altar com o pelotão e o tanque em Seguir, volta com o cristal e monta sacos na extração;
  `--probe-diff`, `--probe-seeds`; imprime a linha do tempo a cada 15 s). Desembarque: `-- --test --probe-assault=mf`
  (bot derruba os poleiros com granadas, finca a bandeira e vai na casamata; barra de apoio). Seguir nas cavernas:
  `-- --test --probe-follow=md,me` (sem inimigos: mede soldado longe e tanque parado/desistindo).
  Templo desabando (screenshot): `-- --mission=9 --autostart --temple-demo=3`. Cerco do reator:
  `-- --test --probe-siege=mg` (cristal entregue, ninhos limpos, bot no anel interno; mede quanto da base as hordas
  tomam; `--probe-nests` deixa os ninhos) e, na tela, `-- --mission=11 --autostart --reactor-demo=2`.
- Mapas das defesas em camadas: `python -I tools/build_maps.py` (imprime os mapas para colar em missions.gd).
- Rede com 2 instâncias: host `-- --net-host --mission=3 --net-start-when=2 --net-log --quit-after=30` (pode ser
  `--headless`) e cliente `-- --net-join=127.0.0.1 --net-bot --net-log --quit-after=24`. `-- --loopback` = réplica sem rede.
  Rede ruim simulada: `--net-lag=120 --net-jitter=20 --net-loss=0.03` (no cliente); `--nettable` deixa a tabela de
  ping (Tab) aberta. O `--net-log` do cliente imprime rtt, folga, perda de estados e erro da previsão.
- Online (código de sala, WebRTC): servidor de salas na Cloudflare (`server/README.md`, já publicado). Host
  `-- --net-host-online --net-log` (imprime `NET room=CÓDIGO`), cliente `-- --net-join-code=CÓDIGO`;
  `--room-server=URL` troca o servidor, `--net-relay` (nos dois) força o relay TURN, `--net-menu` abre a tela de rede.
  Chaves da Cloudflare e do TURN nunca vão para o repositório: ficam nos segredos do Worker.
- Visual: `-- --gfx=alto|medio|baixo`, `-- --seed=N` (screenshot repetível), `-- --shot-all=PASTA --shot-after=8`
  (todas as missões numa janela só). `-- --fx-demo=SEG` dispara uma explosão ao lado do P1 e
  `-- --hurt-demo=SEG` o aviso de dano, para screenshot (só visual); `-- --support-demo=SEG` dá mérito e chama
  um esquadrão (barra de apoio em recarga). Relevo dos sprites:
  `python -I tools/build_normals.py` (rode depois de mudar um sprite). Muros: `python -I tools/build_structures.py`.
  Estruturas 3D (gerador, metralhadora, relé): `python -I tools/build_props.py` (roda o Blender sem janela;
  caminho na variável BLENDER). Depois de gerar PNG novo: `godot --headless --path . --import`.
  FPS: `godot --path . --disable-vsync --print-fps -- --mission=5 --autostart --seed=11 --quit-after=40 > fps.txt 2>&1`
  (sempre para arquivo: pelo pipe o número sai errado).
- Assets das fases de cristal (sentinela, altar, cristais, teia, sacos de areia, chão/rocha da caverna e do templo):
  `python -I tools/build_cave_assets.py [nomes]` (guia em `docs/ideias/ASSETS_FASES_D_E.md`). Desembarque (lancha,
  arqueira, poleiro e casamata do Codex em `art_src/codex/`; bandeira por código): `python -I tools/build_landing_assets.py`.
- Arte: `python -I tools/process_art.py [soldier|bug|mother|nest|terrain|support|title|tutorial|icon|support_bar|studio_logo|briefing]`
  (`briefing`: arte de cada missão, `art_src/codex/briefing/<id>.png` + `prompt_<id>.md` →
  `assets/ui/briefing/<id>.webp`; missão nova precisa da sua, o teste `_test_briefing_layout` cobra)
  (`support_bar`: ícones da barra de apoio; a redução final para 64 px é no PhotoCraft, veja a docstring)
  (`icon` gera `icon.png` e `icon.ico` na raiz).
- Build de Windows (.exe com o jogo embutido + DLL do WebRTC ao lado; tela cheia, ícone): `bash tools/build_windows.sh <pasta> [commit]`. Usa o preset
  `Windows Desktop` de `export_presets.cfg` (versionado; é o mesmo do Projeto → Exportar) e os modelos de exportação
  instalados. Tela cheia só no build via `window/size/mode.release=3`. Nunca copie o editor como executável.
- PDF de um documento: `python -I -X utf8 tools/build_pdf.py docs/DEVELOPMENT_JOURNEY.md` (usa o Chrome/Edge).
- Manual de campo: `-- --manual=N` abre na página N (screenshot). Menu ÁUDIO: `-- --audio-menu`. Telas do menu:
  `-- --screen=play|single|multi|options`; seleção de missões: `-- --select --unlockall`.
- Vídeos de intro (abertura `game` e carregamento das missões m1/me/mf/mg, `main.MISSION_INTROS`): quadros no Gemini
  (`art_src/intros/<nome>/prompt.md` → `panel_1..N.png`), vídeo no fal.ai (Seedance 2.5, 720p, ~US$ 0,47/s; a abertura
  é live-action ultra-realista de 30 s e usa recortes de desenho em `refs/` com papel e "não copie o estilo" no prompt,
  nunca os quadros pintados como keyframes; as missões são desenho animado de 10 s a partir dos quadros):
  `FAL_KEY=... python -I tools/fal_video.py art_src/intros/<nome>` (a chave só pela variável, nunca em arquivo), depois
  `python -I tools/build_intro_video.py <nome>` (SoundCraft normaliza, Movie Maker do Godot grava o .ogv; o Theora do
  ffmpeg 8.1 sai corrompido) → `assets/video/intro_<nome>.ogv`. `-- --mission=1 --autostart --intro` começa pelo
  vídeo da missão. A abertura (`intro_game.ogv`, MiniMax H3 de 15 s) só toca em CRÉDITOS (`-- --credits`,
  `--credits=watch` já toca); antes do menu vem o splash do estúdio (`scripts/ui/splash.gd`, logo em
  `assets/ui/studio_logo.png`, de `process_art.py studio_logo`), que `-- --no-intro` pula.
- Música do menu: `python -I tools/build_music.py` e depois o SoundCraft normaliza (comando na docstring) →
  `assets/audio/music_menu.wav`. Volumes por canal em `Game.volume` (Music, SFX, UI), aplicados por `Sfx.apply_volumes`.
- Treinamento (fase tutorial, `scripts/sim/tutorial.gd`, mapa `Missions.TUTORIAL`): `-- --tutorial`
  (`--tutorial-step=N` pula para o passo N), `-- --tutorial-offer` (pergunta de primeira vez). Passo novo = id em
  `Tutorial.STEPS` + `_enter`/`_check` + chaves `TUT_<ID>_TITLE/_TEXT/_KEYS`; o teste `_test_tutorial` percorre todos.

## Regras do projeto
1. **IP**: mecânicas do Triumph! WAR 2099 podem ser replicadas; sprites, sons, mapas, textos e nomes não.
   Nunca extrair nem traçar assets de `D:\Program Files\WAR2099v23`. Arte nova sai do Codex (prompts no GDD §7) ou de código.
2. **Balanceamento só em `scripts/core/bal.gd`.** Missões só em `scripts/sim/missions.gd` (dados + `validate`).
3. **Simulação sem física do Godot**: `Grid.move_circle`, `SpatialHash`, `FlowField`. Atores são `Node2D` com `tick(dt)`
   chamado pelo `World` e `sync_visual()` no fim do frame. Lógica não lê o visual.
4. Referências entre unidades podem apontar para nós já liberados: sempre `Unit.ok(x)` antes de usar.
5. GDScript: não use `:=` com valores Variant (dicionários `Bal.*`, elementos de Array, parâmetros sem tipo) — dá erro de
   inferência. Declare o tipo (`var x: float = Bal.BUG.speed`).
6. Mudou mecânica? Acrescente um caso em `tests/sim_tests.gd`. Mudou visual? Tire screenshot e olhe.
7. Texto de UI: nunca escrito no código. Toda frase é uma chave em `i18n/strings.csv` (coluna `pt_BR` é a fonte)
   e aparece com `L.t("CHAVE", {valor = x})`. Avisos em rede: `world.toast("CHAVE", cor, {valores})` (cada máquina
   traduz). O teste `_test_i18n_keys` acusa chave sem texto. Plano completo em `docs/I18N_PLAN.md`.
   Idioma: `Game.set_language`, `-- --lang=ja`. Coluna vazia no CSV = cai no pt-BR.
8. Campos de fluxo (Dijkstra em GDScript) são o custo dominante: um campo a cada 4 quadros, pulando os sem uso.
   Não volte a recalcular todo frame.
10. Rede: a simulação só produz efeitos via `world.sfx()`, `world.fx.*`, `world.decal_layer.*`, `world.toast()`,
   `world.shake()` (gravam eventos para os clientes). Entidade nova com estado visível = campo novo em
   `Snapshot.encode/decode` + `Replica._create/_apply_ent`, senão o cliente não vê. O teste de loopback pega isso.
11. Visual (GDD §10): luz, sombra, partículas e pós só LEEM o estado — nunca escrevem na simulação nem usam
   `world.rng` (`Fx` tem o próprio `rnd`; os testes `_test_visuals` e `_test_effects_keep_sim` comparam a simulação
   com e sem a parte visual). Emissivo = `Art.unshaded()` +
   `visibility_layer = Stage.LAYER_BOTH` no nó e nos pais. Desenho sem mapa de relevo = `Art.flat_material()`,
   senão fica mais claro que o chão. Máximo de 16 luzes por item: clarão novo passa por `world.lights.flash()`.
   Clima de missão só em `scripts/world/ambience.gd`.
9. Geração de imagem no Codex: rode as chamadas em SEQUÊNCIA (em paralelo o WSL quebra). Fundo magenta; o
   `process_art.py` remove só o magenta ligado às bordas (sprites têm rosa/roxo por dentro).
12. **Fase nova = planta baixa.** Sempre que planejar uma fase (documento em `docs/ideias/`), desenhe o mapa num
   bloco ` ```mapa ` (20 linhas × 40, ou maior em mapa com rolagem; legenda de `missions.gd`) e as anotações num bloco ` ```planta ` (JSON: título,
   pontos numerados, zonas, rotas, hordas; formato no topo de `tools/render_plan.py`), gere a planta baixa com
   `python -I tools/render_plan.py <doc.md>` (→ `docs/ideias/img/<saida>.png`), olhe a imagem e coloque-a no
   documento. Confira que o tanque alcança os alvos (trechos de 2 casas; o teste `_test_tank_map_coverage`). Mapas
   com rolagem marcam os enquadramentos da câmera no campo `telas` (plano em `docs/ideias/MAPAS_COM_ROLAGEM.md`).
