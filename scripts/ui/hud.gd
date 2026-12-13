class_name Hud
extends Control
## HUD: faixa superior (tropas, tempo, painéis P1–P4, méritos), rodapé (objetivo) e mensagens.

var world: World
var players := 1
var camera := Vector2.ZERO # canto de cima da tela no mundo (mapas com rolagem; main.gd atualiza)
var _toasts: VBoxContainer
var _font: Font


func _ready() -> void:
	UiKit.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_toasts = VBoxContainer.new()
	_toasts.position = Vector2(0, Bal.HUD_TOP + 6)
	_toasts.size = Vector2(Bal.WORLD_W, 120)
	_toasts.add_theme_constant_override("separation", 0)
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toasts)


func bind(w: World, n_players: int) -> void:
	world = w
	players = n_players
	w.toast_requested.connect(show_toast)


func show_toast(text: String, color: Color) -> void:
	var l := UiKit.label(text, 19, color, HORIZONTAL_ALIGNMENT_CENTER)
	l.custom_minimum_size = Vector2(Bal.WORLD_W, 24)
	l.add_theme_constant_override("outline_size", 6)
	_toasts.add_child(l)
	while _toasts.get_child_count() > 3:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()
	var tw := create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	if world == null:
		return
	var W := float(Bal.WORLD_W)
	# faixa superior
	draw_rect(Rect2(0, 0, W, Bal.HUD_TOP), Color("1b1d22"))
	draw_rect(Rect2(0, Bal.HUD_TOP - 3, W, 3), Color("4a505b"))
	_rivets(Rect2(0, 0, W, Bal.HUD_TOP))
	# tropas
	_panel(Rect2(8, 6, 196, 36))
	_draw_soldier_icon(Vector2(30, 24))
	var tc := Color("ffffff") if world.troops > 3 else Color("ff5a5a")
	_text(Vector2(52, 36), "%02d" % world.troops, 30, tc)
	_text(Vector2(106, 22), L.t("HUD_TROOPS"), 11, UiKit.DIM)
	var t := int(world.time)
	_text(Vector2(106, 38), "%d:%02d" % [t / 60, t % 60], 16, UiKit.TEXT)
	# painéis dos jogadores
	var x0 := 220.0
	var room := W - 90.0 - Bal.SUPPORT.order.size() * (SUPPORT_SLOT + 4) - 8.0 - x0
	var pw := minf(214.0, room / maxf(1.0, world.commanders.size()) - 8.0)
	for c in world.commanders:
		var r := Rect2(x0 + c.pid * (pw + 8), 6, pw, 36)
		var col: Color = Bal.PLAYER_COLORS[c.pid]
		_panel(r)
		draw_rect(Rect2(r.position, Vector2(26, r.size.y)), col.darkened(0.35))
		_text(r.position + Vector2(4, 24), "P%d" % (c.pid + 1), 14, Color.WHITE)
		if c.dead:
			var msg := L.t("HUD_RESPAWN", {s = ceili(c.respawn_timer)}) if c.respawn_timer > 0.0 else L.t("HUD_NO_TROOPS")
			if c.disconnected:
				msg = L.t("HUD_DISCONNECTED")
			_text(r.position + Vector2(34, 23), msg, 14, Color("ff7b6b"))
			continue
		var wlabel := L.t(Bal.WEAPONS[c.weapon].label)
		var ammo := "∞" if c.ammo < 0 else str(c.ammo)
		_text(r.position + Vector2(34, 16), "%s %s" % [wlabel, ammo], 12, UiKit.TEXT)
		# granadas: um ícone por granada, logo abaixo da linha da arma
		for gi in c.grenades:
			_draw_grenade(r.position + Vector2(38 + gi * 9, 26))
		if c.grenades == 0:
			_text(r.position + Vector2(34, 32), L.t("HUD_NO_GRENADES"), 10, UiKit.DIM)
		# sacos de areia: um saquinho por kit, depois das granadas (só nas missões que os liberam)
		if world.settings.get("sandbags", false):
			var kx := r.position.x + 38.0 + maxi(c.grenades, 5) * 9.0 + 4.0
			for ki in int(Bal.SANDBAG.max_kits):
				var have: bool = ki < c.sandbag_kits
				draw_texture_rect(_kit_tex(), Rect2(kx + ki * 12.0, r.position.y + 20.0, 11.0, 11.0), false,
					Color.WHITE if have else Color(1, 1, 1, 0.18))
		var olabel := L.t(Bal.ORDER_LABELS[c.order]).to_upper()
		var ow := _font.get_string_size(olabel, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		# botão que monta os sacos, logo depois dos kits: Y (controle) ou a tecla do teclado deste jogador
		if world.settings.get("sandbags", false):
			var hx := r.position.x + 38.0 + maxi(c.grenades, 5) * 9.0 + 4.0 + float(Bal.SANDBAG.max_kits) * 12.0 + 3.0
			var hint := _build_hint(c.pid)
			if hint != "" and hx + 13.0 < r.end.x - 8.0 - ow - 3.0:
				_draw_button_hint(Vector2(hx, r.position.y + 20.0), hint, c.sandbag_kits > 0)
		_text(Vector2(r.end.x - 8 - ow, r.position.y + 32), olabel, 12, col)
		# vida
		var hk: float = c.hp / c.max_hp
		draw_rect(Rect2(r.end.x - 52, r.position.y + 8, 44, 6), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(r.end.x - 52, r.position.y + 8, 44 * hk, 6), Color("7dff6b") if hk > 0.4 else Color("ff5a5a"))
	# méritos e, à esquerda, a barra de apoio
	_panel(Rect2(W - 84, 6, 76, 36))
	_text(Vector2(W - 76, 22), L.t("HUD_MERIT"), 11, UiKit.DIM)
	_text(Vector2(W - 76, 38), str(world.merit), 18, UiKit.AMBER)
	_draw_support(W - 90)
	# rodapé
	var by := float(Bal.HUD_TOP + Bal.WORLD_H)
	draw_rect(Rect2(0, by, W, Bal.HUD_BOTTOM), Color("1b1d22"))
	draw_rect(Rect2(0, by, W, 2), Color("4a505b"))
	_text(Vector2(14, by + 22), L.t("HUD_OBJECTIVE", {text = world.objective_text()}), 15, UiKit.AMBER)
	var mname := L.t(world.mission.name)
	var mw := _font.get_string_size(mname, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_text(Vector2(W - 14 - mw, by + 22), mname, 14, UiKit.DIM)
	if world.reserve >= 0: # desembarque: soldados ainda no navio (as lanchas param quando acaba)
		var rs := L.t("HUD_RESERVE", {n = world.reserve})
		var rw := _font.get_string_size(rs, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_text(Vector2(W - 34 - mw - rw, by + 22), rs, 15, Color("9fe8ff") if world.reserve > 0 else Color("ff7b6b"))
	if world.map_w > Bal.WORLD_W or world.map_h > Bal.WORLD_H:
		_draw_objective_arrow()
		_draw_minimap()
	if world.tutorial != null and not world.tutorial.finished:
		_draw_tutorial(world.tutorial)


## Treinamento: cartão com o passo atual (título, o que fazer, teclas) e um marcador pulsando no alvo.
## O cartão fica embaixo; sobe para o topo quando o comandante está atrás dele.
func _draw_tutorial(tu: Tutorial) -> void:
	var W := float(Bal.WORLD_W)
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)
	if tu.target != Vector2.INF and tu.gap <= 0.0:
		var p := tu.target + Vector2(0, Bal.HUD_TOP)
		draw_arc(p, 20.0 + pulse * 8.0, 0.0, TAU, 40, Color(1.0, 0.79, 0.29, 0.9 - pulse * 0.5), 3.0)
		var ay := p.y - 40.0 - pulse * 8.0
		draw_colored_polygon(PackedVector2Array([Vector2(p.x - 10, ay), Vector2(p.x + 10, ay), Vector2(p.x, ay + 13)]),
			UiKit.AMBER)
	var cw := 780.0
	var ch := 120.0
	var y := float(Bal.HUD_TOP + Bal.WORLD_H) - ch - 10.0
	var hide_x := Vector2((W - cw) * 0.5 - 40.0, (W + cw) * 0.5 + 40.0)
	for c in world.alive_commanders():
		if c.position.y > Bal.WORLD_H - ch - 40.0 and c.position.x > hide_x.x and c.position.x < hide_x.y:
			y = Bal.HUD_TOP + 84.0
	if tu.target != Vector2.INF and tu.target.y > Bal.WORLD_H - ch - 30.0 and tu.target.x > hide_x.x and tu.target.x < hide_x.y:
		y = Bal.HUD_TOP + 84.0
	var r := Rect2((W - cw) * 0.5, y, cw, ch)
	draw_rect(r, Color(0.06, 0.07, 0.09, 0.86))
	draw_rect(r, UiKit.AMBER if tu.gap <= 0.0 else Color("7dff6b"), false, 2.0)
	var x := r.position.x + 16.0
	var head := L.t("TUT_PROGRESS_SHORT", {n = mini(tu.step + 1, Tutorial.STEPS.size()), total = Tutorial.STEPS.size()})
	_text(Vector2(x, y + 20), head, 12, UiKit.DIM)
	var skip := L.t("TUT_MENU_HINT_NET") if Net.is_online() else L.t("TUT_SKIP_HINT")
	_text(Vector2(r.end.x - 16 - _font.get_string_size(skip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, y + 20), skip, 12, UiKit.DIM)
	var title := L.t(tu.title_key())
	if tu.gap > 0.0:
		title = "✓ " + title + "  —  " + L.t("TUT_GOOD")
	_text(Vector2(x, y + 42), title, 20, UiKit.AMBER if tu.gap <= 0.0 else Color("7dff6b"))
	draw_multiline_string(_font, Vector2(x, y + 64), L.t(tu.text_key()), HORIZONTAL_ALIGNMENT_LEFT, cw - 32.0, 15, 2,
		UiKit.TEXT, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
	_text(Vector2(x, y + ch - 10), L.t(tu.keys_key()), 13, Color("9fe8ff"))





const SUPPORT_ICONS := "res://assets/ui/support_icons.png" # 4 ícones de 64 px lado a lado (Bal.SUPPORT.order)
const SUPPORT_SLOT := 38.0
var _sup_tex: Texture2D


## Barra de apoio na faixa de cima, à esquerda do mérito: ícone + número (tecla 1–4 / direcional ↑→↓←).
## Recarga = varredura escura com os segundos; sem mérito = apagado e número vermelho.
func _draw_support(right: float) -> void:
	if _sup_tex == null and ResourceLoader.exists(SUPPORT_ICONS):
		_sup_tex = load(SUPPORT_ICONS)
	var order: Array = Bal.SUPPORT.order
	for i in order.size():
		var kind: String = order[i]
		var info: Dictionary = Bal.SUPPORT[kind]
		var r := Rect2(right - (order.size() - i) * (SUPPORT_SLOT + 4), 5, SUPPORT_SLOT, SUPPORT_SLOT)
		var cd: float = float(world.support_cd.get(kind, 0.0))
		var poor: bool = world.merit < int(info.cost)
		var ready := cd <= 0.0 and not poor
		draw_rect(r, Color("2c3038"))
		if _sup_tex != null:
			draw_texture_rect_region(_sup_tex, r.grow(-2), Rect2(i * 64, 0, 64, 64), Color.WHITE if not poor else Color(0.4, 0.4, 0.4))
		if cd > 0.0:
			_wipe(r.get_center(), SUPPORT_SLOT * 0.5 - 2.0, clampf(cd / float(info.cooldown), 0.0, 1.0))
			var cs := str(ceili(cd))
			var cw := _font.get_string_size(cs, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			_text(r.get_center() + Vector2(-cw * 0.5, 5), cs, 14, Color.WHITE)
		draw_rect(r, UiKit.AMBER if ready else Color("4a505b"), false, 1.0)
		# número = tecla
		var nb := Rect2(r.position + Vector2(-3, -2), Vector2(13, 14))
		draw_rect(nb, Color("15171b"))
		draw_rect(nb, UiKit.AMBER if ready else Color("6a7280"), false, 1.0)
		draw_string(_font, nb.position + Vector2(3, 11), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
			UiKit.AMBER if ready else (Color("ff7b6b") if poor else Color("c9ced4")))


## Varredura de recarga: setor escuro de `k` (1 = cheio) a partir do topo, no sentido horário.
func _wipe(c: Vector2, r: float, k: float) -> void:
	if k <= 0.0:
		return
	var pts := PackedVector2Array([c])
	var steps := maxi(3, ceili(32 * k))
	for j in steps + 1:
		var a := -PI * 0.5 + TAU * k * float(j) / float(steps)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, Color(0, 0, 0, 0.62))


func _panel(r: Rect2) -> void:
	draw_rect(r, Color("2c3038"))
	draw_rect(r, Color("4a505b"), false, 1.0)


func _rivets(r: Rect2) -> void:
	for x in range(int(r.position.x) + 4, int(r.end.x), 64):
		draw_rect(Rect2(x, 2, 2, 2), Color("5b616c"))


func _text(p: Vector2, s: String, fsize: int, col: Color) -> void:
	draw_string_outline(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 3, Color(0, 0, 0, 0.8))
	draw_string(_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, col)


## Granada pequena (ícone de HUD, desenhada em pixels).
var _kit: Texture2D


# ----------------------------------------------------------------------------- mapas com rolagem

const MINI_CELL := 2.0 # px do minimapa por casa
var _mini_img: Image
var _mini_tex: ImageTexture
var _mini_t := 0.0


## Minimapa no canto de cima à direita da tela de jogo: terreno já visto (o resto preto), a tela atual, os comandantes
## nas cores dos jogadores, o cristal e o reator. A imagem é refeita a cada 0,3 s; os pontos, todo quadro.
func _draw_minimap() -> void:
	var g := world.grid
	var size := Vector2(g.cols, g.rows) * MINI_CELL
	var pos := Vector2(float(Bal.WORLD_W) - size.x - 10.0, float(Bal.HUD_TOP + Bal.WORLD_H) - size.y - 10.0)
	if _mini_img == null:
		_mini_img = Image.create(g.cols, g.rows, false, Image.FORMAT_RGBA8)
		_mini_tex = ImageTexture.create_from_image(_mini_img)
	_mini_t -= get_process_delta_time()
	if _mini_t <= 0.0:
		_mini_t = 0.3
		var fog := world.fog_layer
		for i in g.n:
			var col := Color(0.0, 0.0, 0.0, 0.0)
			if fog == null or fog.seen[i] == 1:
				match g.kind[i]:
					Grid.ROCK:
						col = Color(0.36, 0.33, 0.31, 0.95)
					Grid.WALL, Grid.GATE:
						col = Color(0.82, 0.82, 0.78, 1.0)
					Grid.ACID:
						col = Color(0.3, 0.75, 0.2, 0.95)
					Grid.WATER:
						col = Color(0.2, 0.35, 0.5, 0.95)
					Grid.WEB:
						col = Color(0.9, 0.9, 0.95, 0.95)
					_:
						col = Color(0.62, 0.5, 0.33, 0.85)
				if fog != null and fog.vis[i] == 0:
					col = col.darkened(0.35)
			_mini_img.set_pixel(i % g.cols, i / g.cols, col)
		_mini_tex.update(_mini_img)
	draw_rect(Rect2(pos - Vector2(2, 2), size + Vector2(4, 4)), Color(0.05, 0.06, 0.08, 0.8))
	draw_texture_rect(_mini_tex, Rect2(pos, size), false)
	var k := MINI_CELL / float(Bal.TILE)
	draw_rect(Rect2(pos + camera * k, Vector2(Bal.WORLD_W, Bal.WORLD_H) * k), Color(1, 1, 1, 0.75), false, 1.0)
	if world.generator != null and not world.generator.dead:
		draw_rect(Rect2(pos + world.generator.position * k - Vector2(3, 3), Vector2(6, 6)), Color("7dff6b"))
	if world.crystal != null and (world.fog_layer == null or world.fog_layer.seen_at(world.crystal.p)):
		var cp: Vector2 = pos + world.crystal.p * k
		draw_colored_polygon(PackedVector2Array([cp + Vector2(0, -4), cp + Vector2(3, 0), cp + Vector2(0, 4), cp + Vector2(-3, 0)]),
			Color("ff3b5c"))
	for c in world.commanders:
		if not c.dead:
			draw_circle(pos + c.position * k, 2.5, Bal.PLAYER_COLORS[c.pid % Bal.PLAYER_COLORS.size()])


## Seta na borda da tela para o objetivo fora de vista: o cristal (até alguém pegar) e depois o reator.
func _draw_objective_arrow() -> void:
	var goal := Vector2.INF
	if world.crystal != null and not world.crystal.carried and not world.crystal.get("placed", false) \
			and (world.fog_layer == null or world.fog_layer.seen_at(world.crystal.p)):
		goal = world.crystal.p
	elif world.generator != null and not world.generator.dead and (world.crystal == null or world.crystal.carried
			or world.siege_at >= 0.0):
		goal = world.generator.position
	elif world.altar != null:
		goal = world.altar.position
	if goal == Vector2.INF:
		return
	var view := Rect2(camera, Vector2(Bal.WORLD_W, Bal.WORLD_H))
	if view.grow(-20.0).has_point(goal):
		return
	var center := camera + view.size * 0.5
	var dir := (goal - center).normalized()
	# ponto na borda da tela (com margem) na direção do objetivo, em coordenadas da tela
	var half := view.size * 0.5 - Vector2(34, 34)
	var t := minf(absf(half.x / dir.x) if absf(dir.x) > 0.001 else INF, absf(half.y / dir.y) if absf(dir.y) > 0.001 else INF)
	var sp := view.size * 0.5 + dir * t + Vector2(0, Bal.HUD_TOP)
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
	var tip := sp + dir * 14.0
	var side := dir.orthogonal() * 9.0
	draw_colored_polygon(PackedVector2Array([tip, sp - dir * 6.0 + side, sp - dir * 6.0 - side]), Color(1.0, 0.79, 0.29, pulse))
	var dist := roundi(goal.distance_to(center) / float(Bal.TILE))
	_text(sp - dir * 26.0 + Vector2(-10, 5), "%d" % dist, 12, Color(1.0, 0.85, 0.5, pulse))


## Botão de montar sacos de areia de um jogador deste PC: "Y" se ele tem controle ligado, senão a tecla (R no
## WASD, ; nas setas). Em rede, só o do próprio jogador.
func _build_hint(pid: int) -> String:
	if Net.is_online() and pid != Net.my_pid:
		return ""
	var schemes: Array = InputSetup.schemes_for(0, 1) if Net.is_online() else InputSetup.schemes_for(pid, players)
	for s in schemes:
		if s >= InputSetup.PAD0 and s - InputSetup.PAD0 < InputSetup.pads.size():
			return "Y"
	if schemes.has(InputSetup.KB_WASD):
		return "R"
	if schemes.has(InputSetup.KB_ARROWS):
		return ";"
	return ""


## Botão desenhado: Y = círculo amarelo do controle; tecla = quadradinho com a letra.
func _draw_button_hint(p: Vector2, label: String, ready: bool) -> void:
	var a := 1.0 if ready else 0.35
	if label == "Y":
		draw_circle(p + Vector2(6, 6), 6.5, Color(0.95, 0.76, 0.18, a))
		_text(p + Vector2(2.5, 10.5), "Y", 10, Color(0.1, 0.1, 0.1, a))
	else:
		draw_rect(Rect2(p, Vector2(12, 12)), Color(0.12, 0.13, 0.15, a))
		draw_rect(Rect2(p, Vector2(12, 12)), Color(0.85, 0.87, 0.9, a), false, 1.0)
		_text(p + Vector2(3, 10.5), label, 10, Color(1, 1, 1, a))


func _kit_tex() -> Texture2D:
	if _kit == null:
		_kit = load("res://assets/ui/sandbag_kit.png")
	return _kit


func _draw_grenade(p: Vector2) -> void:
	var o := Color(0.08, 0.06, 0.07)
	draw_rect(Rect2(p + Vector2(-3, -3), Vector2(7, 9)), o)
	draw_rect(Rect2(p + Vector2(-2, -2), Vector2(5, 7)), Color("5a6a2c"))
	draw_rect(Rect2(p + Vector2(-2, 0), Vector2(5, 1)), Color("3e4a1e"))
	draw_rect(Rect2(p + Vector2(-2, 2), Vector2(5, 1)), Color("3e4a1e"))
	draw_rect(Rect2(p + Vector2(-1, -2), Vector2(1, 2)), Color("9fb060"))
	draw_rect(Rect2(p + Vector2(-1, -5), Vector2(3, 2)), Color("8a929c"))
	draw_rect(Rect2(p + Vector2(2, -5), Vector2(2, 1)), Color("c9ced4"))


func _draw_soldier_icon(c: Vector2) -> void:
	var tex := Art.tex("soldier")
	var fs: Vector2i = Art.DEFS.soldier.size
	draw_texture_rect_region(tex, Rect2(c - Vector2(fs) * 0.5, Vector2(fs)), Rect2(Vector2(fs.x * 0, fs.y * 1), Vector2(fs)))
