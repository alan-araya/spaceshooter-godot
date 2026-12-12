class_name Tutorial
extends RefCounted
## TREINAMENTO: roteiro da fase tutorial (Missions.TUTORIAL), um elemento do jogo por vez.
## O World chama tick() a cada quadro; cada passo cria o que precisa (insetos, ninho, itens, flores) e termina
## quando o jogador faz o que foi pedido. O HUD lê step/title/text/keys/target para o cartão e o marcador.
## Tudo em posições fixas do mapa e sem world.rng: o roteiro é sempre o mesmo.
## Também em co-op (neste PC ou em rede, escolhido no lobby): cada comandante recebe um pelotão no passo 3 e o
## passo conta quando QUALQUER comandante cumpre. Em rede só o host roda o roteiro; o snapshot leva passo e marcador.

## Cada passo: id (lógica em _enter/_check), chaves de texto em i18n/strings.csv (TUT_<ID>_TITLE, _TEXT, _KEYS).
const STEPS := ["move", "shoot", "squad", "follow", "lead", "attack", "grenade", "drops", "support", "flower",
	"mother", "relay", "final"]
const GAP := 1.6 # s de "muito bem!" entre um passo e o próximo

const CELL := {
	move = Vector2i(9, 4), squad = Vector2i(15, 15), lead = Vector2i(23, 12), nest = Vector2i(27, 4),
	flower = Vector2i(35, 5), mother = Vector2i(35, 15), final = Vector2i(36, 2),
}
const SHOOT_BUGS := [Vector2i(17, 3), Vector2i(18, 5), Vector2i(17, 7)]
## o pelotão pousa no passo 3 (antes disso, os soldados acampados matariam os insetos do passo 2 sozinhos)
const SQUAD := [Vector2i(14, 14), Vector2i(16, 14), Vector2i(15, 15), Vector2i(14, 16), Vector2i(16, 16)]
const ATTACK_BUGS := [Vector2i(32, 12), Vector2i(33, 13), Vector2i(32, 14), Vector2i(34, 12), Vector2i(34, 14), Vector2i(33, 15)]
const DROPS := [[Vector2i(31, 6), "grenades"], [Vector2i(33, 8), "flame"], [Vector2i(31, 10), "reinforce"]]

var world: World
var step := 0
var finished := false
var gap := 0.0 # > 0: comemorando o passo anterior
var t := 0.0 # tempo no passo atual
var target := Vector2.INF # marcador no mapa (INF = sem marcador)
var _units: Array = [] # inimigos criados por este passo
var _items: Array = [] # itens / flores do passo
var _count0 := 0 # contador de referência (stats) no início do passo
var _phase := 0
var _flower: Prop = null
var _bug: Bug = null
var _started := false


func _init(w: World) -> void:
	world = w


func step_id() -> String:
	return STEPS[mini(step, STEPS.size() - 1)]


func title_key() -> String:
	return "TUT_%s_TITLE" % step_id().to_upper()


func text_key() -> String:
	if step_id() == "attack" and _phase == 1:
		return "TUT_ATTACK_TEXT_2"
	return "TUT_%s_TEXT" % step_id().to_upper()


func keys_key() -> String:
	return "TUT_%s_KEYS" % step_id().to_upper()


func tick(dt: float) -> void:
	if finished:
		return
	if not _started: # no primeiro quadro (o HUD já está ligado e recebe o aviso)
		_started = true
		_enter()
		return
	if gap > 0.0:
		gap -= dt
		if gap <= 0.0:
			step += 1
			if step >= STEPS.size():
				finished = true
				target = Vector2.INF
				return
			_enter()
		return
	t += dt
	if _check(dt):
		target = Vector2.INF
		gap = GAP
		world.toast("TUT_GOOD", Color("7dff6b"))
		world.sfx("switch", world.lz.x)


func _cell(c: Vector2i) -> Vector2:
	return world.grid.center(c.x, c.y)


func _enter() -> void:
	t = 0.0
	_phase = 0
	_units = []
	_items = []
	target = Vector2.INF
	world.toast(title_key(), Color("ffc94a"))
	match step_id():
		"move":
			target = _cell(CELL.move)
		"shoot":
			for c in SHOOT_BUGS:
				_spawn_bug(_cell(c))
		"squad":
			target = _cell(CELL.squad)
			for c in world.commanders: # um pelotão por jogador (deslocado para não pousar um em cima do outro)
				var off := Vector2(c.pid % 2, c.pid / 2) * 14.0 - Vector2(7, 7) * float(mini(world.commanders.size() - 1, 1))
				for i in SQUAD.size():
					world.spawn_soldier(_cell(SQUAD[i]) + off, c.pid, 0.7 + i * 0.18 + c.pid * 0.1)
			world.sfx("engine", target.x)
		"lead":
			target = _cell(CELL.lead)
		"grenade":
			var n := world.spawn_nest("nest", _cell(CELL.nest))
			n.hp = 22.0 # duas granadas
			n.max_hp = 22.0
			n.spawn_cd = 9999.0 # este ninho não solta insetos: é só o alvo
			_units.append(n)
			target = n.position
			for c in world.commanders:
				c.grenades = maxi(c.grenades, 3)
		"drops":
			for d in DROPS:
				_items.append(world._add_pickup(_cell(d[0]), d[1], -1.0))
			target = _cell(DROPS[1][0])
		"support":
			world.merit = maxi(world.merit, int(Bal.SUPPORT.squad.cost) + 20)
			world.support_cd["squad"] = 0.0
			_count0 = int(world.stats.supports)
		"flower":
			_flower = _add_flower(_cell(CELL.flower))
			target = _flower.position
		"mother":
			_flower = _add_flower(_cell(CELL.mother))
			_bug = _spawn_bug(_flower.position + Vector2(-26, 0))
			target = _flower.position
			_count0 = int(world.stats.mothers)
		"relay":
			if not world.switches.is_empty():
				target = world.switches[0].position
		"final":
			var n2 := world.spawn_nest("nest", _cell(CELL.final))
			_units.append(n2)
			target = n2.position


func _check(dt: float) -> bool:
	match step_id():
		"move":
			return _near(target, 36.0)
		"shoot":
			return _all_dead()
		"squad":
			return _near(target, 120.0)
		"follow":
			return _order_given("seguir") and _squad_with_order("seguir") >= 3
		"lead":
			return _near(target, 44.0) and _squad_near(140.0) >= 3
		"attack":
			if _phase == 0:
				if _order_given("atacar"):
					_phase = 1
					for c in ATTACK_BUGS:
						_spawn_bug(_cell(c))
					target = _cell(ATTACK_BUGS[2])
				return false
			if not _units.is_empty() and Unit.ok(_units[0]):
				target = _units[0].position
			return _all_dead()
		"grenade":
			return _all_dead()
		"drops":
			for pk in _items:
				if pk != null and not pk.dead:
					target = pk.position
					return false
			return true
		"support":
			return int(world.stats.supports) > _count0
		"flower":
			return _flower == null or _flower.dead
		"mother":
			# o aracnídeo encosta na flor aberta e vira matriarca (forçado depois de 1 s, se ele não chegar sozinho)
			# (se o pelotão matar o aracnídeo ou pisar na flor antes, os dois voltam: a lição é a matriarca)
			if _phase == 0:
				if not _mothers().is_empty():
					_phase = 1
				elif t > 0.7:
					var fp := _cell(CELL.mother)
					if _flower == null or _flower.dead:
						_flower = _add_flower(fp)
					if not Unit.ok(_bug):
						_bug = world.spawn_bug("bug", fp, 0.0)
					if _bug != null:
						world.flower_to_mother(_flower, _bug)
				return false
			var ms := _mothers()
			if not ms.is_empty():
				target = ms[0].position
				return false
			return world.bugs.is_empty()
		"relay":
			return not world.switches.is_empty() and world.switches[0].active
		"final":
			return world.nests.is_empty() and world.bugs.is_empty()
	return false


func _spawn_bug(p: Vector2) -> Bug:
	var b := world.spawn_bug("bug", p, 0.5)
	if b != null:
		_units.append(b)
		world.fx.goo(p, 8)
	return b


func _add_flower(p: Vector2) -> Prop:
	world._add_flower(p, 0.0) # já aberta
	return world.flowers.back()


func _mothers() -> Array:
	var out: Array = []
	for b in world.bugs:
		if not b.dead and b.kind == "mother":
			out.append(b)
	return out


func _all_dead() -> bool:
	for u in _units:
		if Unit.ok(u):
			return false
	return true


func _commanders() -> Array:
	return world.alive_commanders()


func _near(p: Vector2, dist: float) -> bool:
	for c in _commanders():
		if c.position.distance_to(p) <= dist:
			return true
	return false


func _order_given(order: String) -> bool:
	for c in _commanders():
		if c.order == order:
			return true
	return false


func _squad_with_order(order: String) -> int:
	var n := 0
	for s in world.soldiers:
		if not s.dead and s.order == order:
			n += 1
	return n


func _squad_near(dist: float) -> int:
	var n := 0
	for s in world.soldiers:
		if s.dead:
			continue
		for c in _commanders():
			if s.position.distance_to(c.position) <= dist:
				n += 1
				break
	return n


## Rodapé: "TREINAMENTO 3/13 · título".
func objective_parts() -> Array:
	if finished:
		return ["TUT_DONE", {}]
	return ["TUT_PROGRESS", {n = mini(step + 1, STEPS.size()), total = STEPS.size(), title = "@" + title_key()}]
