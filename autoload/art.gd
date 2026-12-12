extends Node
## ART — contrato de sprites por nome (ver docs/GDD.md §7).
## Carrega res://assets/sprites/<nome>.png; se não existir, gera um placeholder procedural
## com a mesma grade de frames. Trocar a arte = trocar o PNG, sem tocar no código.

const DEFS := {
	soldier = { h = 5, v = 4, size = Vector2i(32, 40), offset = Vector2(0, -15) },
	bug = { h = 4, v = 2, size = Vector2i(42, 42), offset = Vector2.ZERO },
	larva = { h = 2, v = 1, size = Vector2i(20, 20), offset = Vector2.ZERO },
	mother = { h = 2, v = 1, size = Vector2i(72, 72), offset = Vector2.ZERO },
	nest = { h = 2, v = 1, size = Vector2i(56, 48), offset = Vector2(0, -10) },
	heart = { h = 2, v = 1, size = Vector2i(96, 80), offset = Vector2(0, -18) },
	flower = { h = 2, v = 1, size = Vector2i(20, 20), offset = Vector2.ZERO },
	pickups = { h = 6, v = 1, size = Vector2i(37, 37), offset = Vector2.ZERO },
	buggy = { h = 1, v = 1, size = Vector2i(64, 40), offset = Vector2.ZERO },
	dropship = { h = 1, v = 1, size = Vector2i(112, 72), offset = Vector2.ZERO },
	robot = { h = 2, v = 1, size = Vector2i(48, 48), offset = Vector2.ZERO },
	# estruturas modeladas no Blender (tools/build_props.py); offset = centro do quadro em relação ao pé da peça
	generator = { h = 1, v = 1, size = Vector2i(64, 60), offset = Vector2(0, -14) },
	turret_base = { h = 1, v = 1, size = Vector2i(44, 44), offset = Vector2(0, -4) },
	turret_gun = { h = 1, v = 1, size = Vector2i(48, 20), offset = Vector2.ZERO },
	relay = { h = 1, v = 1, size = Vector2i(40, 60), offset = Vector2(0, -16) },
	# fases da caverna e do templo (tools/build_cave_assets.py; docs/ideias/ASSETS_FASES_D_E.md)
	sentinel = { h = 2, v = 1, size = Vector2i(56, 56), offset = Vector2.ZERO }, # 0 dormente, 1 acordada; olha para a direita
	altar = { h = 2, v = 1, size = Vector2i(48, 64), offset = Vector2(0, -20) }, # 0 com cristal, 1 vazio
	crystal_cluster = { h = 3, v = 1, size = Vector2i(32, 40), offset = Vector2(0, -12) }, # decoração do '^' na caverna
	web = { h = 3, v = 3, size = Vector2i(32, 32), offset = Vector2.ZERO }, # colunas: inteira, rasgada, em farrapos; linhas: 3 variações
	# desembarque (Codex: art_src/codex/{boat,archer,perch,bunker}; tools/build_landing_assets.py; a bandeira é por código)
	boat = { h = 2, v = 1, size = Vector2i(120, 48), offset = Vector2.ZERO }, # 0 rampa fechada, 1 baixada; proa à direita
	archer = { h = 2, v = 1, size = Vector2i(56, 56), offset = Vector2.ZERO }, # 0 mirando, 1 aviso da rajada; olha para a direita
	perch = { h = 2, v = 1, size = Vector2i(56, 56), offset = Vector2(0, -12) }, # 0 inteiro, 1 danificado
	bunker = { h = 2, v = 1, size = Vector2i(112, 96), offset = Vector2(0, -20) }, # 0 inteira, 1 danificada
	flag = { h = 2, v = 1, size = Vector2i(32, 48), offset = Vector2(4, -18) }, # 0 enrolada, 1 fincada
}

## Texturas de terreno (sem grade de frames).
const TERRAIN := ["ground_sand", "rock_top", "cliff", "creep_ground",
	"ground_cave", "ground_cave_vein", "rock_cave", "cliff_cave",
	"ground_temple", "ground_temple_vein", "rock_temple", "cliff_temple"]

var _tex := {}
var _img := {}


var _mats := {}


func tex(key: String) -> Texture2D:
	if _tex.has(key):
		return _tex[key]
	var t: Texture2D = null
	var path := "res://assets/sprites/%s.png" % key
	if ResourceLoader.exists(path):
		t = load(path)
	if t == null:
		t = ImageTexture.create_from_image(image(key))
	_tex[key] = t
	return t


## Imagem (RGBA8) do asset; usada pelo construtor de terreno. Procedural se o PNG não existir.
func image(key: String) -> Image:
	if _img.has(key):
		return _img[key]
	var img: Image = null
	var path := "res://assets/sprites/%s.png" % key
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path)
		if t != null:
			img = t.get_image()
			if img != null:
				if img.is_compressed():
					img.decompress()
				img.convert(Image.FORMAT_RGBA8)
	if img == null:
		img = _placeholder(key)
	_img[key] = img
	return img


func has_file(key: String) -> bool:
	return ResourceLoader.exists("res://assets/sprites/%s.png" % key)


# =============================================================================
# Luz: texturas com mapa de relevo e materiais compartilhados
# =============================================================================

var _lit := {}
var _flat_n: Texture2D
var _light_tex: Texture2D
var _flat_mat: ShaderMaterial
var _unshaded: CanvasItemMaterial
var _unshaded_add: CanvasItemMaterial
var _soft: Texture2D


## Textura para sprites iluminados: cor + mapa de relevo (`<nome>_n.png`, gerado por tools/build_normals.py).
## Sem o arquivo, usa relevo plano — o sprite recebe a mesma luz que o chão.
func lit(key: String) -> CanvasTexture:
	if _lit.has(key):
		return _lit[key]
	var ct := CanvasTexture.new()
	ct.diffuse_texture = tex(key)
	var path := "res://assets/sprites/%s_n.png" % key
	if ResourceLoader.exists(path):
		ct.normal_texture = load(path)
	else:
		ct.normal_texture = flat_normal()
	ct.specular_color = Color.BLACK # fosco; quem brilha (ácido, gosma) define o próprio
	_lit[key] = ct
	return ct


## Junta cor + relevo gerados em tempo de execução (terreno).
func lit_pair(diffuse: Texture2D, normal: Texture2D) -> CanvasTexture:
	var ct := CanvasTexture.new()
	ct.diffuse_texture = diffuse
	ct.normal_texture = normal if normal != null else flat_normal()
	ct.specular_color = Color.BLACK
	return ct


func flat_normal() -> Texture2D:
	if _flat_n == null:
		var i := Image.create(2, 2, false, Image.FORMAT_RGBA8)
		i.fill(Color(0.5, 0.5, 1.0))
		_flat_n = ImageTexture.create_from_image(i)
	return _flat_n


## Disco de luz com platô no centro e borda macia: (1 - d²)².
func light_texture() -> Texture2D:
	if _light_tex == null:
		var n := 128
		var i := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var dx := (x + 0.5) / n * 2.0 - 1.0
				var dy := (y + 0.5) / n * 2.0 - 1.0
				var k := maxf(0.0, 1.0 - (dx * dx + dy * dy))
				k *= k
				i.set_pixel(x, y, Color(k, k, k, 1.0))
		_light_tex = ImageTexture.create_from_image(i)
	return _light_tex


## Bolinha branca de borda macia em 4 degraus (fumaça e poeira com cara de pixel art).
func soft_dot() -> Texture2D:
	if _soft == null:
		var n := 24
		var i := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var dx := (x + 0.5) / n * 2.0 - 1.0
				var dy := (y + 0.5) / n * 2.0 - 1.0
				var k := clampf(1.0 - (dx * dx + dy * dy), 0.0, 1.0)
				i.set_pixel(x, y, Color(1, 1, 1, ceilf(k * k * 4.0) / 4.0 if k > 0.0 else 0.0))
		_soft = ImageTexture.create_from_image(i)
	return _soft


## Máscara do tecido do uniforme (verde-oliva) do sprite `key`, calculada da própria imagem: R = 1 no tecido,
## 0 em pele, botas, cabelo e arma (escura). Acompanha o sprite sozinha quando a arte muda.
func uniform_mask(key: String) -> Texture2D:
	var mk := key + "#uniform"
	if _tex.has(mk):
		return _tex[mk]
	var src := image(key)
	var m := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_L8)
	for y in src.get_height():
		for x in src.get_width():
			var c := src.get_pixel(x, y)
			var hue := c.h * 360.0
			var on := c.a > 0.5 and hue >= 48.0 and hue <= 110.0 and c.s >= 0.18 and c.v >= 0.30
			m.set_pixel(x, y, Color(1, 1, 1) if on else Color(0, 0, 0))
	var t := ImageTexture.create_from_image(m)
	_tex[mk] = t
	return t


## Material com a cor do jogador no uniforme (comandantes). Um por cor.
func team_material(key: String, color: Color) -> ShaderMaterial:
	var mk := "%s#team#%s" % [key, color.to_html()]
	if _mats.has(mk):
		return _mats[mk]
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/team_color.gdshader")
	mat.set_shader_parameter("mask", uniform_mask(key))
	mat.set_shader_parameter("team", color)
	_mats[mk] = mat
	return mat


## Material para desenhos sem mapa de relevo (formas, decalques, partículas).
func flat_material() -> ShaderMaterial:
	if _flat_mat == null:
		_flat_mat = ShaderMaterial.new()
		_flat_mat.shader = load("res://shaders/flat_lit.gdshader")
	return _flat_mat


## Material que ignora luz e escuridão (marcadores, projéteis, brilhos).
func unshaded(additive: bool = false) -> CanvasItemMaterial:
	if additive:
		if _unshaded_add == null:
			_unshaded_add = CanvasItemMaterial.new()
			_unshaded_add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
			_unshaded_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		return _unshaded_add
	if _unshaded == null:
		_unshaded = CanvasItemMaterial.new()
		_unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return _unshaded


## Sprite das partes que emitem luz (`<nome>_e.png`): somado por cima, sem sofrer com a escuridão.
func emissive(key: String) -> Sprite2D:
	var d: Dictionary = DEFS[key]
	var s := Sprite2D.new()
	s.texture = tex(key + "_e")
	s.offset = d.offset
	s.material = unshaded(true)
	return s


func apply(s: Sprite2D, key: String) -> void:
	var d: Dictionary = DEFS[key]
	s.texture = lit(key)
	s.hframes = d.h
	s.vframes = d.v
	s.offset = d.offset
	s.frame = 0


# =============================================================================
# Placeholders procedurais (mesma grade do contrato). Só servem até a arte chegar.
# =============================================================================

func _placeholder(key: String) -> Image:
	match key:
		"ground_sand":
			return _noise_tex(128, Color("d9a24a"), Color("e8b860"), Color("c98c3a"), 7)
		"rock_top":
			return _noise_tex(128, Color("8c7e6e"), Color("a39582"), Color("6f6255"), 11)
		"creep_ground":
			return _noise_tex(128, Color("6b3a8c"), Color("8e4fb0"), Color("4a2660"), 13)
		"cliff":
			return _cliff_tex()
	if not DEFS.has(key):
		return Image.create(8, 8, false, Image.FORMAT_RGBA8)
	var d: Dictionary = DEFS[key]
	var fs: Vector2i = d.size
	var img := Image.create(fs.x * d.h, fs.y * d.v, false, Image.FORMAT_RGBA8)
	for fy in d.v:
		for fx in d.h:
			var o := Vector2(fx * fs.x, fy * fs.y)
			_paint(img, key, o, fs, fx, fy)
	_outline(img)
	return img


func _noise_tex(size: int, base: Color, light: Color, dark: Color, seed_v: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rnd := RandomNumberGenerator.new()
	rnd.seed = seed_v
	img.fill(base)
	for i in size * size / 6:
		var x := rnd.randi_range(0, size - 1)
		var y := rnd.randi_range(0, size - 1)
		img.set_pixel(x, y, light if rnd.randf() < 0.5 else dark)
	return img


func _cliff_tex() -> Image:
	var img := Image.create(128, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color("8e5427"))
	var rnd := RandomNumberGenerator.new()
	rnd.seed = 5
	for row in 4:
		for i in 10:
			var cx := i * 14 + (7 if row % 2 else 0)
			var cy := row * 8 + 4
			_ellipse(img, Vector2(cx, cy), 7.0, 5.0, Color("b9773a").darkened(row * 0.08))
			_ellipse(img, Vector2(cx - 2, cy - 2), 3.0, 2.0, Color("d0904c").darkened(row * 0.08))
	return img


func _ellipse(img: Image, c: Vector2, rx: float, ry: float, col: Color) -> void:
	var x0 := maxi(0, floori(c.x - rx))
	var x1 := mini(img.get_width() - 1, ceili(c.x + rx))
	var y0 := maxi(0, floori(c.y - ry))
	var y1 := mini(img.get_height() - 1, ceili(c.y + ry))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := (x + 0.5 - c.x) / rx
			var dy := (y + 0.5 - c.y) / ry
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(x, y, col)


func _line(img: Image, a: Vector2, b: Vector2, col: Color) -> void:
	var steps := maxi(1, ceili(a.distance_to(b)))
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		var x := floori(p.x)
		var y := floori(p.y)
		if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
			img.set_pixel(x, y, col)


func _outline(img: Image) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var src := img.duplicate()
	var dark := Color(0.08, 0.06, 0.06, 1.0)
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.5:
				continue
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + o.x
				var ny: int = y + o.y
				if nx >= 0 and ny >= 0 and nx < w and ny < h and src.get_pixel(nx, ny).a > 0.5:
					img.set_pixel(x, y, dark)
					break


func _paint(img: Image, key: String, o: Vector2, fs: Vector2i, fx: int, fy: int) -> void:
	var c := o + Vector2(fs) * 0.5
	match key:
		"soldier":
			# coluna = direção (S, SE, L, NE, N); linha = passo
			var dirs := [Vector2(0, 1), Vector2(0.7, 0.7), Vector2(1, 0), Vector2(0.7, -0.7), Vector2(0, -1)]
			var dv: Vector2 = dirs[fx]
			var step := 3.0 if fy % 2 == 0 else 0.0
			var sgn := 1.0 if fy < 2 else -1.0
			var feet := o + Vector2(fs.x * 0.5, fs.y - 4)
			_ellipse(img, feet + Vector2(-4, -2 + step * sgn * 0.5), 2.5, 3.0, Color("c9a46a"))
			_ellipse(img, feet + Vector2(4, -2 - step * sgn * 0.5), 2.5, 3.0, Color("c9a46a"))
			_ellipse(img, feet + Vector2(0, -12), 7.0, 9.0, Color("6c8a3c"))
			_ellipse(img, feet + Vector2(0, -13), 5.0, 6.0, Color("3f5a26"))
			_ellipse(img, feet + Vector2(0, -25), 5.0, 5.0, Color("e0b088"))
			if fx < 4:
				_ellipse(img, feet + Vector2(-dv.x * 1.5, -27), 5.0, 3.0, Color("6b4423"))
			else:
				_ellipse(img, feet + Vector2(0, -25), 5.0, 5.0, Color("6b4423"))
			var gun_from := feet + Vector2(0, -14)
			_line(img, gun_from, gun_from + Vector2(dv.x, dv.y * 0.6) * 13.0, Color("2a2a2e"))
			_line(img, gun_from + Vector2(0, 1), gun_from + Vector2(dv.x, dv.y * 0.6) * 13.0 + Vector2(0, 1), Color("2a2a2e"))
		"bug", "larva":
			var k := 1.0 if key == "bug" else 0.5
			var leg := 3.0 * k if fx % 2 == 0 else -3.0 * k
			if key == "bug" and fy == 1 and fx >= 2:
				_ellipse(img, c, 14.0 * k, 9.0 * k, Color("b8c060") if fx == 3 else Color("c9a97a"))
				return
			for i in 4:
				var lx := (i - 1.5) * 6.0 * k + (leg if i % 2 == 0 else -leg)
				_line(img, c + Vector2(lx, 0), c + Vector2(lx * 1.3, -16.0 * k), Color("8a6a44"))
				_line(img, c + Vector2(lx, 0), c + Vector2(lx * 1.3, 16.0 * k), Color("8a6a44"))
			_ellipse(img, c + Vector2(-3 * k, 0), 11.0 * k, 9.0 * k, Color("e8d2a6"))
			_ellipse(img, c + Vector2(-5 * k, -2 * k), 6.0 * k, 4.0 * k, Color("f4e6c4"))
			_ellipse(img, c + Vector2(9 * k, 0), 5.0 * k, 5.0 * k, Color("c9a97a"))
			img.set_pixelv(Vector2i(c + Vector2(11 * k, -2 * k)), Color("e05ac8"))
			img.set_pixelv(Vector2i(c + Vector2(11 * k, 2 * k)), Color("e05ac8"))
		"mother":
			var swell := 1.0 + fx * 0.08
			for i in 4:
				var lx := (i - 1.5) * 9.0
				_line(img, c + Vector2(lx, 0), c + Vector2(lx * 1.2, -26), Color("8a6a44"))
				_line(img, c + Vector2(lx, 0), c + Vector2(lx * 1.2, 26), Color("8a6a44"))
			_ellipse(img, c + Vector2(-6, 0), 24.0 * swell, 20.0 * swell, Color("e8a8b8"))
			_ellipse(img, c + Vector2(-10, -6), 10.0, 7.0, Color("f6d0dc"))
			_ellipse(img, c + Vector2(22, 0), 9.0, 8.0, Color("c9a97a"))
			_line(img, c + Vector2(-20, 4), c + Vector2(4, 10), Color("8e4fb0"))
		"nest", "heart":
			var big := 1.0 if key == "nest" else 1.7
			var p := 1.0 + fx * 0.06
			_ellipse(img, c + Vector2(0, 8 * big), 24.0 * big, 10.0 * big, Color("6b3a8c"))
			_ellipse(img, c + Vector2(0, 2), 20.0 * big * p, 16.0 * big * p, Color("7a5236") if key == "nest" else Color("8a2f6a"))
			_ellipse(img, c + Vector2(-5, -4), 8.0 * big, 6.0 * big, Color("9a6e4a") if key == "nest" else Color("c0508f"))
			_ellipse(img, c + Vector2(0, -4 * big), 5.0 * big, 3.0 * big, Color("ff5ad8") if fx == 1 else Color("c03ca8"))
			if key == "heart":
				_ellipse(img, c + Vector2(0, -2), 6.0, 9.0, Color("ff3b5c"))
		"flower":
			if fx == 0:
				_ellipse(img, c + Vector2(0, 2), 3.0, 5.0, Color("5f9a3a"))
				_ellipse(img, c + Vector2(0, -2), 2.0, 2.0, Color("8e4fb0"))
			else:
				for i in 5:
					var a := TAU * i / 5.0
					_ellipse(img, c + Vector2(cos(a), sin(a)) * 5.0, 3.5, 3.5, Color("e05ac8"))
				_ellipse(img, c, 2.5, 2.5, Color("fff2a0"))
		"pickups":
			var cols := [Color("e8c040"), Color("a8c4dc"), Color("c07a3a"), Color("d23c2c"), Color("3c7ad2"), Color("5a6a2c")]
			_ellipse(img, c, 12.0, 12.0, cols[fx])
			_ellipse(img, c + Vector2(-3, -3), 5.0, 5.0, Color(cols[fx]).lightened(0.4))
		"buggy":
			img.fill_rect(Rect2i(Vector2i(o + Vector2(8, 10)), Vector2i(48, 20)), Color("5a6e30"))
			for wp in [Vector2(14, 6), Vector2(14, 30), Vector2(48, 6), Vector2(48, 30)]:
				img.fill_rect(Rect2i(Vector2i(o + wp - Vector2(5, 3)), Vector2i(10, 6)), Color("1e1e1e"))
			img.fill_rect(Rect2i(Vector2i(o + Vector2(30, 12)), Vector2i(4, 16)), Color("2e3a1a"))
		"dropship":
			_ellipse(img, c, 50.0, 14.0, Color("7d858f"))
			_ellipse(img, c + Vector2(-10, -24), 22.0, 8.0, Color("5d646d"))
			_ellipse(img, c + Vector2(-10, 24), 22.0, 8.0, Color("5d646d"))
			_ellipse(img, c + Vector2(-30, -24), 6.0, 5.0, Color("d23c2c"))
			_ellipse(img, c + Vector2(-30, 24), 6.0, 5.0, Color("d23c2c"))
			_ellipse(img, c + Vector2(36, 0), 8.0, 6.0, Color("9fe8ff"))
		"robot":
			if fx == 0:
				img.fill_rect(Rect2i(Vector2i(o + Vector2(8, 10)), Vector2i(32, 28)), Color("5b636e"))
				img.fill_rect(Rect2i(Vector2i(o + Vector2(6, 6)), Vector2i(36, 6)), Color("2a2f36"))
				img.fill_rect(Rect2i(Vector2i(o + Vector2(6, 36)), Vector2i(36, 6)), Color("2a2f36"))
			else:
				_ellipse(img, c, 10.0, 10.0, Color("6c8a3c"))
				img.fill_rect(Rect2i(Vector2i(c + Vector2(4, -4)), Vector2i(16, 3)), Color("2a2a2e"))
				img.fill_rect(Rect2i(Vector2i(c + Vector2(4, 1)), Vector2i(16, 3)), Color("2a2a2e"))
