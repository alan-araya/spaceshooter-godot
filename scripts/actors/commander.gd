class_name Commander
extends Human
## Comandante controlado por um jogador. Mesmas regras de um soldado + ordens, pickups e granadas.

const SNAP8 := PI / 4.0

var weapon := "mg"
var ammo := -1 # -1 = infinita
var grenades := 3
var fire_cd := 0.0
var grenade_cd := 0.0
var invuln := 0.0
var carrying := false
var order := "normal"
var respawn_timer := 0.0
var god := false
var disconnected := false # rede: jogador saiu
# sacos de areia (settings.sandbags): kits, recarga e montagem em andamento
var sandbag_kits := 0
var kit_t := 0.0
var build_t := 0.0 # > 0: montando (parado); mexer cancela
var build_cells: Array = []

# entrada do frame (preenchida pelo World a partir do InputSetup)
var in_move := Vector2.ZERO
var in_fire := false
var in_strafe := false
var in_grenade := false
var in_order_next := false
var in_order_set := ""
var in_support := "" # pedido da barra de apoio neste quadro (chave de Bal.SUPPORT)
var in_build := false # pedido de montar sacos de areia neste quadro
## Rastro dos últimos passos (o mais novo no fim, um ponto a cada TRAIL_STEP px): soldados e tanque em Seguir andam
## por ele nas cavernas, em vez de mirar um ponto "atrás" que pode cair do outro lado da rocha.
var trail := PackedVector2Array()
const TRAIL_STEP := 12.0
const TRAIL_MAX := 48


func setup(w: World, player_id: int) -> void:
	world = w
	pid = player_id
	kind = "commander"
	r = Bal.COMMANDER.radius
	max_hp = Bal.COMMANDER.hp
	hp = max_hp
	grenades = Bal.COMMANDER.start_grenades
	if w.settings.get("sandbags", false):
		sandbag_kits = Bal.SANDBAG.start_kits
	invuln = Bal.TROOPS.respawn_invuln
	face = -PI / 2.0
	Art.apply(visual, "soldier")
	visual.material = Art.team_material("soldier", Bal.PLAYER_COLORS[pid % Bal.PLAYER_COLORS.size()]) # uniforme na cor do jogador


func tick(dt: float) -> void:
	if invuln > 0.0:
		invuln -= dt
	if flash > 0.0:
		flash -= dt
	if drop_t > 0.0:
		drop_t -= dt
	fire_cd -= dt
	grenade_cd -= dt

	# movimento em 8 direções
	moving = in_move.length() > 0.2
	var before := position
	face = step_move(world, self, face, in_move, in_strafe, carrying, r, dt)
	if world.leash.has_area(): # co-op local num mapa com rolagem: não sai da tela compartilhada
		var L := world.leash # (só barra o passo PARA FORA; quem já está fora, ao renascer, pode voltar)
		if (position.x < L.position.x and position.x < before.x) or (position.x > L.end.x and position.x > before.x):
			position.x = before.x
		if (position.y < L.position.y and position.y < before.y) or (position.y > L.end.y and position.y > before.y):
			position.y = before.y
	if moving:
		walk_t += dt * 7.0
	_update_trail()
	trample_flowers()

	# ordens (só para os soldados deste comandante)
	if in_order_next:
		var i := Bal.ORDERS.find(order)
		world.set_order(self, Bal.ORDERS[(i + 1) % Bal.ORDERS.size()])
	elif in_order_set != "" and in_order_set != order:
		world.set_order(self, in_order_set)

	# sacos de areia: kits voltam com o tempo; a montagem leva build_time parado
	if world.settings.get("sandbags", false):
		if sandbag_kits < int(Bal.SANDBAG.max_kits):
			kit_t += dt
			if kit_t >= float(Bal.SANDBAG.recharge):
				kit_t = 0.0
				sandbag_kits += 1
		else:
			kit_t = 0.0
		if in_build:
			world.sandbag_request(self)
		if build_t > 0.0:
			if moving:
				build_t = 0.0 # andou: desistiu de montar
				build_cells = []
			else:
				build_t -= dt
				if build_t <= 0.0:
					build_t = 0.0
					world.place_sandbags(self)

	# tiro na direção em que está virado
	if in_fire and fire_cd <= 0.0 and not carrying and build_t <= 0.0:
		var wp: Dictionary = Bal.WEAPONS[weapon]
		fire_cd = wp.interval
		world.event_owner = pid
		fire_weapon(face, weapon, wp.spread)
		world.sfx(shot_sound(weapon), position.x)
		world.event_owner = -1
		if ammo > 0:
			ammo -= 1
			if ammo <= 0:
				weapon = "mg"
				ammo = -1
				world.toast("TOAST_AMMO_OUT", Color("cccccc"))

	# granada em arco
	if in_grenade and grenade_cd <= 0.0 and grenades > 0:
		grenade_cd = Bal.GRENADE.cooldown
		grenades -= 1
		var dest := position + Vector2(cos(face), sin(face)) * Bal.GRENADE.throw_dist
		dest.x = clampf(dest.x, 8.0, world.map_w - 8.0)
		dest.y = clampf(dest.y, 8.0, world.map_h - 8.0)
		world.projectiles.throw_grenade(position + Vector2(0, -14), dest, Bal.GRENADE.flight_time, false)
		world.sfx("throw", position.x)

	if in_support != "":
		world.call_support(self, in_support)

	in_order_next = false
	in_order_set = ""
	in_grenade = false
	in_support = ""
	in_build = false


func _update_trail() -> void:
	var n := trail.size()
	if n == 0 or position.distance_to(trail[n - 1]) > 64.0: # começo ou salto (renasceu na zona de pouso)
		trail = PackedVector2Array([position])
	elif position.distance_to(trail[n - 1]) >= TRAIL_STEP:
		trail.append(position)
		if n + 1 > TRAIL_MAX:
			trail.remove_at(0)


## Ponto do rastro a `back` px (medidos pelo caminho andado) atrás da posição atual; o ponto mais antigo se o rastro
## for mais curto.
func trail_point(back: float) -> Vector2:
	var p := position
	var left := back
	var i := trail.size() - 1
	while i >= 0:
		var q: Vector2 = trail[i]
		var seg := p.distance_to(q)
		if seg >= left and seg > 0.001:
			return p + (q - p) * (left / seg)
		left -= seg
		p = q
		i -= 1
	return p


static func shot_sound(weapon_key: String) -> String:
	if weapon_key == "flame":
		return "flame"
	if weapon_key == "plasma":
		return "plasma"
	return "shot"


## Movimento de um quadro (o mesmo no host e na previsão do cliente): anda pelo grid, desvia de ninhos e do
## gerador. Move `u` (só a posição dele é usada) e devolve a nova direção.
static func step_move(w: World, u: Node2D, face_in: float, mv: Vector2, strafe: bool, carrying_now: bool, radius: float, dt: float) -> float:
	var f := face_in
	if mv.length() > 0.2:
		mv = mv.limit_length(1.0)
		var speed: float = Bal.COMMANDER.speed * (Bal.COMMANDER.carry_slow if carrying_now else 1.0)
		w.grid.move_circle(u, mv * speed * dt, radius, Grid.MODE_HUMAN)
		if not strafe:
			f = roundf(mv.angle() / SNAP8) * SNAP8
	u.position = Human.push_out_of(w, u.position, radius)
	return f


func sync_visual() -> void:
	visible = not dead
	sync_soldier_visual()
	if invuln > 0.0 and not dead:
		visual.modulate.a = 0.45 if int(invuln * 12.0) % 2 == 0 else 1.0
