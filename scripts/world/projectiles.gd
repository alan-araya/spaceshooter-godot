class_name Projectiles
extends Node2D
## Projéteis e granadas em lote (sem um nó por bala). Sem fogo amigo.

var world: World
var list: Array = [] # Dictionary: kind, p, v, life, max, dmg, pierce, splash, hit, target, bug
var grenades: Array = [] # Dictionary: a, b, t, T, bomb
var _near: Array = []


var bullets: Node2D # balas e obuses: luz própria, mas SEM halo (eram muitos e ofuscavam)


func _ready() -> void:
	# plasma e chamas têm luz própria e halo (buffer de brilho); balas só não escurecem
	visibility_layer = Stage.LAYER_BOTH
	material = Art.unshaded()
	bullets = Node2D.new()
	bullets.name = "Bullets"
	bullets.visibility_layer = Stage.LAYER_SCENE
	bullets.use_parent_material = true
	add_child(bullets)
	bullets.draw.connect(_draw_bullets)


func _draw_bullets() -> void:
	for pr in list:
		var p: Vector2 = pr.p
		var v: Vector2 = pr.v
		if pr.kind == "bullet":
			bullets.draw_line(p - v.normalized() * 7.0, p, Color(1.0, 0.82, 0.4, 0.75), 1.5)
		elif pr.kind == "shell":
			bullets.draw_line(p - v.normalized() * 10.0, p, Color(1.0, 0.6, 0.25, 0.85), 2.5)


## `owner` = comandante que atirou (0..3) ou -1; vai no snapshot para o cliente reconhecer os próprios tiros.
func fire(weapon_key: String, from: Vector2, angle: float, target: Unit = null, owner: int = -1) -> void:
	var wp: Dictionary = Bal.WEAPONS[weapon_key]
	var spd: float = wp.speed
	if weapon_key == "flame":
		spd *= world.rng.randf_range(0.75, 1.15)
	var kind := "bullet"
	if weapon_key == "flame" or weapon_key == "plasma":
		kind = weapon_key
	elif weapon_key == "cannon":
		kind = "shell"
	var dmg: float = wp.damage
	var hit = null
	if kind == "flame" or wp.pierce > 0:
		hit = {}
	var pr := {
		kind = kind, p = from, v = Vector2(cos(angle), sin(angle)) * spd,
		life = wp.reach / spd, max = wp.reach / spd, dmg = dmg, pierce = wp.pierce,
		splash = wp.splash, hit = hit, target = target, bug = false, pid = owner,
	}
	if target != null:
		target.pending += dmg
	list.append(pr)


## Cuspe de inseto. Sem os parâmetros, os números do aracnídeo comum (Bal.BUG); a sentinela passa os dela.
## `through`: atravessa rocha, muros e portões (o da sentinela).
func spit(from: Vector2, angle: float, speed: float = -1.0, reach: float = -1.0, dmg: float = -1.0, through: bool = false) -> void:
	var B: Dictionary = Bal.BUG
	var spd: float = B.spit_speed if speed <= 0.0 else speed
	var rch: float = B.spit_max + 60.0 if reach <= 0.0 else reach
	var life: float = rch / spd
	list.append({
		kind = "spit", p = from, v = Vector2(cos(angle), sin(angle)) * spd,
		life = life, max = life, dmg = B.spit_damage if dmg <= 0.0 else dmg, pierce = 0, splash = 0.0, hit = null,
		target = null, bug = true, through = through,
	})


func throw_grenade(a: Vector2, b: Vector2, flight: float, bomb: bool) -> void:
	grenades.append({ a = a, b = b, t = 0.0, T = flight, bomb = bomb, acid = false })


## Bolota de ácido da matriarca: arco alto que passa por cima de muros.
func lob_acid(a: Vector2, b: Vector2, flight: float) -> void:
	grenades.append({ a = a, b = b, t = 0.0, T = flight, bomb = false, acid = true })


## Pedra do teto do templo: cai reto em `b` depois de `flight` s (o aviso no chão fecha até o impacto).
func drop_rock(b: Vector2, flight: float) -> void:
	grenades.append({ a = b, b = b, t = 0.0, T = flight, bomb = false, acid = false, rock = true })


func _release(pr: Dictionary) -> void:
	var tg = pr.target
	if tg != null and is_instance_valid(tg):
		tg.pending = maxf(0.0, tg.pending - pr.dmg)
	pr.target = null


func tick(dt: float) -> void:
	var g := world.grid
	var w := float(Bal.WORLD_W)
	var h := float(Bal.WORLD_H)
	var keep: Array = []
	for pr in list:
		pr.life -= dt
		if pr.life <= 0.0:
			if pr.kind == "plasma":
				world.fx.plasma_pop(pr.p)
			_release(pr)
			continue
		var prev: Vector2 = pr.p
		pr.p += pr.v * dt
		if pr.kind == "flame":
			pr.v *= 1.0 - dt * 1.5
		var p: Vector2 = pr.p
		if p.x < -16.0 or p.y < -16.0 or p.x > w + 16.0 or p.y > h + 16.0:
			_release(pr)
			continue
		var kp := g.kind_at(p)
		var through: bool = pr.get("through", false)
		if kp == Grid.ROCK and not through:
			if pr.kind != "flame":
				world.fx.spark(prev, 3)
			_release(pr)
			continue
		if kp == Grid.WEB and not pr.bug:
			# a bala para na teia e a fere; as chamas a queimam; o plasma estoura nela
			world.shot_web(p, pr.dmg, pr.kind == "flame")
			if pr.kind == "plasma" and pr.splash > 0.0:
				world.splash(p, pr.splash, pr.dmg * 0.4)
			elif pr.kind != "flame":
				world.fx.spark(prev, 2)
			_release(pr)
			continue
		if pr.bug:
			var kw := g.kind_at(p)
			if (kw == Grid.WALL or kw == Grid.GATE) and not through:
				world.fx.goo(prev, 3) # muros e portões protegem do cuspe (menos do da sentinela)
				continue
			if _hit_humans(pr):
				continue
			keep.append(pr)
			continue
		if _hit_enemies(pr):
			continue
		keep.append(pr)
	list = keep

	var gkeep: Array = []
	for gr in grenades:
		gr.t += dt
		if gr.t >= gr.T:
			if gr.get("rock", false):
				world.rock_impact(gr.b)
			elif gr.acid:
				world.acid_impact(gr.b)
			elif gr.bomb:
				world.explode(gr.b, Bal.PICKUPS.bomb_radius, Bal.PICKUPS.bomb_damage, 1.1)
			else:
				world.explode(gr.b, Bal.GRENADE.radius, Bal.GRENADE.damage, 1.2)
		else:
			gkeep.append(gr)
	grenades = gkeep
	queue_redraw()
	bullets.queue_redraw()


## Cuspe: atinge humanos e o gerador. Retorna true se o projétil acabou.
func _hit_humans(pr: Dictionary) -> bool:
	var p: Vector2 = pr.p
	var hm = world.human_hash.nearest(p, 20.0)
	if hm != null and hm.position.distance_to(p) < hm.r + 5.0:
		world.damage_human(hm, pr.dmg)
		world.fx.goo(p, 4)
		return true
	var gen = world.generator
	if gen != null and not gen.dead and gen.position.distance_to(p) < gen.r + 5.0:
		world.damage_human(gen, pr.dmg)
		world.fx.goo(p, 4)
		return true
	return false


## Tiros humanos: atingem insetos e ninhos. Retorna true se o projétil acabou.
func _hit_enemies(pr: Dictionary) -> bool:
	var p: Vector2 = pr.p
	var kind: String = pr.kind
	var hit_r := 4.0
	if kind == "plasma":
		hit_r = 12.0
	elif kind == "flame":
		hit_r = 10.0
	world.bug_hash.query(p, hit_r + 24.0, _near)
	for b in _near:
		if b.dead or b.emerge > 0.25:
			continue
		if pr.hit != null and pr.hit.has(b.uid):
			continue
		var rr: float = b.r + hit_r
		if b.position.distance_squared_to(p) > rr * rr:
			continue
		if pr.target == b:
			_release(pr)
		world.damage_enemy(b, pr.dmg * _cover_k(b, kind))
		if kind != "flame":
			# respingo de gosma no sentido do tiro; maior na matriarca, menor no filhote
			var dir: Vector2 = pr.v
			world.fx.hit(p, dir.angle(), 2.0 if b.kind == "mother" else (0.7 if b.kind == "larva" else 1.0))
		elif world.rng.randf() < 0.15:
			world.fx.burn(b.position)
		if pr.hit != null:
			pr.hit[b.uid] = true
		if pr.pierce > 0:
			pr.pierce -= 1
			continue
		if kind == "plasma" and pr.splash > 0.0:
			world.splash(p, pr.splash, pr.dmg * 0.4)
		_release(pr)
		return true
	for n in world.nests:
		if n.dead:
			continue
		if pr.hit != null and pr.hit.has(n.uid):
			continue
		var rn: float = n.r + hit_r
		if n.position.distance_squared_to(p) < rn * rn:
			world.damage_enemy(n, pr.dmg * _cover_k(n, kind))
			var dir_n: Vector2 = pr.v
			world.fx.hit(p, dir_n.angle(), 1.3)
			if pr.hit != null:
				pr.hit[n.uid] = true
			if kind == "flame":
				continue
			if kind == "plasma" and pr.splash > 0.0:
				world.splash(p, pr.splash, pr.dmg * 0.4)
			_release(pr)
			return true
	if kind == "flame" and world.rng.randf() < 0.1:
		world.fx.smoke(p)
	return false


## Cobertura (Unit.armor: arqueira, poleiro, casamata): bala e chamas fazem só parte do dano; o resto (canhão,
## plasma) passa inteiro, como granadas, bombas e pedras (que nem são projéteis).
static func _cover_k(u, kind: String) -> float:
	if u.armor > 0.0 and (kind == "bullet" or kind == "flame"):
		return 1.0 - u.armor
	return 1.0


func _draw() -> void:
	for pr in list:
		var p: Vector2 = pr.p
		var v: Vector2 = pr.v
		match pr.kind:
			"flame":
				var k: float = 1.0 - pr.life / pr.max
				var col := Color(1.0, 0.9 - k * 0.6, 0.3 - k * 0.3, 0.85 - k * 0.6)
				draw_circle(p, 4.0 + k * 9.0, col)
			"plasma":
				draw_circle(p, 9.0, Color(0.3, 0.9, 1.0, 0.35))
				draw_circle(p, 5.0, Color(0.6, 1.0, 1.0))
				draw_circle(p, 2.5, Color(1, 1, 1))
			"spit":
				draw_circle(p, 4.5, Color(0.55, 0.9, 0.2, 0.9))
				draw_circle(p - v.normalized() * 4.0, 3.0, Color(0.55, 0.9, 0.2, 0.5))
	for gr in grenades:
		var k2: float = gr.t / gr.T
		var a: Vector2 = gr.a
		var b: Vector2 = gr.b
		if gr.get("rock", false):
			# aviso: sombra que cresce e anel que fecha; a pedra cai reta de cima
			var rad: float = Bal.COLLAPSE.radius
			draw_circle(b, rad * (0.3 + k2 * 0.7), Color(0, 0, 0, 0.18 + k2 * 0.3))
			draw_arc(b, rad * (1.0 + (1.0 - k2) * 0.7), 0.0, TAU, 28, Color(1.0, 0.75, 0.45, 0.35 + k2 * 0.5), 2.0)
			var rp := b - Vector2(0, (1.0 - k2) * 260.0)
			draw_circle(rp, 7.0, Color("5b5247"))
			draw_circle(rp + Vector2(-2, -2), 3.0, Color("8f8474"))
			continue
		var base := a.lerp(b, k2)
		var hgt := sin(k2 * PI) * (18.0 if gr.bomb else (110.0 if gr.acid else 46.0))
		draw_circle(base, 3.5, Color(0, 0, 0, 0.35))
		var pos := base - Vector2(0, hgt)
		if gr.acid:
			# aviso no chão: anel que fecha até o impacto
			var rr: float = Bal.MOTHER.mortar_radius * (1.0 + (1.0 - k2) * 0.6)
			draw_arc(b, rr, 0.0, TAU, 28, Color(0.7, 1.0, 0.3, 0.35 + k2 * 0.5), 2.0)
			draw_circle(b, Bal.MOTHER.mortar_radius, Color(0.6, 0.9, 0.2, 0.08 + k2 * 0.12))
			draw_circle(pos, 6.0, Color(0.55, 0.9, 0.2, 0.95))
			draw_circle(pos + Vector2(-2, -2), 2.5, Color(0.85, 1.0, 0.6))
		elif gr.bomb:
			draw_rect(Rect2(pos - Vector2(3, 5), Vector2(6, 10)), Color("3b3f2a"))
		else:
			draw_circle(pos, 4.0, Color("4e5a2c"))
			draw_circle(pos + Vector2(-1, -1), 1.5, Color("9fb060"))
