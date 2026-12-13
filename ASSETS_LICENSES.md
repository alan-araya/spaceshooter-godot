# Licenças dos assets

| Asset | Origem | Licença / observação |
|---|---|---|
| `assets/sprites/*.png` (soldado, aracnídeo, filhote, matriarca, flor, ninho, coração, pickups, buggy, nave, robô, terreno, arte do menu) | Gerados por IA (Codex / gpt-image) a partir de prompts originais em `docs/GDD.md` §7; imagens-fonte em `art_src/codex/`; reduzidos por `tools/process_art.py` | Criação própria do projeto. Nenhum asset do jogo original foi usado como entrada. |
| `icon.png`, `icon.ico` (ícone do jogo, da janela e do .exe) | Gerado por IA (Codex / gpt-image) a partir de prompt original; fonte em `art_src/codex/icon/`; recortado por `tools/process_art.py icon` | Criação própria do projeto. |
| `assets/sprites/*_n.png` (mapas de relevo) | Calculados dos próprios sprites por `tools/build_normals.py` | Criação própria. |
| `assets/sprites/walls*.png` (muros e portões) | Texturas procedurais geradas por `tools/build_structures.py` | Criação própria. |
| `assets/sprites/generator*.png`, `turret_base*.png`, `turret_gun*.png`, `relay*.png` | Modelados por código e renderizados no Blender por `tools/build_props.py` (cena em `tools/blender/props_scene.py`, renders em `art_src/blender/`) | Criação própria. Sem modelos de terceiros. |
| `assets/ui/tutorial_*.png` (ilustrações do manual de campo) | Gerados por IA (Codex / gpt-image) com os prompts em `art_src/codex/tutorial/`; reduzidos por `tools/process_art.py tutorial` | Criação própria do projeto. |
| `assets/ui/support_icons.png` (ícones da barra de apoio) | Gerados por IA (Codex / gpt-image) com prompt original; fonte em `art_src/codex/support_bar/`; recortados por `tools/process_art.py support_bar` e reduzidos no PhotoCraft (ArtCraft, `image.imageSize`) | Criação própria do projeto. |
| `assets/sprites/sentinel*.png`, `altar*.png`, `crystal_cluster*.png`, `ground_cave*.png`, `rock_cave.png`, `cliff_cave.png`, `ground_temple*.png`, `rock_temple.png`, `cliff_temple.png`, `assets/ui/sandbag_icon.png`, `sandbag_kit.png` (fases de cristal) | Gerados por IA (Codex / gpt-image) com prompts originais em `art_src/codex/{sentinel,altar,crystal,cave_terrain,temple_terrain,sandbag_icon}/`; processados por `tools/build_cave_assets.py` | Criação própria; nenhum asset do jogo original consultado. |
| `assets/sprites/web*.png`, `sandbags*.png` (teia e sacos de areia) | Procedurais, gerados por `tools/build_cave_assets.py` | Criação própria. |
| `assets/sprites/boat*.png`, `archer*.png`, `perch*.png`, `bunker*.png` (Desembarque na Praia Ferrugem) | Gerados por IA (Codex / gpt-image) com prompts originais em `art_src/codex/{boat,archer,perch,bunker}/prompt.md`, usando como referência de estilo folhas do próprio projeto (sentinela, ninhos, veículos); processados por `tools/build_landing_assets.py` | Criação própria; nenhum asset do jogo original consultado. |
| `assets/sprites/flag.png` (bandeira de avanço) | Desenhada por código em `tools/build_landing_assets.py` | Criação própria. |
| `docs/ideias/img/*.png` (plantas baixas das fases planejadas) | Desenhadas por `tools/render_plan.py` e `docs/ideias/img/render_plans_2.py` a partir dos mapas dos documentos e dos sprites do projeto | Criação própria. |
| Efeitos sonoros | Sintetizados em tempo de execução por `autoload/sfx.gd` | Criação própria. |
| `assets/audio/music_menu.wav` (música do menu) | Sintetizada por `tools/build_music.py` (fonte em `art_src/audio/music_menu_raw.wav`) e normalizada no SoundCraft (ArtCraft, `convert --normalize`) | Criação própria. Sem amostras de terceiros. |
| `addons/webrtc_native/` (WebRTC do modo online) | Extensão oficial [godotengine/webrtc-native](https://github.com/godotengine/webrtc-native) 1.2.2, só as DLLs de Windows x86_64 | MIT; inclui libdatachannel, libjuice (MPL-2.0), usrsctp, libsrtp, mbedtls e plog: licenças em `addons/webrtc_native/LICENSE.*`. |
| Fonte da interface | Fonte padrão do Godot (embutida no motor) | Licença do Godot (MIT) / Open Sans e Noto (OFL). |

Regra: todo asset de terceiros que entrar precisa de licença compatível (preferir CC0) e de uma linha aqui.
