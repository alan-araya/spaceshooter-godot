class_name Nest
extends Unit
## Ninho (gera aracnídeos sem parar, taxa crescente) ou Coração da colmeia (missão final).
## Os aracnídeos recém-nascidos juntam um BANDO em volta do ninho e partem juntos.
## Desembarque: "perch" (poleiro: não solta insetos; mantém Bal.PERCH.archers arqueiras e repõe a morta) e
## "bunker" (casamata da colmeia, alvo do objetivo `demolish`; não solta nada). Os dois têm blindagem (armor).

var spawn_cd := 1.0
var pulse := 0.0
var pack: Array = []
var archers: Array = [] # poleiro: as arqueiras dele
var regrow_t := 0.0
var _armed := false


func setup(w: World, type: String, x: Vector2) -> void:
	world = w
	kind = type
	position = x
	add_to_group("nests")
	var base: Dictionary = Bal.HEART if type == "heart" else Bal.NEST
	if type == "perch":
		base = Bal.PERCH
	elif type == "bunker":
		base = Bal.BUNKER
	r = base.radius
	max_hp = ceilf(base.hp * w.diff.bug_hp)
	hp = max_hp
	armor = float(base.get("armor", 0.0))
	spawn_cd = w.rng.randf_range(0.5, float(base.get("spawn_interval", 6.0)))
	pulse = w.rng.randf() * 6.0
	Art.apply(visual, type)


func tick(dt: float) -> void:
	if flash > 0.0:
		flash -= dt
	pulse += dt
	if world.fog_on and not world.cell_seen(position):
		return # zona dormindo: ninho que ninguém viu ainda não solta inseto
	if kind == "perch":
		_tick_perch(dt)
		return
	if kind == "bunker":
		return
	spawn_cd -= dt
	if spawn_cd > 0.0:
		return
	var base: float = Bal.HEART.spawn_interval if kind == "heart" else Bal.NEST.spawn_interval
	var minutes := world.time / 60.0
	var rate: float = world.diff.spawn * world.crowd * (1.0 + world.diff.escalation * minutes) * float(world.settings.get("nest_rate", 1.0))
	spawn_cd = maxf(Bal.NEST.min_interval, base / rate) * world.rng.randf_range(0.8, 1.2)
	if world.bugs.size() >= Bal.LIMITS.max_bugs:
		return
	var a := world.rng.randf_range(0.0, TAU)
	var p := position + Vector2(cos(a), sin(a)) * (r - 4.0)
	if world.grid.kind_at(p) != Grid.GROUND:
		return
	var b: Bug = world.spawn_bug("bug", p, 0.3)
	if b == null:
		return
	b.face = a
	b.impulse = Vector2(cos(a), sin(a)) * 60.0
	# bando: espera junto do ninho (o tempo de espera cai com a escalada)
	var wait: float = Bal.NEST.gather_time / ((1.0 + minutes * 0.5) * world.diff.aggro)
	b.start_gather(self, wait)
	pack.append(b)
	if pack.size() >= Bal.NEST.pack_size:
		release_pack()


## Poleiro: põe as arqueiras no primeiro quadro e, enquanto estiver de pé, repõe uma morta a cada `regrow` s.
func _tick_perch(dt: float) -> void:
	var P: Dictionary = Bal.PERCH
	var alive: Array = []
	for a in archers:
		if Unit.ok(a):
			alive.append(a)
	archers = alive
	var want := int(P.archers)
	if not _armed:
		_armed = true
		for k in want:
			_add_archer(k, want, 0.0)
		return
	if archers.size() >= want:
		regrow_t = float(P.regrow)
		return
	regrow_t -= dt
	if regrow_t <= 0.0:
		regrow_t = float(P.regrow)
		_add_archer(archers.size(), want, 0.6)
		world.fx.goo(position, 8)


func _add_archer(k: int, n: int, emerge_time: float) -> void:
	# lado a lado na boca do poleiro, de frente para a praia (o poleiro olha para onde não há rocha)
	var front := Vector2.ZERO
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		if world.grid.kind_at(position + d * float(Bal.TILE)) != Grid.ROCK:
			front = d
			break
	# de guarda na frente do poleiro (em cima dele, as duas viravam um borrão com a estrutura)
	var side := front.orthogonal() * ((float(k) - (n - 1) * 0.5) * 26.0)
	var b: Bug = world.spawn_bug("archer", position + front * 26.0 + side, emerge_time)
	if b != null:
		b.perch = self
		b.face = front.angle()
		archers.append(b)


func release_pack() -> void:
	for b in pack:
		if Unit.ok(b):
			b.release()
	pack.clear()


func sync_visual() -> void:
	if kind == "perch" or kind == "bunker":
		visual.frame = 1 if hp < max_hp * 0.5 else 0
		apply_flash()
		return
	visual.frame = 1 if fmod(pulse, 1.2) < 0.25 else 0
	var s := 1.0 + sin(pulse * 3.0) * 0.03
	visual.scale = Vector2(s, s)
	apply_flash()
