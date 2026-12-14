class_name World
extends Node2D
## WORLD — estado completo de uma missão + loop de simulação em passo fixo.
## Porte de src/game/world.js do MVP, agora com até 4 comandantes (co-op local).
## Comunicação com HUD/Main por sinais (toast, shake) e pelo estado público (troops, outcome...).

signal toast_requested(text: String, color: Color)
signal shake_requested(amount: float)
## Explosão: o palco distorce a tela em volta (só aparência; emitido por Fx no mundo que apresenta).
signal shock_requested(pos: Vector2, power: float)

const TILE_KIND := {
	".": Grid.GROUND, ",": Grid.GROUND, ":": Grid.GROUND, "_": Grid.GROUND, "f": Grid.GROUND, "x": Grid.GROUND,
	"#": Grid.ROCK, "^": Grid.ROCK, "~": Grid.ACID, "=": Grid.WALL, "+": Grid.GATE, "w": Grid.WEB, "o": Grid.WATER,
}
const PICKUP_INFO := {
	reinforce = { label = "PICK_REINFORCE", color = Color("ffd166") },
	airstrike = { label = "PICK_AIRSTRIKE", color = Color("ff9f43") },
	robot = { label = "PICK_ROBOT", color = Color("9fe8ff") },
	flame = { label = "PICK_FLAME", color = Color("ff7b39") },
	plasma = { label = "PICK_PLASMA", color = Color("7af5ff") },
	grenades = { label = "PICK_GRENADES", color = Color("c3ff6b") },
}

var mission: Dictionary
var diff: Dictionary
var diff_key := "normal"
var crowd := 1.0 # escala do enxame pelo número de jogadores (Bal.PLAYER_SCALE.spawn)
var mother_cap := 3 # matriarcas vivas no máximo (Bal.MOTHER.max_alive × jogadores)
var pressure := 1.0 # multiplicador das hordas desta missão nesta dificuldade (settings.pressure)
var rng := RandomNumberGenerator.new()
var grid: Grid
var time := 0.0
var frame := 0
var next_uid := 1

var commanders: Array = []
var soldiers: Array = []
var robots: Array = []
var bugs: Array = []
var nests: Array = []
var flowers: Array = []
var pickups: Array = []
var vehicles: Array = []
var walls := {} # índice da célula -> Prop
var switches: Array = []
var ambushes: Array = [] # Dictionary: p, t, n, done (emboscadas e hordas)
var turrets: Array = [] # Prop "turret" (metralhadoras de ponto)
var hazards: Array = [] # Dictionary: p, r, t, tick (poças de ácido da matriarca)
var sentinel_cells: Array = [] # Vector2: nichos das sentinelas ('D'); no templo elas brotam de novo ali
var collapse_t := 0.0 # templo: próxima pedra do teto (depois do alarme)
var regrow_t := 0.0 # templo: próxima sentinela que brota
var regrow_toast := false
var sandbag_hint := false # aviso de começo de missão: que botão monta os sacos de areia
# desembarque (settings.landings / beach_pressure; Bal.LANDING)
var reserve := -1 # soldados ainda no navio (-1 = missão sem lanchas)
var landing_t := 0.0
var landing_tank_t := 0.0
var landing_started := false
var landing_pid := 0 # dono da próxima lancha (rodízio entre os comandantes)
var perches_total := 0
var beachhead: Prop = null # bandeira 'B' fincada: lanchas, renascimento e tanque chegam ali
var mothers: Array = [] # matriarcas vivas (reconstruída a cada quadro)
var horde_timer := 0.0
var horde_count := 0
var horde_toast_at := -99.0
var rage_at := -1.0 # quando a colmeia se enfureceu (todos os ninhos caíram e a missão tem hordes.after_nests)
var clear_timer := 0.0
var generator: Prop = null
var tutorial: Tutorial = null # roteiro da fase de treinamento (objetivo "tutorial")
## Comboio (objetivo "escort"): estrada em casas e centros, próxima casa, estado e distância andada
var convoy_cells: Array = [] # Vector2i de 'G' até 'E'
var convoy_path: Array = [] # Vector2 (centro de cada casa)
var convoy_i := 0
var convoy_state := "" # moving | no_escort | blocked | wall | arrived
var convoy_toast_at := -99.0
var convoy_moved := 0.0
var crystal = null # Dictionary: p, carried, carrier
var crystal_taken_at := -1.0 # quando o cristal foi pego pela 1ª vez (alarme e settings.hordes.after_crystal)
var altar: Prop = null # 'K': cristal solto num altar (retrieve sem coração)
var extract_left := -1.0 # settings.extraction_wait: segundos até a nave chegar (-1 = ainda não chamada)
var extract_done := false
var _ship_sent := false
var waves_calm := false # settings.hordes.waves: entre duas ondas
var mother_wave_t := 0.0 # settings.hordes.mothers: tempo até a próxima matriarca pelas laterais
var sentinel_toast_at := -99.0
var webs := {} # índice da célula -> Prop (teia 'w')
var web_broken := {} # índice -> quando caiu (settings.webs_regrow)
var sandbag_cells := {} # índice -> pid (muros montados pelos comandantes, settings.sandbags)
var sandbag_sets: Array = [[], [], [], []] # por comandante: conjuntos montados (do mais antigo ao mais novo)
var extraction := Vector2.INF
var lz := Vector2.ZERO
var map_w := float(Bal.WORLD_W) # tamanho do mundo em px (o do mapa; maior que a tela nos mapas com rolagem)
var map_h := float(Bal.WORLD_H)
## Trava do co-op local nos mapas com rolagem (a tela é uma só): os comandantes não saem deste retângulo. Vazio = sem
## trava (uma tela, um jogador, rede e testes). Quem define é a câmera (main.gd), só neste PC.
var leash := Rect2()
## Névoa (settings.fog): casas já vistas pelo time. Ninho em casa nunca vista dorme (não solta inseto). É regra, então
## a simulação tem a própria cópia (determinística); o desenho da névoa é o FogLayer.
var fog_on := false
var seen := PackedByteArray()
var fog_layer: FogLayer = null
## Objetivo `reactor`: o cristal entregue ao lado do reator ('G') liga a contagem (objective.time); o cerco dura até ela
## chegar a zero. -1 = ainda não começou.
var reactor_t := -1.0
var siege_at := -1.0
var nest_cells: Array = []
var fertile_cells: Array = []
var acid_cells: Array = [] # Vector2 (centro) — bolhas animadas

var troops := 10
var merit := 0
var support_cd := {} # recarga restante (s) de cada apoio da barra, chave de Bal.SUPPORT.order
var stats := { kills = 0, mothers = 0, nests = 0, flowers = 0, troops_lost = 0, commander_deaths = 0, pickups = 0, supports = 0 }
var outcome := ""
var outcome_reason := ""
var outcome_timer := 0.0
var settings := {}
var flower_timer := 0.0
var pickup_timer := 0.0
var ambush_timer := 0.0
var flow_index := 0
var total_nests := 0
var wall_toast_at := -99.0

var bug_hash: SpatialHash
var human_hash: SpatialHash
var ff_bug: FlowField
var ff_flower: FlowField
var ff_enemy: FlowField
var ff_cmd: Array = []
var tmp_a: Array = []
var tmp_b: Array = []

## Rede (fase 0): a simulação não fala direto com som/partículas/decalques/HUD; tudo passa por
## sfx()/record()/toast()/shake(). No host, `recording` guarda os eventos para enviar aos clientes.
var recording := false
## Rede: comandante dono dos eventos gravados agora (tiro dele: som e clarão). O cliente desse jogador já
## desenhou esses efeitos na hora (previsão) e pula os eventos dele. -1 = ninguém.
var event_owner := -1
var _wall_sent := {} # rede: célula -> último nível de vida de muro gravado (0..WALL_LEVELS, -1 = caiu)
const WALL_LEVELS := 31
var net_events: Array = [] # [quadro, tipo, args]
## false = mundo "fantasma" (só simula e grava eventos; não toca som nem cria partículas).
var present := true
## true = mundo do cliente: não simula, só recebe estado (Replica).
var replica := false
var replica_objective: Array = ["", {}] # [chave, valores] vindos do host

## false nos mundos que só simulam (fantasma, testes sem janela): nada de luz, sombra ou relevo.
var visuals := true
## Testes: liga a parte visual mesmo sem janela, para exercitar o código de luz e sombra.
static var headless_visuals := false
var amb: Dictionary # clima visual da missão (Ambience)
var walls_version := 0 # muda quando um muro cai (muros vizinhos e sombras se redesenham)
var unit_tint := Color.WHITE # humanos um pouco mais claros que o cenário nos climas escuros

const CHUNK := 128 # o chão é cortado em blocos: o motor aceita 16 luzes por item desenhado

var ground: Node2D
var acid_glow: Node2D
var decal_layer: WorldLayer
var web_layer: Node2D
var shadow_layer: WorldLayer
var shadows: Shadows
var rocks: Node2D
var lights: Lighting
var atmo: Atmosphere
var entities: Node2D
var projectiles: Projectiles
var fx: Fx
var overlay: WorldLayer
var air: Node2D


# =============================================================================
# carregamento
# =============================================================================

func setup(mission_index: int, difficulty: String, players: int, seed_v: int = 1337) -> void:
	mission = Missions.get_mission(mission_index)
	diff_key = difficulty
	diff = Bal.DIFFICULTY[difficulty].duplicate()
	rng.seed = seed_v
	var mrows: Array = mission.map # tamanho do mundo = tamanho do mapa (40×20 é uma tela; maiores rolam)
	grid = Grid.new(String(mrows[0]).length(), mrows.size())
	map_w = float(grid.cols * Bal.TILE)
	map_h = float(grid.rows * Bal.TILE)
	troops = diff.troops
	settings = { max_flowers = Bal.FLOWER.max_on_map, ambush = true, pickup_interval = 1.0 }
	settings.merge(mission.get("settings", {}), true)
	troops += int(settings.get("troops_bonus", 0)) # missões longas começam com reserva maior
	if settings.has("bug_difficulty"): # missão difícil por padrão: insetos sempre nesta dificuldade; a escolhida
		diff = Bal.DIFFICULTY[settings.bug_difficulty].duplicate() # só muda as tropas e o apoio (lanchas)
	if settings.has("landings"):
		reserve = int(_landing_val("reserve"))
	var extra := maxi(0, players - 1)
	crowd = 1.0 + float(Bal.PLAYER_SCALE.spawn) * extra
	mother_cap = roundi(Bal.MOTHER.max_alive * (1.0 + float(Bal.PLAYER_SCALE.mothers) * extra))
	var pr: Dictionary = settings.get("pressure", {})
	pressure = float(pr.get(difficulty, 1.0))
	var ez: Dictionary = settings.get("ease", {})
	var ease_k: float = float(ez.get(difficulty, 1.0))
	if ease_k != 1.0: # alívio da missão neste nível: menos nascimento, escalada mais lenta, emboscadas mais espaçadas
		diff.spawn = float(diff.spawn) * ease_k
		diff.escalation = float(diff.escalation) * ease_k
		diff.ambush = float(diff.ambush) / ease_k
	flower_timer = Bal.FLOWER.respawn_interval
	horde_timer = 0.0 # primeira horda exatamente em settings.hordes.start
	pickup_timer = rng.randf_range(Bal.PICKUPS.spawn_min, Bal.PICKUPS.spawn_max) * settings.pickup_interval * 0.6
	ambush_timer = Bal.AMBUSH.start_after

	bug_hash = SpatialHash.new(int(map_w), int(map_h), 32.0)
	human_hash = SpatialHash.new(int(map_w), int(map_h), 32.0)
	ff_bug = FlowField.new(grid, Grid.MODE_BUG)
	ff_flower = FlowField.new(grid, Grid.MODE_BUG)
	ff_enemy = FlowField.new(grid, Grid.MODE_HUMAN)

	amb = Ambience.of(mission)
	visuals = present and (headless_visuals or DisplayServer.get_name() != "headless")
	if visuals and Game.gfx >= 1:
		var ub: float = amb.get("unit_boost", 1.0)
		unit_tint = Color(ub, ub, ub)
	fog_on = settings.get("fog", false)
	if fog_on:
		seen.resize(grid.n)
		var rv: Array = settings.get("reveal", [])
		if rv.size() == 4: # a base começa revelada
			for y in range(int(rv[1]), int(rv[3]) + 1):
				for x in range(int(rv[0]), int(rv[2]) + 1):
					seen[grid.idx(x, y)] = 1
	_make_layers()
	_load_map(players)
	if mission.objective.type == "tutorial":
		tutorial = Tutorial.new(self)
	if mission.objective.type == "escort":
		convoy_cells = Missions.road_path(mission.map)
		for c in convoy_cells:
			convoy_path.append(grid.center(c.x, c.y))
		convoy_i = 1 # a casa 0 é onde o gerador já está
		convoy_state = "moving"
	_build_ground(seed_v)
	lights.build_fixed()
	total_nests = 0
	for n in nests:
		if n.kind == "nest":
			total_nests += 1
		elif n.kind == "perch":
			perches_total += 1
	_recompute_all_flows()


func _make_layers() -> void:
	# contêiner: precisa do bit de brilho para os filhos emissivos entrarem no buffer (ver Stage)
	visibility_layer = Stage.LAYER_BOTH
	ground = Node2D.new()
	ground.name = "Ground"
	add_child(ground)
	acid_glow = Node2D.new()
	acid_glow.name = "AcidGlow"
	add_child(acid_glow)
	decal_layer = WorldLayer.new()
	decal_layer.name = "Decals"
	decal_layer.world = self
	decal_layer.mode = WorldLayer.Mode.DECALS
	add_child(decal_layer)
	web_layer = Node2D.new() # teias: rentes ao chão, embaixo das sombras e das unidades
	web_layer.name = "Webs"
	add_child(web_layer)
	shadow_layer = WorldLayer.new()
	shadow_layer.name = "Shadows"
	shadow_layer.world = self
	shadow_layer.mode = WorldLayer.Mode.SHADOWS
	add_child(shadow_layer)
	if visuals and Game.gfx >= 1:
		shadows = Shadows.new()
		shadows.name = "SunShadows"
		shadows.setup(self)
		add_child(shadows)
	rocks = Node2D.new()
	rocks.name = "Rocks"
	add_child(rocks)
	entities = Node2D.new()
	entities.name = "Entities"
	entities.y_sort_enabled = true
	add_child(entities)
	projectiles = Projectiles.new()
	projectiles.name = "Projectiles"
	projectiles.world = self
	add_child(projectiles)
	fx = Fx.new()
	fx.name = "Fx"
	fx.world = self
	add_child(fx)
	air = Node2D.new()
	air.name = "Air"
	add_child(air)
	atmo = Atmosphere.new()
	atmo.name = "Atmosphere"
	atmo.setup(self)
	add_child(atmo)
	lights = Lighting.new()
	lights.name = "Lights"
	lights.setup(self)
	add_child(lights)
	overlay = WorldLayer.new()
	overlay.name = "Overlay"
	overlay.world = self
	overlay.mode = WorldLayer.Mode.OVERLAY
	add_child(overlay)
	if fog_on and visuals:
		fog_layer = FogLayer.new()
		fog_layer.setup(self)
		add_child(fog_layer)


## Chão (base) e platôs (topo) em blocos, com mapa de relevo, mais o brilho próprio do ácido.
func _build_ground(seed_v: int) -> void:
	var gb: Dictionary = GroundBuilder.build(grid, mission.theme, nest_cells, seed_v)
	var base: Image = gb.base
	var top: Image = gb.top
	var base_n: Texture2D = null
	var top_n: Texture2D = null
	if visuals:
		var sat: float = amb.get("ground_sat", 1.0)
		if sat != 1.0:
			base.adjust_bcs(1.0, 1.0, sat)
			top.adjust_bcs(1.0, 1.0, sat)
		var base_relief := GroundBuilder.normal_map(base, 3.6, [])
		if mission.theme != "hive" and mission.theme != "cave":
			GroundBuilder.add_dunes(base_relief, grid, seed_v)
		base_n = ImageTexture.create_from_image(base_relief)
		top_n = ImageTexture.create_from_image(GroundBuilder.normal_map(top, 3.0, gb.faces))
	_chunks(ground, Art.lit_pair(ImageTexture.create_from_image(base), base_n), base, false)
	_chunks(rocks, Art.lit_pair(ImageTexture.create_from_image(top), top_n), top, true)
	if visuals and Game.gfx >= 1 and not acid_cells.is_empty():
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/acid.gdshader")
		m.set_shader_parameter("strength", float(amb.glow) * 0.42)
		acid_glow.material = m
		acid_glow.visibility_layer = Stage.LAYER_BOTH
		acid_glow.draw.connect(_draw_acid_glow)


func _chunks(parent: Node2D, tex: Texture2D, img: Image, skip_empty: bool) -> void:
	for y in range(0, img.get_height(), CHUNK):
		for x in range(0, img.get_width(), CHUNK):
			var r := Rect2i(x, y, mini(CHUNK, img.get_width() - x), mini(CHUNK, img.get_height() - y))
			if skip_empty and img.get_region(r).is_invisible():
				continue
			var s := Sprite2D.new()
			s.centered = false
			s.position = Vector2(x, y)
			s.texture = tex
			s.region_enabled = true
			s.region_rect = Rect2(r)
			parent.add_child(s)


func _draw_acid_glow() -> void:
	var half := Vector2(Bal.TILE, Bal.TILE) * 0.5
	for c in acid_cells:
		acid_glow.draw_rect(Rect2(c - half, half * 2.0), Color.WHITE)


func _load_map(players: int) -> void:
	var map: Array = mission.map
	var floor_ch := "_" if mission.theme == "hive" else "."
	for y in grid.rows:
		var row: String = map[y]
		for x in grid.cols:
			var ch := row[x]
			var i := grid.idx(x, y)
			if TILE_KIND.has(ch):
				grid.kind[i] = TILE_KIND[ch]
				grid.deco[i] = ch.unicode_at(0)
				if ch == "w": # a teia fica por cima do chão da vizinhança
					grid.deco[i] = _floor_from_neighbors(map, x, y, floor_ch).unicode_at(0)
					grid.hp[i] = Bal.WEB.hp
					grid.max_hp[i] = Bal.WEB.hp
				elif ch == "=":
					grid.hp[i] = Bal.STRUCTURES.wall_hp
					grid.max_hp[i] = Bal.STRUCTURES.wall_hp
				elif ch == "+":
					grid.hp[i] = Bal.STRUCTURES.gate_hp
					grid.max_hp[i] = Bal.STRUCTURES.gate_hp
			else:
				grid.kind[i] = Grid.GROUND
				var fl := "f" if ch == "F" else _floor_from_neighbors(map, x, y, floor_ch)
				grid.deco[i] = fl.unicode_at(0)
			if grid.deco[i] == 102:
				fertile_cells.append(i)
			if grid.kind[i] == Grid.ACID:
				acid_cells.append(grid.center(x, y))
	var initial_soldiers := 0
	for y in grid.rows:
		var row2: String = map[y]
		for x in grid.cols:
			var ch2 := row2[x]
			var p := grid.center(x, y)
			match ch2:
				"C":
					lz = p
				"s":
					spawn_soldier(p, initial_soldiers % players, 0.0)
					initial_soldiers += 1
				"b":
					spawn_bug("bug", p, 0.0)
				"D":
					spawn_bug("sentinel", p, 0.0)
					sentinel_cells.append(p)
				"K":
					altar = Prop.new()
					altar.setup_altar(self, p)
					entities.add_child(altar)
					crystal = { p = p, carried = false, carrier = null }
				"M":
					spawn_bug("mother", p, 0.0)
				"N":
					spawn_nest("nest", p)
					nest_cells.append(Vector2i(x, y))
				"H":
					spawn_nest("heart", p)
					nest_cells.append(Vector2i(x, y))
				"P":
					spawn_nest("perch", p) # as arqueiras entram no primeiro quadro (Nest._tick_perch)
				"Q":
					spawn_nest("bunker", p)
					nest_cells.append(Vector2i(x, y))
				"A":
					spawn_bug("archer", p, 0.0)
				"B":
					var fl := Prop.new()
					fl.setup_flag(self, p)
					switches.append(fl)
					entities.add_child(fl)
				"F":
					_add_flower(p, Bal.FLOWER.initial_bloom * rng.randf_range(0.8, 1.2) / _bloom_rate())
				"S":
					var sw := Prop.new()
					sw.setup_switch(self, p)
					switches.append(sw)
					entities.add_child(sw)
				"G":
					generator = Prop.new()
					var escort: bool = mission.objective.type == "escort"
					generator.setup_generator(self, p if escort else p + Vector2(16, 0))
					if escort:
						generator.max_hp = Bal.CONVOY.hp
						generator.hp = generator.max_hp
					elif settings.has("reactor_hp"): # reator do objetivo `reactor`
						generator.max_hp = float(settings.reactor_hp)
						generator.hp = generator.max_hp
					entities.add_child(generator)
				"E":
					extraction = p
				"1", "2", "3", "4", "5", "6":
					var which: String = ["reinforce", "airstrike", "robot", "flame", "plasma", "grenades"][int(ch2) - 1]
					_add_pickup(p, which, -1.0)
				"T":
					var tu := Prop.new()
					tu.setup_turret(self, p)
					turrets.append(tu)
					entities.add_child(tu)
				"=", "+":
					var wl := Prop.new()
					wl.setup_wall(self, p, grid.idx(x, y), ch2 == "+")
					walls[grid.idx(x, y)] = wl
					entities.add_child(wl)
				"w":
					_add_web(grid.idx(x, y))
	var tank_at := Vector2.INF
	for y in grid.rows:
		var c_r: int = String(map[y]).find("R")
		if c_r >= 0:
			tank_at = grid.center(c_r, y)
	for pid in players:
		var c := Commander.new()
		c.setup(self, pid)
		c.uid = _uid()
		c.position = lz + Vector2((pid % 2) * 28 - 14 if players > 1 else 0, (pid / 2) * 24)
		commanders.append(c)
		entities.add_child(c)
		ff_cmd.append(FlowField.new(grid, Grid.MODE_HUMAN))
	# 'R': o tanque já começa em campo, em Seguir (com mais jogadores, um por comandante em volta do 'R')
	if tank_at != Vector2.INF:
		for pid in players:
			var off := Vector2.ZERO if players == 1 else Vector2(cos(TAU * pid / players), sin(TAU * pid / players)) * 40.0
			var tc := grid.nearest_walkable(grid.cell_of(tank_at + off), Grid.MODE_HUMAN)
			spawn_robot(grid.center(tc.x, tc.y), pid, "seguir")
	# soldiers já criados antes dos comandantes: reindexar a formação
	_reslot()


func _floor_from_neighbors(map: Array, x: int, y: int, fallback: String) -> String:
	var counts := {}
	for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		var yy: int = y + o.y
		var xx: int = x + o.x
		if yy < 0 or yy >= map.size() or xx < 0 or xx >= grid.cols:
			continue
		var ch: String = map[yy][xx]
		if ".,:_x".contains(ch):
			counts[ch] = counts.get(ch, 0) + 1
	var best := fallback
	var bc := 0
	for k in counts:
		if counts[k] > bc:
			bc = counts[k]
			best = k
	return best


func _uid() -> int:
	next_uid += 1
	return next_uid


# =============================================================================
# spawns
# =============================================================================

func spawn_soldier(p: Vector2, pid: int, drop: float) -> Soldier:
	if soldiers.size() >= Bal.TROOPS.max_in_field:
		return null
	var s := Soldier.new()
	s.setup(self, p, pid)
	s.uid = _uid()
	s.drop_t = drop
	soldiers.append(s)
	entities.add_child(s)
	_reslot()
	return s


func drop_soldier(p: Vector2, pid: int, drop: float, default_order: String = "") -> Soldier:
	var c := grid.nearest_walkable(grid.cell_of(p), Grid.MODE_HUMAN)
	var q := grid.center(c.x, c.y) + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
	# a tropa entra na contagem mesmo se o campo estiver cheio (reserva)
	troops += 1
	var s := spawn_soldier(q, pid, drop)
	# reforço que pousa perto do comandante chega com a ordem dele (em Seguir, já vem atrás; antes ficava parado
	# em Normal no ponto do pouso e parecia que "não seguia")
	if s != null and pid < commanders.size():
		var cmd: Commander = commanders[pid]
		if not cmd.dead and cmd.position.distance_to(q) <= float(Bal.SOLDIER.order_radius) * 1.5:
			s.order = cmd.order
		elif default_order != "": # lancha longe do comandante: o desembarque avança
			s.order = default_order
	return s


func spawn_robot(p: Vector2, pid: int = 0, order: String = "seguir") -> Robot:
	var r := Robot.new()
	r.setup(self, p, pid, order)
	r.uid = _uid()
	robots.append(r)
	entities.add_child(r)
	return r


func spawn_bug(type: String, p: Vector2, emerge_time: float) -> Bug:
	if type != "mother" and bugs.size() >= Bal.LIMITS.max_bugs:
		return null
	var b := Bug.new()
	b.setup(self, type, p, emerge_time)
	b.uid = _uid()
	bugs.append(b)
	entities.add_child(b)
	return b


func spawn_nest(type: String, p: Vector2) -> Nest:
	var n := Nest.new()
	n.setup(self, type, p)
	n.uid = _uid()
	nests.append(n)
	entities.add_child(n)
	return n


func _add_flower(p: Vector2, bloom: float) -> void:
	var f := Prop.new()
	f.setup_flower(self, p, bloom)
	f.uid = _uid()
	flowers.append(f)
	entities.add_child(f)


## Teia 'w' na célula `i` (a grade já tem kind WEB e a vida).
func _add_web(i: int) -> void:
	var wb := Prop.new()
	wb.setup_web(self, grid.center_i(i), i)
	webs[i] = wb
	web_layer.add_child(wb)


func _add_pickup(p: Vector2, which: String, lifetime: float) -> Prop:
	var pk := Prop.new()
	pk.setup_pickup(self, p, which, lifetime)
	pk.uid = _uid()
	pickups.append(pk)
	entities.add_child(pk)
	return pk


## Lugar de cada soldado na formação: conta só quem está em SEGUIR (formação compacta).
func _reslot() -> void:
	var counts := [0, 0, 0, 0]
	for s in soldiers:
		if s.dead or s.order != "seguir":
			continue
		s.slot = counts[s.pid]
		counts[s.pid] += 1


# =============================================================================
# eventos de jogo
# =============================================================================

## Aviso no topo da tela. `key` = chave de i18n/strings.csv; em rede vai como [chave, valores] e cada
## máquina traduz no próprio idioma (Replica).
func toast(key: String, color: Color = Color("ffe066"), params: Dictionary = {}) -> void:
	record("toast", [key, params, color])
	toast_requested.emit(L.t(key, params).to_upper(), color)


func shake(amount: float) -> void:
	record("shake", [amount])
	shake_requested.emit(amount)


func sfx(sound: String, x: float = 0.0) -> void:
	record("sfx", [sound, x])
	if present:
		Sfx.play(sound, x)


## Rede: muro mudou de nível de vida (ou caiu) → evento "wall" [célula, nível] para os clientes.
## Só quando o nível muda, para não mandar uma mensagem a cada mordida.
func _record_wall(idx: int, broke: bool) -> void:
	if not recording:
		return
	var q := -1 if broke else clampi(int(grid.hp[idx] / maxf(grid.max_hp[idx], 0.001) * WALL_LEVELS), 0, WALL_LEVELS)
	if int(_wall_sent.get(idx, WALL_LEVELS)) != q:
		_wall_sent[idx] = q
		record("wall", [idx, q])


func record(type: String, args: Array) -> void:
	if recording:
		if event_owner >= 0:
			net_events.append([frame, type, args, event_owner])
		else:
			net_events.append([frame, type, args])


func humans_alive() -> Array:
	var list: Array = []
	for c in commanders:
		if not c.dead:
			list.append(c)
	for s in soldiers:
		if not s.dead and s.drop_t <= 0.0:
			list.append(s)
	for r in robots:
		if not r.dead:
			list.append(r)
	return list


func alive_commanders() -> Array:
	var list: Array = []
	for c in commanders:
		if not c.dead:
			list.append(c)
	return list


func set_order(cmd: Commander, order: String) -> void:
	if not Bal.ORDERS.has(order):
		return
	cmd.order = order
	# a ordem só alcança os soldados do jogador num raio em volta do comandante; os de longe (ex.: numa
	# metralhadora do outro lado do mapa) continuam no que estavam fazendo
	var rad: float = Bal.SOLDIER.order_radius
	for s in soldiers:
		if s.pid == cmd.pid and not s.dead and s.position.distance_to(cmd.position) <= rad:
			s.order = order
			s.anchor = s.position
			s.wander = s.position
	for rb in robots: # o tanque do jogador obedece no mesmo raio
		if rb.pid == cmd.pid and not rb.dead and rb.position.distance_to(cmd.position) <= rad:
			rb.set_order(order)
	_reslot()
	fx.order_ring(cmd.position, rad, Bal.PLAYER_COLORS[cmd.pid])
	toast("TOAST_ORDER", Bal.PLAYER_COLORS[cmd.pid], {p = cmd.pid + 1, order = "@" + Bal.ORDER_LABELS[order]})
	sfx("order", cmd.position.x)


## Escolha de alvo por AMEAÇA (melhoria sobre o MVP, que só pegava o mais próximo).
## nests = false: só insetos (metralhadoras de ponto não miram ninhos — eles têm de ser destruídos a pé).
func pick_target(h, reach: float, with_nests: bool = true) -> Unit:
	var cands: Array = []
	var near: Array = tmp_a
	bug_hash.query(h.position, reach + 24.0, near)
	var cmd = null
	if h is Human and h.pid < commanders.size():
		cmd = commanders[h.pid]
		if cmd.dead:
			cmd = null
	# sentinelas dormindo só são alvo de quem está em Atacar (o jogador decide quando acordar cada grupo)
	var wake_ok: bool = (h is Soldier or h is Robot) and h.order == "atacar"
	for b in near:
		if b.dead or b.emerge > 0.2:
			continue
		if b.kind == "sentinel" and not b.awake and not wake_ok:
			continue
		var d: float = h.position.distance_to(b.position)
		if d > reach + b.r:
			continue
		var score := d
		if b.kind == "mother":
			score -= 90.0
		if d < 70.0:
			score -= 50.0 # colado em mim
		if cmd != null:
			var dc: float = cmd.position.distance_to(b.position)
			if dc < 110.0:
				score -= (110.0 - dc) * 0.8 # ameaça ao comandante
		if b.pending >= b.hp:
			score += 260.0 # já vai morrer com os tiros a caminho
		cands.append([score, b])
	for n in (nests if with_nests else []):
		if n.dead:
			continue
		var dn: float = h.position.distance_to(n.position) - n.r
		if dn <= reach:
			cands.append([dn + 60.0, n])
	if cands.is_empty():
		return null
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var checks := 0
	for cd in cands:
		var u: Unit = cd[1]
		if grid.line_clear(h.position, u.position, Grid.MODE_SHOT):
			return u
		checks += 1
		if checks >= 5:
			break
	return null


func damage_enemy(e, dmg: float) -> void:
	if e.dead:
		return
	if e.kind == "sentinel" and not e.awake:
		dmg *= float(Bal.SENTINEL.sleep_damage) # pega de surpresa
		e.wake(0.0)
	e.hp -= dmg
	e.flash = 0.08
	if e.hp <= 0.0:
		kill_enemy(e)
	elif e.kind == "mother":
		# ninhada de emergência ao perder 1/3 e 2/3 da vida
		var stage: int = 2 if e.hp < e.max_hp / 3.0 else (1 if e.hp < e.max_hp * 2.0 / 3.0 else 0)
		while e.brood_stage < stage:
			e.brood_stage += 1
			for i in Bal.MOTHER.brood_burst:
				var a: float = e.face + PI + rng.randf_range(-1.2, 1.2)
				var l := spawn_bug("larva", e.position + Vector2(cos(a), sin(a)) * 16.0, 0.1)
				if l != null:
					l.impulse = Vector2(cos(a), sin(a)) * 160.0
			fx.goo(e.position, 12)
			sfx("birth", e.position.x)


## Inseto preso que se desfaz sozinho (Bug._check_stuck): some com gosma, sem mérito nem abate.
func self_destruct(b) -> void:
	if b.dead:
		return
	b.dead = true
	fx.goo(b.position, 10)
	decal_layer.add_decal("goo", b.position, 6.0)
	sfx("squish", b.position.x)


func kill_enemy(e) -> void:
	if e.dead:
		return
	e.dead = true
	var p: Vector2 = e.position
	if e.kind == "bug" or e.kind == "larva":
		stats.kills += 1
		merit += Bal.MERIT.bug if e.kind == "bug" else Bal.MERIT.larva
		fx.goo(p, 5 if e.kind == "larva" else 9)
		if e.kind == "bug":
			decal_layer.add_corpse("bug", 7, p, e.face)
		else:
			decal_layer.add_decal("goo", p, 4.0)
		sfx("squish", p.x)
	elif e.kind == "archer":
		stats.kills += 1
		merit += Bal.MERIT.archer
		fx.goo(p, 10)
		decal_layer.add_corpse("bug", 7, p, e.face)
		sfx("squish", p.x)
	elif e.kind == "perch":
		stats.nests += 1
		merit += Bal.MERIT.perch
		for a in e.archers:
			if Unit.ok(a):
				kill_enemy(a)
		fx.explosion(p, 1.3)
		fx.dust(p, 20)
		decal_layer.add_decal("rubble", p, 22.0)
		sfx("bigboom", p.x)
		shake(6.0)
		var left := 0
		for n in nests:
			if n.kind == "perch" and not n.dead:
				left += 1
		toast("TOAST_PERCH_DOWN", Color("ffb347"), {left = left, total = perches_total})
		if left == 0 and settings.has("landings") and settings.landings.has("beach_interval"):
			toast("TOAST_BEACH_CLEAR", Color("9fe8ff"), {r = reserve}) # o reforço passa a sair do navio
	elif e.kind == "bunker":
		stats.nests += 1
		merit += Bal.MERIT.bunker
		fx.explosion(p, 3.0)
		fx.goo(p, 40)
		decal_layer.add_decal("crater", p, 48.0)
		sfx("bigboom", p.x)
		shake(14.0)
		toast("TOAST_BUNKER_DOWN", Color("ff7ae0"))
	elif e.kind == "sentinel":
		stats.kills += 1
		merit += Bal.MERIT.sentinel
		fx.goo(p, 16)
		decal_layer.add_corpse("sentinel", 1, p, e.face)
		decal_layer.add_decal("goo", p, 10.0)
		sfx("burst", p.x)
		shake(2.0)
	elif e.kind == "mother":
		stats.kills += 1
		stats.mothers += 1
		merit += Bal.MERIT.mother
		fx.goo(p, 26)
		fx.explosion(p, 0.7)
		decal_layer.add_decal("goo", p, 20.0)
		for i in Bal.MOTHER.death_larvae:
			var a: float = TAU * i / Bal.MOTHER.death_larvae
			var l := spawn_bug("larva", p + Vector2(cos(a), sin(a)) * 12.0, 0.15)
			if l != null:
				l.impulse = Vector2(cos(a), sin(a)) * 180.0
		sfx("burst", p.x)
		shake(4.0)
	elif e.kind == "nest" or e.kind == "heart":
		stats.nests += 1
		merit += Bal.MERIT.heart if e.kind == "heart" else Bal.MERIT.nest
		fx.explosion(p, 2.2 if e.kind == "heart" else 1.4)
		fx.goo(p, 30)
		decal_layer.add_decal("crater", p, 40.0 if e.kind == "heart" else 26.0)
		sfx("bigboom", p.x)
		shake(10.0 if e.kind == "heart" else 7.0)
		e.release_pack()
		if e.kind == "heart":
			toast("TOAST_HEART_DOWN", Color("ff7ae0"))
			crystal = { p = p, carried = false, carrier = null }
		else:
			toast("TOAST_NEST_DOWN", Color("ffb347"))
			if rng.randf() < Bal.NEST.pickup_drop_chance:
				spawn_random_pickup(p)


## Dano em humano (comandante, soldado, robô) ou no gerador.
func damage_human(h, dmg: float) -> void:
	if h.dead:
		return
	if h is Commander and (h.invuln > 0.0 or h.god):
		return
	h.flash = 0.12
	if h is Prop and h == generator and not convoy_path.is_empty():
		dmg *= float(Bal.CONVOY.bite_k) # transporte blindado
	h.hp -= dmg
	if h is Prop:
		if h.hp <= 0.0:
			h.dead = true
			h.hp = 0.0
			fx.explosion(h.position, 2.0)
			shake(12.0)
			sfx("bigboom", h.position.x)
		return
	if h is Commander:
		h.invuln = Bal.COMMANDER.hit_invuln
		sfx("hurt", h.position.x)
	if h.hp <= 0.0:
		kill_human(h)


func kill_human(h) -> void:
	if h.dead:
		return
	h.dead = true
	fx.blood(h.position, 12)
	decal_layer.add_decal("blood", h.position, 6.0)
	if h is Robot:
		fx.explosion(h.position, 1.1)
		toast("TOAST_ROBOT_DOWN", Color("ff6b6b"))
		sfx("boom", h.position.x)
		return
	troops = maxi(0, troops - 1)
	stats.troops_lost += 1
	if h is Commander:
		stats.commander_deaths += 1
		sfx("death", h.position.x)
		if h.carrying and crystal != null:
			h.carrying = false
			crystal.carried = false
			crystal.carrier = null
			crystal.p = h.position
		h.build_t = 0.0
		h.build_cells = []
		h.respawn_timer = Bal.TROOPS.commander_respawn
		if troops > 0:
			toast("TOAST_PLAYER_DOWN", Color("ff6b6b"), {p = h.pid + 1})
		else:
			toast("TOAST_PLAYER_DOWN_NO_TROOPS", Color("ff3b3b"), {p = h.pid + 1})
	else:
		sfx("scream", h.position.x)


## Empurra uma unidade (investida da matriarca), respeitando paredes.
func knockback(u, dir: Vector2, dist: float) -> void:
	if not is_instance_valid(u) or u.dead or not (u is Unit):
		return
	var steps := 4
	for i in steps:
		grid.move_circle(u, dir * dist / steps, u.r, Grid.MODE_HUMAN)
	fx.dust(u.position, 6)


func nearest_nest(p: Vector2):
	var best = null
	var bd := INF
	for n in nests:
		if n.dead:
			continue
		var d := p.distance_squared_to(n.position)
		if d < bd:
			bd = d
			best = n
	return best


## Impacto do morteiro de ácido: dano em área + poça que fere quem ficar em cima.
## Templo depois do alarme: pedras caem do teto em cima de quem ficou lá dentro (settings.collapse.from_col: só
## a parte do mapa a partir desta coluna) e sentinelas mortas brotam de novo nos nichos longe dos humanos
## (settings.sentinel_regrow). Quem demora lá dentro paga; a saída tem de ser rápida.
func _update_temple(dt: float) -> void:
	if crystal_taken_at < 0.0 or outcome != "":
		return
	var pk := maxf(0.1, pressure)
	if settings.has("collapse"):
		collapse_t -= dt
		if collapse_t <= 0.0:
			var C: Dictionary = Bal.COLLAPSE
			collapse_t = float(C.interval) * rng.randf_range(0.7, 1.3) / pk
			var x0: float = float(settings.collapse.get("from_col", 0)) * Bal.TILE
			var inside: Array = []
			for arr in [commanders, soldiers, robots]:
				for h in arr:
					if not h.dead and h.drop_t <= 0.0 and h.position.x >= x0:
						inside.append(h)
			if not inside.is_empty():
				var h = inside[rng.randi() % inside.size()]
				var sc: float = C.scatter
				var p: Vector2 = h.position + Vector2(rng.randf_range(-sc, sc), rng.randf_range(-sc, sc))
				p.x = clampf(p.x, 8.0, map_w - 8.0)
				p.y = clampf(p.y, 8.0, map_h - 8.0)
				projectiles.drop_rock(p, float(C.flight))
	if settings.get("sentinel_regrow", false):
		regrow_t -= dt
		if regrow_t <= 0.0:
			regrow_t = float(Bal.SENTINEL_REGROW.interval) * rng.randf_range(0.8, 1.2) / pk
			_regrow_sentinel()


func _regrow_sentinel() -> void:
	var alive: Array = []
	for b in bugs:
		if b.kind == "sentinel" and not b.dead:
			alive.append(b)
	if alive.size() >= sentinel_cells.size():
		return
	var md: float = Bal.SENTINEL_REGROW.min_dist
	var cands: Array = []
	for p in sentinel_cells:
		var taken := false
		for b in alive:
			if b.position.distance_to(p) < 24.0:
				taken = true
				break
		if taken:
			continue
		human_hash.query(p, md, tmp_a)
		var near := false
		for h in tmp_a:
			if not h.dead and h.position.distance_to(p) < md:
				near = true
				break
		if not near:
			cands.append(p)
	if cands.is_empty():
		return
	var q: Vector2 = cands[rng.randi() % cands.size()]
	var s := spawn_bug("sentinel", q, 0.0)
	if s == null:
		return
	s.wake(0.8)
	fx.goo(q, 14)
	decal_layer.add_decal("goo", q, 12.0)
	sfx("birth", q.x)
	if not regrow_toast:
		regrow_toast = true
		toast("TOAST_SENTINEL_REGROW", Color("ff7b6b"))


## Névoa: o time vê em volta de cada humano (Bal.FOG); a casa vista fica vista.
func _update_seen() -> void:
	for c in commanders:
		if not c.dead:
			_reveal(c.position, int(Bal.FOG.commander))
	for rb in robots:
		if not rb.dead:
			_reveal(rb.position, int(Bal.FOG.robot))
	for s in soldiers:
		if not s.dead and s.drop_t <= 0.0:
			_reveal(s.position, int(Bal.FOG.soldier))


func _reveal(p: Vector2, rad: int) -> void:
	var c := grid.cell_of(p)
	var r2 := rad * rad
	for dy in range(-rad, rad + 1):
		var y := c.y + dy
		if y < 0 or y >= grid.rows:
			continue
		for dx in range(-rad, rad + 1):
			var x := c.x + dx
			if x >= 0 and x < grid.cols and dx * dx + dy * dy <= r2:
				seen[y * grid.cols + x] = 1


func cell_seen(p: Vector2) -> bool:
	if not fog_on:
		return true
	var c := grid.cell_of(p)
	return seen[c.y * grid.cols + c.x] == 1


## Valor de settings.landings[key]: número ou { facil, normal, dificil } pela dificuldade ESCOLHIDA (o apoio).
func _landing_val(key: String) -> float:
	var v = settings.landings.get(key, 0.0)
	if v is Dictionary:
		return float(v.get(diff_key, v.get("normal", 0.0)))
	return float(v)


## Desembarque: lanchas de reforço a cada `interval` s (tirando da reserva do navio), um tanque a cada `tank_every` s
## para quem está sem tanque. Antes da bandeira chegam pelo mar (Vehicle "boat"); depois, caem do céu na bandeira.
func _update_landings(dt: float) -> void:
	if not settings.has("landings") or outcome != "":
		return
	if not landing_started:
		landing_started = true
		landing_t = _landing_val("interval")
		landing_tank_t = _landing_val("tank_every")
		var n0 := int(_landing_val("first")) # o grosso do desembarque, em duas lanchas logo no começo
		if n0 > 0:
			_send_boat(n0 / 2, false, 0.6)
			_send_boat(n0 - n0 / 2, false, 1.4)
		return
	landing_t -= dt
	if landing_t <= 0.0:
		# praia sob fogo (algum poleiro de pé): lancha pequena e constante, que não gasta o navio
		var beach: bool = settings.landings.has("beach_interval") and _perches_alive() > 0
		landing_t = _landing_val("beach_interval" if beach else "interval") * rng.randf_range(0.9, 1.1)
		if beach:
			_land(int(_landing_val("beach_size")), false)
		elif reserve > 0:
			var n := mini(int(_landing_val("size")), reserve)
			reserve -= n
			_land(n)
			if reserve == 0:
				toast("TOAST_RESERVE_EMPTY", Color("ff9f43"))
	landing_tank_t -= dt
	if landing_tank_t <= 0.0:
		landing_tank_t = _landing_val("tank_every")
		for c in commanders:
			if c.disconnected:
				continue
			var has_tank := false
			for rb in robots:
				if rb.pid == c.pid and not rb.dead:
					has_tank = true
			if has_tank:
				continue
			if beachhead != null:
				call_robot(c) # depois da bandeira, o tanque entra pela borda mais perto
			else:
				_send_boat(0, true, 0.0, c.pid)
			toast("TOAST_TANK_LANDING", Bal.PLAYER_COLORS[c.pid % Bal.PLAYER_COLORS.size()], {p = c.pid + 1})


func _next_landing_pid() -> int:
	for k in commanders.size():
		var pid := (landing_pid + k) % commanders.size()
		if not commanders[pid].disconnected:
			landing_pid = pid + 1
			return pid
	return 0


func _perches_alive() -> int:
	var k := 0
	for ne in nests:
		if ne.kind == "perch" and not ne.dead:
			k += 1
	return k


func _land(n: int, announce: bool = true) -> void:
	if beachhead != null: # cabeça de praia no planalto: a tropa cai do céu junto da bandeira
		var pid := _next_landing_pid()
		for i in n:
			var a := TAU * float(i) / float(n) + rng.randf() * 0.5
			drop_soldier(beachhead.position + Vector2(cos(a), sin(a)) * 34.0, pid, 0.5 + 0.12 * i, "atacar")
		sfx("jet", beachhead.position.x)
	else:
		_send_boat(n, false, 0.0)
	if announce: # (a lancha da praia, a cada poucos segundos, não fica avisando)
		toast("TOAST_LANDING", Color("9fe8ff"), {n = n, r = reserve})


## Lancha pela borda do mar, na altura da zona de pouso (±2 casas).
func _send_boat(n: int, with_tank: bool, d: float, pid: int = -1) -> void:
	if pid < 0:
		pid = _next_landing_pid()
	var y := clampf(lz.y + float(rng.randi_range(-2, 2) * Bal.TILE), 48.0, map_h - 48.0)
	var v := Vehicle.new()
	v.setup_boat(self, y, n, pid, with_tank, d)
	v.uid = _uid()
	vehicles.append(v)
	entities.add_child(v)
	sfx("engine", 0.0)


## Bandeira fincada: a cabeça de praia avança (renascimento, lanchas e tanque chegam ali).
func _plant_beachhead(s: Prop) -> void:
	beachhead = s
	lz = s.position
	merit += Bal.MERIT.beachhead
	toast("TOAST_BEACHHEAD", Color("9fe8ff"))
	sfx("switch", s.position.x)
	fx.order_ring(s.position, 90.0, Color("80c8ff"))


## Pressão da praia (settings.beach_pressure): as hordas vêm mais fortes com os poleiros de pé e aliviam a cada um
## que cai (Bal.LANDING.beach_low a beach_high).
func _beach_k() -> float:
	if not settings.get("beach_pressure", false) or perches_total <= 0:
		return 1.0
	var alive := 0
	for n in nests:
		if n.kind == "perch" and not n.dead:
			alive += 1
	var L: Dictionary = Bal.LANDING
	return float(L.beach_low) + (float(L.beach_high) - float(L.beach_low)) * float(alive) / float(perches_total)


## Pedra do teto do templo caiu em `p`: fere quem estiver embaixo (humanos e insetos) e levanta poeira.
func rock_impact(p: Vector2) -> void:
	var C: Dictionary = Bal.COLLAPSE
	var rad: float = C.radius
	human_hash.query(p, rad + 24.0, tmp_a)
	for h in tmp_a.duplicate():
		if not h.dead and h.position.distance_to(p) < rad + h.r:
			damage_human(h, float(C.damage))
	bug_hash.query(p, rad + 24.0, tmp_b)
	for b in tmp_b.duplicate():
		if not b.dead and b.position.distance_to(p) < rad + b.r:
			damage_enemy(b, float(C.bug_damage))
	fx.dust(p, 18)
	fx.spark(p, 4)
	decal_layer.add_decal("rubble", p, 12.0)
	sfx("wallbreak", p.x)
	shake(2.5)


func acid_impact(p: Vector2) -> void:
	var M: Dictionary = Bal.MOTHER
	human_hash.query(p, M.mortar_radius + 24.0, tmp_a)
	var hits := tmp_a.duplicate()
	for h in hits:
		if not h.dead and h.position.distance_to(p) < M.mortar_radius + h.r:
			damage_human(h, M.mortar_damage)
	hazards.append({ p = p, r = M.pool_radius, t = M.pool_time, tick = 0.0 })
	fx.goo(p, 16)
	decal_layer.add_decal("goo", p, 14.0)
	sfx("splat", p.x)
	shake(2.0)


func _update_hazards(dt: float) -> void:
	if hazards.is_empty():
		return
	var M: Dictionary = Bal.MOTHER
	var keep: Array = []
	for hz in hazards:
		hz.t -= dt
		if hz.t <= 0.0:
			continue
		hz.tick -= dt
		if hz.tick <= 0.0:
			hz.tick = M.pool_tick
			human_hash.query(hz.p, hz.r + 16.0, tmp_a)
			var inside := tmp_a.duplicate()
			for h in inside:
				if not h.dead and h.position.distance_to(hz.p) < hz.r:
					damage_human(h, M.pool_damage)
		keep.append(hz)
	hazards = keep


## Alvo do morteiro: o humano com mais aliados em volta (grupo), entre o alcance mínimo e o máximo.
func mortar_target(from: Vector2):
	var M: Dictionary = Bal.MOTHER
	var humans := humans_alive()
	var best = null
	var best_score := -1
	for h in humans:
		var d: float = from.distance_to(h.position)
		if d < M.mortar_min or d > M.mortar_range:
			continue
		var score := 0
		for o in humans:
			if o != h and o.position.distance_squared_to(h.position) < 3600.0:
				score += 1
		if h is Commander:
			score += 1
		if score > best_score:
			best_score = score
			best = h
	return best


## Soldado em Normal/Defender procura uma metralhadora de ponto livre por perto.
func claim_turret(s: Soldier) -> Prop:
	var best: Prop = null
	var bd: float = Bal.TURRET.claim_radius
	for tu in turrets:
		if Unit.ok(tu.claimed_by):
			continue
		var d := s.position.distance_to(tu.position)
		if d < bd:
			bd = d
			best = tu
	if best != null:
		best.claimed_by = s
	return best


func explode(p: Vector2, radius: float, damage: float, scale_k: float) -> void:
	bug_hash.query(p, radius + 24.0, tmp_b)
	var hits := tmp_b.duplicate()
	for b in hits:
		if b.dead:
			continue
		var d: float = b.position.distance_to(p)
		if d < radius + b.r:
			damage_enemy(b, damage * (1.0 if d < radius * 0.5 else 0.6))
	for n in nests:
		if not n.dead and n.position.distance_to(p) < radius + n.r:
			damage_enemy(n, damage * 0.8)
	_blast_walls(p, radius, damage)
	_blast_webs(p, radius, damage)
	wake_sentinels(p, radius + float(Bal.SENTINEL.wake_blast), 0.0)
	fx.explosion(p, scale_k)
	decal_layer.add_decal("scorch", p, radius * 0.22)
	shake(2.0 + scale_k * 3.0)
	sfx("boom", p.x)


func splash(p: Vector2, radius: float, dmg: float) -> void:
	bug_hash.query(p, radius + 20.0, tmp_b)
	var hits := tmp_b.duplicate()
	for b in hits:
		if not b.dead and b.position.distance_to(p) < radius + b.r:
			damage_enemy(b, dmg)
	_blast_walls(p, radius, dmg * 2.0)
	_blast_webs(p, radius, dmg * 2.0)
	fx.plasma_pop(p)
	sfx("zap", p.x)


## Inseto travado num muro/portão: morde o tile.
func bite_tile(b: Bug, tile_idx: int) -> void:
	if b.bite_cd > 0.0:
		return
	b.bite_cd = Bal.BUG.bite_interval
	var k := grid.kind[tile_idx]
	if k != Grid.WALL and k != Grid.GATE:
		return
	var cx := tile_idx % grid.cols
	var cy := tile_idx / grid.cols
	var c := grid.center(cx, cy)
	b.attacking = 0.25
	fx.dust(c + (b.position - c) * 0.4, 2)
	damage_wall(tile_idx, Bal.BUG.wall_damage * (3.0 if b.kind == "mother" else 1.0))


## Dano num muro/portão (mordida, empurrão do comboio, explosão com explosives_break_walls). true = caiu.
func damage_wall(tile_idx: int, dmg: float) -> bool:
	var k := grid.kind[tile_idx]
	if k != Grid.WALL and k != Grid.GATE:
		return false
	var cx := tile_idx % grid.cols
	var cy := tile_idx / grid.cols
	var c := grid.center(cx, cy)
	if walls.has(tile_idx):
		walls[tile_idx].flash = 0.08
	var broke := grid.damage_tile(cx, cy, dmg)
	_record_wall(tile_idx, broke)
	if broke:
		fx.dust(c, 16)
		decal_layer.add_decal("rubble", c, 12.0)
		sfx("wallbreak", c.x)
		shake(3.0)
		if walls.has(tile_idx):
			walls[tile_idx].queue_free()
			walls.erase(tile_idx)
			walls_version += 1
		sandbag_cells.erase(tile_idx)
		if time - wall_toast_at > 4.0:
			wall_toast_at = time
			toast("TOAST_GATE_BROKEN" if k == Grid.GATE else "TOAST_WALL_BROKEN", Color("ff6b6b"))
	elif rng.randf() < 0.3:
		sfx("scratch", c.x)
	return broke


## Dano numa teia (bala, chamas, explosão, tanque empurrando, buggy). true = caiu.
func damage_web(tile_idx: int, dmg: float) -> bool:
	if tile_idx < 0 or tile_idx >= grid.n or grid.kind[tile_idx] != Grid.WEB:
		return false
	var c := grid.center_i(tile_idx)
	if webs.has(tile_idx):
		webs[tile_idx].flash = 0.06
	var broke := grid.damage_tile(tile_idx % grid.cols, tile_idx / grid.cols, dmg)
	_record_wall(tile_idx, broke)
	if broke:
		fx.dust(c, 6)
		decal_layer.add_decal("web", c, 9.0)
		sfx("trample", c.x)
		if webs.has(tile_idx):
			webs[tile_idx].queue_free()
			webs.erase(tile_idx)
		web_broken[tile_idx] = time
	return broke


## Tiro humano entrou numa teia em `p`: a bala para e fere (chamas queimam mais).
func shot_web(p: Vector2, dmg: float, flame: bool) -> void:
	var c := grid.cell_of(p)
	damage_web(grid.idx(c.x, c.y), dmg * (float(Bal.WEB.flame_k) if flame else 1.0))


## Granadas e plasma ferem as teias do raio.
func _blast_webs(p: Vector2, radius: float, damage: float) -> void:
	if webs.is_empty():
		return
	var c := grid.cell_of(p)
	var reach := ceili(radius / Bal.TILE) + 1
	for y in range(c.y - reach, c.y + reach + 1):
		for x in range(c.x - reach, c.x + reach + 1):
			if x < 0 or y < 0 or x >= grid.cols or y >= grid.rows:
				continue
			var i := grid.idx(x, y)
			if webs.has(i) and grid.center(x, y).distance_to(p) < radius + Bal.TILE * 0.5:
				damage_web(i, damage * float(Bal.WEB.blast_k))


## settings.webs_regrow: teia derrubada volta depois de N s, se nenhum humano estiver perto.
func _update_webs() -> void:
	var regrow: float = float(settings.get("webs_regrow", 0.0))
	if regrow <= 0.0 or web_broken.is_empty() or frame % 30 != 0:
		return
	var humans := humans_alive()
	for i in web_broken.keys():
		if time - float(web_broken[i]) < regrow or grid.kind[i] != Grid.GROUND:
			continue
		var c := grid.center_i(i)
		var close := false
		for h in humans:
			if h.position.distance_to(c) < float(Bal.WEB.regrow_clear) + h.r:
				close = true
				break
		if close:
			continue
		web_broken.erase(i)
		grid.kind[i] = Grid.WEB
		grid.hp[i] = Bal.WEB.hp
		grid.max_hp[i] = Bal.WEB.hp
		grid.version += 1
		_wall_sent.erase(i)
		_add_web(i)
		record("web", [i])
		fx.goo(c, 4)


## Acorda as sentinelas a até `radius` de `p` (explosão, alarme).
func wake_sentinels(p: Vector2, radius: float, delay: float) -> void:
	for b in bugs:
		if b.kind == "sentinel" and not b.dead and not b.awake and b.position.distance_to(p) <= radius:
			b.wake(delay)


func trample_flower(f: Prop, h) -> void:
	if f.dead:
		return
	f.dead = true
	stats.flowers += 1
	merit += Bal.MERIT.flower
	fx.petals(f.position)
	decal_layer.add_decal("petals", f.position, 4.0)
	sfx("trample", f.position.x)
	if h is Commander:
		toast("TOAST_FLOWER_PULLED", Color("c3ff6b"))


## Direção para fugir de perigo de área (poça de ácido ou bolota prestes a cair), ou ZERO.
func danger_dir(p: Vector2, r: float) -> Vector2:
	var out := Vector2.ZERO
	for hz in hazards:
		var d: Vector2 = p - hz.p
		if d.length() < hz.r + r + 6.0:
			out += d.normalized() if d.length() > 0.5 else Vector2.RIGHT
	for gr in projectiles.grenades:
		var rock: bool = gr.get("rock", false)
		if not (gr.acid or rock) or gr.T - gr.t > 0.9:
			continue
		var d2: Vector2 = p - gr.b
		if d2.length() < (float(Bal.COLLAPSE.radius) if rock else Bal.MOTHER.mortar_radius) + r + 6.0:
			out += d2.normalized() if d2.length() > 0.5 else Vector2.UP
	return out.normalized() if out != Vector2.ZERO else Vector2.ZERO


func flower_to_mother(f: Prop, b: Bug) -> void:
	if mothers.size() >= mother_cap:
		# colmeia já tem matriarcas demais: a flor só é comida
		f.dead = true
		fx.petals(f.position)
		return
	f.dead = true
	b.dead = true
	var m := spawn_bug("mother", f.position, 0.6)
	fx.goo(f.position, 14)
	fx.petals(f.position)
	decal_layer.add_decal("goo", f.position, 12.0)
	if m != null:
		toast("TOAST_MOTHER_BORN", Color("ff7ae0"))
		sfx("alarm", f.position.x)


# =============================================================================
# apoio: pickups, buggies, nave, robô
# =============================================================================

func spawn_random_pickup(at: Vector2 = Vector2.INF) -> Prop:
	var weights: Dictionary = Bal.PICKUPS.weights
	var total := 0.0
	for k in weights:
		total += weights[k]
	var roll := rng.randf() * total
	var which := "grenades"
	for k in weights:
		roll -= weights[k]
		if roll <= 0.0:
			which = k
			break
	var p := at
	if p == Vector2.INF:
		var alive := alive_commanders()
		var ref: Vector2 = lz if alive.is_empty() else alive[rng.randi() % alive.size()].position
		var reach: FlowField = ff_cmd[0]
		reach.compute([ref]) # alcançável a pé a partir do comandante (sob demanda)
		for tries in 50:
			var cx := rng.randi_range(1, grid.cols - 2)
			var cy := rng.randi_range(1, grid.rows - 2)
			if grid.kind[grid.idx(cx, cy)] != Grid.GROUND:
				continue
			var q := grid.center(cx, cy)
			if reach.at(q) == INF:
				continue
			var d := q.distance_to(ref)
			if d < 100.0 or d > 520.0:
				continue
			var crowded := false
			for pk in pickups:
				if pk.position.distance_to(q) < 60.0:
					crowded = true
			if crowded:
				continue
			p = q
			break
		if p == Vector2.INF:
			return null
	return _add_pickup(p, which, Bal.PICKUPS.lifetime)


func _update_pickups(dt: float) -> void:
	pickup_timer -= dt
	if pickup_timer <= 0.0 and outcome == "":
		pickup_timer = rng.randf_range(Bal.PICKUPS.spawn_min, Bal.PICKUPS.spawn_max) * settings.pickup_interval
		if pickups.size() < 4:
			spawn_random_pickup()
	for pk in pickups:
		if pk.dead:
			continue
		if pk.life > 0.0:
			pk.life -= dt
			if pk.life <= 0.0:
				pk.dead = true
				continue
		for c in commanders:
			if not c.dead and c.position.distance_to(pk.position) < c.r + pk.r:
				pk.dead = true
				apply_pickup(pk.pick, c)
				break


func apply_pickup(which: String, c: Commander) -> void:
	var info: Dictionary = PICKUP_INFO[which]
	stats.pickups += 1
	toast("TOAST_PICKUP", info.color, {p = c.pid + 1, item = "@" + info.label})
	sfx("pickup", c.position.x)
	fx.sparkle(c.position, info.color)
	match which:
		"reinforce":
			call_reinforcements(c)
		"airstrike":
			call_airstrike(c)
		"robot":
			call_robot(c)
		"flame", "plasma":
			c.weapon = which
			c.ammo = Bal.WEAPONS[which].ammo
		"grenades":
			c.grenades = mini(Bal.COMMANDER.max_grenades, c.grenades + Bal.PICKUPS.grenade_pack)


## Caminho da borda do mapa até perto do comandante, seguindo o campo de fluxo dele.
func edge_path(c: Commander, stop_cells: float) -> Array:
	var ff: FlowField = ff_cmd[c.pid]
	ff.compute([c.position])
	var best := -1
	var bd := INF
	for x in grid.cols:
		for y in [0, grid.rows - 1]:
			var i := grid.idx(x, y)
			if ff.dist[i] < bd:
				bd = ff.dist[i]
				best = i
	for y in grid.rows:
		for x in [0, grid.cols - 1]:
			var i2 := grid.idx(x, y)
			if ff.dist[i2] < bd:
				bd = ff.dist[i2]
				best = i2
	if best < 0 or bd == INF:
		return []
	var cx := best % grid.cols
	var cy := best / grid.cols
	var s := grid.center(cx, cy)
	var off := Vector2.ZERO
	if cx == 0:
		off.x = -56
	elif cx == grid.cols - 1:
		off.x = 56
	if cy == 0:
		off.y = -56
	elif cy == grid.rows - 1:
		off.y = 56
	var out: Array = [s + off, s]
	for guard in 300:
		var i3 := grid.idx(cx, cy)
		if ff.dist[i3] <= stop_cells:
			break
		var nb := -1
		var nd: float = ff.dist[i3]
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				if ox == 0 and oy == 0:
					continue
				var nx := cx + ox
				var ny := cy + oy
				if not grid.in_bounds(nx, ny):
					continue
				if ox != 0 and oy != 0 and (not grid.is_walkable_cell(cx + ox, cy) or not grid.is_walkable_cell(cx, cy + oy)):
					continue
				var d: float = ff.dist[grid.idx(nx, ny)]
				if d < nd:
					nd = d
					nb = grid.idx(nx, ny)
		if nb < 0:
			break
		cx = nb % grid.cols
		cy = nb / grid.cols
		out.append(grid.center(cx, cy))
	return out


func call_reinforcements(c: Commander) -> void:
	var path := edge_path(c, 2.0)
	var n: int = Bal.PICKUPS.reinforce_buggies
	var per := ceili(float(Bal.PICKUPS.reinforce_soldiers) / n)
	if path.size() < 2:
		for i in Bal.PICKUPS.reinforce_soldiers:
			drop_soldier(lz + Vector2(rng.randf_range(-40, 40), rng.randf_range(-40, 40)), c.pid, 0.45)
		return
	for k in n:
		var my: Array = path.slice(0, maxi(2, path.size() - k))
		var v := Vehicle.new()
		v.setup_buggy(self, my, k * 0.45, per, c.pid)
		v.uid = _uid()
		vehicles.append(v)
		entities.add_child(v)
	sfx("engine", c.position.x)


func call_airstrike(c: Commander) -> void:
	var y := clampf(c.position.y, 40.0, map_h - 40.0)
	var drops: Array = []
	var n: int = Bal.PICKUPS.airstrike_soldiers
	for i in n:
		var dx := (i - (n - 1) * 0.5) * 44.0
		drops.append({ p = Vector2(clampf(c.position.x + dx, 20.0, map_w - 20.0), y), soldier = true, done = false })
	var ship := Vehicle.new()
	ship.setup_dropship(self, Vector2(-100, y), Bal.VEHICLES.dropship_speed, 0.2, drops, c.pid)
	ship.uid = _uid()
	vehicles.append(ship)
	air.add_child(ship)
	# segunda passagem: bombas na faixa com mais insetos
	var rows := []
	rows.resize(grid.rows)
	rows.fill(0)
	for b in bugs:
		if not b.dead:
			rows[clampi(int(b.position.y / Bal.TILE), 0, grid.rows - 1)] += 6 if b.kind == "mother" else 1
	for nst in nests:
		rows[clampi(int(nst.position.y / Bal.TILE), 0, grid.rows - 1)] += 8
	var br := 0
	for i in grid.rows:
		if rows[i] > rows[br]:
			br = i
	var by := br * Bal.TILE + Bal.TILE * 0.5 if rows[br] > 0 else y + 80.0
	var bombs: Array = []
	var x := 24.0
	while x < map_w:
		bombs.append({ p = Vector2(x, by), soldier = false, done = false })
		x += Bal.PICKUPS.bomb_spacing
	var bomber := Vehicle.new()
	bomber.setup_dropship(self, Vector2(map_w + 100, by), -Bal.VEHICLES.dropship_speed * 1.15, 1.6, bombs, c.pid)
	bomber.uid = _uid()
	vehicles.append(bomber)
	air.add_child(bomber)
	sfx("jet", c.position.x)


## Barra de apoio: "ok" se dá para chamar agora, senão o motivo ("cooldown", "merit", "dead").
func support_state(kind: String, c: Commander = null) -> String:
	if c != null and c.dead:
		return "dead"
	if float(support_cd.get(kind, 0.0)) > 0.0:
		return "cooldown"
	if merit < int(Bal.SUPPORT[kind].cost):
		return "merit"
	return "ok"


## Gasta mérito da missão e chama o apoio `kind` para o comandante `c`. Devolve true se chamou.
func call_support(c: Commander, kind: String) -> bool:
	if not Bal.SUPPORT.has(kind) or outcome != "":
		return false
	var st := support_state(kind, c)
	if st != "ok":
		if c.pid >= 0:
			toast("TOAST_SUPPORT_WAIT" if st == "cooldown" else "TOAST_SUPPORT_NO_MERIT", Color("cccccc"),
				{p = c.pid + 1, item = "@" + Bal.SUPPORT[kind].label, c = Bal.SUPPORT[kind].cost})
		return false
	var info: Dictionary = Bal.SUPPORT[kind]
	merit -= int(info.cost)
	support_cd[kind] = float(info.cooldown)
	stats.supports += 1
	toast("TOAST_SUPPORT", Color("ffd23f"), {p = c.pid + 1, item = "@" + info.label})
	sfx("pickup", c.position.x)
	fx.sparkle(c.position, Color("ffd23f"))
	match kind:
		"squad":
			call_reinforcements(c)
		"tank":
			call_robot(c)
		"grenades":
			c.grenades = mini(Bal.COMMANDER.max_grenades, c.grenades + Bal.PICKUPS.grenade_pack)
		"airstrike":
			call_airstrike(c)
	return true


## Continuar depois da derrota: tropas repostas, gerador a meio, comandantes renascem já e cada um pousa
## com um esquadrão de apoio na zona de pouso.
func continue_after_defeat(base_troops: int) -> void:
	outcome = ""
	outcome_reason = ""
	outcome_timer = 0.0
	troops = base_troops
	if generator != null and generator.dead:
		generator.dead = false
		generator.hp = generator.max_hp * 0.5
	for c in commanders:
		if c.disconnected:
			continue
		c.respawn_timer = 0.0
		if c.dead:
			_respawn_commander(c)
		var n_sq: int = Bal.SUPPORT.continue_squad
		for i in n_sq:
			var a: float = TAU * float(i) / float(n_sq) + c.pid
			drop_soldier(c.position + Vector2(cos(a), sin(a)) * 30.0, c.pid, 0.5 + 0.12 * i)
	toast("TOAST_CONTINUE", Color("ffd23f"))


## Tanque da barra de apoio ou do item: entra pela borda mais próxima já em Seguir com quem chamou.
func call_robot(c: Commander) -> void:
	var path := edge_path(c, 3.0)
	var start := lz
	if path.size() > 1:
		start = path[1]
	var r := spawn_robot(start, c.pid, "seguir")
	fx.dust(r.position, 10)


# =============================================================================
# loop
# =============================================================================

## Perfil opcional (testes): soma de microssegundos por seção do update.
var profile := {}
var profiling := false
var _pt := 0


func _prof(section: String) -> void:
	if not profiling:
		return
	var now := Time.get_ticks_usec()
	profile[section] = profile.get(section, 0) + (now - _pt)
	_pt = now


func update(dt: float) -> void:
	if dt <= 0.0:
		return
	_pt = Time.get_ticks_usec()
	time += dt
	frame += 1
	for k in support_cd:
		support_cd[k] = maxf(0.0, support_cd[k] - dt)
	_update_respawns(dt)
	_rebuild_hashes()
	if fog_on and frame % 9 == 0:
		_update_seen()
	_prof("hashes")
	_step_flows()
	_prof("flows")

	for c in commanders:
		if not c.dead:
			c.tick(dt)
	for s in soldiers:
		if not s.dead:
			s.tick(dt)
	for r in robots:
		if not r.dead:
			r.tick(dt)
	_prof("humans")
	for b in bugs:
		if not b.dead:
			b.tick(dt)
	_prof("bugs")
	for n in nests:
		if not n.dead:
			n.tick(dt)
	for f in flowers:
		f.tick(dt)
	for pk in pickups:
		pk.tick(dt)
	for sw in switches:
		sw.tick(dt)
	for wl in walls.values():
		wl.tick(dt)
	for tu in turrets:
		tu.tick(dt)
	if generator != null:
		generator.tick(dt)

	_prof("props")
	projectiles.tick(dt)
	_prof("projectiles")
	for v in vehicles:
		if not v.dead:
			v.tick(dt)
	_update_pickups(dt)
	_update_flowers(dt)
	_update_ambush(dt)
	_update_hordes(dt)
	_update_hazards(dt)
	_update_switches_and_crystal(dt)
	_update_extraction(dt)
	if reactor_t > 0.0 and outcome == "":
		reactor_t = maxf(0.0, reactor_t - dt)
	_update_temple(dt)
	_update_landings(dt)
	_update_webs()
	if not sandbag_hint and time >= 5.0 and settings.get("sandbags", false) and tutorial == null:
		sandbag_hint = true
		toast("TOAST_SANDBAGS_HINT", Color("ffd166"))
	if not convoy_path.is_empty() and outcome == "":
		_update_convoy(dt)
	if tutorial != null and outcome == "":
		tutorial.tick(dt)
	_prof("support")
	fx.tick(dt)
	lights.update(dt)
	atmo.update(dt)
	_prof("fx")
	_compact()
	_prof("compact")

	if outcome == "":
		var res := _objective_update()
		if res == "failed":
			_finish("defeat", outcome_reason)
		elif res == "done":
			_finish("victory", "END_OBJECTIVE_DONE")
		elif troops <= 0 and reserve <= 0 and alive_commanders().is_empty(): # (desembarque: o navio ainda tem gente)
			_finish("defeat", "END_NO_TROOPS")
		elif _area_secure(dt):
			_finish("victory", "END_AREA_SECURE")
	else:
		outcome_timer += dt
	_sync_visuals()
	_prof("visuals")


func _update_respawns(dt: float) -> void:
	for c in commanders:
		if not c.dead or c.disconnected:
			continue
		if c.respawn_timer > 0.0:
			c.respawn_timer -= dt
		if c.respawn_timer <= 0.0 and troops <= 0 and reserve > 0 and outcome == "":
			reserve -= 1 # desembarque: sem tropa em campo, o comandante volta numa vaga do navio
			troops += 1
		if c.respawn_timer <= 0.0 and troops > 0 and outcome == "":
			_respawn_commander(c)


func _respawn_commander(c: Commander) -> void:
	var p := lz + Vector2(rng.randf_range(-10, 10), rng.randf_range(-10, 10))
	if not convoy_path.is_empty() and generator != null and not generator.dead:
		# escolta: a cápsula cai junto do transporte (renascer no começo da estrada deixava o comboio sozinho)
		var cc := grid.nearest_walkable(grid.cell_of(generator.position + Vector2(0, 44)), Grid.MODE_HUMAN)
		p = grid.center(cc.x, cc.y) + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
	c.position = p
	c.dead = false
	c.hp = Bal.COMMANDER.hp
	c.invuln = Bal.TROOPS.respawn_invuln
	c.flash = 0.0
	c.weapon = "mg"
	c.ammo = -1
	c.fire_cd = 0.0
	c.drop_t = 0.5
	c.respawn_timer = 0.0
	c.grenades = maxi(c.grenades, 1)
	# cápsula de pouso: esmaga insetos colados
	for b in bugs:
		if not b.dead and b.kind != "mother" and b.kind != "sentinel" and b.position.distance_to(p) < Bal.TROOPS.pod_clear_radius:
			kill_enemy(b)
	fx.explosion(p, 0.6)
	decal_layer.add_decal("scorch", p, 18.0)
	toast("TOAST_PLAYER_BACK", Color("7cff8a"), {p = c.pid + 1})
	sfx("respawn", p.x)


func _rebuild_hashes() -> void:
	bug_hash.clear()
	for b in bugs:
		if not b.dead:
			bug_hash.insert(b)
	human_hash.clear()
	for c in commanders:
		if not c.dead:
			human_hash.insert(c)
	for s in soldiers:
		if not s.dead and s.drop_t <= 0.0:
			human_hash.insert(s)
	for r in robots:
		if not r.dead:
			human_hash.insert(r)
	mothers.clear()
	for b in bugs:
		if b.kind == "mother" and not b.dead:
			mothers.append(b)


## Recalcula UM campo de fluxo a cada FLOW_FRAMES quadros, em rodízio (cada campo é
## atualizado a cada ~0,2 s, como no MVP). Campos sem usuário no momento são pulados.
## Os campos por comandante (ff_cmd) são calculados sob demanda (rota dos buggies, pickups).
const FLOW_FRAMES := 4


func _step_flows() -> void:
	if frame % FLOW_FRAMES != 0:
		return
	match flow_index % 3:
		0:
			_flow_bug()
		1:
			if _needs_enemy_flow():
				_flow_enemy()
		2:
			if _needs_flower_flow():
				_flow_flower()
	flow_index += 1


func _needs_enemy_flow() -> bool:
	for rb in robots:
		if rb.order == "atacar":
			return true
	for s in soldiers:
		if s.order == "atacar":
			return true
	return false


func _needs_flower_flow() -> bool:
	for f in flowers:
		if not f.dead and f.grow <= 0.0:
			return true
	return false


func _recompute_all_flows() -> void:
	_flow_bug()
	_flow_enemy()
	_flow_flower()
	for pid in ff_cmd.size():
		_flow_cmd(pid)


func _flow_bug() -> void:
	var targets: Array = []
	for h in humans_alive():
		targets.append(h.position)
	if generator != null and not generator.dead and (mission.objective.type != "reactor" or reactor_t >= 0.0):
		targets.append(generator.position)
	ff_bug.compute(targets)


func _flow_enemy() -> void:
	var targets: Array = []
	for b in bugs:
		if not b.dead:
			targets.append(b.position)
	for n in nests:
		if not n.dead:
			targets.append(n.position)
	ff_enemy.compute(targets)


func _flow_flower() -> void:
	var targets: Array = []
	for f in flowers:
		if not f.dead and f.grow <= 0.0:
			targets.append(f.position)
	ff_flower.compute(targets)


func _flow_cmd(pid: int) -> void:
	var c: Commander = commanders[pid]
	ff_cmd[pid].compute([lz if c.dead else c.position])


func _update_flowers(dt: float) -> void:
	flower_timer -= dt
	if flower_timer > 0.0:
		return
	flower_timer = Bal.FLOWER.respawn_interval * rng.randf_range(0.7, 1.3)
	var alive := 0
	for f in flowers:
		if not f.dead:
			alive += 1
	if alive >= settings.max_flowers:
		return
	var humans := humans_alive()
	for tries in 30:
		var i: int
		if not fertile_cells.is_empty() and rng.randf() < 0.85:
			i = fertile_cells[rng.randi() % fertile_cells.size()]
		else:
			i = rng.randi_range(0, grid.n - 1)
		if grid.kind[i] != Grid.GROUND:
			continue
		var p := grid.center_i(i)
		var bad := false
		for f in flowers:
			if not f.dead and f.position.distance_to(p) < 28.0:
				bad = true
		for h in humans:
			if h.position.distance_to(p) < 80.0:
				bad = true
		if generator != null and generator.position.distance_to(p) < 120.0:
			bad = true
		if bad:
			continue
		_add_flower(p, Bal.FLOWER.bloom_time / _bloom_rate())
		return


func _update_ambush(dt: float) -> void:
	for a in ambushes:
		a.t -= dt
		if a.t <= 0.0 and not a.done:
			a.done = true
			for i in a.n:
				var spread: float = 28.0 if a.get("edge", false) else 16.0
				var kind := "mother" if (i == 0 and a.get("mother", false)) else "bug"
				spawn_bug(kind, a.p + Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread)), 0.4)
			fx.dust(a.p, 16)
			sfx("burrow", a.p.x)
		elif not a.done and rng.randf() < dt * 20.0:
			fx.dust(a.p + Vector2(rng.randf_range(-12, 12), rng.randf_range(-12, 12)), 1)
	if not settings.ambush or outcome != "":
		return
	if nests.is_empty() and not _is_defense():
		return
	if time < Bal.AMBUSH.start_after:
		return
	ambush_timer -= dt
	if ambush_timer > 0.0:
		return
	var minutes := time / 60.0
	ambush_timer = maxf(Bal.AMBUSH.min_interval, Bal.AMBUSH.base_interval * diff.ambush / (1.0 + 0.25 * minutes))
	var humans := humans_alive()
	if humans.is_empty():
		return
	var cmds := alive_commanders()
	var target: Node2D = cmds[rng.randi() % cmds.size()] if not cmds.is_empty() else humans[rng.randi() % humans.size()]
	for tries in 20:
		var a := rng.randf_range(0.0, TAU)
		var d := rng.randf_range(Bal.AMBUSH.min_dist, Bal.AMBUSH.max_dist)
		var p := target.position + Vector2(cos(a), sin(a)) * d
		if p.x < 24 or p.y < 24 or p.x > map_w - 24 or p.y > map_h - 24:
			continue
		if grid.kind_at(p) != Grid.GROUND:
			continue
		var close := false
		for h in humans:
			if h.position.distance_to(p) < Bal.AMBUSH.min_dist:
				close = true
		if close:
			continue
		var c := grid.cell_of(p)
		if grid.deco_at(c.x, c.y) == 95 and _is_defense():
			continue
		ambushes.append({ p = p, t = Bal.AMBUSH.warn_time, n = rng.randi_range(Bal.AMBUSH.size_min, Bal.AMBUSH.size_max), done = false })
		toast("TOAST_AMBUSH", Color("ff9f43"))
		return


func _is_defense() -> bool:
	var t: String = mission.objective.type
	return t == "survive" or t == "hold" or t == "escort"


## Hordas pelas bordas: ativas em missões de defesa; nas outras, enquanto houver ninhos. Com
## hordes.after_crystal, seguem depois que o cristal é pego até a extração.
func _hordes_active() -> bool:
	if not settings.has("hordes") or outcome != "":
		return false
	if crystal_taken_at >= 0.0 and settings.hordes.has("after_crystal"):
		return true
	if reactor_t >= 0.0: # cerco do reator: até o fim da contagem
		return true
	if settings.hordes.get("always", false): # a missão inteira, com ou sem ninhos
		return true
	return _is_defense() or not nests.is_empty()


func _update_hordes(dt: float) -> void:
	if not _hordes_active():
		return
	var hz: Dictionary = settings.hordes
	if hz.has("after_nests") and total_nests > 0 and nests.is_empty():
		# colmeia enfurecida: sem ninhos, as hordas viram um fluxo contínuo por todas as bordas
		if rage_at < 0.0:
			rage_at = time
			horde_timer = minf(horde_timer, 1.0)
			horde_toast_at = time
			toast("TOAST_HIVE_RAGE", Color("ff5a5a"))
			sfx("alarm", map_w * 0.5)
		hz = hz.merged(hz.after_nests, true)
	var started: bool = time >= float(hz.start)
	if hz.has("after_crystal") and crystal_taken_at >= 0.0:
		hz = hz.merged(hz.after_crystal, true)
		if hz.has("waves"): # ondas com pausa: a calma é a hora de montar o perímetro
			var on: float = float(hz.waves.on)
			var cycle: float = on + float(hz.waves.off)
			var calm: bool = fmod(time - crystal_taken_at, cycle) >= on
			if calm != waves_calm:
				waves_calm = calm
				toast("TOAST_WAVE_CALM" if calm else "TOAST_WAVE", Color("7dff6b") if calm else Color("ff9f43"))
				horde_toast_at = time
				if not calm:
					horde_timer = minf(horde_timer, 0.4)
			if calm:
				return
		started = time - crystal_taken_at >= float(hz.start)
	if hz.has("siege") and siege_at >= 0.0: # cerco do reator: o ritmo do Bastião, até a contagem acabar
		hz = hz.merged(hz.siege, true)
		started = time - siege_at >= float(hz.siege.get("start", 0.0))
	if hz.has("mothers"):
		_update_mother_waves(hz.mothers, dt)
	if not started:
		return
	horde_timer -= dt
	if horde_timer > 0.0:
		return
	var growth: float = 1.0 + (time / 60.0) * float(hz.get("growth", Bal.HORDES.growth_per_min)) * pressure
	var boost: float = pressure * crowd * _beach_k()
	var min_iv: float = float(hz.get("min_interval", Bal.HORDES.min_interval)) / boost
	horde_timer = maxf(min_iv, hz.interval / (diff.spawn * boost * growth)) * rng.randf_range(0.85, 1.15)
	var groups: int = int(hz.get("groups", 1)) # grupos por onda, cada um por uma borda sorteada
	for gi in groups:
		var n := roundi(rng.randi_range(hz.size_min, hz.size_max) * sqrt(growth))
		var p := Vector2.INF
		if hz.has("spots") and rng.randf() < _per_diff(hz.get("spot_share", 0.5)):
			p = _spot_spawn_point(hz.spots) # tocas dentro do mapa (ex.: em volta do cristal do Templo)
		if p == Vector2.INF:
			p = _edge_spawn_point(hz.edges)
		if p == Vector2.INF:
			continue
		var mchance: float = float(hz.get("mother_chance", 0.0)) * (1.0 + float(Bal.PLAYER_SCALE.mothers) * (commanders.size() - 1))
		var with_mother: bool = time > 60.0 and mothers.size() < mother_cap and rng.randf() < mchance
		ambushes.append({ p = p, t = Bal.HORDES.warn_time, n = n, done = false, edge = true, mother = with_mother })
		horde_count += 1
	if time - horde_toast_at > 30.0: # com hordas contínuas, avisar a cada 30 s e não a cada horda
		horde_toast_at = time
		toast("TOAST_HORDE", Color("ff9f43"))


## settings.hordes.mothers = { start, interval, after, edges, escort }: uma matriarca com escolta chega por uma das
## bordas a cada `interval` s (`after` depois do alarme do cristal), se a colmeia ainda tiver vaga de matriarca.
func _update_mother_waves(mw: Dictionary, dt: float) -> void:
	if time < float(mw.get("start", 60.0)):
		return
	mother_wave_t -= dt
	if mother_wave_t > 0.0:
		return
	var iv: float = float(mw.get("after", mw.interval)) if crystal_taken_at >= 0.0 else float(mw.interval)
	mother_wave_t = iv / maxf(0.1, pressure) * rng.randf_range(0.85, 1.15)
	if mothers.size() >= mother_cap:
		return
	var p := Vector2.INF
	if mw.has("spots") and rng.randf() < _per_diff(mw.get("spot_share", 0.5)): # matriarca que já nasce colada na base
		p = _spot_spawn_point(mw.spots)
	if p == Vector2.INF:
		p = _edge_spawn_point(String(mw.get("edges", "ns")))
	if p == Vector2.INF:
		return
	ambushes.append({ p = p, t = Bal.HORDES.warn_time * 1.5, n = int(mw.get("escort", 3)) + 1, done = false, edge = true, mother = true })
	toast("TOAST_MOTHER_WAVE", Color("ff7ae0"))


## Número de settings: valor único ou { facil, normal, dificil } pela dificuldade escolhida.
func _per_diff(v) -> float:
	if v is Dictionary:
		return float(v.get(diff_key, v.get("normal", 0.0)))
	return float(v)


## Ponto de horda numa das tocas `spots` ([[x, y], ...]) que esteja livre e longe dos humanos.
func _spot_spawn_point(spots: Array) -> Vector2:
	var humans := humans_alive()
	var order: Array = spots.duplicate()
	for i in range(order.size() - 1, 0, -1): # embaralha com a semente da missão
		var j := rng.randi_range(0, i)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	for sp in order:
		var c := Vector2i(int(sp[0]), int(sp[1]))
		if not grid.is_walkable_cell(c.x, c.y, Grid.MODE_BUG):
			continue
		var p := grid.center(c.x, c.y)
		var close := false
		for h in humans:
			if h.position.distance_to(p) < 140.0:
				close = true
				break
		if not close:
			return p
	return Vector2.INF


## Ponto de chegada de horda numa das bordas permitidas ("n", "s", "e", "w"), longe dos humanos.
func _edge_spawn_point(edges: String) -> Vector2:
	var all: Array = []
	if edges.contains("n"):
		for x in grid.cols:
			all.append(Vector2i(x, 0))
	if edges.contains("s"):
		for x in grid.cols:
			all.append(Vector2i(x, grid.rows - 1))
	if edges.contains("w"):
		for y in grid.rows:
			all.append(Vector2i(0, y))
	if edges.contains("e"):
		for y in grid.rows:
			all.append(Vector2i(grid.cols - 1, y))
	# só as casas de borda onde um inseto pisa (em mapas quase todo de rocha, as "tocas" são poucas casas)
	var cands: Array = []
	for c0 in all:
		var i0 := grid.idx(c0.x, c0.y)
		if (grid.kind[i0] == Grid.GROUND or grid.kind[i0] == Grid.WEB) and grid.deco[i0] != 95 and ff_bug.dist[i0] < INF:
			cands.append(c0) # só onde dá para chegar aos humanos (bolsões fechados da borda não servem)
	var humans := humans_alive()
	for tries in 30:
		if cands.is_empty():
			break
		var c: Vector2i = cands[rng.randi() % cands.size()]
		var p := grid.center(c.x, c.y)
		var close := false
		for h in humans:
			if h.position.distance_to(p) < 140.0:
				close = true
				break
		if close:
			continue
		return p
	return Vector2.INF


## Rede de segurança: numa defesa sem hordas, sem ninhos e sem insetos por 3 s, a área está segura.
func _area_secure(dt: float) -> bool:
	if not _is_defense() or _hordes_active():
		return false
	if not bugs.is_empty() or not nests.is_empty():
		clear_timer = 0.0
		return false
	for a in ambushes:
		if not a.done:
			clear_timer = 0.0
			return false
	clear_timer += dt
	return clear_timer > 3.0


func _update_switches_and_crystal(dt: float) -> void:
	for s in switches:
		if s.active:
			continue
		var on := false
		for c in commanders:
			if not c.dead and not c.moving and c.position.distance_to(s.position) < 24.0:
				on = true
		if on:
			s.progress += dt / Bal.STRUCTURES.switch_time
			if s.progress >= 1.0:
				s.active = true
				s.progress = 1.0
				if s.kind == "flag":
					_plant_beachhead(s)
					continue
				merit += Bal.MERIT.switch
				toast("TOAST_RELAY_ON", Color("7cff8a"))
				sfx("switch", s.position.x)
		else:
			s.progress = maxf(0.0, s.progress - dt * 0.25)
	if crystal != null:
		if not crystal.carried and not crystal.get("placed", false):
			for c in commanders:
				if not c.dead and c.position.distance_to(crystal.p) < 24.0:
					crystal.carried = true
					crystal.carrier = c
					c.carrying = true
					toast("TOAST_CRYSTAL_TAKEN", Color("9fe8ff"), {p = c.pid + 1})
					sfx("pickup", c.position.x)
					if crystal_taken_at < 0.0:
						_on_crystal_taken()
					break
		elif crystal.carried and crystal.carrier != null and not crystal.carrier.dead:
			crystal.p = crystal.carrier.position + Vector2(0, -22)
			if mission.objective.type == "reactor" and generator != null and not generator.dead \
					and crystal.carrier.position.distance_to(generator.position) < 48.0:
				_deliver_crystal()


## Objetivo `reactor`: o cristal fica ao lado do reator e começa a contagem do cerco.
func _deliver_crystal() -> void:
	var c = crystal.carrier
	c.carrying = false
	crystal.carried = false
	crystal.carrier = null
	crystal.placed = true
	crystal.p = generator.position + Vector2(22, -4)
	reactor_t = float(mission.objective.get("time", 120.0))
	siege_at = time
	horde_timer = minf(horde_timer, 0.5)
	mother_wave_t = minf(mother_wave_t, 6.0)
	merit += Bal.MERIT.objective / 2
	toast("TOAST_REACTOR_CHARGING", Color("7dff6b"), {s = roundi(reactor_t)})
	sfx("switch", generator.position.x)
	sfx("alarm", generator.position.x)
	shake(5.0)
	fx.sparkle(generator.position, Color("9fe8ff"))


## Primeira vez que o cristal sai do lugar: alarme (todas as sentinelas acordam, em cascata a partir do altar) e,
## com hordes.after_crystal, as hordas mudam para o ritmo da fuga.
func _on_crystal_taken() -> void:
	crystal_taken_at = time
	collapse_t = 2.0
	regrow_t = float(Bal.SENTINEL_REGROW.first)
	var any := false
	for b in bugs:
		if b.kind == "sentinel" and not b.dead and not b.awake:
			b.wake(0.2 + b.position.distance_to(crystal.p) / 600.0)
			any = true
	if settings.has("hordes") and settings.hordes.has("after_crystal"):
		horde_timer = minf(horde_timer, 1.0)
		any = true
	if any:
		toast("TOAST_ALARM", Color("ff5a5a"))
		sfx("alarm", crystal.p.x)
	if settings.has("collapse"):
		toast("TOAST_COLLAPSE", Color("ffb36b"))
		shake(4.0)


## settings.extraction_wait: com o cristal na zona de 'E', a nave é chamada e chega em N s. O relógio só corre
## com o portador dentro da zona (Bal.EXTRACTION.zone). Sem a espera, chegar a 'E' basta (_objective_update).
func _update_extraction(dt: float) -> void:
	var wait: float = float(settings.get("extraction_wait", 0.0))
	if wait <= 0.0 or extract_done or crystal == null or not crystal.carried or outcome != "":
		return
	var cr = crystal.carrier
	if cr == null or cr.dead:
		return
	var inside: bool = cr.position.distance_to(extraction) <= float(Bal.EXTRACTION.zone)
	if not inside:
		return
	if extract_left < 0.0:
		extract_left = wait
		toast("TOAST_SHIP_CALLED", Color("9fe8ff"), {s = roundi(wait)})
		sfx("switch", extraction.x)
	extract_left = maxf(0.0, extract_left - dt)
	if extract_left <= 2.5 and not _ship_sent:
		_ship_sent = true # a nave passa por cima da zona e recolhe o cristal
		var ship := Vehicle.new()
		ship.setup_dropship(self, Vector2(-100, extraction.y), Bal.VEHICLES.dropship_speed, 0.0, [], cr.pid)
		ship.uid = _uid()
		vehicles.append(ship)
		air.add_child(ship)
		sfx("jet", extraction.x)
	if extract_left <= 0.0:
		extract_done = true


func _compact() -> void:
	var n_soldiers := soldiers.size()
	soldiers = _keep(soldiers)
	robots = _keep(robots)
	bugs = _keep(bugs)
	nests = _keep(nests)
	flowers = _keep(flowers)
	pickups = _keep(pickups)
	vehicles = _keep(vehicles)
	var amb: Array = []
	for a in ambushes:
		if not a.done or a.t > -0.5:
			amb.append(a)
	ambushes = amb
	if soldiers.size() != n_soldiers:
		_reslot()


func _keep(arr: Array) -> Array:
	var any_dead := false
	for u in arr:
		if u.dead:
			any_dead = true
			break
	if not any_dead:
		return arr
	var out: Array = []
	for u in arr:
		if u.dead:
			u.queue_free()
		else:
			out.append(u)
	return out


func _sync_visuals() -> void:
	for c in commanders:
		c.sync_visual()
	for s in soldiers:
		s.sync_visual()
	for r in robots:
		r.sync_visual()
	for b in bugs:
		b.sync_visual()
	for n in nests:
		n.sync_visual()
	for f in flowers:
		f.sync_visual()
	for pk in pickups:
		pk.sync_visual()
	for sw in switches:
		sw.sync_visual()
	for wl in walls.values():
		wl.sync_visual()
	for wb in webs.values():
		wb.sync_visual()
	for tu in turrets:
		tu.sync_visual()
	if altar != null:
		altar.sync_visual()
	if generator != null:
		generator.sync_visual()
	for v in vehicles:
		v.sync_visual()
	decal_layer.tick()
	shadow_layer.tick()
	if shadows != null:
		shadows.tick()
	overlay.tick()


func shadow_casters() -> Array:
	var out: Array = []
	out.append_array(commanders)
	out.append_array(soldiers)
	out.append_array(robots)
	out.append_array(bugs)
	return out


# =============================================================================
# objetivos (data-driven por mission.objective.type)
# =============================================================================

func _objective_update() -> String:
	var def: Dictionary = mission.objective
	match def.type:
		"eliminate":
			return "done" if nests.is_empty() and bugs.is_empty() else ""
		"nests":
			for n in nests:
				if n.kind == "nest":
					return ""
			return "done"
		"switches":
			if switches.is_empty():
				return ""
			for s in switches:
				if not s.active:
					return ""
			return "done"
		"survive":
			if generator != null and generator.dead:
				outcome_reason = "END_GENERATOR_LOST"
				return "failed"
			return "done" if time >= def.time else ""
		"hold":
			if generator != null and generator.dead:
				outcome_reason = "END_GENERATOR_LOST"
				return "failed"
			return "done" if stats.kills >= int(def.kills * diff.spawn * crowd) else ""
		"tutorial":
			return "done" if tutorial != null and tutorial.finished else ""
		"escort":
			if generator != null and generator.dead:
				outcome_reason = "END_CONVOY_LOST"
				return "failed"
			return "done" if convoy_state == "arrived" else ""
		"demolish":
			for n in nests:
				if n.kind == "bunker" and not n.dead:
					return ""
			return "done"
		"reactor":
			if generator != null and generator.dead:
				outcome_reason = "END_REACTOR_LOST"
				return "failed"
			return "done" if siege_at >= 0.0 and reactor_t <= 0.0 else ""
		"retrieve":
			if float(settings.get("extraction_wait", 0.0)) > 0.0:
				return "done" if extract_done else ""
			if crystal != null and crystal.carried and crystal.carrier != null and not crystal.carrier.dead:
				if crystal.carrier.position.distance_to(extraction) < 32.0:
					return "done"
			return ""
	return ""


## Texto do objetivo no idioma desta máquina.
func objective_text() -> String:
	return L.tp(replica_objective if replica else objective_parts())


## Objetivo como [chave, valores] (o host manda assim no snapshot).
func objective_parts() -> Array:
	var def: Dictionary = mission.objective
	match def.type:
		"eliminate":
			if not nests.is_empty():
				return ["OBJ_NESTS_AND_BUGS", {left = nests.size(), total = total_nests, bugs = bugs.size()}]
			return ["OBJ_BUGS_LEFT", {bugs = bugs.size()}]
		"nests":
			var alive := 0
			for n in nests:
				if n.kind == "nest":
					alive += 1
			return ["OBJ_NESTS_DESTROYED", {done = total_nests - alive, total = total_nests}]
		"switches":
			var on := 0
			for s in switches:
				if s.active:
					on += 1
			return ["OBJ_RELAYS", {on = on, total = switches.size()}]
		"survive":
			var left := maxf(0.0, def.time - time)
			var gp := 0
			if generator != null:
				gp = roundi(generator.hp / generator.max_hp * 100.0)
			return ["OBJ_SURVIVE", {time = "%d:%02d" % [int(left) / 60, int(left) % 60], gen = gp}]
		"hold":
			var gp2 := 100
			if generator != null:
				gp2 = roundi(generator.hp / generator.max_hp * 100.0)
			return ["OBJ_HOLD", {kills = stats.kills, goal = int(def.kills * diff.spawn * crowd), gen = gp2}]
		"retrieve":
			if crystal == null:
				for n in nests:
					if n.kind == "heart":
						return ["OBJ_HEART_HP", {hp = roundi(n.hp)}]
				return ["OBJ_HEART", {}]
			if not crystal.carried:
				return ["OBJ_TAKE_CRYSTAL", {}]
			if extract_left >= 0.0:
				var cr = crystal.carrier
				var inside: bool = cr != null and not cr.dead and cr.position.distance_to(extraction) <= float(Bal.EXTRACTION.zone)
				return ["OBJ_EXTRACT_WAIT" if inside else "OBJ_EXTRACT_BACK", {s = ceili(extract_left)}]
			return ["OBJ_CARRY_CRYSTAL", {}]
		"tutorial":
			if tutorial != null:
				return tutorial.objective_parts()
		"reactor":
			var gp4 := 0
			if generator != null:
				gp4 = roundi(generator.hp / generator.max_hp * 100.0)
			if siege_at >= 0.0:
				var left := maxf(0.0, reactor_t)
				return ["OBJ_REACTOR_HOLD", {time = "%d:%02d" % [int(ceilf(left)) / 60, int(ceilf(left)) % 60], gen = gp4}]
			if crystal != null and crystal.carried:
				return ["OBJ_REACTOR_CARRY", {gen = gp4}]
			return ["OBJ_REACTOR_FETCH", {gen = gp4}]
		"demolish":
			var bhp := 0.0
			var perches := 0
			for n in nests:
				if n.dead:
					continue
				if n.kind == "bunker":
					bhp += n.hp
				elif n.kind == "perch":
					perches += 1
			return ["OBJ_DEMOLISH", {hp = roundi(bhp), left = perches, total = perches_total}]
		"escort":
			var gp3 := 0
			if generator != null:
				gp3 = roundi(generator.hp / generator.max_hp * 100.0)
			return ["OBJ_CONVOY", {p = roundi(convoy_progress() * 100.0), gen = gp3}]
	return [def.text, {}]


func _finish(result: String, reason: String) -> void:
	outcome = result
	outcome_reason = reason
	outcome_timer = 0.0
	if result == "victory":
		merit += Bal.MERIT.objective + troops * Bal.MERIT.per_surviving_troop
		sfx("victory", map_w * 0.5)
	else:
		sfx("defeat", map_w * 0.5)


# =============================================================================
# comboio (objetivo "escort")
# =============================================================================

## O gerador anda pela estrada. Para sem escolta (nenhum humano perto), com inseto encostado ou diante de uma
## barricada '=' (que ele empurra devagar enquanto tiver escolta). Chegar à última casa ('E') vence.
func _update_convoy(dt: float) -> void:
	var g := generator
	if g == null or g.dead or convoy_state == "arrived":
		return
	if convoy_i >= convoy_path.size():
		convoy_state = "arrived"
		return
	var C: Dictionary = Bal.CONVOY
	var escorted := false
	for h in humans_alive():
		if h.position.distance_to(g.position) <= float(C.escort_radius):
			escorted = true
			break
	var touching := 0
	bug_hash.query(g.position, float(C.block_radius) + 12.0, tmp_b)
	for b in tmp_b:
		if not b.dead and b.position.distance_to(g.position) <= float(C.block_radius) + b.r:
			touching += 1
	var blocked: bool = touching >= int(C.block_count)
	var cell: Vector2i = convoy_cells[convoy_i]
	var idx := grid.idx(cell.x, cell.y)
	var wall: bool = grid.kind[idx] == Grid.WALL or grid.kind[idx] == Grid.GATE
	var prev := convoy_state
	if not escorted:
		convoy_state = "no_escort"
	elif wall: # empurra a barricada mesmo cercado (parar aqui deixava a horda se acumular em volta)
		convoy_state = "wall"
		damage_wall(idx, float(C.ram_dps) * dt)
		if rng.randf() < dt * 6.0:
			fx.dust(grid.center(cell.x, cell.y) + (g.position - grid.center(cell.x, cell.y)) * 0.4, 1)
	elif blocked:
		convoy_state = "blocked"
	else:
		convoy_state = "moving"
		var step := float(C.speed) * dt
		while step > 0.0 and convoy_i < convoy_path.size():
			var to: Vector2 = convoy_path[convoy_i] - g.position
			var d := to.length()
			if d <= step:
				g.position = convoy_path[convoy_i]
				step -= d
				convoy_moved += d
				convoy_i += 1
				if convoy_i < convoy_path.size():
					var nc: Vector2i = convoy_cells[convoy_i]
					var nk := grid.kind[grid.idx(nc.x, nc.y)]
					if nk == Grid.WALL or nk == Grid.GATE:
						break # a próxima casa é barricada: espera o próximo quadro
			else:
				g.position += to / d * step
				convoy_moved += step
				step = 0.0
		if convoy_i >= convoy_path.size():
			convoy_state = "arrived"
	if convoy_state != prev and (convoy_state == "no_escort" or convoy_state == "blocked"):
		if time - convoy_toast_at > float(C.toast_every):
			convoy_toast_at = time
			toast("TOAST_CONVOY_NO_ESCORT" if convoy_state == "no_escort" else "TOAST_CONVOY_BLOCKED", Color("ff9f43"))


## Fração da estrada já percorrida (0..1).
func convoy_progress() -> float:
	if convoy_path.size() < 2 or generator == null:
		return 0.0
	if convoy_state == "arrived":
		return 1.0
	var done := float(convoy_i - 1)
	var seg: float = convoy_path[convoy_i - 1].distance_to(convoy_path[mini(convoy_i, convoy_path.size() - 1)])
	if seg > 0.0:
		done += clampf(generator.position.distance_to(convoy_path[convoy_i - 1]) / seg, 0.0, 1.0)
	return clampf(done / float(convoy_path.size() - 1), 0.0, 1.0)


func _bloom_rate() -> float:
	return maxf(0.05, float(settings.get("bloom_rate", 1.0)))


## settings.explosives_break_walls: explosões do jogador ferem os muros/portões do raio.
func _blast_walls(p: Vector2, radius: float, damage: float) -> void:
	if not settings.get("explosives_break_walls", false) or walls.is_empty():
		return
	var c := grid.cell_of(p)
	var reach := ceili(radius / Bal.TILE) + 1
	for y in range(c.y - reach, c.y + reach + 1):
		for x in range(c.x - reach, c.x + reach + 1):
			if x < 0 or y < 0 or x >= grid.cols or y >= grid.rows:
				continue
			var i := grid.idx(x, y)
			if walls.has(i) and grid.center(x, y).distance_to(p) < radius + Bal.TILE * 0.5:
				damage_wall(i, damage * float(Bal.CONVOY.explosive_wall_k))


# =============================================================================
# sacos de areia (settings.sandbags)
# =============================================================================

## As casas da linha à frente do comandante, perpendicular ao olhar (no olhar diagonal, a linha é diagonal).
func sandbag_plan(c: Commander) -> Array:
	var fwd := Vector2(cos(c.face), sin(c.face))
	var d8 := Vector2i(roundi(fwd.x), roundi(fwd.y))
	var center := grid.cell_of(c.position + fwd * Bal.TILE * 1.25)
	var side := Vector2i(-d8.y, d8.x)
	var cells: Array = []
	var half := int(Bal.SANDBAG.line) / 2
	for k in range(-half, half + 1):
		cells.append(center + side * k)
	return cells


## Círculo encostando na casa de centro `cc`?
static func _circle_in_cell(p: Vector2, r: float, cc: Vector2) -> bool:
	var half := Bal.TILE * 0.5
	var dx := maxf(absf(p.x - cc.x) - half, 0.0)
	var dy := maxf(absf(p.y - cc.y) - half, 0.0)
	return dx * dx + dy * dy < r * r


## Dá para montar saco de areia nesta casa? Só em chão livre, sem unidade, estrutura, item ou flor em cima.
func sandbag_cell_ok(cell: Vector2i) -> bool:
	if not grid.in_bounds(cell.x, cell.y):
		return false
	var i := grid.idx(cell.x, cell.y)
	if grid.kind[i] != Grid.GROUND:
		return false
	var cc := grid.center(cell.x, cell.y)
	for h in humans_alive():
		if _circle_in_cell(h.position, h.r, cc):
			return false
	for b in bugs:
		if not b.dead and _circle_in_cell(b.position, b.r, cc):
			return false
	for arr in [nests, turrets, switches, pickups, flowers]:
		for o in arr:
			if not o.dead and _circle_in_cell(o.position, o.r + 2.0, cc):
				return false
	for o2 in [generator, altar]:
		if o2 != null and not o2.dead and _circle_in_cell(o2.position, o2.r + 2.0, cc):
			return false
	return true


## Inseto acordado a menos de Bal.SANDBAG.no_bug_radius de alguma das casas?
func _bugs_near_cells(cells: Array) -> bool:
	var rad: float = Bal.SANDBAG.no_bug_radius
	for cell in cells:
		var cc := grid.center(cell.x, cell.y)
		for b in bugs:
			if b.dead or (b.kind == "sentinel" and not b.awake):
				continue
			if b.position.distance_to(cc) < rad + b.r:
				return true
	return false


## Pedido de montar (tecla própria): confere kit e lugar e começa a montagem (Commander.build_t).
func sandbag_request(c: Commander) -> void:
	if not settings.get("sandbags", false) or c.dead or c.build_t > 0.0 or outcome != "":
		return
	if c.sandbag_kits <= 0:
		toast("TOAST_SANDBAG_NO_KIT", Color("cccccc"), {p = c.pid + 1})
		return
	var ok: Array = []
	for cell in sandbag_plan(c):
		if sandbag_cell_ok(cell):
			ok.append(cell)
	if ok.is_empty():
		toast("TOAST_SANDBAG_BLOCKED", Color("cccccc"), {p = c.pid + 1})
		return
	if _bugs_near_cells(ok):
		toast("TOAST_SANDBAG_BUGS", Color("ff9f43"), {p = c.pid + 1})
		return
	c.build_cells = ok
	c.build_t = float(Bal.SANDBAG.build_time)
	sfx("throw", c.position.x)


## Fim da montagem: grava as casas como muro fraco. Passou de max_tiles, o conjunto mais antigo se desfaz.
func place_sandbags(c: Commander) -> void:
	var placed: Array = []
	for cell in c.build_cells:
		if sandbag_cell_ok(cell):
			placed.append(grid.idx(cell.x, cell.y))
	c.build_cells = []
	if placed.is_empty():
		toast("TOAST_SANDBAG_BLOCKED", Color("cccccc"), {p = c.pid + 1})
		return
	c.sandbag_kits -= 1
	var sets: Array = sandbag_sets[c.pid]
	while not sets.is_empty() and alive_sandbags(c.pid) + placed.size() > int(Bal.SANDBAG.max_tiles):
		_remove_sandbag_set(sets.pop_front())
	for i in placed:
		add_sandbag(i, c.pid)
		fx.dust(grid.center_i(i), 5)
	sets.append(placed)
	record("sandbag", [placed, c.pid])
	sfx("burrow", c.position.x)


## Casa `i` vira saco de areia do comandante `pid` (host e, pelo evento "sandbag", cliente).
func add_sandbag(i: int, pid: int) -> void:
	grid.kind[i] = Grid.WALL
	grid.hp[i] = Bal.SANDBAG.hp
	grid.max_hp[i] = Bal.SANDBAG.hp
	grid.version += 1
	_wall_sent.erase(i)
	sandbag_cells[i] = pid
	var wl := Prop.new()
	wl.setup_wall(self, grid.center_i(i), i, false)
	wl.sandbag = true
	walls[i] = wl
	entities.add_child(wl)
	walls_version += 1


## Sacos vivos do comandante `pid`.
func alive_sandbags(pid: int) -> int:
	var n := 0
	for i in sandbag_cells:
		if int(sandbag_cells[i]) == pid and walls.has(i):
			n += 1
	return n


func _remove_sandbag_set(cells: Array) -> void:
	for i in cells:
		if not sandbag_cells.has(i) or not walls.has(i):
			continue
		sandbag_cells.erase(i)
		grid.kind[i] = Grid.GROUND
		grid.deco[i] = 120
		grid.version += 1
		walls[i].queue_free()
		walls.erase(i)
		walls_version += 1
		_record_wall(i, true)
		fx.dust(grid.center_i(i), 4)


# =============================================================================
# depuração / testes
# =============================================================================

## Jogador saiu da partida (rede): o comandante sai de campo sem custar tropa e não renasce.
func disconnect_commander(pid: int) -> void:
	if pid < 0 or pid >= commanders.size():
		return
	var c: Commander = commanders[pid]
	c.disconnected = true
	c.dead = true
	c.respawn_timer = 0.0
	if c.carrying and crystal != null:
		c.carrying = false
		crystal.carried = false
		crystal.carrier = null
		crystal.p = c.position
	for s in soldiers:
		if s.pid == pid:
			s.pid = 0 # o pelotão passa para o P1
	for rb in robots:
		if rb.pid == pid:
			rb.pid = 0
	toast("TOAST_PLAYER_LEFT", Color("ff9f43"), {p = pid + 1})


func debug_kill_nests() -> void:
	for n in nests.duplicate():
		kill_enemy(n)


func summary() -> Dictionary:
	return {
		time = time, troops = troops, soldiers = soldiers.size(), bugs = bugs.size(),
		nests = nests.size(), flowers = flowers.size(), pickups = pickups.size(), merit = merit,
		outcome = outcome, objective = objective_text(), stats = stats.duplicate(),
	}
