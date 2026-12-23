extends Node
## MAIN — máquina de estados: menu → missões → briefing → jogo ↔ pausa → resultado,
## e o fluxo em rede: menu de rede → lobby → jogo (host simula / cliente desenha a réplica).
## Simulação em passo fixo de 60 Hz (_physics_process).
## Argumentos de depuração (depois de "--"):
##   --mission=N --players=N --difficulty=facil|normal|dificil --autostart --unlockall
##   --gfx=alto|medio|baixo   qualidade gráfica só nesta execução
##   --lang=pt_BR|en_US|es|pt_PT|de|ja|zh_CN   idioma só nesta execução
##   --manual[=PÁGINA]   abre direto o manual de campo (screenshots)
##   --seed=N   semente fixa da missão (screenshots e medições repetíveis)
##   --fx-demo=SEG   aos SEG segundos dispara efeitos de explosão ao lado do P1 (só visual, para screenshot)
##   --hurt-demo=SEG   aos SEG segundos dispara o aviso de dano na tela
##   --support-demo=SEG   aos SEG segundos dá mérito e chama um esquadrão (screenshot da barra de apoio)
##   --select   abre direto a seleção de missões (com --unlockall, todas liberadas)
##   --no-intro   pula o splash do estúdio · --mission=N --autostart --intro   começa pelo vídeo da missão (se houver)
##   --credits[=watch]   abre direto a tela CRÉDITOS (o filme de abertura só toca lá; =watch já começa o filme)
##   --screen=play|single|multi|options   abre direto essa tela do menu (screenshot)
##   --cave-demo=SEG   aos SEG segundos leva o cristal, o P1, o pelotão e o tanque à extração e monta sacos de areia
##   --temple-demo=SEG   aos SEG segundos o P1 pega o cristal com o pelotão dentro do templo (pedras caindo)
##   --reactor-demo=SEG   aos SEG segundos o cristal vai ao reator (cerco do Cristal do Reator, mapa visto, ninhos limpos)
##                     (screenshot das fases de cristal)
##   --test [--probe] [--timeline=m3]   testes headless
##   --shot=arquivo.png --shot-after=SEG --quit-after-shot   screenshot
##   --shot-all=PASTA [--shot-after=SEG]   uma janela só: joga cada missão SEG segundos e salva mN.png
##   --stress   mede um frame renderizado com 180 insetos
##   --loopback   jogo local desenhado por um mundo-réplica alimentado por snapshots (fase 0)
##   --net-host [--net-start-when=N]   hospeda e começa sozinho quando houver N jogadores
##   --net-join=IP [--net-bot]   entra; --net-bot manda comandos sintéticos (andar em círculo e atirar)
##   --net-port=N   porta UDP (testes com outro jogo aberto na máquina) · --net-version=X finge outra versão
##   --net-log   imprime estatísticas de rede a cada 2 s · --quit-after=SEG
##   --net-lag=MS --net-jitter=MS --net-loss=0.02   simula rede ruim nesta máquina (atraso de ida e volta,
##               variação e perda de pacotes não confiáveis) — para testar sem VPN
##   --nettable  deixa a tabela de jogadores (Tab) aberta, para screenshot
##   --room-server=URL   servidor de salas do modo online · --net-host-online (hospeda e imprime o código)
##   --audio-menu   abre o menu ÁUDIO · --tutorial   abre direto a fase de treinamento (--tutorial-step=N começa no passo N) · --tutorial-offer
##     mostra a pergunta de primeira vez
##   --net-join-code=CÓDIGO   entra numa sala online · --net-relay força o relay TURN (teste) · --net-menu abre a tela de rede

enum Screen { MENU, SELECT, BRIEFING, PLAYING, PAUSED, RESULT, NET_MENU, LOBBY, AUDIO, PLAY, SINGLE, MULTI, OPTIONS, INTRO,
	CREDITS }
## Missões com vídeo de "carregamento" (assets/video/intro_<id>.ogv): a primeira e as mais complexas.
const MISSION_INTROS := ["m1", "me", "mf", "mg"]
## CRÉDITOS: autor, estúdio e links (nomes próprios e endereços, não frases: ficam fora do strings.csv).
# briefing e lobby: colunas laterais sobre a arte da missão (tela de 1280x720)
const SIDE_MARGIN := 24.0
const BRIEF_W := 600.0
const LOBBY_W := 400.0
const PANEL_PAD := Vector2(44, 28) # margens internas do PanelContainer do tema (UiKit._box)

const CREDITS_AUTHOR := "Alan Araya"
const CREDITS_STUDIO_NAME := "Capturados Team"
const CREDITS_LINKS := [
	["capturados.dev", "https://capturados.dev/"],
	["GitHub · alan-araya", "https://github.com/alan-araya"],
	["LinkedIn · alanmaraya", "https://www.linkedin.com/in/alanmaraya/"],
	["X · @alanm_araya", "https://x.com/alanm_araya"],
]

const STEP := 1.0 / 60.0

var screen := Screen.MENU
var world: World
var replica: Replica
var stage: Stage # palco: mundo num SubViewport + pós-processamento
var game_root: Node2D # raiz do mundo, dentro do palco
var hud: Hud
var net_table: NetTable
var hud_layer: CanvasLayer
var ui_layer: CanvasLayer
var ui: Control
var shake := 0.0
var args := {}
var _shot_timer := -1.0
var _quit_timer := -1.0
var _net_frame := 0
var _client_outcome_t := 0.0
var _overlay := false # menu de rede aberto sobre o jogo (a partida continua)
var _last_ip := "127.0.0.1"
var _loop_sim: World # --loopback: mundo-fantasma que simula
var _audio_back := Callable() # para onde o menu ÁUDIO volta
var _select_back := Callable() # para onde a seleção de missões volta (SINGLEPLAYER ou MULTIPLAYER)
const AUDIO_LABELS := { master = "AUDIO_MASTER", music = "AUDIO_MUSIC", sfx = "AUDIO_SFX", ui = "AUDIO_UI" }
const DIFF_DESC := { facil = "MENU_DIFF_FACIL", normal = "MENU_DIFF_NORMAL", dificil = "MENU_DIFF_DIFICIL" }
var _log_t := 0.0


func _ready() -> void:
	_parse_args()
	stage = Stage.new()
	add_child(stage)
	game_root = stage.content
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 5
	add_child(hud_layer)
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	Net.lobby_changed.connect(_on_lobby_changed)
	Input.joy_connection_changed.connect(_on_joy_changed)
	Net.status_changed.connect(_on_net_status)
	Net.start_requested.connect(_on_net_start)
	Net.lobby_requested.connect(show_lobby)
	Net.host_left.connect(_on_host_left)
	Net.peer_left.connect(_on_peer_left)
	Net.snapshot_received.connect(_on_snapshot)
	Net.events_received.connect(_on_events)
	if args.has("players"):
		Game.players = clampi(int(args.players), 1, 4)
	if args.has("difficulty") and Bal.DIFFICULTY.has(args.difficulty):
		Game.difficulty = args.difficulty
	if args.has("gfx") and Game.GFX_KEYS.has(args.gfx):
		Game.gfx = Game.GFX_KEYS[args.gfx]
	if args.has("lang"): # só nesta execução (screenshots e testes); não grava
		Game.set_language(args.lang)
	if args.has("shot"):
		_shot_timer = float(args.get("shot-after", "4"))
	if args.has("quit-after"):
		_quit_timer = float(args["quit-after"])
	if args.has("mission"):
		Game.mission_index = clampi(int(args.mission) - 1, 0, Missions.count() - 1)
	if args.has("test"):
		var tests := SimTests.new()
		add_child(tests)
		tests.run.call_deferred(self)
		return
	if args.has("net-version"): # depuração: finge outra versão para testar a recusa
		Net.version = args["net-version"]
	Net.sim_lag = float(args.get("net-lag", 0.0))
	Net.sim_jitter = float(args.get("net-jitter", 0.0))
	Net.sim_loss = float(args.get("net-loss", 0.0))
	Net.force_relay = args.has("net-relay")
	if args.has("room-server"):
		Game.room_server = args["room-server"]
	if args.has("net-host"):
		_host()
		return
	if args.has("shot-all"):
		_shot_all(args["shot-all"])
		return
	if args.has("net-join"):
		_join(args["net-join"])
		return
	if args.has("net-menu"):
		show_net_menu()
		return
	if args.has("net-host-online"):
		_host_online()
		return
	if args.has("net-join-code"):
		_join_online(args["net-join-code"])
		return
	if args.has("manual"):
		var m := show_manual(show_menu, L.t("MANUAL_BACK_TO_MENU"))
		if args["manual"] != "1":
			m._go(int(args["manual"]) - 1)
		return
	if args.has("tutorial"): # direto na fase de treinamento (testes e screenshots)
		Game.mission_index = Missions.TUTORIAL_INDEX
		start_mission()
		return
	if args.has("audio-menu"): # screenshot do menu ÁUDIO
		show_audio(show_menu)
		return
	if args.has("select"): # screenshot da seleção de missões
		show_select()
		return
	if args.has("screen"): # screenshot das telas do menu: play, single, multi, options
		match String(args.screen):
			"play":
				show_play()
			"single":
				show_single()
			"multi":
				show_multi()
			"options":
				show_options()
			_:
				show_menu()
		return
	if args.has("tutorial-offer"):
		show_tutorial_offer()
		return
	if args.has("credits"): # screenshot da tela CRÉDITOS (--credits=watch já começa o filme de abertura)
		show_credits()
		if args.credits == "watch":
			_watch_opening()
		return
	if args.has("mission"):
		if args.has("autostart") and args.has("intro"):
			_start_with_intro() # (o vídeo de carregamento da missão, como ao clicar COMEÇAR)
		elif args.has("autostart"):
			start_mission()
		else:
			show_briefing()
		return
	var first := func() -> void:
		if Game.first_run():
			show_tutorial_offer()
		else:
			show_menu()
	if _intro_allowed(): # splash do estúdio (3 s, pula com qualquer tecla); o filme de abertura fica em CRÉDITOS
		_play_splash(first)
	else:
		first.call()


## Splash e vídeos automáticos só no jogo de verdade: nunca sem janela (testes) nem com -- --no-intro.
func _intro_allowed() -> bool:
	return DisplayServer.get_name() != "headless" and not args.has("no-intro")


## Splash do estúdio por cima de tudo; chama `then` quando some (ou quando o jogador pula).
func _play_splash(then: Callable) -> void:
	screen = Screen.INTRO
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var sp := Splash.new()
	layer.add_child(sp)
	sp.setup()
	sp.finished.connect(func() -> void:
		layer.queue_free()
		then.call())


## Toca um vídeo de intro por cima de tudo e chama `then` no fim (ou quando o jogador pula).
func _play_intro(intro_name: String, then: Callable) -> void:
	var prev := screen
	screen = Screen.INTRO # (sem música do menu por baixo; numa missão, a simulação espera)
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var ip := IntroPlayer.new()
	layer.add_child(ip)
	ip.setup(intro_name)
	ip.finished.connect(func() -> void:
		layer.queue_free()
		if screen == Screen.INTRO:
			screen = prev
		then.call())


func _on_host_left(reason: String) -> void:
	if args.has("net-log"):
		print("NET left: ", reason)
	_end_world()
	show_net_menu(reason)


func _on_peer_left(pid: int) -> void:
	if world != null and not world.replica:
		world.disconnect_commander(pid)


func _on_snapshot(bytes: PackedByteArray) -> void:
	if replica != null:
		replica.push_snapshot(bytes)


func _on_events(evs: Array) -> void:
	if replica != null:
		replica.push_events(evs)


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		var s: String = a.trim_prefix("--")
		var kv := s.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"


# =============================================================================
# telas
# =============================================================================

func _clear_ui() -> void:
	if ui != null:
		ui.queue_free()
		ui = null
	_overlay = false


func _screen_root(dim: float = 0.0) -> Control:
	_clear_ui()
	var root := Control.new()
	root.theme = UiKit.theme()
	UiKit.full_rect(root)
	ui_layer.add_child(root)
	ui = root
	if dim > 0.0:
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, dim)
		UiKit.full_rect(shade)
		root.add_child(shade)
	return root


func _background(root: Control) -> void:
	if Art.has_file("title_bg"):
		var bg_tex := TextureRect.new()
		bg_tex.texture = Art.tex("title_bg")
		bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		UiKit.full_rect(bg_tex)
		root.add_child(bg_tex)
	else:
		var bg := ColorRect.new()
		bg.color = Color("2a1a2e")
		UiKit.full_rect(bg)
		root.add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	UiKit.full_rect(shade)
	root.add_child(shade)


func _center_box(root: Control, y: float = 0.0) -> VBoxContainer:
	var center := CenterContainer.new()
	UiKit.full_rect(center)
	center.offset_top = y
	root.add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)
	return box


func _panel(box: Control, width: float = 0.0) -> VBoxContainer:
	var panel := PanelContainer.new()
	if width > 0.0:
		panel.custom_minimum_size = Vector2(width, 0)
	box.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	return v


func show_menu() -> void:
	screen = Screen.MENU
	_end_world()
	if Net.is_online():
		Net.leave()
	var root := _screen_root()
	_background(root)
	var logo := UiKit.label(L.t("GAME_TITLE"), 84, UiKit.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	logo.add_theme_constant_override("outline_size", 14)
	logo.position = Vector2(0, 90)
	logo.size = Vector2(1280, 100)
	root.add_child(logo)
	var sub := UiKit.label(L.t("MENU_TAGLINE"), 20, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	sub.position = Vector2(0, 192)
	sub.size = Vector2(1280, 30)
	root.add_child(sub)
	_merit_badge(root)
	var box := _center_box(root, 110)
	var play := UiKit.button(L.t("MENU_PLAY"), show_play, 420)
	box.add_child(play)
	box.add_child(UiKit.button(L.t("MENU_OPTIONS"), show_options, 420))
	box.add_child(UiKit.button(L.t("MENU_MANUAL"), show_manual.bind(_menu_focus.bind(2), L.t("MANUAL_BACK_TO_MENU")), 420))
	box.add_child(UiKit.button(L.t("MENU_CREDITS"), show_credits, 420))
	box.add_child(UiKit.button(L.t("MENU_QUIT"), func(): get_tree().quit(), 420))
	play.grab_focus.call_deferred()


## Volta ao menu principal com o foco no botão `i` (0 = JOGAR, 1 = OPÇÕES, 2 = MANUAL, 3 = CRÉDITOS).
func _menu_focus(i: int) -> void:
	show_menu()
	_focus_index(i)


## Méritos da carreira no canto superior direito (menu e telas de jogar).
func _merit_badge(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.position = Vector2(1280 - 24 - 180, 22)
	panel.custom_minimum_size = Vector2(180, 0)
	root.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	panel.add_child(v)
	v.add_child(UiKit.label(L.t("MENU_MERITS"), 13, UiKit.DIM, HORIZONTAL_ALIGNMENT_RIGHT))
	v.add_child(UiKit.label(str(Game.merit_total), 28, UiKit.AMBER, HORIZONTAL_ALIGNMENT_RIGHT))


## Título de uma tela do menu (JOGAR, SINGLEPLAYER, OPÇÕES...).
func _menu_screen(title: String, merit: bool = true) -> VBoxContainer:
	var root := _screen_root()
	_background(root)
	if merit:
		_merit_badge(root)
	var box := _center_box(root)
	box.add_child(UiKit.label(title, 34, UiKit.AMBER, HORIZONTAL_ALIGNMENT_CENTER))
	return box


## Linha de opções em que uma está escolhida (dificuldade, jogadores). `items` = [[valor, texto], ...].
func _choice_row(items: Array, current, on_pick: Callable, w: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for it in items:
		var b := UiKit.button(str(it[1]), on_pick.bind(it[0]), w)
		if it[0] == current:
			UiKit.mark_selected(b)
		row.add_child(b)
	return row


## Bloco "DIFICULDADE" com Recruta / Soldado / Veterano e as tropas do nível escolhido. `again` refaz a tela.
func _difficulty_block(v: VBoxContainer, again: Callable) -> void:
	v.add_child(UiKit.label(L.t("MENU_DIFF_TITLE"), 18, UiKit.AMBER))
	var items: Array = []
	for k in Bal.DIFFICULTY_ORDER:
		items.append([k, L.t(Bal.DIFFICULTY[k].label).to_upper()])
	var pick := func(k: String) -> void:
		Game.difficulty = k
		Game.save()
		Sfx.play("ui_ok")
		again.call()
		_focus_index(Bal.DIFFICULTY_ORDER.find(k))
	v.add_child(_choice_row(items, Game.difficulty, pick, 196))
	var d: Dictionary = Bal.DIFFICULTY[Game.difficulty]
	v.add_child(UiKit.label(L.t(DIFF_DESC[Game.difficulty]), 14, UiKit.DIM))
	v.add_child(UiKit.label(L.t("MENU_DIFF_TROOPS", {t = d.troops}), 14, UiKit.DIM))


## JOGAR: um jogador ou vários.
func show_play() -> void:
	screen = Screen.PLAY
	Sfx.play("ui_ok")
	var box := _menu_screen(L.t("MENU_PLAY"))
	var single := UiKit.button(L.t("MENU_SINGLE"), show_single, 520)
	box.add_child(single)
	box.add_child(UiKit.label(L.t("MENU_SINGLE_HELP"), 14, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UiKit.button(L.t("MENU_MULTI"), show_multi, 520))
	box.add_child(UiKit.label(L.t("MENU_MULTI_HELP"), 14, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UiKit.button(L.t("BACK"), _menu_focus.bind(0), 520))
	single.grab_focus.call_deferred()


## SINGLEPLAYER: dificuldade e campanha (1 jogador neste PC).
func show_single() -> void:
	screen = Screen.SINGLE
	var box := _menu_screen(L.t("MENU_SINGLE"))
	var v := _panel(box, 640)
	_difficulty_block(v, show_single)
	var go := func() -> void:
		Game.players = 1
		Game.save()
		_select_back = show_single
		show_select()
	box.add_child(UiKit.button(L.t("MENU_CAMPAIGN"), go, 640))
	box.add_child(UiKit.button(L.t("BACK"), _play_focus.bind(0), 640))
	_focus_index(3) # ESCOLHER MISSÃO (a dificuldade fica logo acima)


## MULTIPLAYER: dificuldade, co-op neste PC (2 a 4) ou em rede.
func show_multi() -> void:
	screen = Screen.MULTI
	var box := _menu_screen(L.t("MENU_MULTI"))
	var v := _panel(box, 640)
	_difficulty_block(v, show_multi)
	var loc := _panel(box, 640)
	loc.add_child(UiKit.label(L.t("MENU_LOCAL_TITLE"), 18, UiKit.AMBER))
	loc.add_child(UiKit.label(L.t("MENU_LOCAL_HELP"), 14, UiKit.DIM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	loc.add_child(row)
	var pl := UiKit.label(L.t("MENU_LOCAL_PLAYERS"), 18, UiKit.TEXT)
	pl.custom_minimum_size = Vector2(196, 0)
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(pl)
	var pick := func(n: int) -> void:
		Game.local_players = n
		Game.save()
		Sfx.play("ui_ok")
		show_multi()
		_focus_index(3 + n - 2)
	row.add_child(_choice_row([[2, "2"], [3, "3"], [4, "4"]], Game.local_players, pick, 124))
	var go := func() -> void:
		Game.players = Game.local_players
		Game.save()
		_select_back = show_multi
		show_select()
	var tut := func() -> void:
		Game.players = Game.local_players
		Game.save()
		start_tutorial(not Game.tutorial_seen)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 10)
	loc.add_child(brow)
	brow.add_child(UiKit.button(L.t("MENU_CAMPAIGN"), go, 300))
	brow.add_child(UiKit.button(L.t("MENU_TUTORIAL_COOP") + (" ✓" if Game.tutorial_done else ""), tut, 300))
	var net := _panel(box, 640)
	net.add_child(UiKit.label(L.t("MENU_NET_TITLE"), 18, UiKit.AMBER))
	net.add_child(UiKit.label(L.t("MENU_NET_HELP"), 14, UiKit.DIM))
	net.add_child(UiKit.label(L.t("MENU_NET_TUTORIAL_HELP"), 14, UiKit.DIM))
	net.add_child(UiKit.button(L.t("MENU_NET"), show_net_menu.bind(""), 610))
	box.add_child(UiKit.button(L.t("BACK"), _play_focus.bind(1), 640))
	_focus_index(6) # ESCOLHER MISSÃO do co-op neste PC


## Volta à tela JOGAR com o foco no botão `i` (0 = SINGLEPLAYER, 1 = MULTIPLAYER).
func _play_focus(i: int) -> void:
	show_play()
	_focus_index(i)


## OPÇÕES: gráficos, áudio e idioma.
func show_options() -> void:
	screen = Screen.OPTIONS
	Sfx.play("ui_ok")
	var box := _menu_screen(L.t("MENU_OPTIONS"), false)
	var cycle_gfx := func() -> void:
		Game.gfx = (Game.gfx + 2) % 3 # alto → médio → baixo → alto
		Game.save()
		show_options()
		_focus_index(0)
	var gfx := UiKit.button(L.t("MENU_GFX", {g = "@" + Game.GFX_LABELS[Game.gfx]}), cycle_gfx, 520)
	box.add_child(gfx)
	var audio_back := func() -> void:
		show_options()
		_focus_index(1)
	box.add_child(UiKit.button(L.t("MENU_AUDIO"), show_audio.bind(audio_back), 520))
	var cycle_lang := func() -> void:
		Game.cycle_language()
		show_options()
		_focus_index(2)
	box.add_child(UiKit.button(L.t("MENU_LANGUAGE", {name = Game.LANGUAGE_NAMES[Game.language]}), cycle_lang, 520))
	box.add_child(UiKit.button(L.t("BACK"), _menu_focus.bind(1), 520))
	gfx.grab_focus.call_deferred()


## CRÉDITOS: logo, autor e estúdio, links (abrem no navegador) e o filme de abertura, que só toca daqui.
func show_credits() -> void:
	screen = Screen.CREDITS
	Sfx.play("ui_ok")
	var box := _panel(_menu_screen(L.t("MENU_CREDITS"), false), 660) # (painel escuro: o fundo do título é carregado)
	if ResourceLoader.exists(Splash.LOGO):
		box.add_child(Splash.logo_rect(140))
	box.add_child(UiKit.label(L.t("CREDITS_MADE_BY"), 16, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UiKit.label(CREDITS_AUTHOR, 30, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UiKit.label(L.t("CREDITS_STUDIO", {name = CREDITS_STUDIO_NAME}), 18, UiKit.AMBER,
		HORIZONTAL_ALIGNMENT_CENTER))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	for link in CREDITS_LINKS:
		grid.add_child(UiKit.button(String(link[0]), OS.shell_open.bind(String(link[1])), 315))
	box.add_child(grid)
	var watch := UiKit.button(L.t("CREDITS_WATCH_INTRO"), _watch_opening, 630)
	watch.disabled = not IntroPlayer.has_video("game")
	box.add_child(watch)
	box.add_child(UiKit.button(L.t("BACK"), _menu_focus.bind(3), 630))
	box.add_child(UiKit.label(L.t("CREDITS_GODOT"), 13, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	watch.grab_focus.call_deferred()


## O filme de abertura (assets/video/intro_game.ogv), tocado de CRÉDITOS; no fim (ou ao pular) volta para lá.
func _watch_opening() -> void:
	if not IntroPlayer.has_video("game"):
		return
	get_viewport().gui_release_focus() # (o Enter que abriu o vídeo não aperta o botão de novo por baixo dele)
	_play_intro("game", show_credits)


func _focus_index(i: int) -> void:
	var btns := ui.find_children("*", "Button", true, false)
	if i < btns.size():
		(btns[i] as Button).grab_focus.call_deferred()


## Manual de campo (tutorial ilustrado). `then` roda ao fechar.
func show_manual(then: Callable, finish_text: String) -> FieldManual:
	var root := _screen_root()
	_background(root)
	var m := FieldManual.new(finish_text)
	m.closed.connect(then)
	root.add_child(m)
	return m


# =============================================================================
# treinamento (fase tutorial)
# =============================================================================

## Primeira vez que o jogo abre, sem histórico: pergunta se quer fazer o treinamento.
func show_tutorial_offer() -> void:
	screen = Screen.MENU
	_end_world()
	var root := _screen_root()
	_background(root)
	var box := _center_box(root, 60)
	var v := _panel(box, 760)
	v.add_child(UiKit.label(L.t("TUT_OFFER_TITLE"), 34, UiKit.AMBER, HORIZONTAL_ALIGNMENT_CENTER))
	var txt := UiKit.label(L.t("TUT_OFFER_TEXT"), 18, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.custom_minimum_size = Vector2(720, 0)
	v.add_child(txt)
	var yes := UiKit.button(L.t("TUT_OFFER_YES"), _tutorial_from_offer, 760)
	box.add_child(yes)
	box.add_child(UiKit.button(L.t("TUT_OFFER_SKIP"), _skip_tutorial, 760))
	var cycle_lang := func() -> void:
		Game.cycle_language()
		show_tutorial_offer()
		_focus_index(2)
	box.add_child(UiKit.button(L.t("MENU_LANGUAGE", {name = Game.LANGUAGE_NAMES[Game.language]}), cycle_lang, 760))
	yes.grab_focus.call_deferred()


func _tutorial_from_offer() -> void:
	Game.tutorial_offered = true
	Game.save()
	start_tutorial(true)


## Treinamento: o manual de campo (como jogar) vem antes na primeira vez.
func start_tutorial(with_manual: bool) -> void:
	Game.mission_index = Missions.TUTORIAL_INDEX
	if with_manual:
		Game.tutorial_seen = true
		Game.save()
		show_manual(start_mission.bind(-1, -1), L.t("TUT_START"))
		return
	start_mission()


## Pular o treinamento: vai para a Missão 1 de verdade.
func _skip_tutorial() -> void:
	Game.tutorial_offered = true
	Game.save()
	Game.mission_index = 0
	show_briefing()


func _is_tutorial() -> bool:
	return Game.mission_index == Missions.TUTORIAL_INDEX and not Net.is_online()


func _show_tutorial_result(win: bool) -> void:
	if win:
		Game.tutorial_done = true
		Game.tutorial_offered = true
		Game.save()
	var root := _screen_root(0.6)
	var box := _center_box(root)
	var v := _panel(box, 680)
	v.add_child(UiKit.label(L.t("TUT_RESULT_WIN") if win else L.t("RESULT_LOSE"), 36,
		Color("7dff6b") if win else Color("ff5a5a"), HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.label(L.t("TUT_RESULT_TEXT") if win else L.t(world.outcome_reason), 18, UiKit.TEXT,
		HORIZONTAL_ALIGNMENT_CENTER))
	var t := int(world.time)
	v.add_child(UiKit.label(L.t("RESULT_TIME", {time = "%d:%02d" % [t / 60, t % 60]}), 17, UiKit.TEXT,
		HORIZONTAL_ALIGNMENT_CENTER))
	if Net.is_online(): # em rede: o host leva todos para a missão 1, repete ou volta ao lobby
		_result_buttons_net(box, win)
		return
	var go := func() -> void:
		Game.mission_index = 0
		show_briefing()
	var first := UiKit.button(L.t("TUT_GO_M1"), go, 680)
	box.add_child(first)
	box.add_child(UiKit.button(L.t("TUT_RETRY"), start_mission.bind(-1, -1), 680))
	box.add_child(UiKit.button(L.t("PAUSE_MAIN_MENU"), show_menu, 680))
	first.grab_focus.call_deferred()


## COMEÇAR no briefing: na primeira vez da missão 1, o manual vem antes.
func _begin_from_briefing() -> void:
	if Game.mission_index == 0 and not Game.tutorial_seen:
		Game.tutorial_seen = true
		Game.save()
		show_manual(_start_with_intro, L.t("MANUAL_START_MISSION"))
		return
	_start_with_intro()


## COMEÇAR do briefing: nas missões com intro (um jogador, fora da rede), o vídeo faz o papel do carregamento:
## o mundo é montado e a partida só começa quando o vídeo acaba ou é pulado.
func _start_with_intro() -> void:
	var id: String = Missions.get_mission(Game.mission_index).id
	if Game.players == 1 and not Net.is_online() and _intro_allowed() and MISSION_INTROS.has(id) and IntroPlayer.has_video(id):
		start_mission()
		_play_intro(id, func() -> void:
			_no_pause_until = Time.get_ticks_msec() + 300 # o ESC que pulou o vídeo não abre a pausa
			screen = Screen.PLAYING)
	else:
		start_mission()


func show_select() -> void:
	screen = Screen.SELECT
	Sfx.play("ui_ok")
	var box := _menu_screen(L.t("SELECT_TITLE"))
	var tut := UiKit.button(L.t("SELECT_TUTORIAL") + (" ✓" if Game.tutorial_done else ""),
		func(): start_tutorial(not Game.tutorial_seen), 820)
	box.add_child(tut)
	# duas colunas, na ordem da campanha (1–5 à esquerda, 6–10 à direita): 10 missões cabem na tela
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 10)
	box.add_child(cols)
	var half := ceili(Missions.count() / 2.0)
	var lists: Array = []
	for k in 2:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		cols.add_child(v)
		lists.append(v)
	var first: Button = null
	for i in Missions.count():
		var m := Missions.get_mission(i)
		var done := " ✓" if Game.is_completed(i) else ""
		var pick := func() -> void:
			Game.mission_index = i
			show_briefing()
		var b := UiKit.button(L.t("SELECT_ITEM", {n = i + 1, name = "@" + m.name}) + done, pick, 405)
		b.disabled = not Game.is_unlocked(i) and not args.has("unlockall")
		lists[0 if i < half else 1].add_child(b)
		if first == null and not b.disabled:
			first = b
	box.add_child(UiKit.button(L.t("BACK"), _select_back_go, 820))
	(first if first != null else tut).grab_focus.call_deferred()


## VOLTAR da seleção de missões: para a tela de onde veio (SINGLEPLAYER ou MULTIPLAYER).
func _select_back_go() -> void:
	if _select_back.is_valid():
		_select_back.call()
	elif Game.players > 1:
		show_multi()
	else:
		show_single()


## Ilustração da missão (assets/ui/briefing/<id>.webp, de tools/process_art.py briefing); o treinamento usa a do manual.
static func mission_art_path(mission_index: int) -> String:
	if mission_index == Missions.TUTORIAL_INDEX:
		return "res://assets/ui/tutorial_welcome.png"
	return "res://assets/ui/briefing/%s.webp" % Missions.get_mission(mission_index).id


## Fundo do briefing e do lobby: a arte da missão na tela inteira, escurecida do lado do texto (a cena fica à
## direita, de propósito). Sem o arquivo, cai na capa do jogo.
func _mission_background(root: Control, mission_index: int) -> void:
	var path := mission_art_path(mission_index)
	if not ResourceLoader.exists(path):
		_background(root)
		return
	var art := TextureRect.new()
	art.name = "MissionArt"
	art.texture = load(path)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR # ilustração reduzida: suavizar
	UiKit.full_rect(art)
	root.add_child(art)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 0.65])
	grad.colors = PackedColorArray([Color(0, 0, 0, 0.6), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 256
	tex.height = 4
	var shade := TextureRect.new()
	shade.texture = tex
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	UiKit.full_rect(shade)
	root.add_child(shade)


## Coluna encostada na esquerda (ou direita) da tela, centrada na vertical.
func _side_box(root: Control, width: float, right: bool = false) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	box.position = Vector2(1280.0 - SIDE_MARGIN - width if right else SIDE_MARGIN, SIDE_MARGIN)
	box.size = Vector2(width, 720.0 - 2.0 * SIDE_MARGIN)
	root.add_child(box)
	return box


## Textos do briefing num painel de BRIEF_W, com quebra de linha. Se passar de `max_h` (idioma comprido, 4
## jogadores), a letra diminui até caber.
func _briefing_panel(box: Control, mission_index: int, difficulty: String, players: int, max_h: float) -> void:
	var v := _panel(box, BRIEF_W)
	v.add_theme_constant_override("separation", 7)
	for body in [17, 16, 15, 14, 13]:
		for c in v.get_children():
			v.remove_child(c)
			c.queue_free()
		_briefing_lines(v, mission_index, difficulty, players, body)
		if v.get_combined_minimum_size().y + PANEL_PAD.y <= max_h:
			break


func _briefing_lines(v: VBoxContainer, mission_index: int, difficulty: String, players: int, body: int) -> void:
	var m := Missions.get_mission(mission_index)
	var w := BRIEF_W - PANEL_PAD.x
	if mission_index == Missions.TUTORIAL_INDEX:
		v.add_child(UiKit.paragraph(L.t(m.name).to_upper(), w, 28, UiKit.AMBER))
		v.add_child(UiKit.paragraph(L.t("LOBBY_TUTORIAL_TEXT"), w, body))
	else:
		v.add_child(UiKit.paragraph(L.t("BRIEF_TITLE", {n = mission_index + 1, name = L.t(m.name).to_upper()}), w, 28, UiKit.AMBER))
	for line in m.briefing:
		v.add_child(UiKit.paragraph(L.t(line), w, body))
	v.add_child(UiKit.paragraph(L.t("BRIEF_OBJECTIVE", {text = "@" + m.objective.text}), w, body, Color("9fe8ff")))
	var d: Dictionary = Bal.DIFFICULTY[difficulty]
	v.add_child(UiKit.paragraph(L.t("BRIEF_FOOTER", {t = d.troops, d = "@" + d.label, p = players}), w, body - 2, UiKit.DIM))
	if players > 1:
		var extra := players - 1
		var swarm: float = 1.0 + float(Bal.PLAYER_SCALE.spawn) * extra
		var cap := roundi(Bal.MOTHER.max_alive * (1.0 + float(Bal.PLAYER_SCALE.mothers) * extra))
		v.add_child(UiKit.paragraph(L.t("BRIEF_SCALE", {p = players, s = "%.1f" % swarm, m = cap}), w, body - 2, Color("ff9f43")))
	if not Net.is_online():
		var dev := InputSetup.describe(players)
		var grid := GridContainer.new() # 2+ jogadores: duas colunas
		grid.columns = 1 if dev.size() == 1 else 2
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 4)
		v.add_child(grid)
		var cw := w if dev.size() == 1 else (w - 12.0) / 2.0
		for pid in dev.size():
			grid.add_child(UiKit.paragraph(L.t("BRIEF_DEVICES", {p = pid + 1, devices = dev[pid]}), cw, body - 2, Bal.PLAYER_COLORS[pid]))


func show_briefing() -> void:
	screen = Screen.BRIEFING
	var root := _screen_root()
	_mission_background(root, Game.mission_index)
	var box := _side_box(root, BRIEF_W)
	_briefing_panel(box, Game.mission_index, Game.difficulty, Game.players, box.size.y - 56.0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var go := UiKit.button(L.t("BRIEF_START"), _begin_from_briefing, int(BRIEF_W) - 210)
	row.add_child(go)
	row.add_child(UiKit.button(L.t("BACK"), show_select, 200))
	go.grab_focus.call_deferred()


# =============================================================================
# telas de rede
# =============================================================================

func show_net_menu(message: String = "") -> void:
	screen = Screen.NET_MENU
	_end_world()
	if Net.is_online():
		Net.leave()
	var root := _screen_root()
	_background(root)
	var box := _center_box(root)
	box.add_child(UiKit.label(L.t("NET_TITLE"), 30, UiKit.AMBER, HORIZONTAL_ALIGNMENT_CENTER))
	if message != "":
		var mv := _panel(box, 640)
		mv.add_child(UiKit.label(message, 17, Color("ff9f43")))
	# online por código de sala (WebRTC)
	var on := _panel(box, 640)
	on.add_child(UiKit.label(L.t("NET_ONLINE_TITLE"), 18, UiKit.AMBER))
	on.add_child(UiKit.label(L.t("NET_ONLINE_HELP"), 14, UiKit.DIM))
	var host_btn := UiKit.button(L.t("NET_HOST_ONLINE"), _host_online, 610)
	on.add_child(host_btn)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 10)
	on.add_child(crow)
	var code := LineEdit.new()
	code.text = Game.last_room
	code.placeholder_text = L.t("NET_CODE_HINT")
	code.custom_minimum_size = Vector2(360, 46)
	code.max_length = 12
	code.add_theme_font_size_override("font_size", 20)
	crow.add_child(code)
	crow.add_child(UiKit.button(L.t("NET_JOIN"), func(): _join_online(code.text), 240))
	code.text_submitted.connect(func(t: String): _join_online(t))
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 10)
	on.add_child(srow)
	srow.add_child(UiKit.label(L.t("NET_SERVER"), 14, UiKit.DIM))
	var server := LineEdit.new()
	server.text = _room_server()
	server.custom_minimum_size = Vector2(300, 30)
	server.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	server.add_theme_font_size_override("font_size", 14)
	server.text_changed.connect(func(t: String):
		Game.room_server = t.strip_edges()
		Game.save())
	srow.add_child(server)
	# rede local / VPN por IP
	var lan := _panel(box, 640)
	lan.add_child(UiKit.label(L.t("NET_LAN_TITLE"), 18, UiKit.AMBER))
	lan.add_child(UiKit.label(L.t("NET_HELP_2", {port = Net.DEFAULT_PORT}), 14, UiKit.DIM))
	lan.add_child(UiKit.button(L.t("NET_HOST"), _host, 610))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	lan.add_child(row)
	var ip := LineEdit.new()
	ip.text = _last_ip
	ip.placeholder_text = L.t("NET_IP_HINT")
	ip.custom_minimum_size = Vector2(360, 46)
	ip.add_theme_font_size_override("font_size", 20)
	row.add_child(ip)
	var join_btn := UiKit.button(L.t("NET_JOIN"), func(): _join(ip.text.strip_edges()), 240)
	row.add_child(join_btn)
	ip.text_submitted.connect(func(t: String): _join(t.strip_edges()))
	box.add_child(UiKit.button(L.t("BACK"), show_multi, 640))
	host_btn.grab_focus.call_deferred()


func _host() -> void:
	var err := Net.host_game(int(args.get("net-port", Net.DEFAULT_PORT)))
	if err != OK:
		show_net_menu(L.t("NET_HOST_FAILED", {err = err, port = Net.DEFAULT_PORT}))
		return
	Net.set_lobby(maxi(Game.mission_index, 0), Game.difficulty) # o treinamento não existe em rede
	show_lobby()


func _room_server() -> String:
	return Game.room_server if Game.room_server != "" else Net.ROOM_SERVER_DEFAULT


func _online_error(server: String, err: Error) -> String:
	if err == ERR_UNAVAILABLE:
		return L.t("NET_WEBRTC_MISSING")
	return L.t("NET_SERVER_FAILED", {server = server, err = err})


func _host_online() -> void:
	var server := _room_server()
	_show_wait(L.t("NET_STATUS_SERVER", {server = server}))
	var err: Error = await Net.host_online(server)
	if err != OK:
		show_net_menu(_online_error(server, err))
		return
	if args.has("net-log"):
		print("NET room=", Net.room_code)
	Net.set_lobby(maxi(Game.mission_index, 0), Game.difficulty) # o treinamento não existe em rede
	show_lobby()


func _join_online(code: String) -> void:
	code = code.strip_edges().to_upper()
	if code == "":
		return
	Game.last_room = code
	Game.save()
	var server := _room_server()
	_show_wait(L.t("NET_STATUS_JOINING_ROOM", {code = code}))
	var err: Error = await Net.join_online(server, code)
	if err != OK:
		show_net_menu(_online_error(server, err))
		return
	show_lobby()


## Tela simples de "aguarde" enquanto fala com o servidor online.
func _show_wait(text: String) -> void:
	screen = Screen.NET_MENU
	_end_world()
	var root := _screen_root()
	_background(root)
	var box := _center_box(root)
	var v := _panel(box, 640)
	v.add_child(UiKit.label(text, 20, UiKit.TEXT))


func _join(address: String) -> void:
	if address == "":
		return
	_last_ip = address
	var err := Net.join_game(address, int(args.get("net-port", Net.DEFAULT_PORT)))
	if err != OK:
		show_net_menu(L.t("NET_BAD_ADDRESS", {err = err}))
		return
	show_lobby()


func show_lobby() -> void:
	screen = Screen.LOBBY
	_end_world()
	var root := _screen_root()
	_mission_background(root, Net.lobby_mission)
	# à esquerda, a missão; à direita, a sala e os botões; no meio aparece a arte
	var left := _side_box(root, BRIEF_W)
	_briefing_panel(left, Net.lobby_mission, Net.lobby_difficulty, maxi(1, Net.player_count()), left.size.y)
	var box := _side_box(root, LOBBY_W, true)
	var v := _panel(box, LOBBY_W)
	var w := LOBBY_W - PANEL_PAD.x
	var title := L.t("LOBBY_TITLE_HOST") if Net.is_host() else L.t("LOBBY_TITLE")
	v.add_child(UiKit.paragraph(title, w, 26, UiKit.AMBER))
	if Net.is_host() and Net.room_code != "":
		v.add_child(UiKit.paragraph(L.t("LOBBY_ROOM_CODE", {code = Net.room_code}), w, 26, Color("9fe8ff")))
		v.add_child(UiKit.paragraph(L.t("LOBBY_ROOM_HELP"), w, 15, UiKit.DIM))
	elif Net.is_host():
		var ips := Net.local_addresses()
		var ip_txt := ", ".join(ips) if not ips.is_empty() else L.t("LOBBY_NO_LAN")
		v.add_child(UiKit.paragraph(L.t("LOBBY_MY_IP", {ip = ip_txt, port = Net.DEFAULT_PORT}), w, 16, Color("9fe8ff")))
	# jogadores
	var by_pid := {}
	for id in Net.roster:
		by_pid[int(Net.roster[id])] = int(id)
	for pid in Bal.MAX_PLAYERS:
		var txt := L.t("LOBBY_SLOT", {p = pid + 1})
		if by_pid.has(pid):
			txt += L.t("LOBBY_HOST") if by_pid[pid] == 1 else L.t("LOBBY_PLAYER")
			if pid == Net.my_pid and Net.roster.has(multiplayer.get_unique_id()):
				txt += L.t("LOBBY_YOU")
			v.add_child(UiKit.paragraph(txt, w, 18, Bal.PLAYER_COLORS[pid]))
		else:
			v.add_child(UiKit.label(txt + L.t("LOBBY_FREE"), 18, UiKit.DIM))
	if Net.is_client() and Net.roster.is_empty():
		v.add_child(UiKit.label(L.t("LOBBY_CONNECTING"), 16, UiKit.DIM))
	var first: Button = null
	if Net.is_host():
		var next_mission := func() -> void: # ... → última missão → TREINAMENTO → missão 1 → ...
			var nxt := Net.lobby_mission + 1
			if nxt >= Missions.count():
				nxt = Missions.TUTORIAL_INDEX
			Net.set_lobby(nxt, Net.lobby_difficulty)
		var next_diff := func() -> void:
			var i := Bal.DIFFICULTY_ORDER.find(Net.lobby_difficulty)
			Net.set_lobby(Net.lobby_mission, Bal.DIFFICULTY_ORDER[(i + 1) % Bal.DIFFICULTY_ORDER.size()])
		box.add_child(UiKit.button(L.t("LOBBY_NEXT_MISSION"), next_mission, int(LOBBY_W)))
		box.add_child(UiKit.button(L.t("LOBBY_NEXT_DIFF"), next_diff, int(LOBBY_W)))
		first = UiKit.button(L.t("LOBBY_START_MANY", {n = Net.player_count()}) if Net.player_count() > 1 else L.t("LOBBY_START_ONE"), func(): Net.start_game(randi()), int(LOBBY_W))
		box.add_child(first)
	else:
		v.add_child(UiKit.paragraph(L.t("LOBBY_WAIT_HOST"), w, 18))
	var leave := UiKit.button(L.t("LOBBY_LEAVE"), show_net_menu.bind(""), int(LOBBY_W))
	box.add_child(leave)
	(first if first != null else leave).grab_focus.call_deferred()


## Controle ligou/desligou: o briefing mostra de novo quem usa o quê.
func _on_joy_changed(_device: int, _connected: bool) -> void:
	if screen == Screen.BRIEFING:
		show_briefing.call_deferred()


func _on_lobby_changed() -> void:
	if screen == Screen.LOBBY:
		var focused := get_viewport().gui_get_focus_owner()
		var focus_text := (focused as Button).text if focused is Button else ""
		show_lobby()
		if focus_text != "":
			for b in ui.find_children("*", "Button", true, false):
				if (b as Button).text.begins_with(focus_text.substr(0, 8)):
					(b as Button).grab_focus.call_deferred()
					break
	if args.has("net-start-when") and Net.is_host() and not Net.in_game:
		if Net.player_count() >= int(args["net-start-when"]):
			Net.start_game(randi())


func _on_net_status(text: String) -> void:
	if args.has("net-log"):
		print("NET ", text)


func _on_net_start(mission_index: int, difficulty: String, players: int, seed_v: int) -> void:
	Game.mission_index = mission_index
	Game.difficulty = difficulty
	start_mission(seed_v, players)


# =============================================================================
# partida
# =============================================================================

func start_mission(seed_v: int = -1, players: int = -1) -> void:
	_clear_ui()
	_end_world()
	Sfx.play("ui_ok")
	if seed_v < 0:
		seed_v = int(args.seed) if args.has("seed") else randi()
	if players < 0:
		players = Game.players
	InputSetup.reset()
	world = World.new()
	world.name = "World"
	game_root.add_child(world)
	var difficulty := "facil" if Game.mission_index == Missions.TUTORIAL_INDEX else Game.difficulty # treinamento: sempre Recruta
	world.setup(Game.mission_index, difficulty, players, seed_v)
	world.shake_requested.connect(func(a: float): shake = maxf(shake, a))
	world.shock_requested.connect(stage.add_shock)
	_hp_seen = {}
	stage.apply(world.amb.grade, Game.gfx)
	stage.set_active(true)
	if Net.is_client():
		replica = Replica.new(world)
		replica.predictor = Predictor.new(world, Net.my_pid)
	elif Net.is_host():
		world.recording = true
	elif args.has("loopback"):
		# fase 0: um mundo-fantasma simula; o visível só desenha a partir de snapshots + eventos
		_loop_sim = World.new()
		_loop_sim.name = "LoopbackSim"
		_loop_sim.visible = false
		_loop_sim.present = false
		_loop_sim.recording = true
		game_root.add_child(_loop_sim)
		_loop_sim.setup(Game.mission_index, Game.difficulty, players, seed_v)
		replica = Replica.new(world)
	hud = Hud.new()
	hud.theme = UiKit.theme()
	hud_layer.add_child(hud)
	hud.bind(world, players)
	net_table = NetTable.new()
	net_table.players = players
	net_table.replica = replica
	net_table.force = args.has("nettable")
	hud_layer.add_child(net_table)
	world.toast(world.mission.name, UiKit.AMBER)
	if world.tutorial != null and args.has("tutorial-step"): # depuração/screenshot: começa no passo N (1 = primeiro)
		world.tutorial.step = clampi(int(args["tutorial-step"]) - 1, 0, Tutorial.STEPS.size() - 1)
	screen = Screen.PLAYING
	_net_frame = 0
	_client_outcome_t = 0.0
	if args.has("stress"):
		_start_stress()


## --stress: 180 insetos imortais + 40 soldados; mede o frame RENDERIZADO após 6 s e sai.
func _start_stress() -> void:
	for i in 180:
		var b := world.spawn_bug("bug", Vector2(760 + (i % 15) * 30, 40 + (i / 15) * 48), 0.0)
		if b != null:
			b.hp = 99999.0
			b.max_hp = 99999.0
	for i in 40:
		world.spawn_soldier(Vector2(120 + (i % 8) * 28, 180 + (i / 8) * 40), 0, 0.0)
	for c in world.commanders:
		c.god = true
	await get_tree().create_timer(6.0).timeout
	var fps := Engine.get_frames_per_second()
	var proc := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var phys := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	print("STRESS fps=%d process=%.2fms physics=%.2fms bugs=%d soldiers=%d decals=%d particles=%d draw_calls=%d" % [
		fps, proc, phys, world.bugs.size(), world.soldiers.size(), world.decal_layer.decal_count(), world.fx.parts.size(),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	get_tree().quit()


func _end_world() -> void:
	stage.set_active(false)
	_cam = Vector2.INF
	if world != null:
		world.queue_free()
		world = null
	if _loop_sim != null:
		_loop_sim.queue_free()
		_loop_sim = null
	if replica != null and replica.predictor != null:
		replica.predictor.free_nodes()
	replica = null
	if hud != null:
		hud.queue_free()
		hud = null
	if net_table != null:
		net_table.queue_free()
		net_table = null


func show_pause() -> void:
	if Net.is_online():
		_show_net_overlay()
		return
	screen = Screen.PAUSED
	var root := _screen_root(0.55)
	var box := _center_box(root)
	box.add_child(UiKit.label(L.t("PAUSE_TITLE"), 40, UiKit.AMBER, HORIZONTAL_ALIGNMENT_CENTER))
	var cont := UiKit.button(L.t("PAUSE_RESUME"), _resume)
	box.add_child(cont)
	box.add_child(UiKit.button(L.t("PAUSE_RESTART"), start_mission.bind(-1, -1)))
	var back_pause := func() -> void:
		show_pause()
		_focus_index(2)
	box.add_child(UiKit.button(L.t("MENU_AUDIO"), show_audio.bind(back_pause)))
	if _is_tutorial():
		box.add_child(UiKit.button(L.t("TUT_SKIP"), _skip_tutorial))
	box.add_child(UiKit.button(L.t("PAUSE_MAIN_MENU"), show_menu))
	cont.grab_focus.call_deferred()


## Menu ÁUDIO: volume geral, música, efeitos do jogo e interface (0–100%, salvo). Abre pelo menu principal,
## pela pausa (ESC) e, em rede, pelo menu por cima da partida (keep_screen: a partida continua rodando).
func show_audio(back: Callable, keep_screen: bool = false) -> void:
	_audio_back = back
	if not keep_screen:
		screen = Screen.AUDIO
	var root := _screen_root(0.6 if world != null else 0.0)
	if world == null:
		_background(root)
	if keep_screen:
		_overlay = true # em rede: o menu fica por cima e a partida continua
	var box := _center_box(root)
	var v := _panel(box, 680)
	v.add_child(UiKit.label(L.t("AUDIO_TITLE"), 34, UiKit.AMBER, HORIZONTAL_ALIGNMENT_CENTER))
	var first: HSlider = null
	for key in Game.VOLUME_KEYS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		v.add_child(row)
		var lab := UiKit.label(L.t(AUDIO_LABELS[key]), 18)
		lab.custom_minimum_size = Vector2(230, 0)
		row.add_child(lab)
		var s := HSlider.new()
		s.min_value = 0
		s.max_value = 100
		s.step = 5
		s.value = roundf(float(Game.volume[key]) * 100.0)
		s.custom_minimum_size = Vector2(300, 30)
		s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s.focus_mode = Control.FOCUS_ALL
		row.add_child(s)
		var pct := UiKit.label("%d%%" % int(s.value), 18, UiKit.AMBER)
		pct.custom_minimum_size = Vector2(70, 0)
		row.add_child(pct)
		s.value_changed.connect(func(val: float) -> void:
			Game.volume[key] = val / 100.0
			pct.text = "%d%%" % int(val)
			Sfx.apply_volumes()
			# amostra do canal, para ouvir o nível
			if key == "sfx" or key == "master":
				Sfx.play("shot")
			elif key == "ui":
				Sfx.play("ui_move"))
		s.focus_entered.connect(func(): Sfx.play("ui_move"))
		if first == null:
			first = s
	v.add_child(UiKit.label(L.t("AUDIO_HELP"), 14, UiKit.DIM, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UiKit.button(L.t("BACK"), _close_audio, 680))
	first.grab_focus.call_deferred()


func _close_audio() -> void:
	Game.save()
	var back := _audio_back
	_audio_back = Callable()
	if back.is_valid():
		back.call()
	else:
		show_menu()


## Fecha o menu que fica por cima da partida em rede; do ÁUDIO, volta para esse menu.
func _close_overlay() -> void:
	if _audio_back.is_valid():
		_close_audio()
	else:
		_clear_ui()


## Em rede a partida não pausa: só abre um menu por cima.
func _show_net_overlay() -> void:
	var root := _screen_root(0.35)
	_overlay = true
	var box := _center_box(root)
	box.add_child(UiKit.label(L.t("NETPAUSE_TITLE"), 28, UiKit.AMBER, HORIZONTAL_ALIGNMENT_CENTER))
	var back := UiKit.button(L.t("NETPAUSE_BACK"), _clear_ui)
	box.add_child(back)
	box.add_child(UiKit.button(L.t("MENU_AUDIO"), show_audio.bind(_show_net_overlay, true)))
	if Net.is_host():
		box.add_child(UiKit.button(L.t("NETPAUSE_END"), Net.back_to_lobby))
	box.add_child(UiKit.button(L.t("NETPAUSE_LEAVE"), show_net_menu.bind("")))
	back.grab_focus.call_deferred()


func show_result() -> void:
	screen = Screen.RESULT
	var win := world.outcome == "victory"
	if Game.mission_index == Missions.TUTORIAL_INDEX:
		_show_tutorial_result(win)
		return
	if win:
		Game.mission_won(Game.mission_index, world.merit)
	else:
		Game.add_merit(world.merit / 2)
	var root := _screen_root(0.6)
	var box := _center_box(root)
	var v := _panel(box, 620)
	v.add_child(UiKit.label(L.t("RESULT_WIN") if win else L.t("RESULT_LOSE"), 36, Color("7dff6b") if win else Color("ff5a5a"), HORIZONTAL_ALIGNMENT_CENTER))
	v.add_child(UiKit.label(L.t(world.outcome_reason), 18, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var s: Dictionary = world.stats
	var t := int(world.time)
	for line in [
		L.t("RESULT_TIME", {time = "%d:%02d" % [t / 60, t % 60]}),
		L.t("RESULT_KILLS", {k = s.kills, m = s.mothers}),
		L.t("RESULT_NESTS", {n = s.nests, f = s.flowers}),
		L.t("RESULT_LOSSES", {t = s.troops_lost, c = s.commander_deaths}),
		L.t("RESULT_MERIT_WIN" if win else "RESULT_MERIT_LOSE", {m = world.merit if win else world.merit / 2, total = Game.merit_total}),
	]:
		v.add_child(UiKit.label(line, 17, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	if Net.is_online():
		_result_buttons_net(box, win)
		return
	var first: Button
	if win and Game.mission_index + 1 < Missions.count():
		var next_m := func() -> void:
			Game.mission_index += 1
			show_briefing()
		first = UiKit.button(L.t("RESULT_NEXT"), next_m, 620)
		box.add_child(first)
	if not win:
		var cost: int = Bal.MERIT.continue_cost
		var cont_m := func() -> void:
			if Game.spend_merit(cost):
				_continue_mission()
		var cb := UiKit.button(L.t("RESULT_CONTINUE", {c = cost}), cont_m, 620)
		cb.disabled = Game.merit_total < cost
		box.add_child(cb)
		if not cb.disabled:
			first = cb
	var retry := UiKit.button(L.t("RESULT_RETRY"), start_mission.bind(-1, -1), 620)
	box.add_child(retry)
	box.add_child(UiKit.button(L.t("PAUSE_MAIN_MENU"), show_menu, 620))
	(first if first != null else retry).grab_focus.call_deferred()


func _result_buttons_net(box: VBoxContainer, win: bool) -> void:
	var first: Button = null
	if Net.is_host():
		if win and Net.lobby_mission + 1 < Missions.count():
			var next_m := func() -> void:
				Net.set_lobby(Net.lobby_mission + 1, Net.lobby_difficulty)
				Net.start_game(randi())
			first = UiKit.button(L.t("RESULT_NEXT_ALL"), next_m, 620)
			box.add_child(first)
		var retry := UiKit.button(L.t("RESULT_RETRY_ALL"), func(): Net.start_game(randi()), 620)
		box.add_child(retry)
		if first == null:
			first = retry
		box.add_child(UiKit.button(L.t("RESULT_BACK_LOBBY"), Net.back_to_lobby, 620))
	else:
		box.add_child(UiKit.label(L.t("RESULT_WAIT_HOST"), 17, UiKit.TEXT, HORIZONTAL_ALIGNMENT_CENTER))
	var leave := UiKit.button(L.t("NETPAUSE_LEAVE"), show_net_menu.bind(""), 620)
	box.add_child(leave)
	(first if first != null else leave).grab_focus.call_deferred()


## Continue: mesma missão, mesmo estado, tropas repostas e um esquadrão de apoio pousando com cada comandante.
func _continue_mission() -> void:
	_clear_ui()
	world.continue_after_defeat(Bal.DIFFICULTY[Game.difficulty].troops)
	screen = Screen.PLAYING


# =============================================================================
# loop
# =============================================================================

func _physics_process(_delta: float) -> void:
	if screen == Screen.PLAYING and world != null:
		if Net.is_client():
			_tick_client()
		elif _loop_sim != null:
			_tick_loopback()
		elif not world.replica:
			_tick_sim() # (um mundo-réplica nunca simula: acontece por 1 quadro quando o cliente sai da rede)
		if Input.is_action_just_pressed("pause") and Time.get_ticks_msec() > _no_pause_until:
			if not _overlay:
				show_pause()
			else:
				_close_overlay() # ESC/START de novo fecha o menu de rede (ou volta do ÁUDIO para ele)
		if Input.is_action_just_pressed("debug_win") and OS.is_debug_build() and not world.replica:
			world.debug_kill_nests()
	elif screen == Screen.PAUSED and Input.is_action_just_pressed("pause"):
		_resume()
	elif screen == Screen.AUDIO and Input.is_action_just_pressed("pause") and world != null:
		_close_audio() # START no controle volta para a pausa


## Jogo local ou HOST: lê comandos, simula e (host) envia estado + eventos.
func _tick_sim() -> void:
	for c in world.commanders:
		if not Net.is_online():
			InputSetup.read_into(c, Game.players)
		elif c.pid == Net.my_pid:
			InputSetup.read_into(c, 1, 0)
		else:
			Net.apply_remote(c)
	world.update(STEP)
	if Net.is_host():
		_net_frame += 1
		if _net_frame % Net.SNAPSHOT_EVERY == 0:
			Net.broadcast_state(Snapshot.encode(world, Net.acked), world.net_events)
			world.net_events = []
	if world.outcome != "" and world.outcome_timer > 2.5:
		show_result()


## CLIENTE: só manda os comandos; o desenho vem do Replica (em _process).
func _tick_client() -> void:
	var cmd: CmdInput
	if args.has("net-bot"):
		cmd = _bot_cmd()
	else:
		cmd = InputSetup.sample(0, 1)
	if replica != null and replica.predictor != null:
		replica.predictor.next_cmd(cmd)
		Net.send_input(replica.predictor.history)
	if world.outcome != "":
		_client_outcome_t += STEP
		if _client_outcome_t > 2.5:
			show_result()


var _bot := CmdInput.new()


func _bot_cmd() -> CmdInput:
	var a := Time.get_ticks_msec() / 1500.0
	_bot.move = Vector2(cos(a), sin(a))
	_bot.fire = true
	if Engine.get_physics_frames() % 240 == 0:
		_bot.grenade_n = (_bot.grenade_n + 1) & 255
	return _bot


## --loopback: o mundo-fantasma simula com os comandos locais; o visível é uma réplica.
func _tick_loopback() -> void:
	for c in _loop_sim.commanders:
		InputSetup.read_into(c, Game.players)
	_loop_sim.update(STEP)
	_net_frame += 1
	if _net_frame % Net.SNAPSHOT_EVERY == 0:
		replica.push_snapshot(Snapshot.encode(_loop_sim))
		replica.push_events(_loop_sim.net_events)
		_loop_sim.net_events = []
	if world.outcome != "":
		_client_outcome_t += STEP
		if _client_outcome_t > 2.5:
			show_result()


func _resume() -> void:
	_clear_ui()
	screen = Screen.PLAYING


var _hp_seen := {} # pid -> [vida, morto] no quadro anterior


## Depuração visual: dispara efeitos num instante marcado, sem mexer na simulação.
func _fx_demo() -> void:
	if args.has("fx-demo") and world.time >= float(args["fx-demo"]):
		args.erase("fx-demo")
		var p: Vector2 = world.commanders[0].position + Vector2(130, -20)
		world.fx.explosion(p, 1.0)
		world.fx.spark(p + Vector2(-70, 40), 8)
		world.fx.smoke(p + Vector2(60, 50))
		world.fx.muzzle(world.commanders[0].position + Vector2(14, -14), 0.0)
	if args.has("hurt-demo") and world.time >= float(args["hurt-demo"]):
		args.erase("hurt-demo")
		stage.add_hurt(1.0)
	if args.has("support-demo") and world.time >= float(args["support-demo"]):
		args.erase("support-demo")
		world.merit += Bal.SUPPORT.squad.cost + 30
		world.call_support(world.commanders[0], "squad")
	if args.has("reactor-demo") and world.time >= float(args["reactor-demo"]) and world.crystal != null \
			and world.generator != null:
		args.erase("reactor-demo") # entrega o cristal ao reator (cerco começa) com o mapa todo visto e os ninhos limpos
		world.seen.fill(1)
		for n in world.nests.duplicate():
			if n.kind == "nest":
				world.kill_enemy(n)
		var rc: Commander = world.commanders[0]
		rc.position = world.crystal.p
		world.crystal.carried = true
		world.crystal.carrier = rc
		rc.carrying = true
		world._on_crystal_taken()
		rc.position = world.generator.position + Vector2(70, -40)
		world._deliver_crystal()
	if args.has("temple-demo") and world.time >= float(args["temple-demo"]) and world.crystal != null:
		args.erase("temple-demo") # pega o cristal com o P1 e o pelotão dentro do templo (desabamento, screenshot)
		var tc: Commander = world.commanders[0]
		tc.position = world.crystal.p + Vector2(-70, 10)
		var ti := 0
		for s in world.soldiers:
			s.position = tc.position + Vector2(-40 + (ti % 4) * 24, -30 + (ti / 4) * 26)
			ti += 1
		world.crystal.carried = true
		world.crystal.carrier = tc
		tc.carrying = true
		world._on_crystal_taken()
		world.collapse_t = 0.0
	if args.has("cave-demo") and world.time >= float(args["cave-demo"]):
		args.erase("cave-demo")
		_cave_demo()


## Depuração (screenshot): cristal com o P1 na extração, pelotão e tanque em volta e dois conjuntos de sacos.
func _cave_demo() -> void:
	var c: Commander = world.commanders[0]
	if world.crystal == null or world.extraction == Vector2.INF:
		return
	c.position = world.extraction + Vector2(40, -20)
	world.crystal.carried = true
	world.crystal.carrier = c
	c.carrying = true
	world._on_crystal_taken()
	var i := 0
	for s in world.soldiers:
		s.position = c.position + Vector2(-30 + (i % 3) * 22, 30 + (i / 3) * 20)
		i += 1
	for rb in world.robots:
		rb.position = c.position + Vector2(-60, -50)
	if world.settings.get("sandbags", false):
		for f in [0.0, -PI / 2.0]:
			c.face = f
			c.sandbag_kits = 3
			c.build_cells = []
			for cell in world.sandbag_plan(c):
				if world.sandbag_cell_ok(cell):
					c.build_cells.append(cell)
			world.place_sandbags(c)
	c.face = 0.0


## Pulso vermelho na tela quando um comandante DESTE jogador perde vida (só leitura do estado).
func _watch_damage() -> void:
	for c in world.commanders:
		if Net.is_online() and c.pid != Net.my_pid:
			continue
		var prev: Array = _hp_seen.get(c.pid, [c.hp, c.dead])
		if c.dead and not prev[1]:
			stage.add_hurt(1.0)
		elif not c.dead and c.hp < float(prev[0]) - 0.01:
			stage.add_hurt(clampf((float(prev[0]) - c.hp) / maxf(1.0, c.max_hp) * 4.0, 0.35, 1.0))
		_hp_seen[c.pid] = [c.hp, c.dead]


func _process(delta: float) -> void:
	# música só nas telas de menu (fora da partida, da pausa e do resultado)
	Sfx.set_music(screen in [Screen.MENU, Screen.SELECT, Screen.BRIEFING, Screen.NET_MENU, Screen.LOBBY, Screen.CREDITS]
		or (screen == Screen.AUDIO and world == null))
	if replica != null and world != null and screen in [Screen.PLAYING, Screen.RESULT]:
		replica.render(delta)
	if world != null and screen == Screen.PLAYING:
		_watch_damage()
		_fx_demo()
	if shake > 0.0:
		shake = maxf(0.0, shake - delta * 30.0)
		stage.set_shake(Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake)
	else:
		stage.set_shake(Vector2.ZERO)
	if world != null and screen in [Screen.PLAYING, Screen.PAUSED, Screen.RESULT, Screen.AUDIO, Screen.INTRO]:
		_update_camera(delta)
	if _shot_timer >= 0.0:
		_shot_timer -= delta
		if _shot_timer < 0.0:
			_save_shot(args.shot)
	if _quit_timer >= 0.0:
		_quit_timer -= delta
		if _quit_timer < 0.0:
			_quit_timer = -1.0
			_net_log()
			Net.leave()
			get_tree().quit()
	if args.has("net-log"):
		_log_t += delta
		if _log_t >= 2.0:
			_log_t = 0.0
			_net_log()


## Câmera dos mapas maiores que a tela: segue o centro dos comandantes deste PC (em rede, o próprio), presa às
## bordas do mapa. No co-op local, a tela é uma só: quem tenta sair dela fica preso na borda (world.leash).
var _cam := Vector2.INF
var _no_pause_until := 0


func _update_camera(delta: float) -> void:
	var view := Vector2(Bal.WORLD_W, Bal.WORLD_H)
	var mapsz := Vector2(world.map_w, world.map_h)
	if mapsz.x <= view.x and mapsz.y <= view.y:
		_cam = Vector2.INF
		world.leash = Rect2()
		stage.set_camera(Vector2.ZERO)
		if hud != null:
			hud.camera = Vector2.ZERO
		return
	var sum := Vector2.ZERO
	var n := 0
	for c in world.commanders:
		if c.dead or c.disconnected or (Net.is_online() and c.pid != Net.my_pid):
			continue
		sum += c.position
		n += 1
	var center := sum / n if n > 0 else (world.lz if _cam == Vector2.INF else _cam + view * 0.5)
	var target := (center - view * 0.5).clamp(Vector2.ZERO, mapsz - view)
	_cam = target if _cam == Vector2.INF else _cam.lerp(target, 1.0 - exp(-delta * 6.0))
	var cam := _cam.round()
	stage.set_camera(cam)
	if hud != null:
		hud.camera = cam
	# trava do co-op local: todos os comandantes deste PC ficam dentro da tela (um pouco para dentro da borda)
	var local_many := not Net.is_online() and world.commanders.size() > 1
	world.leash = Rect2(cam + Vector2(28, 28), view - Vector2(56, 56)) if local_many else Rect2()


func _net_log() -> void:
	if not args.has("net-log"):
		return
	var st: Dictionary = Net.stats
	var info := "mode=%s screen=%d players=%d" % [["offline", "host", "client"][Net.mode], screen, Net.player_count()]
	if world != null:
		var p2 := "-"
		if world.commanders.size() > 1:
			var c2: Commander = world.commanders[1]
			p2 = "(%d,%d)%s" % [c2.position.x, c2.position.y, " morto" if c2.dead else ""]
		info += " t=%.1f bugs=%d soldiers=%d P2=%s" % [world.time, world.bugs.size(), world.soldiers.size(), p2]
	if Net.is_host():
		var kb: float = st.bytes_out / 1024.0
		info += " snaps_out=%d kb_out=%.0f inputs_in=%d" % [st.snapshots_out, kb, st.inputs_in]
	elif Net.is_client() and replica != null:
		info += " snaps_in=%d render_tick=%.0f decals=%d" % [st.snapshots_in, replica.render_tick, world.decal_layer.decal_count()]
		var me: Dictionary = Net.netinfo.get(Net.my_pid, {})
		info += " link=%s" % (Net.online_link if Net.online_link != "" else "ip")
		info += " rtt=%.0f delay_ms=%.0f jitter=%.1f snap_loss=%.1f%% pred_err=%.1f pending=%d" % [
			float(me.get("rtt", -1.0)), replica.delay_ticks * 1000.0 / 60.0, replica.jitter_ms, replica.snap_loss * 100.0,
			replica.predictor.err_avg if replica.predictor != null else 0.0,
			replica.predictor.history.size() if replica.predictor != null else 0]
	print("NET ", info)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		# B do controle (ESC é "pause" e já é tratado em _physics_process): fecha a pausa e o menu de rede
		if not event.is_action("pause"):
			if screen == Screen.PAUSED:
				_resume()
				return
			if screen == Screen.PLAYING and _overlay:
				_close_overlay()
				get_viewport().set_input_as_handled()
				return
		match screen:
			Screen.PLAY, Screen.OPTIONS:
				_menu_focus(0 if screen == Screen.PLAY else 1)
			Screen.CREDITS:
				_menu_focus(3)
			Screen.SINGLE, Screen.MULTI:
				_play_focus(0 if screen == Screen.SINGLE else 1)
			Screen.SELECT:
				_select_back_go()
			Screen.BRIEFING:
				show_select()
			Screen.NET_MENU:
				show_multi()
			Screen.AUDIO:
				_close_audio()


## Screenshot de todas as missões numa execução só (comparar antes/depois sem abrir seis janelas).
func _shot_all(dir: String) -> void:
	var wait := float(args.get("shot-after", "8"))
	for i in Missions.count():
		Game.mission_index = i
		start_mission()
		await get_tree().create_timer(wait).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/m%d.png" % [dir, i + 1])
	print("SCREENSHOTS salvos em ", dir)
	get_tree().quit()


func _save_shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("SCREENSHOT salvo em ", path)
	if args.has("quit-after-shot"):
		Net.leave()
		get_tree().quit()
