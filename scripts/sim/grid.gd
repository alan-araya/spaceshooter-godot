class_name Grid
extends RefCounted
## Grade de tiles: colisão círculo × grade, linha de visão e dano em muros.
## Sem dependência de nós/render: roda em testes headless.

enum { GROUND, ROCK, ACID, WALL, GATE, WEB, WATER } # WATER: mar ('o'): ninguém anda, tiro e cuspe passam

const MODE_HUMAN := 0
const MODE_BUG := 1
const MODE_SHOT := 2 # visão dos humanos: rocha e teia bloqueiam
const MODE_SPIT := 3 # cuspe: rocha, muros e portões bloqueiam (a teia não)
const MODE_TANK := 4 # caminho do tanque (path_next): só casas com 2 de largura; teias contam como passagem

var cols: int
var rows: int
var tile: int
var n: int
var kind := PackedByteArray()
var deco := PackedByteArray() # código ASCII do caractere do mapa (variações de chão)
var hp := PackedFloat32Array()
var max_hp := PackedFloat32Array()
var version := 0 # incrementa quando um tile muda
var wide := PackedByteArray() # 1 = o tanque cabe (casa dentro de um bloco 2×2 livre); refeito quando a grade muda
var _wide_version := -1


func _init(c: int = Bal.COLS, r: int = Bal.ROWS, t: int = Bal.TILE) -> void:
	cols = c
	rows = r
	tile = t
	n = c * r
	kind.resize(n)
	deco.resize(n)
	hp.resize(n)
	max_hp.resize(n)
	deco.fill(46) # '.'


func idx(cx: int, cy: int) -> int:
	return cy * cols + cx


func in_bounds(cx: int, cy: int) -> bool:
	return cx >= 0 and cy >= 0 and cx < cols and cy < rows


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(floori(p.x / tile), 0, cols - 1), clampi(floori(p.y / tile), 0, rows - 1))


func center(cx: int, cy: int) -> Vector2:
	return Vector2(cx * tile + tile * 0.5, cy * tile + tile * 0.5)


func center_i(i: int) -> Vector2:
	return center(i % cols, i / cols)


func kind_at(p: Vector2) -> int:
	var cx := floori(p.x / tile)
	var cy := floori(p.y / tile)
	if cx < 0 or cy < 0 or cx >= cols or cy >= rows:
		return GROUND
	return kind[cy * cols + cx]


func deco_at(cx: int, cy: int) -> int:
	if not in_bounds(cx, cy):
		return 0
	return deco[cy * cols + cx]


static func blocks_move(k: int, mode: int) -> bool:
	if k == GROUND:
		return false
	if k == GATE:
		return mode == MODE_BUG
	if k == WEB:
		return mode != MODE_BUG # aranhas atravessam a própria teia
	return true


static func blocks_shot(k: int) -> bool:
	return k == ROCK or k == WEB


func is_walkable_cell(cx: int, cy: int, mode: int = MODE_HUMAN) -> bool:
	if not in_bounds(cx, cy):
		return false
	return not blocks_move(kind[cy * cols + cx], mode)


## Aplica dano a muro/portão/teia. Retorna true se o tile foi destruído.
func damage_tile(cx: int, cy: int, amount: float) -> bool:
	if not in_bounds(cx, cy):
		return false
	var i := idx(cx, cy)
	var k := kind[i]
	if k != WALL and k != GATE and k != WEB:
		return false
	hp[i] -= amount
	version += 1
	if hp[i] <= 0.0:
		kind[i] = GROUND
		if k != WEB: # a teia some sem deixar escombros (o chão embaixo continua o mesmo)
			deco[i] = 120 # 'x' escombros
		return true
	return false


## Casas onde o tanque cabe: livres para humanos (ou teia, que ele empurra) e dentro de algum bloco 2×2 livre.
func _refresh_wide() -> void:
	if _wide_version == version and wide.size() == n:
		return
	_wide_version = version
	wide.resize(n)
	var free := PackedByteArray()
	free.resize(n)
	for i in n:
		var k := kind[i]
		free[i] = 1 if (k == GROUND or k == GATE or k == WEB) else 0
	for cy in rows:
		for cx in cols:
			var i := cy * cols + cx
			var ok := 0
			if free[i] == 1:
				for oy in [-1, 0]:
					for ox in [-1, 0]:
						var x0: int = cx + ox
						var y0: int = cy + oy
						if x0 < 0 or y0 < 0 or x0 + 1 >= cols or y0 + 1 >= rows:
							continue
						var j := y0 * cols + x0
						if free[j] == 1 and free[j + 1] == 1 and free[j + cols] == 1 and free[j + cols + 1] == 1:
							ok = 1
			wide[i] = ok


## Passagem para a busca de caminho (`mode` como em blocks_move, ou MODE_TANK).
func _blocked(i: int, mode: int) -> bool:
	if mode == MODE_TANK:
		return wide[i] == 0
	return blocks_move(kind[i], mode)


## Move um círculo com colisão por eixo (desliza nas paredes).
## Retorna o índice do tile que bloqueou o movimento, ou -1.
func move_circle(u: Node2D, d: Vector2, r: float, mode: int) -> int:
	var blocked := -1
	var p := u.position
	if d.x != 0.0:
		var hit := _hit_tile(p.x + d.x, p.y, r, mode)
		if hit < 0:
			p.x += d.x
		else:
			blocked = hit
	if d.y != 0.0:
		var hit2 := _hit_tile(p.x, p.y + d.y, r, mode)
		if hit2 < 0:
			p.y += d.y
		else:
			blocked = hit2
	p.x = clampf(p.x, r, cols * tile - r)
	p.y = clampf(p.y, r, rows * tile - r)
	u.position = p
	return blocked


## true se o círculo já está DENTRO de um tile que bloqueia (não só encostado).
func overlaps_blocked(p: Vector2, r: float, mode: int) -> bool:
	return _hit_tile(p.x, p.y, r, mode) >= 0


func _hit_tile(x: float, y: float, r: float, mode: int) -> int:
	var x0 := floori((x - r) / tile)
	var x1 := floori((x + r - 0.001) / tile)
	var y0 := floori((y - r) / tile)
	var y1 := floori((y + r - 0.001) / tile)
	for cy in range(y0, y1 + 1):
		if cy < 0 or cy >= rows:
			continue
		for cx in range(x0, x1 + 1):
			if cx < 0 or cx >= cols:
				continue
			var i := cy * cols + cx
			if blocks_move(kind[i], mode):
				return i
	return -1


## Linha de visão em passos de 8 px. mode: MODE_SHOT (só rocha bloqueia), MODE_HUMAN ou MODE_BUG.
func line_clear(a: Vector2, b: Vector2, mode: int = MODE_SHOT) -> bool:
	var d := b - a
	var dist := d.length()
	var steps := maxi(1, ceili(dist / 8.0))
	for i in range(1, steps):
		var k := kind_at(a + d * (float(i) / steps))
		if mode == MODE_SHOT:
			if k == ROCK or k == WEB:
				return false
		elif mode == MODE_SPIT:
			if k == ROCK or k == WALL or k == GATE:
				return false
		elif blocks_move(k, mode):
			return false
	return true


## Linha de visão "grossa" para movimento: checa o centro e as duas bordas do corpo.
func line_clear_thick(a: Vector2, b: Vector2, r: float, mode: int = MODE_HUMAN) -> bool:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return true
	var nrm := Vector2(-d.y, d.x) / l * r
	return line_clear(a, b, mode) and line_clear(a + nrm, b + nrm, mode) and line_clear(a - nrm, b - nrm, mode)


var _stamp := PackedInt32Array()
var _stamp_id := 0
var _depth := PackedInt32Array()
var _queue := PackedInt32Array()


## Próximo ponto do caminho mais curto (BFS em 8 vizinhos, sem cortar quina) de `a` até `b`.
## Busca a partir do destino e para ao alcançar a origem. Vector2.INF se não houver caminho.
func path_next(a: Vector2, b: Vector2, mode: int, max_nodes: int = 600) -> Vector2:
	if _stamp.size() != n:
		_stamp.resize(n)
		_depth.resize(n)
		_queue.resize(n)
		_stamp.fill(0)
	_stamp_id += 1
	var ca := cell_of(a)
	var cb := cell_of(b)
	var ia := ca.y * cols + ca.x
	var ib := cb.y * cols + cb.x
	if ia == ib:
		return b
	if mode == MODE_TANK:
		_refresh_wide()
	var head := 0
	var tail := 0
	_queue[tail] = ib
	tail += 1
	_stamp[ib] = _stamp_id
	_depth[ib] = 0
	var found := false
	while head < tail and head < max_nodes:
		var i := _queue[head]
		head += 1
		if i == ia:
			found = true
			break
		var cx := i % cols
		var cy := i / cols
		for k in 8:
			var nx: int = cx + FlowField.DX[k]
			var ny: int = cy + FlowField.DY[k]
			if nx < 0 or ny < 0 or nx >= cols or ny >= rows:
				continue
			var ni := ny * cols + nx
			if _stamp[ni] == _stamp_id:
				continue
			if ni != ia and _blocked(ni, mode):
				continue
			if k >= 4 and (_blocked(cy * cols + nx, mode) or _blocked(ny * cols + cx, mode)):
				continue
			_stamp[ni] = _stamp_id
			_depth[ni] = _depth[i] + 1
			_queue[tail] = ni
			tail += 1
	if not found:
		return Vector2.INF
	# da origem, anda para o vizinho visitado com menor profundidade
	var best := -1
	var bd := _depth[ia]
	for k in 8:
		var nx2: int = ca.x + FlowField.DX[k]
		var ny2: int = ca.y + FlowField.DY[k]
		if nx2 < 0 or ny2 < 0 or nx2 >= cols or ny2 >= rows:
			continue
		var ni2 := ny2 * cols + nx2
		if _stamp[ni2] != _stamp_id or _depth[ni2] >= bd:
			continue
		if k >= 4 and (_blocked(ca.y * cols + nx2, mode) or _blocked(ny2 * cols + ca.x, mode)):
			continue
		bd = _depth[ni2]
		best = ni2
	if best < 0:
		return Vector2.INF
	return center_i(best)


var _bfree := PackedByteArray() # blocos 2×2 livres (o tanque cabe), (cols-1)×(rows-1)
var _bversion := -1
var _bdepth := PackedInt32Array()
var _bstamp := PackedInt32Array()
var _bstamp_id := 0
var _bqueue := PackedInt32Array()


func _refresh_blocks() -> void:
	var bc := cols - 1
	var nb := bc * (rows - 1)
	if _bversion == version and _bfree.size() == nb:
		return
	_bversion = version
	_bfree.resize(nb)
	for by in rows - 1:
		for bx in bc:
			var ok := 1
			for oy in 2:
				for ox in 2:
					var k := kind[(by + oy) * cols + bx + ox]
					if k != GROUND and k != GATE and k != WEB:
						ok = 0
			_bfree[by * bc + bx] = ok


## Centro do bloco 2×2 (o canto comum às quatro casas): o meio de um corredor de 2 casas.
func block_center(b: int) -> Vector2:
	var bc := cols - 1
	return Vector2((b % bc + 1) * tile, (b / bc + 1) * tile)


## Bloco livre mais perto de `p` (até 3 casas) que se vê de `p` (sem rocha no meio: senão o tanque iria para o
## corredor vizinho, do outro lado da parede). Sem nenhum à vista, o mais perto. -1 se não houver.
func _nearest_block(p: Vector2) -> int:
	var b0 := _nearest_block_any(p, true)
	return b0 if b0 >= 0 else _nearest_block_any(p, false)


func _nearest_block_any(p: Vector2, need_sight: bool) -> int:
	var bc := cols - 1
	var cx := roundi(p.x / tile) - 1
	var cy := roundi(p.y / tile) - 1
	var best := -1
	var bd := INF
	for rad in 4:
		for oy in range(-rad, rad + 1):
			for ox in range(-rad, rad + 1):
				if maxi(absi(ox), absi(oy)) != rad:
					continue
				var bx := cx + ox
				var by := cy + oy
				if bx < 0 or by < 0 or bx >= bc or by >= rows - 1:
					continue
				var b := by * bc + bx
				if _bfree[b] == 0:
					continue
				if need_sight and not line_clear(p, block_center(b), MODE_HUMAN):
					continue
				var d := block_center(b).distance_squared_to(p)
				if d < bd:
					bd = d
					best = b
		if best >= 0:
			return best
	return -1


## Próximo ponto do caminho do TANQUE de `a` até `b`: busca em largura sobre blocos 2×2 livres (o tanque, com
## 18 px de raio, cabe em 2 casas e não em 1), andando pelo meio dos corredores. Teias e portões contam como
## passagem (ele as empurra). Vector2.INF se não houver caminho; `b` se já está no bloco do destino.
func tank_path_next(a: Vector2, b: Vector2) -> Vector2:
	_refresh_blocks()
	var bc := cols - 1
	var nb := bc * (rows - 1)
	var sa := _nearest_block(a)
	var sb := _nearest_block(b)
	if sa < 0 or sb < 0:
		return Vector2.INF
	if sa == sb:
		return b
	if _bstamp.size() != nb:
		_bstamp.resize(nb)
		_bdepth.resize(nb)
		_bqueue.resize(nb)
		_bstamp.fill(0)
	_bstamp_id += 1
	var head := 0
	var tail := 0
	_bqueue[tail] = sb
	tail += 1
	_bstamp[sb] = _bstamp_id
	_bdepth[sb] = 0
	var found := false
	while head < tail:
		var i := _bqueue[head]
		head += 1
		if i == sa:
			found = true
			break
		var x := i % bc
		var y := i / bc
		for k in 8:
			var nx: int = x + FlowField.DX[k]
			var ny: int = y + FlowField.DY[k]
			if nx < 0 or ny < 0 or nx >= bc or ny >= rows - 1:
				continue
			var ni := ny * bc + nx
			if _bstamp[ni] == _bstamp_id or _bfree[ni] == 0:
				continue
			if k >= 4 and (_bfree[y * bc + nx] == 0 or _bfree[ny * bc + x] == 0):
				continue # diagonal só sem cortar quina
			_bstamp[ni] = _bstamp_id
			_bdepth[ni] = _bdepth[i] + 1
			_bqueue[tail] = ni
			tail += 1
	if not found:
		return Vector2.INF
	var best := -1
	var bd := _bdepth[sa]
	var ax := sa % bc
	var ay := sa / bc
	for k in 8:
		var nx2: int = ax + FlowField.DX[k]
		var ny2: int = ay + FlowField.DY[k]
		if nx2 < 0 or ny2 < 0 or nx2 >= bc or ny2 >= rows - 1:
			continue
		var n2 := ny2 * bc + nx2
		if _bstamp[n2] != _bstamp_id or _bdepth[n2] >= bd:
			continue
		if k >= 4 and (_bfree[ay * bc + nx2] == 0 or _bfree[ny2 * bc + ax] == 0):
			continue
		bd = _bdepth[n2]
		best = n2
	if best < 0:
		return Vector2.INF
	# ainda longe do centro do bloco de partida (encostado numa parede): primeiro vai ao meio do corredor
	if block_center(sa).distance_to(a) > tile * 0.6:
		return block_center(sa)
	return block_center(best)


## Célula caminhável mais próxima (anéis crescentes). Útil para spawns.
func nearest_walkable(c: Vector2i, mode: int = MODE_HUMAN) -> Vector2i:
	if is_walkable_cell(c.x, c.y, mode):
		return c
	for rad in range(1, maxi(cols, rows)):
		for oy in range(-rad, rad + 1):
			for ox in range(-rad, rad + 1):
				if absi(ox) != rad and absi(oy) != rad:
					continue
				if is_walkable_cell(c.x + ox, c.y + oy, mode):
					return Vector2i(c.x + ox, c.y + oy)
	return c
