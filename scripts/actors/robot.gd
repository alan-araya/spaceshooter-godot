class_name Robot
extends Human
## Tanque de apoio com dono (pid) e ordem, como um soldado (Bal.TANK):
## - SEGUIR: vai atrás do comandante, a follow_dist dele. O caminho só passa por trechos de 2 casas de largura
##   (o tanque não cabe num vão de 1). Sem caminho ou travado por wait_blocked s, avisa (TOAST_TANK_BLOCKED) e
##   segura a posição até o comandante voltar para perto ou dar outra ordem;
## - DEFENDER: volta ao ponto onde recebeu a ordem e segura ali;
## - ATACAR: caça os insetos pelo campo de fluxo (o comportamento antigo do blindado);
## - NORMAL: patrulha curta em volta da âncora.
## Atira andando (a torre gira à parte do casco), esmaga filhotes e aracnídeos e empurra as teias que o bloqueiam.

var target: Unit = null
var fire_cd := 0.0
var retarget_cd := 0.0
var turret := 0.0
var turret_sprite: Sprite2D
var order := "seguir"
var anchor := Vector2.ZERO
var held := false # Seguir sem caminho: segurando a posição
var web_hit := -1 # teia que bloqueou o movimento neste quadro (empurra e atira nela)
var _stuck_t := 0.0
var _retry_t := 0.0
var _wander := Vector2.ZERO
var _wander_t := 0.0
var _toast_at := -99.0
var _wp := Vector2.INF
var _wp_t := 0.0
var _wp_goal := Vector2.INF


func setup(w: World, x: Vector2, owner_pid: int = 0, start_order: String = "seguir") -> void:
	world = w
	kind = "robot"
	position = x
	pid = owner_pid
	order = start_order
	anchor = x
	_wander = x
	r = Bal.VEHICLES.robot_radius
	max_hp = Bal.VEHICLES.robot_hp
	hp = max_hp
	Art.apply(visual, "robot")
	visual.frame = 0
	turret_sprite = Sprite2D.new()
	Art.apply(turret_sprite, "robot")
	turret_sprite.frame = 1
	turret_sprite.position = Vector2(0, -6)
	add_child(turret_sprite)
	paint()


## Casco e torre na cor do dono (como o uniforme do comandante).
func paint() -> void:
	var mat := Art.team_material("robot", Bal.PLAYER_COLORS[pid % Bal.PLAYER_COLORS.size()])
	visual.material = mat
	turret_sprite.material = mat


func set_order(o: String) -> void:
	order = o
	anchor = position
	_wander = position
	held = false
	_stuck_t = 0.0


func tick(dt: float) -> void:
	if flash > 0.0:
		flash -= dt
	fire_cd -= dt
	retarget_cd -= dt
	moving = false
	web_hit = -1
	var reach: float = Bal.WEAPONS.cannon.reach
	if retarget_cd <= 0.0 or not Unit.ok(target):
		retarget_cd = 0.3
		target = world.pick_target(self, reach)
	var t: Unit = target if Unit.ok(target) else null
	var dist := position.distance_to(t.position) if t != null else INF
	match order:
		"atacar":
			_tick_hunt(t, dist, dt)
		"seguir":
			_tick_follow(dt)
		"defender":
			_drive(anchor, 1.0, dt)
		_:
			_tick_patrol(dt)
	push_out_of_structures()
	_separate_tanks(dt)
	trample_flowers()
	# esmaga filhotes e aracnídeos ao passar (matriarca e sentinela são grandes demais)
	var near: Array = world.tmp_b
	world.bug_hash.query(position, r + 12.0, near)
	for b in near:
		if not b.dead and b.kind != "mother" and b.kind != "sentinel" and position.distance_to(b.position) < r + b.r - 2.0:
			world.damage_enemy(b, 0.5)
	if web_hit >= 0:
		world.damage_web(web_hit, float(Bal.TANK.ram_dps) * dt)
	if t != null and dist <= reach + t.r:
		_aim_and_fire(t.position, t, dt)
	elif web_hit >= 0:
		_aim_and_fire(world.grid.center_i(web_hit), null, dt) # canhão na teia da frente
	else:
		turret = lerp_angle(turret, face, minf(1.0, dt * 4.0))


func _aim_and_fire(p: Vector2, t: Unit, dt: float) -> void:
	turret = lerp_angle(turret, (p - position).angle(), minf(1.0, dt * 10.0))
	if fire_cd <= 0.0:
		fire_cd = Bal.WEAPONS.cannon.interval
		fire_weapon(turret, "cannon", Bal.WEAPONS.cannon.spread, t)
		world.sfx("cannon", position.x)


func _tick_hunt(t: Unit, dist: float, dt: float) -> void:
	if t != null and dist <= 180.0:
		return
	var dir := world.ff_enemy.dir_from(position)
	if dir != Vector2.ZERO and world.ff_enemy.at(position) > 2.0:
		_step(dir, 1.0, dt)


func _tick_patrol(dt: float) -> void:
	_wander_t -= dt
	if _wander_t <= 0.0:
		_wander_t = world.rng.randf_range(2.5, 5.0)
		var a := world.rng.randf_range(0.0, TAU)
		_wander = anchor + Vector2(cos(a), sin(a)) * world.rng.randf_range(0.0, float(Bal.TANK.patrol_radius))
	_drive(_wander, 0.6, dt)


func _tick_follow(dt: float) -> void:
	var cmd: Commander = world.commanders[pid] if pid < world.commanders.size() else null
	if cmd == null or cmd.dead:
		return # sem o dono, fica onde está (e atira)
	var T: Dictionary = Bal.TANK
	var fd: float = T.follow_dist
	var dc := position.distance_to(cmd.position)
	if held:
		_retry_t -= dt
		if _retry_t <= 0.0 or dc < fd * 2.0:
			held = false
			_stuck_t = 0.0
		return
	if dc <= fd * 1.25 and world.grid.line_clear(position, cmd.position, Grid.MODE_HUMAN):
		_stuck_t = 0.0
		return
	# ponto a follow_dist atrás do comandante PELO RASTRO dele: sempre no corredor por onde ele passou (um ponto
	# "em linha reta" cairia do outro lado da rocha nas cavernas e o tanque iria parar num beco)
	var dest := cmd.trail_point(fd)
	if dest.distance_to(cmd.position) < fd * 0.5: # rastro curto (acabou de renascer): ponto ao lado dele
		dest = cmd.position + (position - cmd.position).normalized() * fd
	var before := position
	var k := 1.35 if dc > fd * 3.0 else 1.0 # longe: acelera para alcançar
	var went := _drive(dest, k, dt)
	var moved := position.distance_to(before)
	if web_hit >= 0:
		_stuck_t = 0.0 # empurrando teia conta como avanço
	elif not went or moved < float(Bal.VEHICLES.robot_speed) * dt * 0.25:
		_stuck_t += dt
	else:
		_stuck_t = maxf(0.0, _stuck_t - dt * 2.0)
	if _stuck_t > float(T.wait_blocked):
		held = true
		_retry_t = 2.5
		_stuck_t = 0.0
		if world.time - _toast_at > 6.0:
			_toast_at = world.time
			world.toast("TOAST_TANK_BLOCKED", Bal.PLAYER_COLORS[pid % Bal.PLAYER_COLORS.size()], {p = pid + 1})


## Anda até `dest`. Sem linha livre, segue o caminho do tanque (só trechos de 2 casas; teias contam como
## passagem). Devolve false se não há caminho ou já chegou.
func _drive(dest: Vector2, speed_k: float, dt: float) -> bool:
	var to := dest - position
	var d := to.length()
	if d < 6.0:
		return false
	var v := to / d
	if d > 24.0 and not world.grid.line_clear_thick(position, dest, r, Grid.MODE_HUMAN):
		_wp_t -= dt
		if _wp_t <= 0.0 or _wp_goal.distance_to(dest) > 32.0 or position.distance_to(_wp) < 6.0:
			_wp_t = 0.3
			_wp_goal = dest
			_wp = world.grid.tank_path_next(position, dest)
		if _wp == Vector2.INF:
			return false
		var tw := _wp - position
		if tw.length() > 0.5:
			v = tw.normalized()
	_step(v, speed_k, dt)
	return true


func _step(v: Vector2, speed_k: float, dt: float) -> void:
	var blocked := world.grid.move_circle(self, v * float(Bal.VEHICLES.robot_speed) * speed_k * dt, r, Grid.MODE_HUMAN)
	if blocked >= 0 and world.grid.kind[blocked] == Grid.WEB:
		web_hit = blocked
	walk_t += dt * 4.0
	moving = true
	face = lerp_angle(face, v.angle(), minf(1.0, dt * 6.0))


## Dois tanques não se sobrepõem.
func _separate_tanks(dt: float) -> void:
	for o in world.robots:
		if o == self or o.dead:
			continue
		var d: Vector2 = position - o.position
		var l := d.length()
		var mn: float = r + o.r
		if l < mn and l > 0.01:
			world.grid.move_circle(self, d / l * (mn - l) * minf(1.0, dt * 8.0), r, Grid.MODE_HUMAN)


func sync_visual() -> void:
	visual.rotation = face
	turret_sprite.rotation = turret
	apply_flash()
	turret_sprite.self_modulate = visual.self_modulate
