class_name Vehicle
extends Node2D
## Veículos de apoio: buggy de reforço (atropela insetos e desembarca soldados), nave (soldados/bombas) e lancha de
## desembarque (fase F: entra pelo mar, baixa a rampa na areia e solta soldados ou um tanque; Bal.LANDING).

var world: World
var uid := 0
var kind := ""
var dead := false
var r := 18.0
var delay := 0.0
var face := 0.0
# buggy
var path: Array = []
var path_i := 0
var phase := "in"
var wait := 0.0
var carry := 2
var hit_cd := 0.0
var owner_pid := 0
# lancha
var tank := false
var stop_x := 0.0
# nave
var vx := 0.0
var drops: Array = [] # Dictionary: p, soldier, done
var sprite: Sprite2D


func setup_buggy(w: World, p: Array, d: float, n: int, pid: int) -> void:
	world = w
	kind = "buggy"
	path = p
	position = p[0]
	delay = d
	carry = n
	owner_pid = pid
	r = Bal.VEHICLES.buggy_radius
	sprite = Sprite2D.new()
	add_child(sprite)
	Art.apply(sprite, "buggy")
	visible = false


func setup_dropship(w: World, start: Vector2, speed: float, d: float, drop_list: Array, pid: int) -> void:
	world = w
	kind = "dropship"
	position = start
	vx = speed
	delay = d
	drops = drop_list
	owner_pid = pid
	sprite = Sprite2D.new()
	add_child(sprite)
	Art.apply(sprite, "dropship")
	sprite.flip_h = speed < 0.0
	visible = false


## Lancha: entra pela borda esquerda (o mar) na altura `y`, para em Bal.LANDING.beach_x e baixa a rampa.
func setup_boat(w: World, y: float, n: int, pid: int, with_tank: bool, d: float) -> void:
	world = w
	kind = "boat"
	position = Vector2(-60.0, y)
	stop_x = float(Bal.LANDING.beach_x)
	carry = n
	owner_pid = pid
	tank = with_tank
	delay = d
	r = 20.0
	sprite = Sprite2D.new()
	add_child(sprite)
	Art.apply(sprite, "boat")
	visible = false


## Cliente de rede: só o visual (posição e estado vêm do snapshot).
func setup_replica(w: World, which: String, flip: bool) -> void:
	world = w
	kind = which
	sprite = Sprite2D.new()
	add_child(sprite)
	Art.apply(sprite, which)
	sprite.flip_h = flip
	vx = -1.0 if flip else 1.0


func tick(dt: float) -> void:
	if delay > 0.0:
		delay -= dt
		return
	visible = true
	if kind == "buggy":
		_tick_buggy(dt)
	elif kind == "boat":
		_tick_boat(dt)
	else:
		_tick_dropship(dt)


func _tick_boat(dt: float) -> void:
	var spd: float = Bal.LANDING.boat_speed
	match phase:
		"in":
			position.x = minf(stop_x, position.x + spd * dt)
			if world.rng.randf() < dt * 8.0:
				world.fx.dust(position + Vector2(-38, world.rng.randf_range(-10, 10)), 1)
			if position.x >= stop_x:
				phase = "drop"
				wait = float(Bal.LANDING.drop_time)
				var front := position + Vector2(44, 0)
				if tank:
					var tc := world.grid.nearest_walkable(world.grid.cell_of(front + Vector2(24, 0)), Grid.MODE_HUMAN)
					world.spawn_robot(world.grid.center(tc.x, tc.y), owner_pid, "seguir")
					world.fx.dust(world.grid.center(tc.x, tc.y), 10)
				for i in carry:
					var off := Vector2(8.0 + float(i % 2) * 16.0, (float(i) - (carry - 1) * 0.5) * 14.0)
					world.drop_soldier(front + off, owner_pid, 0.0, "atacar")
				world.sfx("brake", position.x)
		"drop":
			wait -= dt
			if wait <= 0.0:
				phase = "out"
		_:
			position.x -= spd * 1.3 * dt
			if position.x < -100.0:
				dead = true


func _tick_buggy(dt: float) -> void:
	hit_cd -= dt
	if phase == "drop":
		wait -= dt
		if wait <= 0.0:
			phase = "out"
			path.reverse()
			path_i = 0
		return
	if path_i >= path.size():
		if phase == "in":
			phase = "drop"
			wait = 0.9
			for i in carry:
				var a := face + PI / 2.0 + (i - (carry - 1) * 0.5) * 0.9
				world.drop_soldier(position + Vector2(cos(a), sin(a)) * 24.0, owner_pid, 0.0)
			world.sfx("brake", position.x)
		else:
			dead = true
		return
	var target: Vector2 = path[path_i]
	var to := target - position
	var d := to.length()
	var slow := 0.6 if (phase == "in" and path_i >= path.size() - 2) else 1.0
	var step: float = Bal.VEHICLES.buggy_speed * dt * slow
	if d <= step:
		position = target
		path_i += 1
	else:
		position += to / d * step
	if d > 0.5:
		face = lerp_angle(face, to.angle(), minf(1.0, dt * 10.0))
	# atropela insetos
	var near: Array = world.tmp_b
	world.bug_hash.query(position, r + 16.0, near)
	for b in near:
		if b.dead:
			continue
		if position.distance_to(b.position) < r + b.r:
			if b.kind == "mother" or b.kind == "sentinel":
				if hit_cd <= 0.0:
					hit_cd = 0.3
					world.damage_enemy(b, 8.0)
			else:
				world.kill_enemy(b)
				world.sfx("splat", b.position.x)
	# rasga as teias do caminho (o buggy passa por cima)
	var wc := world.grid.cell_of(position)
	var wi := world.grid.idx(wc.x, wc.y)
	if world.grid.kind[wi] == Grid.WEB:
		world.damage_web(wi, 999.0)
	if world.rng.randf() < dt * 12.0:
		world.fx.dust(position - Vector2(cos(face), sin(face)) * 20.0, 1)


func _tick_dropship(dt: float) -> void:
	position.x += vx * dt
	for d in drops:
		if d.done:
			continue
		var dp: Vector2 = d.p
		if (vx > 0.0 and position.x >= dp.x) or (vx < 0.0 and position.x <= dp.x):
			d.done = true
			if d.soldier:
				world.drop_soldier(dp, owner_pid, 0.45)
			else:
				world.projectiles.throw_grenade(dp + Vector2(0, -8), dp, 0.35, true)
	if position.x < -160.0 or position.x > Bal.WORLD_W + 160.0:
		dead = true


func sync_visual() -> void:
	if kind == "buggy":
		sprite.rotation = face
	elif kind == "boat":
		sprite.frame = 0 if phase == "in" else 1
