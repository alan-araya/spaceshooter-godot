class_name FogLayer
extends Node2D
## NÉVOA (settings.fog, mapas com rolagem): casa nunca vista = preta; já vista e fora da vista = escurecida (sem
## insetos); à vista = normal. É só desenho: calcula a própria visão a partir das posições dos humanos (o cliente de
## rede também, pelos humanos replicados). A simulação tem a dela (World.seen: ninho em casa nunca vista dorme).
## Uma textura de 1 pixel por casa, ampliada com filtro linear: a borda da névoa sai suave.

var world: World
var cols := 0
var rows := 0
var seen := PackedByteArray() # 1 = já vista (fica)
var vis := PackedByteArray() # 1 = à vista agora
var _alpha := PackedByteArray()
var img: Image
var tex: ImageTexture
var _t := 0.0


func setup(w: World) -> void:
	world = w
	name = "Fog"
	cols = w.grid.cols
	rows = w.grid.rows
	seen.resize(cols * rows)
	vis.resize(cols * rows)
	_alpha.resize(cols * rows)
	_alpha.fill(255)
	var r: Array = w.settings.get("reveal", [])
	if r.size() == 4: # a base começa revelada
		for y in range(int(r[1]), int(r[3]) + 1):
			for x in range(int(r[0]), int(r[2]) + 1):
				seen[y * cols + x] = 1
	img = Image.create(cols, rows, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	tex = ImageTexture.create_from_image(img)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	visibility_layer = Stage.LAYER_BOTH # cobre também o brilho (tiro e ácido no escuro não acendem a tela)
	_refresh()


func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = float(Bal.FOG.every)
	_refresh()


func _refresh() -> void:
	vis.fill(0)
	for c in world.commanders:
		if not c.dead:
			_mark(c.position, int(Bal.FOG.commander))
	for rb in world.robots:
		if not rb.dead:
			_mark(rb.position, int(Bal.FOG.robot))
	for s in world.soldiers:
		if not s.dead and s.drop_t <= 0.0:
			_mark(s.position, int(Bal.FOG.soldier))
	var dim := int(255.0 * float(Bal.FOG.seen_alpha))
	var changed := false
	for i in vis.size():
		var a := 0 if vis[i] == 1 else (dim if seen[i] == 1 else 255)
		if a != _alpha[i]:
			_alpha[i] = a
			img.set_pixel(i % cols, i / cols, Color8(0, 0, 0, a))
			changed = true
	if changed:
		tex.update(img)
		queue_redraw()


func _mark(p: Vector2, rad: int) -> void:
	var c := world.grid.cell_of(p)
	var r2 := rad * rad
	for dy in range(-rad, rad + 1):
		var y := c.y + dy
		if y < 0 or y >= rows:
			continue
		for dx in range(-rad, rad + 1):
			var x := c.x + dx
			if x < 0 or x >= cols or dx * dx + dy * dy > r2:
				continue
			var i := y * cols + x
			vis[i] = 1
			seen[i] = 1


func visible_at(p: Vector2) -> bool:
	var c := world.grid.cell_of(p)
	return vis[c.y * cols + c.x] == 1


func seen_at(p: Vector2) -> bool:
	var c := world.grid.cell_of(p)
	return seen[c.y * cols + c.x] == 1


func _draw() -> void:
	draw_texture_rect(tex, Rect2(0, 0, world.map_w, world.map_h), false)
