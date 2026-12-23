class_name SimTests
extends Node
## Testes headless da simulação. Rodar:
##   godot --headless --path . -- --test
## Sai com código 0 se tudo passou, 1 se algo falhou. Imprime desempenho por missão.

var main: Node
var failures: Array = []
var passes := 0


func run(m: Node) -> void:
	main = m
	if main.args.has("timeline"):
		_timeline(main.args.timeline)
		get_tree().quit(0)
		return
	print("=== ENXAME 2199 — testes da simulação ===")
	if main.args.has("probe-retrieve"):
		var dk2: String = main.args.get("probe-diff", "normal")
		for id2 in String(main.args["probe-retrieve"]).split(","):
			for k2 in int(main.args.get("probe-seeds", "1")):
				_probe_retrieve(id2, dk2, 31 + k2, int(main.args.get("probe-players", "1")))
		get_tree().quit(0)
		return
	if main.args.has("probe-siege"):
		for id5 in String(main.args["probe-siege"]).split(","):
			for k5 in int(main.args.get("probe-seeds", "1")):
				_probe_siege(id5, main.args.get("probe-diff", "normal"), 61 + k5, int(main.args.get("probe-players", "1")))
		get_tree().quit(0)
		return
	if main.args.has("probe-assault"):
		for id4 in String(main.args["probe-assault"]).split(","):
			for k4 in int(main.args.get("probe-seeds", "1")):
				_probe_assault(id4, main.args.get("probe-diff", "normal"), 51 + k4, int(main.args.get("probe-players", "1")))
		get_tree().quit(0)
		return
	if main.args.has("probe-follow"):
		for id3 in String(main.args["probe-follow"]).split(","):
			for k3 in int(main.args.get("probe-seeds", "1")):
				_probe_follow(id3, 41 + k3, int(main.args.get("probe-players", "1")))
		get_tree().quit(0)
		return
	if main.args.has("only"): # -- --test --only=webs,sandbags: só esses _test_<nome> (e a sonda, se pedida)
		for nm in String(main.args.only).split(","):
			if has_method("_test_" + nm):
				call("_test_" + nm)
			else:
				failures.append("--only: _test_%s não existe" % nm)
		if main.args.has("probe"):
			_run_probes()
		print("=== %d ok, %d falhas ===" % [passes, failures.size()])
		for f in failures:
			print("FALHA: ", f)
		get_tree().quit(0 if failures.is_empty() else 1)
		return
	_test_missions_valid()
	_test_intros()
	_test_briefing_layout()
	_test_flowfield()
	for i in Missions.count():
		_test_mission_runs(i)
	_test_pickups()
	_test_flower_to_mother()
	_test_retrieve()
	_test_commander_respawn()
	_test_survive_ends()
	_test_hold_quota()
	_test_hordes_spawn()
	_test_player_scale()
	_test_support_bar()
	_test_tutorial()
	_test_veteran_ease()
	_test_marsh()
	_test_convoy()
	_test_webs()
	_test_tank_orders()
	_test_tank_reach_caves()
	_test_sentinels()
	_test_sandbags()
	_test_crystal_altar()
	_test_temple_hordes()
	_test_temple_collapse()
	_test_loopback_tutorial()
	_test_tank_map_coverage()
	_test_landings()
	_test_archers()
	_test_demolish()
	_test_loopback_landing()
	_test_big_map()
	_test_sleeping_nests()
	_test_leash()
	_test_reactor()
	_test_progress_migration()
	_test_audio_buses()
	_test_continue_squad()
	_test_team_uniform()
	_test_hive_rage()
	_test_turret_ignores_nests()
	_test_area_secure()
	_test_turret_manned()
	_test_mother_mortar_and_brood()
	_test_cmd_input_roundtrip()
	_test_snapshot_roundtrip()
	_test_loopback_replica()
	_test_loopback_caves()
	_test_wall_events()
	_test_prediction()
	_test_room_client()
	_test_visuals()
	_test_effects_keep_sim()
	_test_i18n_keys()
	_test_input_assignments()
	_test_stuck_bug()
	_test_order_radius()
	if main.args.has("probe"):
		_run_probes()
	_test_stress()
	print("=== %d ok, %d falhas ===" % [passes, failures.size()])
	for f in failures:
		print("FALHA: ", f)
	get_tree().quit(0 if failures.is_empty() else 1)


## --probe (m3, m4, m5) ou --probe=m5; --probe-diff=facil|normal|dificil; --probe-seeds=3
func _run_probes() -> void:
	var ids: Array = ["m3", "m4", "m5"] if main.args.probe == "1" else String(main.args.probe).split(",")
	var dk: String = main.args.get("probe-diff", "normal")
	var np := int(main.args.get("probe-players", "1"))
	var kill_at := float(main.args.get("probe-kill-nests", "-1")) # destrói os ninhos neste segundo (fase sem ninhos)
	var seeds := int(main.args.get("probe-seeds", "1"))
	for id in ids:
		for k in seeds:
			_probe_defense(id, dk, 21 + k, np, kill_at)


func _main_args() -> Dictionary:
	var m = get_parent()
	return m.args if m != null and "args" in m else {}


func check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
	else:
		failures.append(msg)


func _new_world(i: int, players: int = 1, diff: String = "normal", seed_v: int = 7) -> World:
	var w := World.new()
	add_child(w)
	w.setup(i, diff, players, seed_v)
	return w


## Bot simples: anda até o inimigo mais próximo mantendo distância e atira sem parar.
func _bot(w: World) -> void:
	if w.frame % 12 == 0:
		w._flow_enemy() # o bot navega pelo campo de inimigos (jogadores reais não precisam)
	for c in w.commanders:
		if c.dead:
			continue
		var t = w.pick_target(c, 400.0)
		var dir := Vector2.ZERO
		if t != null:
			var to: Vector2 = t.position - c.position
			if to.length() > 200.0:
				dir = w.ff_enemy.dir_from(c.position)
			elif to.length() < 110.0:
				dir = -to.normalized()
			c.face = to.angle()
			c.in_strafe = true
		else:
			dir = w.ff_enemy.dir_from(c.position)
			c.in_strafe = false
		c.in_move = dir
		c.in_fire = true
		c.in_grenade = w.rng.randf() < 0.01


func _run(w: World, seconds: float, bot: bool = true) -> float:
	var frames := int(seconds * 60.0)
	var t0 := Time.get_ticks_usec()
	for f in frames:
		if bot:
			_bot(w)
		w.update(1.0 / 60.0)
		if w.outcome != "" and w.outcome_timer > 0.5:
			break
	return float(Time.get_ticks_usec() - t0) / 1000.0 / maxf(1.0, frames)


func _test_missions_valid() -> void:
	for i in Missions.count():
		var m := Missions.get_mission(i)
		var errs := Missions.validate(m)
		check(errs.is_empty(), "missão %s inválida: %s" % [m.id, str(errs)])


## Vídeos de intro (abertura e carregamento das missões): as missões da lista existem, o caminho é o esperado e,
## sem janela (testes, servidor), nenhum vídeo toca.
func _test_intros() -> void:
	for id in main.MISSION_INTROS:
		check(_idx(String(id)) >= 0, "intro de missão sem missão: %s" % id)
	check(IntroPlayer.path_for("m1") == "res://assets/video/intro_m1.ogv", "caminho do vídeo de intro")
	check(not main._intro_allowed(), "sem janela, nenhuma intro deveria tocar")
	check(L.t("INTRO_SKIP") != "INTRO_SKIP", "INTRO_SKIP sem texto")
	# splash do estúdio antes do menu; o filme de abertura só toca em CRÉDITOS
	check(ResourceLoader.exists(Splash.LOGO), "logo do estúdio (assets/ui/studio_logo.png)")
	check(IntroPlayer.has_video("game"), "filme de abertura (assets/video/intro_game.ogv)")
	check(L.t("SPLASH_BY").contains("<3"), "SPLASH_BY sem o coração")
	main.show_credits()
	check(main.screen == main.Screen.CREDITS, "CRÉDITOS: tela não abriu")
	var btns: Array = main.ui.find_children("*", "Button", true, false)
	check(btns.size() == main.CREDITS_LINKS.size() + 2, "CRÉDITOS: links + abertura + voltar (%d botões)" % btns.size())
	var watch: Button = btns[main.CREDITS_LINKS.size()]
	check(not watch.disabled, "CRÉDITOS: botão da abertura desligado")
	for link in main.CREDITS_LINKS:
		check(String(link[1]).begins_with("https://"), "CRÉDITOS: link sem https: %s" % link[1])
	main._clear_ui()
	main.screen = main.Screen.MENU


## Briefing e lobby cabem na tela (1280x720) em todos os idiomas, missões e números de jogadores: uma frase sem
## quebra de linha esticava o painel para fora. Cada missão tem a própria arte.
func _test_briefing_layout() -> void:
	var lang0: String = Game.language
	var idx0: int = Game.mission_index
	var players0: int = Game.players
	var smallest := 99
	for i in Missions.count():
		var art: String = main.mission_art_path(i)
		check(ResourceLoader.exists(art), "briefing sem arte: %s" % art)
	check(ResourceLoader.exists(main.mission_art_path(Missions.TUTORIAL_INDEX)), "lobby do treinamento sem arte")
	for lang in Game.LANGUAGES:
		Game.set_language(lang)
		for i in Missions.count():
			for n in [1, 4]:
				Game.mission_index = i
				Game.players = n
				main.show_briefing()
				var tag := "briefing %s %s %dP" % [lang, Missions.get_mission(i).id, n]
				var col: VBoxContainer = main.ui.find_children("*", "VBoxContainer", false, false)[0]
				var need := col.get_combined_minimum_size()
				check(need.x <= main.BRIEF_W + 0.5, "%s: %d px de largura" % [tag, need.x])
				check(need.y <= col.size.y + 0.5, "%s: %d px de altura (cabem %d)" % [tag, need.y, col.size.y])
				for l in main.ui.find_children("*", "Label", true, false):
					smallest = mini(smallest, (l as Label).get_theme_font_size("font_size"))
	print("  briefing: menor letra usada = %d px" % smallest)
	Game.set_language(lang0)
	Game.mission_index = idx0
	Game.players = players0
	main._clear_ui()
	main.screen = main.Screen.MENU


func _test_flowfield() -> void:
	var g := Grid.new()
	g.kind[g.idx(5, 5)] = Grid.ROCK
	var ff := FlowField.new(g, Grid.MODE_HUMAN)
	ff.compute([g.center(0, 0)])
	check(ff.at(g.center(0, 0)) == 0.0, "flowfield: fonte com custo 0")
	check(ff.at(g.center(5, 5)) == INF, "flowfield: rocha inalcançável")
	check(ff.dir_from(g.center(3, 3)).length() > 0.9, "flowfield: direção normalizada")


func _print_profile(w: World, label: String) -> void:
	var total := 0
	for k in w.profile:
		total += w.profile[k]
	var parts: Array = []
	var keys := w.profile.keys()
	keys.sort_custom(func(a, b): return w.profile[a] > w.profile[b])
	for k in keys:
		parts.append("%s %d%%" % [k, roundi(100.0 * w.profile[k] / maxf(1.0, total))])
	print("   perfil %s: %s" % [label, ", ".join(parts)])


func _test_mission_runs(i: int) -> void:
	var w := _new_world(i, 2)
	w.profiling = true
	var ms := _run(w, 45.0)
	_print_profile(w, "missão %d" % (i + 1))
	var s := w.summary()
	print("missão %d (%s): %.2f ms/frame · t=%.0fs bugs=%d ninhos=%d tropas=%d abates=%d resultado=%s" % [
		i + 1, w.mission.name, ms, s.time, s.bugs, s.nests, s.troops, s.stats.kills, s.outcome])
	check(s.stats.kills > 0 or s.outcome != "", "missão %d: nenhum abate em 45 s" % (i + 1))
	check(ms < 12.0, "missão %d: lenta demais (%.1f ms/frame)" % [i + 1, ms])
	w.queue_free()


func _test_pickups() -> void:
	for kind in ["reinforce", "airstrike", "robot", "flame", "plasma", "grenades"]:
		var w := _new_world(0)
		var c: Commander = w.commanders[0]
		var before := w.troops
		var g_before := c.grenades
		w.apply_pickup(kind, c)
		if kind == "grenades":
			check(c.grenades == mini(Bal.COMMANDER.max_grenades, g_before + Bal.PICKUPS.grenade_pack), "granadas não somaram")
		_run(w, 8.0)
		match kind:
			"reinforce":
				check(w.troops > before, "reforço: tropas não subiram (%d -> %d)" % [before, w.troops])
			"airstrike":
				check(w.troops > before, "ataque aéreo: soldados não desceram")
			"robot":
				check(w.stats.pickups == 1, "robô: pickup não contou")
			"flame", "plasma":
				check(c.weapon == kind or c.weapon == "mg", "arma %s não equipou" % kind)
		w.queue_free()


func _test_flower_to_mother() -> void:
	var w := _new_world(_idx("m2"))
	var f = null
	for fl in w.flowers:
		f = fl
		break
	check(f != null, "missão 2 sem flores")
	if f == null:
		return
	f.grow = 0.0
	var b := w.spawn_bug("bug", f.position + Vector2(4, 0), 0.0)
	var mothers_before := 0
	for x in w.bugs:
		if x.kind == "mother":
			mothers_before += 1
	w.update(1.0 / 60.0)
	var mothers := 0
	for x in w.bugs:
		if x.kind == "mother":
			mothers += 1
	check(mothers == mothers_before + 1, "flor não virou matriarca (%d -> %d)" % [mothers_before, mothers])
	w.queue_free()


func _test_retrieve() -> void:
	var w := _new_world(_idx("m6"))
	w.debug_kill_nests()
	w.update(1.0 / 60.0)
	check(w.crystal != null, "coração destruído não liberou cristal")
	if w.crystal == null:
		return
	var c: Commander = w.commanders[0]
	c.position = w.crystal.p
	c.invuln = 99.0
	w.update(1.0 / 60.0)
	check(w.crystal.carried, "comandante não pegou o cristal")
	c.position = w.extraction
	w.update(1.0 / 60.0)
	check(w.outcome == "victory", "extração não deu vitória (outcome=%s)" % w.outcome)
	w.queue_free()


func _test_commander_respawn() -> void:
	var w := _new_world(0)
	var c: Commander = w.commanders[0]
	var before := w.troops
	c.invuln = 0.0
	w.damage_human(c, 99.0)
	check(c.dead and w.troops == before - 1, "morte do comandante não custou 1 tropa")
	for i in int((Bal.TROOPS.commander_respawn + 0.5) * 60.0):
		w.update(1.0 / 60.0)
	check(not c.dead, "comandante não renasceu em 10 s")
	w.queue_free()


func _test_stress() -> void:
	var w := _new_world(0, 4)
	for i in 230:
		var b := w.spawn_bug("bug", Vector2(900 + (i % 15) * 18, 60 + (i / 15) * 34), 0.0)
		if b != null:
			b.hp = 9999.0 # vivos o teste inteiro: mede carga sustentada
			b.max_hp = 9999.0
	for i in 36:
		w.spawn_soldier(Vector2(200 + (i % 6) * 24, 200 + (i / 6) * 24), i % 4, 0.0)
	for c in w.commanders:
		c.god = true
	w.profiling = true
	var ms := _run(w, 6.0)
	_print_profile(w, "estresse")
	print("estresse: %d insetos, %d soldados: %.2f ms/frame" % [w.bugs.size(), w.soldiers.size(), ms])
	# 200 insetos amontoados sobre 4 comandantes imortais: pior caso artificial (o jogo real fica em 1–3 ms)
	check(ms < 20.0, "estresse: %.1f ms/frame (meta < 20)" % ms)
	w.queue_free()


func _idx(id: String) -> int:
	for i in Missions.count():
		if Missions.get_mission(i).id == id:
			return i
	return -1


func _god(w: World) -> void:
	for c in w.commanders:
		c.god = true


## Bug relatado: defesa com tudo limpo ficava com o relógio correndo sem fim.
func _test_survive_ends() -> void:
	var w := _new_world(_idx("m3"))
	_god(w)
	w.time = w.mission.objective.time - 0.01
	w.update(1.0 / 60.0)
	check(w.outcome == "victory", "defesa por tempo não terminou (outcome=%s)" % w.outcome)
	w.queue_free()


func _test_hold_quota() -> void:
	var w := _new_world(_idx("m4"))
	_god(w)
	w.update(1.0 / 60.0)
	check(w.outcome == "", "defesa por abates terminou cedo")
	w.stats.kills = int(w.mission.objective.kills * w.diff.spawn)
	w.update(1.0 / 60.0)
	check(w.outcome == "victory", "cota de abates não deu vitória")
	w.queue_free()


func _test_hordes_spawn() -> void:
	var w := _new_world(_idx("m3"))
	_god(w)
	var before := w.bugs.size()
	_run(w, float(w.settings.hordes.start) + 5.0, false)
	check(w.horde_count > 0, "nenhuma horda depois do início configurado")
	check(w.stats.kills + w.bugs.size() > before, "hordas não trouxeram aracnídeos")
	w.queue_free()


## Mais jogadores = enxame e matriarcas multiplicados; pressure da missão vale por dificuldade.
func _test_player_scale() -> void:
	var m5 := _idx("m5")
	var horde_n := {}
	for np in [1, 3]:
		var w := _new_world(m5, np, "normal", 5)
		check(is_equal_approx(w.crowd, 1.0 + Bal.PLAYER_SCALE.spawn * (np - 1)), "escala do enxame errada com %d jogadores" % np)
		check(w.mother_cap == roundi(Bal.MOTHER.max_alive * (1.0 + Bal.PLAYER_SCALE.mothers * (np - 1))), "limite de matriarcas errado")
		check(is_equal_approx(w.pressure, 1.3), "pressure de Soldado na M5 não aplicado")
		_god(w)
		_run(w, 80.0, false)
		horde_n[np] = w.horde_count
		w.queue_free()
	check(horde_n[3] > horde_n[1] * 2, "3 jogadores não trouxeram hordas bem maiores (%d × %d)" % [horde_n[3], horde_n[1]])
	var easy := _new_world(m5, 1, "facil", 5)
	check(is_equal_approx(easy.pressure, 1.0), "Recruta não deveria ter pressure na M5")
	easy.queue_free()
	var hard := _new_world(m5, 1, "dificil", 5)
	check(hard.pressure > 1.3, "Veterano deveria começar acima do Soldado na M5")
	hard.queue_free()


## Barra de apoio: gasta mérito, respeita recarga e falta de mérito, e chega pela entrada do jogador.
func _test_support_bar() -> void:
	var w := _new_world(_idx("m1"))
	_god(w)
	var c: Commander = w.commanders[0]
	w.merit = 1000
	var veh := w.vehicles.size()
	check(w.call_support(c, "squad"), "apoio 'squad' não foi chamado com mérito de sobra")
	check(w.merit == 1000 - int(Bal.SUPPORT.squad.cost), "mérito não foi descontado")
	check(w.vehicles.size() > veh or w.soldiers.size() > 0, "o esquadrão de apoio não veio")
	check(not w.call_support(c, "squad"), "apoio chamado de novo durante a recarga")
	check(w.support_state("squad") == "cooldown", "estado da recarga errado")
	_run(w, float(Bal.SUPPORT.squad.cooldown) + 0.5, false)
	check(w.support_state("squad") == "ok", "recarga não terminou")
	var g := c.grenades
	# pela entrada (CmdInput): o contador de apoio mudou → chama
	var prev := CmdInput.new()
	var cmd := prev.copy()
	cmd.support_set = Bal.SUPPORT.order.find("grenades")
	cmd.support_n = 1
	var back := CmdInput.decode(cmd.encode())
	check(back.support_set == cmd.support_set and back.support_n == 1, "apoio não sobrevive ao encode/decode")
	back.apply_to(c, prev)
	w.update(1.0 / 60.0)
	check(c.grenades == mini(Bal.COMMANDER.max_grenades, g + Bal.PICKUPS.grenade_pack), "granadas do apoio não chegaram")
	w.merit = 10
	check(not w.call_support(c, "airstrike"), "ataque aéreo chamado sem mérito")
	check(w.merit == 10, "mérito gasto num apoio recusado")
	w.queue_free()


## Treinamento: mapa válido, fora da lista de missões e o roteiro inteiro até a vitória, passo a passo.
func _test_tutorial() -> void:
	var tm := Missions.get_mission(Missions.TUTORIAL_INDEX)
	check(Missions.validate(tm).is_empty(), "treinamento: mapa inválido %s" % str(Missions.validate(tm)))
	check(not Missions.LIST.has(tm), "treinamento não pode estar na lista de missões (nem no lobby)")
	var w := _new_world(Missions.TUTORIAL_INDEX, 1, "facil")
	_god(w)
	var c: Commander = w.commanders[0]
	var tu := w.tutorial
	check(tu != null, "treinamento: mundo sem roteiro")
	if tu == null:
		w.queue_free()
		return
	_run(w, 0.2, false)
	check(tu.step == 0 and tu.target != Vector2.INF, "treinamento: primeiro passo sem marcador")
	_run(w, 2.0, false)
	check(tu.step == 0, "treinamento: passo avançou sem o jogador fazer nada")
	var guard := 0
	while not tu.finished and guard < Tutorial.STEPS.size() + 2:
		guard += 1
		var id := tu.step_id()
		var before := tu.step
		match id:
			"move", "squad", "flower":
				c.position = tu.target
			"shoot", "grenade", "final":
				_tut_kill_all(w)
			"follow":
				w.set_order(c, "seguir")
			"lead":
				c.position = tu.target
				for sd in w.soldiers:
					sd.position = tu.target + Vector2(20, 0)
			"attack":
				w.set_order(c, "atacar")
				_run(w, 0.1, false)
				check(w.bugs.size() >= 6, "treinamento: ATACAR não trouxe o grupo de insetos")
				_run(w, 0.6, false)
				_tut_kill_all(w)
			"drops":
				for pk in w.pickups.duplicate():
					c.position = pk.position
					_run(w, 0.05, false)
			"support":
				check(w.merit >= int(Bal.SUPPORT.squad.cost), "treinamento: mérito insuficiente para o apoio")
				w.call_support(c, "squad")
			"mother":
				c.position = w.lz
				_run(w, 1.2, false)
				var born := false
				for b in w.bugs:
					if b.kind == "mother":
						born = true
				check(born, "treinamento: a matriarca não nasceu da flor")
				for k in 4:
					_tut_kill_all(w)
					_run(w, 0.3, false)
			"relay":
				c.position = w.switches[0].position + Vector2(12, 0)
				_run(w, Bal.STRUCTURES.switch_time + 0.3, false)
		for k in 60:
			_run(w, 0.1, false)
			if tu.step != before or tu.finished:
				break
		check(tu.step != before or tu.finished, "treinamento: passo '%s' não terminou" % id)
		if tu.step == before and not tu.finished:
			break
	_run(w, 1.0, false)
	check(tu.finished and w.outcome == "victory", "treinamento: não terminou em vitória (passo %d, outcome '%s')" % [tu.step, w.outcome])
	w.queue_free()


## Brejo das Rainhas: 5 ninhos, 7 flores que abrem no dobro do tempo (bloom_rate 0.5), objetivo só os ninhos.
## Teias 'w': humanos não passam, insetos sim; tiro para e fere, chamas ×3, granada fere; tapa a visão dos
## soldados; settings.webs_regrow só volta sem humano perto; queda e volta chegam ao cliente.
func _test_webs() -> void:
	check(Grid.blocks_move(Grid.WEB, Grid.MODE_HUMAN) and not Grid.blocks_move(Grid.WEB, Grid.MODE_BUG), "teia: bloqueio errado")
	var sim := _new_world(_idx("md"), 1, "normal", 4)
	sim.present = false
	sim.recording = true
	var rep_world := _new_world(_idx("md"), 1, "normal", 4)
	var rep := Replica.new(rep_world)
	check(sim.webs.size() == 15, "teia: Grutas com %d teias (esperado 15)" % sim.webs.size())
	var cells: Array = sim.webs.keys()
	cells.sort()
	var a: int = -1
	for ci in cells: # teia com duas casas livres à esquerda (o tiro sai de lá)
		if sim.grid.kind[ci - 1] == Grid.GROUND and sim.grid.kind[ci - 2] == Grid.GROUND:
			a = ci
			break
	check(a >= 0, "teia: nenhuma com chão livre à esquerda")
	if a < 0:
		return
	var pa := sim.grid.center_i(a)
	# tiro de metralhadora para na teia e fere
	var hp0: float = sim.grid.hp[a]
	sim.projectiles.fire("mg", pa + Vector2(-60, 0), 0.0)
	for k in 10:
		sim.projectiles.tick(1.0 / 60.0)
	check(sim.grid.hp[a] < hp0 and sim.projectiles.list.is_empty(), "teia: a bala não parou nem feriu (%.1f)" % sim.grid.hp[a])
	var hp1: float = sim.grid.hp[a]
	sim.shot_web(pa, 1.0, true)
	check(absf(hp1 - sim.grid.hp[a] - Bal.WEB.flame_k) < 0.01, "teia: chamas não fizeram dano ×%.0f" % Bal.WEB.flame_k)
	# visão dos soldados
	check(not sim.grid.line_clear(pa + Vector2(-48, 0), pa + Vector2(48, 0), Grid.MODE_SHOT) or sim.grid.kind_at(pa + Vector2(48, 0)) == Grid.ROCK,
		"teia: soldados enxergam através da teia")
	# inseto atravessa
	var b := sim.spawn_bug("bug", pa, 0.0)
	check(b != null and not sim.grid.overlaps_blocked(b.position, b.r, Grid.MODE_BUG), "teia: inseto não fica dentro da teia")
	if b != null:
		sim.kill_enemy(b)
	# granada derruba
	sim.explode(pa, Bal.GRENADE.radius, Bal.GRENADE.damage, 1.0)
	sim.explode(pa, Bal.GRENADE.radius, Bal.GRENADE.damage, 1.0)
	check(sim.grid.kind[a] == Grid.GROUND and not sim.webs.has(a), "teia: duas granadas não derrubaram")
	# rede: queda chega ao cliente
	rep.push_snapshot(Snapshot.encode(sim))
	rep.push_events(sim.net_events.duplicate())
	sim.net_events.clear()
	rep.catch_up()
	check(rep_world.grid.kind[a] == Grid.GROUND and not rep_world.webs.has(a), "teia: queda não replicada")
	# volta a crescer só sem humano perto
	var c: Commander = sim.commanders[0]
	_god(sim)
	c.position = pa + Vector2(40, 0)
	for k in 60 * 47:
		c.position = pa + Vector2(40, 0)
		c.in_move = Vector2.ZERO
		sim.update(1.0 / 60.0)
	check(sim.grid.kind[a] == Grid.GROUND, "teia: cresceu com um humano do lado")
	for s in sim.soldiers.duplicate():
		sim.kill_human(s)
	for rb in sim.robots.duplicate():
		sim.kill_human(rb)
	c.position = sim.lz
	for k in 60 * 3:
		c.position = sim.lz
		sim.update(1.0 / 60.0)
	var far := true
	for h in sim.humans_alive():
		if h.position.distance_to(pa) < Bal.WEB.regrow_clear + 20.0:
			far = false
	check(far, "teia: teste mal montado (humano perto da teia)")
	check(sim.grid.kind[a] == Grid.WEB and sim.webs.has(a), "teia: não voltou a crescer (webs_regrow)")
	rep.push_snapshot(Snapshot.encode(sim))
	rep.push_events(sim.net_events.duplicate())
	rep.catch_up()
	check(rep_world.grid.kind[a] == Grid.WEB and rep_world.webs.has(a), "teia: a volta não chegou ao cliente")
	sim.queue_free()
	rep_world.queue_free()


## Tanque com dono e ordem: 'R' cria um por comandante; a ordem do dono o alcança e a do outro não; Seguir
## alcança o comandante; não passa em vão de 1 casa (segura e avisa); Defender segura a âncora; empurra teia.
func _test_tank_orders() -> void:
	# caminho do tanque só por trechos de 2 casas
	var g := Grid.new(10, 6, 32)
	for i in g.n:
		g.kind[i] = Grid.ROCK
	for x in 10:
		g.kind[g.idx(x, 1)] = Grid.GROUND
		g.kind[g.idx(x, 2)] = Grid.GROUND
	g.kind[g.idx(5, 1)] = Grid.ROCK # vão de 1 casa na coluna 5
	g.version += 1
	var a := g.center(1, 2)
	var b := g.center(8, 2)
	check(g.path_next(a, b, Grid.MODE_HUMAN) != Vector2.INF, "tanque: infantaria deveria achar o vão de 1 casa")
	check(g.path_next(a, b, Grid.MODE_TANK) == Vector2.INF, "tanque: achou caminho por um vão de 1 casa")
	g.kind[g.idx(5, 1)] = Grid.GROUND
	g.version += 1
	check(g.path_next(a, b, Grid.MODE_TANK) != Vector2.INF, "tanque: não achou o corredor de 2 casas")

	var w2 := _new_world(_idx("md"), 2)
	check(w2.robots.size() == 2 and w2.robots[0].pid == 0 and w2.robots[1].pid == 1 and w2.robots[0].order == "seguir",
		"tanque: 'R' com 2 jogadores deveria criar 2 tanques em Seguir")
	var c0: Commander = w2.commanders[0]
	var t0: Robot = w2.robots[0]
	var t1: Robot = w2.robots[1]
	c0.position = t0.position + Vector2(20, 0)
	w2.set_order(c0, "defender")
	check(t0.order == "defender" and t1.order == "seguir", "tanque: ordem do P1 alcançou o tanque do P2 (ou não o dele)")
	var snap := Snapshot.decode(Snapshot.encode(w2, {}))
	var e = snap.by_uid.get(t1.uid)
	check(e != null and e.pid == 1 and e.order == "seguir", "tanque: dono/ordem fora do snapshot")
	w2.queue_free()

	# Seguir em campo aberto (M1) e Defender
	var w := _new_world(_idx("m1"))
	_god(w)
	var c: Commander = w.commanders[0]
	for s in w.soldiers.duplicate():
		w.kill_human(s)
	var p0 := w.grid.center(4, 10)
	c.position = w.grid.center(14, 10)
	var tk := w.spawn_robot(p0, 0, "seguir")
	var d0 := tk.position.distance_to(c.position)
	for k in 60 * 5:
		c.position = w.grid.center(14, 10)
		c.in_move = Vector2.ZERO
		w.update(1.0 / 60.0)
	var d1 := tk.position.distance_to(c.position)
	check(d1 < d0 * 0.5 and d1 < Bal.TANK.follow_dist * 1.6, "tanque: Seguir não alcançou o comandante (%.0f -> %.0f px)" % [d0, d1])
	tk.set_order("defender")
	var anchor := tk.position
	for k in 60 * 4:
		c.position = w.grid.center(30, 3)
		w.update(1.0 / 60.0)
	check(tk.position.distance_to(anchor) < 24.0, "tanque: Defender saiu da âncora (%.0f px)" % tk.position.distance_to(anchor))
	# muro com vão de 1 casa entre o tanque e o comandante: segura e avisa
	var wx := 20
	for y in w.grid.rows:
		w.grid.kind[w.grid.idx(wx, y)] = Grid.ROCK if y != 10 else Grid.GROUND
	w.grid.version += 1
	tk.position = w.grid.center(16, 10)
	tk.set_order("seguir")
	for k in 60 * 6:
		c.position = w.grid.center(26, 10)
		w.update(1.0 / 60.0)
	check(tk.held and tk.position.x < wx * Bal.TILE, "tanque: não segurou diante do vão de 1 casa (held=%s x=%.0f)" % [tk.held, tk.position.x])
	# teia no caminho: empurra e derruba
	w.grid.kind[w.grid.idx(wx, 10)] = Grid.WEB
	w.grid.hp[w.grid.idx(wx, 10)] = Bal.WEB.hp
	w.grid.max_hp[w.grid.idx(wx, 10)] = Bal.WEB.hp
	for y in [9, 11]:
		w.grid.kind[w.grid.idx(wx, y)] = Grid.WEB # abre 3 casas de teia: o tanque cabe depois de derrubar
		w.grid.hp[w.grid.idx(wx, y)] = Bal.WEB.hp
		w.grid.max_hp[w.grid.idx(wx, y)] = Bal.WEB.hp
	w.grid.version += 1
	tk.held = false
	var broke := false
	for k in 60 * 12:
		c.position = w.grid.center(26, 10)
		w.update(1.0 / 60.0)
		if w.grid.kind[w.grid.idx(wx, 10)] != Grid.WEB or w.grid.kind[w.grid.idx(wx, 9)] != Grid.WEB or w.grid.kind[w.grid.idx(wx, 11)] != Grid.WEB:
			broke = true
			break
	check(broke, "tanque: não derrubou a teia que o bloqueava")
	w.queue_free()


## Sentinelas 'D': dormem; não são alvo de soldado em Normal (só em Atacar); acordam por proximidade (à vista),
## dano (dobrado dormindo), explosão e em cadeia; muro barra o cuspe; o alarme do altar acorda todas.
func _test_sentinels() -> void:
	var w := _new_world(_idx("me"))
	var sens := 0
	var all_asleep := true
	for bg in w.bugs:
		if bg.kind == "sentinel":
			sens += 1
			if bg.awake:
				all_asleep = false
	check(sens == 12 and all_asleep, "sentinela: Templo com %d (esperado 12, todas dormindo)" % sens)
	w.queue_free()
	# granada mata a sentinela dormindo (no Veterano também)
	var wv := _new_world(_idx("me"), 1, "dificil")
	var one: Bug = null
	for bg in wv.bugs:
		if bg.kind == "sentinel":
			one = bg
			break
	wv._rebuild_hashes()
	wv.explode(one.position, Bal.GRENADE.radius, Bal.GRENADE.damage, 1.0)
	check(one.dead, "sentinela: uma granada não matou a sentinela dormindo no Veterano (%.1f PV)" % one.hp)
	wv.queue_free()
	# campo aberto (M1), sem soldados: alvo, proximidade, cadeia, dano, muro e cuspe
	var w3 := _new_world(_idx("m1"))
	_god(w3)
	for s in w3.soldiers.duplicate():
		w3.kill_human(s)
	for bg in w3.bugs.duplicate():
		w3.kill_enemy(bg)
	var c3: Commander = w3.commanders[0]
	c3.position = w3.grid.center(3, 18)
	var sa := w3.spawn_bug("sentinel", w3.grid.center(10, 10), 0.0)
	var sb := w3.spawn_bug("sentinel", w3.grid.center(10, 13), 0.0) # 3 casas: cadeia (Bal.SENTINEL.wake_chain)
	var sd := w3.spawn_bug("sentinel", w3.grid.center(10, 15), 0.0) # 5 casas de sa, 2 de sb: acorda pela sb
	var sc := w3.spawn_bug("sentinel", w3.grid.center(30, 3), 0.0) # longe de tudo
	var sol := w3.spawn_soldier(w3.grid.center(16, 10), 0, 0.0) # 6 casas: não acorda ninguém
	w3._rebuild_hashes()
	check(w3.pick_target(sol, 400.0) == null, "sentinela: soldado em Normal mirou a sentinela dormindo")
	sol.order = "atacar"
	check(w3.pick_target(sol, 400.0) == sa, "sentinela: soldado em Atacar ignorou a sentinela")
	w3.kill_human(sol)
	for k in 20:
		w3.update(1.0 / 60.0)
	check(not sa.awake and not sb.awake, "sentinela: acordou com ninguém perto")
	c3.position = w3.grid.center(13, 10) # 3 casas, à vista
	for k in 12:
		c3.position = w3.grid.center(13, 10)
		w3.update(1.0 / 60.0)
	check(sa.awake, "sentinela: não acordou com o comandante a 3 casas")
	for k in 60:
		c3.position = w3.grid.center(13, 10)
		w3.update(1.0 / 60.0)
	check(sb.awake and sd.awake and not sc.awake, "sentinela: cadeia errada (vizinha %s, da vizinha %s, longe %s)" % [sb.awake, sd.awake, sc.awake])
	var hp0: float = sc.hp
	w3.damage_enemy(sc, 1.0)
	check(absf(hp0 - sc.hp - Bal.SENTINEL.sleep_damage) < 0.01 and sc.awake, "sentinela: dano dormindo não dobrou ou não acordou")
	# o cuspe da sentinela atravessa muro e rocha
	w3.grid.kind[w3.grid.idx(12, 10)] = Grid.WALL
	w3.grid.hp[w3.grid.idx(12, 10)] = 40.0
	w3.grid.kind[w3.grid.idx(12, 9)] = Grid.ROCK
	w3.grid.kind[w3.grid.idx(12, 11)] = Grid.ROCK
	c3.position = w3.grid.center(14, 10)
	w3._rebuild_hashes()
	check(sa._sentinel_target() == c3, "sentinela: não mirou através do muro")
	var past_wall := false
	for k in 60 * 3:
		c3.position = w3.grid.center(14, 10)
		w3.update(1.0 / 60.0)
		for pr in w3.projectiles.list:
			if pr.kind == "spit" and pr.p.x > 13 * Bal.TILE:
				past_wall = true
	check(past_wall, "sentinela: o cuspe não atravessou o muro")
	# rede: tipo e acordada no snapshot
	var snap := Snapshot.decode(Snapshot.encode(w3, {}))
	var e = snap.by_uid.get(sa.uid)
	check(e != null and e.t == Snapshot.T.SENTINEL and e.awake, "sentinela: tipo/acordada fora do snapshot")
	w3.queue_free()


## Sacos de areia: só com settings.sandbags; montar leva build_time parado (andar cancela); recusa com inseto perto;
## no máximo 9 casas por comandante; insetos roem; o cliente vê os sacos.
func _test_sandbags() -> void:
	var w0 := _new_world(_idx("m1"))
	check(w0.commanders[0].sandbag_kits == 0, "sacos: kits numa missão sem sacos")
	w0.queue_free()
	var sim := _new_world(_idx("me"), 1, "normal", 3)
	sim.present = false
	sim.recording = true
	var rep_world := _new_world(_idx("me"), 1, "normal", 3)
	var rep := Replica.new(rep_world)
	_god(sim)
	var c: Commander = sim.commanders[0]
	check(c.sandbag_kits == Bal.SANDBAG.start_kits, "sacos: começou com %d kits" % c.sandbag_kits)
	for s in sim.soldiers.duplicate():
		sim.kill_human(s)
	for rb in sim.robots.duplicate():
		sim.kill_human(rb)
	var spot := sim.grid.center(6, 9) # areia aberta perto da extração
	c.position = spot
	c.face = 0.0
	c.in_build = true
	sim.update(1.0 / 60.0)
	check(c.build_t > 0.0, "sacos: a montagem não começou")
	for k in 60 * 2:
		c.position = spot
		c.in_move = Vector2.ZERO
		sim.update(1.0 / 60.0)
	check(sim.alive_sandbags(0) == 3 and c.sandbag_kits == Bal.SANDBAG.start_kits - 1, "sacos: %d casas montadas, %d kits" % [sim.alive_sandbags(0), c.sandbag_kits])
	var one: int = sim.sandbag_cells.keys()[0]
	check(sim.grid.kind[one] == Grid.WALL and sim.walls.has(one) and sim.walls[one].sandbag, "sacos: casa não virou muro de sacos")
	rep.push_snapshot(Snapshot.encode(sim))
	rep.push_events(sim.net_events.duplicate())
	sim.net_events.clear()
	rep.catch_up()
	check(rep_world.walls.has(one) and rep_world.grid.kind[one] == Grid.WALL and rep_world.walls[one].sandbag, "sacos: cliente não viu os sacos")
	# andar cancela
	c.face = PI
	c.in_build = true
	sim.update(1.0 / 60.0)
	c.in_move = Vector2(0, 1)
	sim.update(1.0 / 60.0)
	check(c.build_t == 0.0, "sacos: andar não cancelou a montagem")
	c.in_move = Vector2.ZERO
	# inseto perto: recusa
	c.position = spot
	c.face = PI
	var bug := sim.spawn_bug("bug", spot + Vector2(-60, 20), 0.0)
	sim._rebuild_hashes()
	var kits := c.sandbag_kits
	c.in_build = true
	sim.update(1.0 / 60.0)
	check(c.build_t == 0.0 and c.sandbag_kits == kits, "sacos: montou com inseto perto")
	if bug != null:
		sim.kill_enemy(bug)
	# limite de casas por comandante
	for n in 4:
		c.sandbag_kits = 3
		c.position = sim.grid.center(4 + n * 4, 15)
		c.face = -PI / 2.0
		c.in_build = true
		sim.update(1.0 / 60.0)
		for k in 80:
			c.in_move = Vector2.ZERO
			sim.update(1.0 / 60.0)
	check(sim.alive_sandbags(0) <= Bal.SANDBAG.max_tiles, "sacos: %d casas vivas (máximo %d)" % [sim.alive_sandbags(0), Bal.SANDBAG.max_tiles])
	# inseto rói
	var hp0: float = sim.grid.hp[one] if sim.walls.has(one) else 0.0
	if sim.walls.has(one):
		sim.damage_wall(one, 999.0)
		check(not sim.sandbag_cells.has(one) and sim.grid.kind[one] == Grid.GROUND, "sacos: derrubado continua contado")
	check(hp0 <= Bal.SANDBAG.hp, "sacos: vida acima de %d" % Bal.SANDBAG.hp)
	# comando de rede leva o pedido
	var ci := CmdInput.new()
	ci.build_n = 5
	var back := CmdInput.decode(ci.encode())
	check(back.build_n == 5, "sacos: pedido fora do CmdInput")
	sim.queue_free()
	rep_world.queue_free()


## Cristal no altar 'K' (Templo): pegar soa o alarme (todas as sentinelas acordam), liga after_crystal (hordas mesmo
## sem ninhos, em ondas com calma), e a vitória pede a espera da nave na zona de 'E' (o relógio para fora dela).
func _test_crystal_altar() -> void:
	var w := _new_world(_idx("me"))
	_god(w)
	check(w.altar != null and w.crystal != null and w.altar.altar_full(), "altar: cristal não começou no altar")
	w.debug_kill_nests()
	for k in 30:
		w.update(1.0 / 60.0)
	check(w._hordes_active(), "altar: hordas paradas sem ninhos (hordes.always)")
	var c: Commander = w.commanders[0]
	c.position = w.crystal.p
	w.update(1.0 / 60.0)
	check(w.crystal.carried and w.crystal_taken_at >= 0.0 and not w.altar.altar_full(), "altar: cristal não foi pego")
	check(w._hordes_active(), "altar: hordas paradas depois do alarme")
	for k in 60 * 3:
		c.position = w.crystal.p if not w.crystal.carried else c.position
		w.update(1.0 / 60.0)
	var awake := 0
	var total := 0
	for bg in w.bugs:
		if bg.kind == "sentinel":
			total += 1
			if bg.awake:
				awake += 1
	check(total > 0 and awake == total, "altar: alarme acordou %d de %d sentinelas" % [awake, total])
	# ondas: calma depois de `on` segundos
	var wv: Dictionary = w.settings.hordes.after_crystal.waves
	var calm_seen := false
	for k in int(60 * (float(wv.on) + 2.0)):
		w.update(1.0 / 60.0)
		if w.waves_calm:
			calm_seen = true
			break
	check(calm_seen, "altar: as ondas não tiveram calma")
	# extração com espera
	c.position = w.extraction
	for k in 60 * 10:
		c.position = w.extraction
		w.update(1.0 / 60.0)
	var wait: float = w.settings.extraction_wait
	check(w.extract_left > 0.0 and absf(w.extract_left - (wait - 10.0)) < 1.0 and w.outcome == "", "altar: relógio da nave %.1f" % w.extract_left)
	var left := w.extract_left
	for k in 60 * 3:
		c.position = w.extraction + Vector2(0, -200)
		w.update(1.0 / 60.0)
	check(absf(w.extract_left - left) < 0.05, "altar: relógio correu com o portador fora da zona")
	for k in int(60 * (left + 3.0)):
		c.position = w.extraction
		w.update(1.0 / 60.0)
		if w.outcome != "":
			break
	check(w.outcome == "victory", "altar: não venceu depois da espera da nave (outcome '%s', %.1f s)" % [w.outcome, w.extract_left])
	w.queue_free()
	# Grutas: hordas pelas tocas (bordas quase todas de rocha) sempre acham lugar
	var wd := _new_world(_idx("md"))
	for c2 in wd.commanders:
		c2.position = wd.lz
	var found := 0
	for k in 20:
		if wd._edge_spawn_point("ns") != Vector2.INF:
			found += 1
	check(found == 20, "grutas: horda sem lugar nas tocas (%d/20)" % found)
	wd.queue_free()


## Grutas: o tanque chega a todo trecho de 2 casas do labirinto (caminho por blocos 2×2, sem enroscar nas quinas).
func _test_tank_reach_caves() -> void:
	var w := _new_world(_idx("md"), 1, "normal", 5)
	_god(w)
	w.settings.erase("hordes")
	w.settings.ambush = false
	for s in w.soldiers.duplicate():
		w.kill_human(s)
	w.debug_kill_nests()
	var tk: Robot = w.robots[0]
	var start := tk.position
	var g := w.grid
	g._refresh_blocks()
	var bc := g.cols - 1
	# blocos alcançáveis a partir do tanque (mesma regra do caminho)
	var seen := { g._nearest_block(start): true }
	var queue: Array = [g._nearest_block(start)]
	while not queue.is_empty():
		var i: int = queue.pop_front()
		for k in 4:
			var nx: int = i % bc + FlowField.DX[k]
			var ny: int = i / bc + FlowField.DY[k]
			if nx < 0 or ny < 0 or nx >= bc or ny >= g.rows - 1:
				continue
			var ni := ny * bc + nx
			if g._bfree[ni] == 1 and not seen.has(ni):
				seen[ni] = true
				queue.append(ni)
	var all: Array = seen.keys()
	all.sort()
	var fails: Array = []
	var tried := 0
	for j in range(0, all.size(), maxi(1, all.size() / 18)):
		var dest: Vector2 = g.block_center(all[j])
		tk.position = start
		tk.hp = tk.max_hp
		tk.set_order("defender")
		tk.anchor = dest
		var ok := false
		for f in 60 * 40:
			w.commanders[0].position = w.lz
			for b in w.bugs.duplicate():
				w.kill_enemy(b)
			w.update(1.0 / 60.0)
			if tk.dead:
				break
			if tk.position.distance_to(dest) < 20.0:
				ok = true
				break
		tried += 1
		if not ok:
			fails.append("%s (parou em %s)" % [str(g.cell_of(dest)), str(g.cell_of(tk.position))])
		if tk.dead:
			break
	print("tanque nas Grutas: %d destinos, %d falhas %s" % [tried, fails.size(), str(fails)])
	check(tried >= 10 and fails.is_empty(), "tanque não chegou a %d trechos das Grutas: %s" % [fails.size(), str(fails)])
	# SEGUIR: o comandante atravessa o labirinto pelos corredores largos e o tanque vai atrás
	var c: Commander = w.commanders[0]
	var follow_fails: Array = []
	for j in [all.size() / 3, all.size() / 2, all.size() - 1]:
		var goal: Vector2 = g.block_center(all[j])
		tk.position = start
		c.position = start + Vector2(40, 0)
		tk.set_order("seguir")
		for f in 60 * 60:
			var step := g.tank_path_next(c.position, goal)
			if step != Vector2.INF and c.position.distance_to(goal) > 8.0:
				c.position += (step - c.position).limit_length(Bal.COMMANDER.speed * 0.6 / 60.0)
			for b in w.bugs.duplicate():
				w.kill_enemy(b)
			w.update(1.0 / 60.0)
		if tk.position.distance_to(c.position) > Bal.TANK.follow_dist * 2.5 or tk.held:
			follow_fails.append("%s (tanque em %s, comandante em %s)" % [str(g.cell_of(goal)), str(g.cell_of(tk.position)), str(g.cell_of(c.position))])
	check(follow_fails.is_empty(), "tanque em SEGUIR ficou para trás nas Grutas: %s" % str(follow_fails))
	w.queue_free()


## Templo: hordas a missão toda (sem ninhos também), parte delas saindo das tocas em volta do cristal, matriarcas
## pelas laterais, e nenhuma horda nasce num bolsão da borda sem caminho até os humanos.
## Templo depois do alarme: pedras caem em quem ficou dentro, ferem embaixo, e sentinelas mortas brotam de novo
## longe dos humanos (e já acordadas).
func _test_temple_collapse() -> void:
	var w := _new_world(_idx("me"), 1, "normal", 12)
	_god(w)
	var c: Commander = w.commanders[0]
	c.position = w.crystal.p
	w.update(1.0 / 60.0)
	check(w.crystal.carried, "desabamento: cristal não foi pego")
	var rocks := 0
	for f in 60 * 6:
		w.update(1.0 / 60.0)
		for gr in w.projectiles.grenades:
			if gr.get("rock", false) and gr.t < 0.5 / 60.0: # acabou de cair do teto
				rocks += 1
				check(float(gr.b.x) >= 18.0 * Bal.TILE - float(Bal.COLLAPSE.scatter) - 1.0, "desabamento: pedra fora do templo")
	check(rocks >= 2, "desabamento: só %d pedras em 6 s com o comandante no templo" % rocks)
	# fora do templo, nada cai
	c.position = w.lz
	for f in 60 * 3:
		w.update(1.0 / 60.0)
	var late := 0
	for gr in w.projectiles.grenades:
		if gr.get("rock", false):
			late += 1
	check(late == 0, "desabamento: %d pedras caindo sem ninguém no templo" % late)
	# a pedra fere quem está embaixo
	var sd := w.spawn_soldier(w.lz + Vector2(40, 0), 0, 0.0)
	var hp0 := sd.hp
	w._rebuild_hashes()
	w.rock_impact(sd.position)
	check(sd.hp < hp0 or sd.dead, "desabamento: pedra não feriu o soldado embaixo")
	# sentinelas brotam de novo, acordadas, longe dos humanos
	var total := w.sentinel_cells.size()
	for b in w.bugs.duplicate():
		if b.kind == "sentinel":
			w.kill_enemy(b)
	for f in 60 * 30:
		c.position = w.lz
		w.update(1.0 / 60.0)
	var back := 0
	var asleep := 0
	for b in w.bugs:
		if b.kind == "sentinel" and not b.dead:
			back += 1
			if not b.awake and b.wake_t <= 0.0:
				asleep += 1
	print("templo: %d pedras em 6 s; %d de %d sentinelas brotaram em 30 s" % [rocks, back, total])
	check(back >= 2 and back <= total, "desabamento: %d sentinelas brotaram de novo em 30 s (de %d)" % [back, total])
	check(asleep == 0, "desabamento: sentinela brotou dormindo")
	w.queue_free()


## Tanque: em toda missão que não é defesa (as defesas fecham a base com portões de 1 casa), o caminho do tanque
## (blocos 2×2) liga a zona de pouso aos alvos que importam: coração, altar, extração e casamata.
func _test_tank_map_coverage() -> void:
	var bad: Array = []
	for i in Missions.count():
		var m := Missions.get_mission(i)
		if m.objective.type in ["survive", "hold"]:
			continue
		var w := _new_world(i, 1, "normal", 3)
		var map: Array = m.map
		for y in map.size():
			var row: String = map[y]
			for x in row.length():
				if "HKEQ".find(row[x]) < 0:
					continue
				var p := w.grid.center(x, y)
				if w.grid.tank_path_next(w.lz, p) == Vector2.INF:
					bad.append("%s %s(%d,%d)" % [m.id, row[x], x, y])
		w.queue_free()
	check(bad.is_empty(), "tanque não chega a alvos: %s" % [bad])


func _mf_world(seed_v: int = 5) -> World:
	var w := _new_world(_idx("mf"), 1, "normal", seed_v)
	_god(w)
	w.settings.hordes = w.settings.hordes.duplicate(true) # (os dicionários da missão são constantes)
	w.settings.hordes.start = 99999.0 # sem hordas: o teste mexe no resto
	w.settings.landings = w.settings.landings.duplicate(true)
	for n in w.nests.duplicate():
		if n.kind == "nest":
			w.kill_enemy(n)
	return w


## Desembarque: o grosso chega nas duas primeiras lanchas, o reforço sai da reserva do navio, o tanque desembarca
## para quem não tem, e a bandeira leva a chegada para o planalto (tropa caindo do céu).
func _test_landings() -> void:
	var w := _mf_world()
	w.settings.landings.interval = 2.0
	w.settings.landings.beach_interval = 2.0
	w.settings.landings.tank_every = 3.0
	var res0 := w.reserve
	var s0 := w.soldiers.size()
	check(w.diff.bug_hp == Bal.DIFFICULTY.dificil.bug_hp and w.troops == Bal.DIFFICULTY.normal.troops,
		"desembarque: insetos deviam ser do Veterano e as tropas do Soldado")
	var boats := 0
	for f in 60 * 5:
		for b in w.bugs.duplicate():
			if b.kind != "archer":
				w.kill_enemy(b)
		w.update(1.0 / 60.0)
		for v in w.vehicles:
			if v.kind == "boat" and v.phase == "in" and v.position.x < -50.0:
				boats += 1
	var first := int(w._landing_val("first"))
	check(w.soldiers.size() >= s0 + first + 3, "desembarque: %d soldados depois das lanchas (esperado >= %d)" % [w.soldiers.size(), s0 + first + 3])
	check(w.reserve == res0, "desembarque: com poleiro de pé, a lancha da praia não devia gastar o navio (%d de %d)" % [w.reserve, res0])
	# poleiros no chão: o reforço passa a sair do navio
	for n in w.nests.duplicate():
		if n.kind == "perch":
			w.kill_enemy(n)
	for f in 60 * 5:
		w.update(1.0 / 60.0)
	check(w.reserve < res0, "desembarque: sem poleiros, a reserva do navio não baixou (%d)" % w.reserve)
	var tanks := 0
	for rb in w.robots:
		if not rb.dead:
			tanks += 1
	check(tanks >= 1, "desembarque: nenhum tanque em campo")
	# mata o tanque: outra lancha traz um
	for rb in w.robots:
		rb.dead = true
	w.robots = []
	for f in 60 * 6:
		w.update(1.0 / 60.0)
	check(not w.robots.is_empty(), "desembarque: o tanque não voltou numa lancha")
	# bandeira: parado em cima até fincar
	var flag: Prop = null
	for sw in w.switches:
		if sw.kind == "flag":
			flag = sw
	check(flag != null, "desembarque: sem bandeira 'B'")
	var c: Commander = w.commanders[0]
	for f in 60 * 3:
		c.position = flag.position
		c.in_move = Vector2.ZERO
		w.update(1.0 / 60.0)
	check(w.beachhead == flag and w.lz == flag.position, "desembarque: bandeira não virou a cabeça de praia")
	for sd in w.soldiers.duplicate(): # abre vaga no campo (Bal.TROOPS.max_in_field)
		sd.dead = true
	w.soldiers = []
	w.landing_t = 0.05
	var near_flag := 0
	for f in 30:
		w.update(1.0 / 60.0)
	for sd in w.soldiers:
		if sd.drop_t > 0.0 and sd.position.distance_to(flag.position) < 80.0:
			near_flag += 1
	check(near_flag > 0, "desembarque: depois da bandeira a tropa não chegou no planalto")
	# reserva vazia: as lanchas param
	w.reserve = 0
	var n0 := w.soldiers.size()
	for f in 60 * 5:
		w.update(1.0 / 60.0)
	check(w.soldiers.size() <= n0, "desembarque: chegou tropa com o navio vazio")
	w.queue_free()


## Arqueira: só atira com linha livre (o ouriço bloqueia), bala faz metade, o poleiro repõe a morta e, caído, leva as
## arqueiras junto; a pressão da praia cai com os poleiros.
func _test_archers() -> void:
	var w := _mf_world()
	w.update(1.0 / 60.0) # poleiros armam no primeiro quadro
	var archers: Array = []
	for b in w.bugs:
		if b.kind == "archer":
			archers.append(b)
	check(archers.size() == w.perches_total * int(Bal.PERCH.archers), "arqueiras: %d para %d poleiros" % [archers.size(), w.perches_total])
	check(absf(w._beach_k() - float(Bal.LANDING.beach_high)) < 0.01, "arqueiras: pressão da praia não começou no máximo")
	var a: Bug = archers[0]
	check(Projectiles._cover_k(a, "bullet") == 0.5 and Projectiles._cover_k(a, "shell") == 1.0, "arqueiras: cobertura errada")
	# linha de tiro: um ouriço no meio bloqueia
	var wall_p := Vector2.INF
	for wi in w.walls.keys():
		var wp: Vector2 = w.grid.center_i(int(wi))
		if wp.distance_to(a.position) < 300.0 and wp.x < a.position.x:
			wall_p = wp
			break
	var sd := w.spawn_soldier(w.lz, 0, 0.0)
	if wall_p != Vector2.INF:
		sd.position = a.position + (wall_p - a.position) * 1.5
		check(not a._archer_sees(sd), "arqueiras: viu através do ouriço")
	sd.position = a.position + Vector2(-120, 0)
	if w.grid.line_clear(a.position, sd.position, Grid.MODE_SPIT):
		check(a._archer_sees(sd), "arqueiras: não viu um soldado à vista")
	# atira: cuspe saindo das arqueiras
	var spits := 0
	for f in 60 * 4:
		var c: Commander = w.commanders[0]
		c.position = Vector2(14.0 * Bal.TILE, 9.5 * Bal.TILE) # na faixa da morte
		w.update(1.0 / 60.0)
		for b in w.bugs:
			if b.kind == "archer" and b.attacking > 0.14: # acabou de cuspir
				spits += 1
	check(spits >= 3, "arqueiras: só %d cuspes em 4 s com o comandante na faixa da morte" % spits)
	# poleiro repõe a arqueira morta
	var pe: Nest = a.perch
	w.kill_enemy(a)
	for f in 60 * int(float(Bal.PERCH.regrow) + 2.0):
		w.update(1.0 / 60.0)
	var alive := 0
	for x in pe.archers:
		if Unit.ok(x):
			alive += 1
	check(alive == int(Bal.PERCH.archers), "arqueiras: o poleiro não repôs (%d)" % alive)
	# poleiro caído leva as arqueiras e alivia a praia
	var mine: Array = pe.archers.duplicate()
	w.kill_enemy(pe)
	var left := 0
	for x in mine:
		if Unit.ok(x):
			left += 1
	check(left == 0, "arqueiras: sobreviveram ao poleiro")
	check(w._beach_k() < float(Bal.LANDING.beach_high), "arqueiras: a pressão da praia não caiu")
	for n in w.nests.duplicate():
		if n.kind == "perch":
			w.kill_enemy(n)
	check(absf(w._beach_k() - float(Bal.LANDING.beach_low)) < 0.01, "arqueiras: sem poleiros, a pressão devia ser a mínima")
	w.queue_free()


## Casamata: bala quase não fere, explosivo fere; caída, vitória.
func _test_demolish() -> void:
	var w := _mf_world()
	var bk: Nest = null
	for n in w.nests:
		if n.kind == "bunker":
			bk = n
	check(bk != null, "casamata: não existe")
	var hp0 := bk.hp
	w.damage_enemy(bk, 10.0 * Projectiles._cover_k(bk, "bullet"))
	check(absf(hp0 - bk.hp - 1.0) < 0.01, "casamata: bala devia fazer 10%")
	w.explode(bk.position, Bal.GRENADE.radius, Bal.GRENADE.damage, 1.0)
	check(bk.hp < hp0 - 5.0, "casamata: granada não feriu")
	check(w._objective_update() == "", "casamata: vitória antes da hora")
	w.kill_enemy(bk)
	check(w._objective_update() == "done", "casamata: caiu e a missão não terminou")
	w.queue_free()


## Mapa com rolagem: o mundo sai do tamanho do mapa (80×40 no Cristal do Reator), maior que a tela.
func _test_big_map() -> void:
	var w := _new_world(_idx("mg"), 1, "normal", 5)
	check(w.grid.cols == 80 and w.grid.rows == 40 and w.map_w == 2560.0 and w.map_h == 1280.0,
		"mapa grande: grade %dx%d, mundo %.0fx%.0f" % [w.grid.cols, w.grid.rows, w.map_w, w.map_h])
	check(w.bug_hash != null and w.generator != null and w.crystal != null, "mapa grande: faltou reator ou cristal")
	# a névoa: só a base começa vista; o canto do cristal não
	check(w.cell_seen(w.generator.position) and not w.cell_seen(w.crystal.p), "mapa grande: névoa inicial errada")
	w.queue_free()


## Zona dormindo: ninho em casa que ninguém viu não solta inseto; visto, acorda.
func _test_sleeping_nests() -> void:
	var w := _new_world(_idx("mg"), 1, "normal", 6)
	_god(w)
	w.settings.hordes = w.settings.hordes.duplicate(true)
	w.settings.hordes.start = 99999.0
	for f in 60 * 15:
		w.update(1.0 / 60.0)
	check(w.bugs.size() <= 4, "zona dormindo: %d insetos com todos os ninhos no escuro" % w.bugs.size())
	var nest: Nest = null
	for n in w.nests:
		if n.kind == "nest":
			nest = n
			break
	var c: Commander = w.commanders[0]
	for f in 60 * 20:
		c.position = nest.position + Vector2(-90, 0)
		w.update(1.0 / 60.0)
	check(w.cell_seen(nest.position), "zona dormindo: o ninho não foi visto com o comandante do lado")
	# (o tanque segue o comandante e mata os filhotes: conta quem nasceu, vivo ou morto)
	check(w.bugs.size() + w.stats.kills > 4, "zona dormindo: o ninho visto não acordou (%d insetos)" % w.bugs.size())
	w.queue_free()


## Trava do co-op local: com a trava ligada, o comandante não sai do retângulo da tela.
func _test_leash() -> void:
	var w := _new_world(_idx("mg"), 2, "normal", 7)
	_god(w)
	var c: Commander = w.commanders[0]
	w.leash = Rect2(c.position - Vector2(60, 60), Vector2(120, 120))
	for f in 60 * 2:
		c.in_move = Vector2.RIGHT
		w.update(1.0 / 60.0)
	check(c.position.x <= w.leash.end.x + 0.5, "trava: o comandante saiu da tela (x %.0f > %.0f)" % [c.position.x, w.leash.end.x])
	w.leash = Rect2()
	var x0 := c.position.x
	for f in 30:
		c.in_move = Vector2.RIGHT
		w.update(1.0 / 60.0)
	check(c.position.x > x0 + 20.0 or w.grid.overlaps_blocked(c.position + Vector2(12, 0), c.r, Grid.MODE_HUMAN),
		"trava: sem trava o comandante devia andar")
	w.queue_free()


## Reator: pegar o cristal, entregar ao lado do reator liga a contagem e o cerco; contagem no fim = vitória;
## reator destruído = derrota.
func _test_reactor() -> void:
	var w := _new_world(_idx("mg"), 1, "normal", 8)
	_god(w)
	var c: Commander = w.commanders[0]
	c.position = w.crystal.p
	w.update(1.0 / 60.0)
	check(w.crystal.carried, "reator: cristal não foi pego")
	check(w.objective_parts()[0] == "OBJ_REACTOR_CARRY", "reator: objetivo devia pedir para levar o cristal")
	c.position = w.generator.position + Vector2(30, 0)
	w.update(1.0 / 60.0)
	check(w.crystal.get("placed", false) and not w.crystal.carried and w.siege_at >= 0.0 and absf(w.reactor_t - 120.0) < 0.1,
		"reator: entrega não ligou a contagem (t=%.1f)" % w.reactor_t)
	# o cristal entregue não sai mais
	c.position = w.crystal.p
	w.update(1.0 / 60.0)
	check(not w.crystal.carried, "reator: deu para pegar o cristal de volta")
	# cerco: hordas chegando
	var n0 := w.horde_count
	for f in 60 * 12:
		w.update(1.0 / 60.0)
	check(w.horde_count - n0 >= 6, "reator: só %d hordas em 12 s de cerco" % (w.horde_count - n0))
	w.reactor_t = 0.05
	for f in 10:
		w.update(1.0 / 60.0)
	check(w.outcome == "victory", "reator: contagem acabou sem vitória (%s)" % w.outcome)
	w.queue_free()
	var w2 := _new_world(_idx("mg"), 1, "normal", 9)
	_god(w2)
	w2.generator.hp = 0.0
	w2.generator.dead = true
	for f in 5:
		w2.update(1.0 / 60.0)
	check(w2.outcome == "defeat" and w2.outcome_reason == "END_REACTOR_LOST", "reator: reator caído não deu derrota (%s %s)" % [w2.outcome, w2.outcome_reason])
	w2.queue_free()
	# rede: a contagem vai no snapshot
	var w3 := _new_world(_idx("mg"), 1, "normal", 10)
	w3.reactor_t = 87.3
	var dec := Snapshot.decode(Snapshot.encode(w3))
	check(absf(float(dec.reactor) - 87.3) < 0.11, "reator: contagem não passou pelo snapshot")
	w3.queue_free()


func _test_temple_hordes() -> void:
	var w := _new_world(_idx("me"), 1, "normal", 8)
	_god(w)
	w.debug_kill_nests()
	w.settings.max_flowers = 0 # matriarcas só das ondas pelas laterais (as das flores ocupariam o limite)
	for fl in w.flowers:
		fl.dead = true
	var spots: Array = []
	for sp in w.settings.hordes.spots:
		spots.append(w.grid.center(int(sp[0]), int(sp[1])))
	var seen := {}
	var from_spot := 0
	var mother_waves := 0
	var stranded := 0
	for f in 60 * 80:
		w.commanders[0].position = w.lz
		for b in w.bugs.duplicate(): # sem insetos acumulando (as matriarcas também saem, liberando vaga)
			if b.kind != "sentinel":
				w.kill_enemy(b)
		w.update(1.0 / 60.0)
		for a in w.ambushes:
			var key := "%d_%d_%d" % [roundi(a.p.x), roundi(a.p.y), a.n]
			if seen.has(key) or a.done:
				continue
			seen[key] = true
			for sp in spots:
				if sp.distance_to(a.p) < 2.0:
					from_spot += 1
			if a.get("mother", false):
				mother_waves += 1
			var c := w.grid.cell_of(a.p)
			if w.ff_bug.dist[w.grid.idx(c.x, c.y)] == INF:
				stranded += 1
	print("templo: %d hordas em 80 s, %d das tocas do cristal, %d com matriarca, %d sem caminho" % [seen.size(), from_spot, mother_waves, stranded])
	check(seen.size() >= 10, "templo: poucas hordas sem ninhos (%d em 80 s)" % seen.size())
	check(from_spot > 0, "templo: nenhuma horda saiu das tocas do cristal")
	check(mother_waves > 0, "templo: nenhuma matriarca pelas laterais")
	check(stranded == 0, "templo: %d hordas nasceram sem caminho até os humanos" % stranded)
	w.queue_free()


func _test_marsh() -> void:
	var w := _new_world(_idx("ma"))
	check(w.nests.size() == 5 and w.flowers.size() == 7, "brejo: %d ninhos, %d flores" % [w.nests.size(), w.flowers.size()])
	var slow := true
	for f in w.flowers:
		if f.grow < Bal.FLOWER.initial_bloom * 0.8 / 0.5 - 0.01:
			slow = false
	check(slow, "brejo: flores abrindo no ritmo normal (bloom_rate ignorado)")
	w.debug_kill_nests()
	w.update(1.0 / 60.0)
	check(w.outcome == "victory", "brejo: sem ninhos deveria vencer mesmo com insetos vivos (outcome '%s')" % w.outcome)
	w.queue_free()


## Travessia Rubra (escort): estrada G→E, anda só com escolta, para diante de barricada e a empurra,
## explosões quebram muros só nesta missão, posição do gerador vai no snapshot e chegar a E vence.
func _test_convoy() -> void:
	var m := Missions.get_mission(_idx("mb"))
	var road := Missions.road_path(m.map)
	check(road.size() > 20, "comboio: estrada curta demais (%d)" % road.size())
	var w := _new_world(_idx("mb"))
	_god(w)
	var g := w.generator
	var c: Commander = w.commanders[0]
	check(g != null and w.convoy_path.size() == road.size(), "comboio: gerador ou estrada faltando")
	if g == null:
		w.queue_free()
		return
	for s in w.soldiers.duplicate():
		w.kill_human(s)
	w.troops = 40
	# sem escolta: parado
	c.position = Vector2(40, 600)
	var p0 := g.position
	_run(w, 1.0, false)
	check(g.position == p0 and w.convoy_state == "no_escort", "comboio andou sem escolta (%s)" % w.convoy_state)
	# com escolta: anda
	for k in 120:
		c.position = g.position + Vector2(0, 40)
		w.update(1.0 / 60.0)
	check(g.position.distance_to(p0) > 30.0, "comboio não andou com escolta")
	var prog := w.convoy_progress()
	check(prog > 0.0 and prog < 1.0, "comboio: progresso %.2f" % prog)
	# barricada: leva até a casa antes do primeiro '='
	var wi := -1
	for i in road.size():
		if w.grid.kind[w.grid.idx(road[i].x, road[i].y)] == Grid.WALL:
			wi = i
			break
	check(wi > 0, "comboio: estrada sem barricada")
	if wi > 0:
		w.convoy_i = wi
		g.position = w.convoy_path[wi - 1]
		var wc: Vector2i = road[wi]
		var widx := w.grid.idx(wc.x, wc.y)
		var hp0: float = w.grid.hp[widx]
		for k in 60:
			c.position = g.position + Vector2(0, 40)
			w.update(1.0 / 60.0)
		check(w.convoy_state == "wall" and w.grid.hp[widx] < hp0, "comboio não empurrou a barricada (%s)" % w.convoy_state)
		check(g.position.distance_to(w.convoy_path[wi - 1]) < 1.0, "comboio atravessou a barricada")
		# granada derruba (explosives_break_walls)
		var hp1: float = w.grid.hp[widx]
		w.explode(w.grid.center(wc.x, wc.y), Bal.GRENADE.radius, Bal.GRENADE.damage, 1.0)
		check(w.grid.hp[widx] < hp1 - Bal.GRENADE.damage, "granada não feriu a barricada do comboio")
	# rede: posição do gerador no snapshot
	var snap := Snapshot.decode(Snapshot.encode(w, {}))
	check(snap.gen != null and snap.gen.p.distance_to(g.position) <= 0.5, "snapshot sem a posição do comboio")
	# chegada
	w.convoy_i = road.size() - 1
	g.position = w.convoy_path[road.size() - 2]
	for k in 200:
		c.position = g.position + Vector2(0, 40)
		w.update(1.0 / 60.0)
		if w.outcome != "":
			break
	check(w.outcome == "victory", "comboio chegou e a missão não terminou (outcome '%s', %s)" % [w.outcome, w.convoy_state])
	w.queue_free()
	# em outra missão as explosões não ferem muros (a muralha do jogador)
	var w3 := _new_world(_idx("m3"))
	var any_wall: int = w3.walls.keys()[0]
	var cx := any_wall % w3.grid.cols
	var cy := any_wall / w3.grid.cols
	var hp3: float = w3.grid.hp[any_wall]
	w3.explode(w3.grid.center(cx, cy), Bal.GRENADE.radius, Bal.GRENADE.damage, 1.0)
	check(w3.grid.hp[any_wall] == hp3, "explosão feriu muro numa missão sem explosives_break_walls")
	w3.queue_free()


## Progresso salvo por id; saves antigos (índice na ordem de 6 missões) são convertidos e as missões novas abrem
## para quem já passou da anterior.
func _test_progress_migration() -> void:
	var keep_c: Dictionary = Game.completed.duplicate()
	var keep_u: Dictionary = Game.unlocked_ids.duplicate()
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "completed", { 0: true, 1: true, 2: true }) # m1, m2, m3 no formato antigo
	cfg.set_value("progress", "unlocked", 4)
	Game.load_progress(cfg)
	check(Game.is_completed(_idx("m3")) and not Game.is_completed(_idx("ma")), "migração: concluídas erradas")
	check(Game.is_unlocked(_idx("ma")) and Game.is_unlocked(_idx("mb")) and Game.is_unlocked(_idx("m4")),
		"migração: missões novas ou já liberadas ficaram trancadas")
	check(not Game.is_unlocked(_idx("m5")), "migração: missão 5 não deveria estar liberada")
	Game.completed = {}
	Game.unlocked_ids = {}
	check(Game.is_unlocked(0) and not Game.is_unlocked(1), "progresso novo: só a primeira liberada")
	Game.completed = keep_c
	Game.unlocked_ids = keep_u


## Veterano 15% mais leve nas missões 4–6 (settings.ease); as outras e os outros níveis ficam como estão.
func _test_veteran_ease() -> void:
	var base: float = Bal.DIFFICULTY.dificil.spawn
	for id in ["m4", "m5", "m6"]:
		var w := _new_world(_idx(id), 1, "dificil")
		check(is_equal_approx(float(w.diff.spawn), base * 0.85), "%s: Veterano sem o alívio de 15%%" % id)
		w.queue_free()
	var w1 := _new_world(_idx("m1"), 1, "dificil")
	check(is_equal_approx(float(w1.diff.spawn), base), "m1: Veterano não deveria mudar")
	w1.queue_free()
	var w4 := _new_world(_idx("m4"), 1, "normal")
	check(is_equal_approx(float(w4.diff.spawn), float(Bal.DIFFICULTY.normal.spawn)), "m4: Soldado não deveria mudar")
	w4.queue_free()
	check(is_equal_approx(float(Bal.DIFFICULTY.dificil.spawn), base), "o alívio alterou a tabela de dificuldades")


## Canais de áudio criados e volumes aplicados (0 = mudo).
func _test_audio_buses() -> void:
	for b in ["Music", "SFX", "UI"]:
		check(AudioServer.get_bus_index(b) >= 0, "canal de áudio '%s' não existe" % b)
	var old: float = Game.volume.sfx
	Game.volume.sfx = 0.0
	Sfx.apply_volumes()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "volume 0 não emudece os efeitos")
	Game.volume.sfx = old
	Sfx.apply_volumes()
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "efeitos continuam mudos")
	check(Sfx._music != null and Sfx._music.stream != null, "música do menu não carregou")
	if Sfx._music != null and Sfx._music.stream is AudioStreamWAV:
		check((Sfx._music.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "música do menu sem loop")


func _tut_kill_all(w: World) -> void:
	for n in w.nests.duplicate():
		if not n.dead:
			w.kill_enemy(n)
	for b in w.bugs.duplicate():
		if not b.dead:
			w.kill_enemy(b)


## Continuar depois da derrota traz um esquadrão junto de cada comandante.
func _test_continue_squad() -> void:
	var w := _new_world(_idx("m1"), 2)
	for s in w.soldiers:
		w.kill_human(s)
	for c in w.commanders:
		w.kill_human(c)
	w.troops = 0
	_run(w, 1.0, false)
	check(w.outcome == "defeat", "sem tropas e sem comandantes deveria perder")
	w.continue_after_defeat(Bal.DIFFICULTY.normal.troops)
	check(w.outcome == "", "continuar não limpou o resultado")
	for c in w.commanders:
		check(not c.dead, "comandante não voltou no continuar")
		var near := 0
		for s in w.soldiers:
			if s.pid == c.pid and s.position.distance_to(c.position) < 80.0:
				near += 1
		check(near >= int(Bal.SUPPORT.continue_squad), "esquadrão de apoio não pousou junto do P%d (%d)" % [c.pid + 1, near])
	_run(w, 2.0, false)
	check(w.outcome == "", "perdeu de novo logo depois de continuar")
	w.queue_free()


## Uniforme do comandante na cor do jogador: a máscara pega o tecido e não a pele/arma; cada P# tem a sua cor.
func _test_team_uniform() -> void:
	var m: Image = Art.uniform_mask("soldier").get_image()
	var src := Art.image("soldier")
	var on := 0
	var skin_on := 0
	for y in m.get_height():
		for x in m.get_width():
			if m.get_pixel(x, y).r > 0.5:
				on += 1
				var c := src.get_pixel(x, y)
				if c.h * 360.0 < 40.0:
					skin_on += 1
	check(on > m.get_width() * m.get_height() / 20, "máscara do uniforme quase vazia (%d px)" % on)
	check(skin_on == 0, "máscara do uniforme pegou pele/cabelo (%d px)" % skin_on)
	var w := _new_world(_idx("m1"), 2)
	var a: ShaderMaterial = w.commanders[0].visual.material
	var b: ShaderMaterial = w.commanders[1].visual.material
	check(a != null and b != null and a.get_shader_parameter("team") != b.get_shader_parameter("team"), "P1 e P2 sem cores próprias no uniforme")
	w.queue_free()


## Posto Avançado Eco: sem ninhos, a colmeia se enfurece e as hordas viram fluxo contínuo por todas as bordas.
func _test_hive_rage() -> void:
	var counts := []
	for kill in [false, true]:
		var w := _new_world(_idx("m3"), 1, "normal", 9)
		_god(w)
		_run(w, 45.0, false)
		if kill:
			w.debug_kill_nests()
		var h0 := w.horde_count
		_run(w, 40.0, false)
		counts.append(w.horde_count - h0)
		if kill:
			check(w.rage_at > 0.0, "colmeia não se enfureceu sem ninhos")
			check(w.outcome != "victory", "defesa não pode ser vencida só por destruir os ninhos")
		w.queue_free()
	check(counts[1] >= counts[0] * 4, "sem ninhos as hordas deveriam ser contínuas (%d contra %d)" % [counts[1], counts[0]])


## Metralhadora de ponto não mira ninho (na Linha de Trincheiras ela limpava os ninhos sozinha).
func _test_turret_ignores_nests() -> void:
	var w := _new_world(_idx("m4"))
	for b in w.bugs:
		b.dead = true
	w._compact()
	var tu: Prop = w.turrets[0]
	var n: Nest = w.nests[0]
	n.position = tu.position + Vector2(0, -120)
	w._rebuild_hashes()
	check(w.pick_target(tu, Bal.WEAPONS.turret.reach, false) == null, "metralhadora mirou um ninho")
	check(w.pick_target(tu, Bal.WEAPONS.turret.reach) == n, "soldado deveria poder mirar o ninho")
	w.queue_free()


func _test_area_secure() -> void:
	var w := _new_world(_idx("m3"))
	_god(w)
	w.settings.erase("hordes")
	w.debug_kill_nests()
	for b in w.bugs:
		w.kill_enemy(b)
	_run(w, 4.0, false)
	check(w.outcome == "victory", "defesa sem inimigos e sem hordas não terminou (área segura)")
	w.queue_free()


func _test_turret_manned() -> void:
	var w := _new_world(_idx("m4"))
	_god(w)
	var manned := false
	for f in 300:
		w.update(1.0 / 60.0)
		for tu in w.turrets:
			if tu.operator != null:
				manned = true
		if manned:
			break
	check(not w.turrets.is_empty(), "missão de trincheiras sem metralhadoras")
	check(manned, "nenhum soldado assumiu uma metralhadora de ponto em 5 s")
	w.queue_free()


func _test_mother_mortar_and_brood() -> void:
	var w := _new_world(0)
	_god(w)
	var c: Commander = w.commanders[0]
	var m := w.spawn_bug("mother", c.position + Vector2(0, 250), 0.0)
	m.mortar_cd = 0.1
	var saw_pool := false
	for f in 240:
		w.update(1.0 / 60.0)
		if not w.hazards.is_empty():
			saw_pool = true
			break
	check(saw_pool, "matriarca não lançou morteiro de ácido em 4 s")
	var larvae_before := 0
	for b in w.bugs:
		if b.kind == "larva":
			larvae_before += 1
	if not m.dead:
		w.damage_enemy(m, m.max_hp * 0.4)
		var larvae := 0
		for b in w.bugs:
			if b.kind == "larva":
				larvae += 1
		check(larvae >= larvae_before + Bal.MOTHER.brood_burst, "matriarca ferida não soltou ninhada")
	w.queue_free()


## Sonda de balanceamento (só com --probe): bots que defendem o gerador (--probe-players=N, padrão 1).
## Sonda das fases de cristal (retrieve): um bot vai ao coração/altar com o pelotão e o tanque em SEGUIR, pega o
## cristal e volta à extração (lá monta sacos de areia nas calmarias). Imprime a linha do tempo.
## -- --test --probe-retrieve=md,me --probe-diff=dificil --probe-seeds=2
func _probe_retrieve(id: String, dk: String, seed_v: int, players: int = 1) -> void:
	var w := _new_world(_idx(id), players, dk, seed_v)
	var nav := FlowField.new(w.grid, Grid.MODE_HUMAN)
	for c: Commander in w.commanders:
		w.set_order(c, "seguir")
	var frames := 60 * 600
	var last_print := -99.0
	var face_k := 0
	for f in frames:
		var goal := w.extraction
		if w.crystal == null:
			for n in w.nests:
				if n.kind == "heart" and not n.dead:
					goal = n.position
		elif not w.crystal.carried:
			goal = w.crystal.p
		if f % 20 == 0:
			nav.compute([goal])
		for c: Commander in w.commanders:
			if c.dead:
				continue
			var my_goal := goal
			if w.crystal != null and w.crystal.carried and w.crystal.carrier != c and w.crystal.carrier != null:
				my_goal = w.crystal.carrier.position
			var dist := c.position.distance_to(my_goal)
			var dir := nav.dir_from(c.position) if dist > 40.0 else (my_goal - c.position).normalized() if dist > 6.0 else Vector2.ZERO
			if my_goal != goal:
				dir = (my_goal - c.position).normalized() if dist > 70.0 else Vector2.ZERO
			var stop_at := 50.0 if float(w.settings.get("extraction_wait", 0.0)) > 0.0 else 12.0
			var near_goal: bool = w.crystal != null and w.crystal.carried and c.position.distance_to(w.extraction) < stop_at
			if near_goal:
				dir = Vector2.ZERO
			# espera o pelotão (quem corre sozinho morre sozinho)
			var with_me := 0
			var squad := 0
			for s in w.soldiers:
				if not s.dead and s.pid == c.pid:
					squad += 1
					if s.position.distance_to(c.position) < 150.0:
						with_me += 1
			if with_me < mini(3, squad) and not c.carrying and f % 240 < 150:
				dir = Vector2.ZERO
			c.in_move = dir
			# barra de apoio: reforço com o pelotão pequeno, tanque quando o seu caiu, granadas no templo
			var my_tank := false
			for rb in w.robots:
				if rb.pid == c.pid and not rb.dead:
					my_tank = true
			if squad < 3 and w.support_state("squad", c) == "ok":
				c.in_support = "squad"
			elif not my_tank and w.support_state("tank", c) == "ok":
				c.in_support = "tank"
			elif c.grenades < 2 and w.support_state("grenades", c) == "ok":
				c.in_support = "grenades"
			var t = w.pick_target(c, 360.0)
			c.in_fire = false
			c.in_strafe = t != null
			# sentinela dormindo à vista e no alcance da granada: para e joga
			var sleeper = null
			for bg in w.bugs:
				# a granada vai em arco: passa por cima do muro do templo
				if bg.kind == "sentinel" and not bg.dead and not bg.awake and bg.position.distance_to(c.position) < Bal.GRENADE.throw_dist + 20.0:
					sleeper = bg
					break
			if sleeper != null and c.grenades > 0 and not c.carrying:
				c.in_move = Vector2.ZERO
				c.face = (sleeper.position - c.position).angle()
				c.in_strafe = true
				c.in_grenade = c.grenade_cd <= 0.0 and c.position.distance_to(sleeper.position) > Bal.SENTINEL.wake_radius * 0.6
				t = null
			if t != null and not c.carrying:
				c.face = (t.position - c.position).angle()
				c.in_fire = true
				w.bug_hash.query(t.position, 80.0, w.tmp_b)
				c.in_grenade = w.tmp_b.size() >= 4 and c.grenade_cd <= 0.0
			elif dir != Vector2.ZERO:
				var ahead := w.grid.cell_of(c.position + dir * 24.0)
				if w.grid.kind[w.grid.idx(ahead.x, ahead.y)] == Grid.WEB and not c.carrying:
					c.face = dir.angle()
					c.in_strafe = true
					c.in_fire = true
			# na zona, nas calmarias: sacos de areia em volta
			if near_goal and w.settings.get("sandbags", false) and c.sandbag_kits > 0 and c.build_t <= 0.0 and f % 30 == 0:
				c.face = [0.0, -PI / 2.0, PI / 2.0, PI][face_k % 4]
				face_k += 1
				c.in_build = true
		w.update(1.0 / 60.0)
		if w.time - last_print >= 30.0 or w.outcome != "":
			last_print = w.time
			var awake := 0
			var sens := 0
			for b in w.bugs:
				if b.kind == "sentinel":
					sens += 1
					if b.awake:
						awake += 1
			var tank := "-"
			if not w.robots.is_empty():
				tank = "%d%%%s" % [roundi(w.robots[0].hp / w.robots[0].max_hp * 100.0), " held" if w.robots[0].held else ""]
			var c0: Commander = w.commanders[0]
			print("  %s %s s%d t=%3.0f tropas=%2d insetos=%3d ninhos=%d sent=%d/%d tanque=%s teias=%d sacos=%d P1=%s mérito=%d obj=%s" % [
				id, dk, seed_v, w.time, w.troops, w.bugs.size(), w.nests.size(), awake, sens, tank, w.webs.size(),
				w.sandbag_cells.size(), "morto" if c0.dead else str(w.grid.cell_of(c0.position)), w.merit, w.objective_text()])
		if w.outcome != "":
			break
	print("RESULTADO %s %s s%d: %s (%s) em %.0f s, abates %d, tropas perdidas %d" % [id, dk, seed_v, w.outcome,
		w.outcome_reason, w.time, w.stats.kills, w.stats.troops_lost])
	w.queue_free()


## CERCO DO REATOR: o mapa inteiro já explorado (ninhos acordados), o cristal entregue logo no começo e o bot no anel
## interno, atirando, com granadas e barra de apoio; os soldados em Normal ocupam as metralhadoras. Mede até onde as
## hordas entram na base: invasão = 1 − (menor distância de um inseto ao reator) / (do reator ao portão externo).
## -- --test --probe-siege=mg [--probe-diff=facil|normal|dificil] [--probe-seeds=3]
func _probe_siege(id: String, dk: String, seed_v: int, players: int = 1) -> void:
	var w := _new_world(_idx(id), players, dk, seed_v)
	w.seen.fill(1)
	if not _main_args().has("probe-nests"): # o jogador limpa os ninhos no caminho até o cristal (--probe-nests: deixa)
		for n in w.nests.duplicate():
			if n.kind == "nest":
				w.kill_enemy(n)
	var c0: Commander = w.commanders[0]
	c0.position = w.crystal.p
	w.update(1.0 / 60.0)
	c0.position = w.generator.position + Vector2(30, 0)
	w.update(1.0 / 60.0)
	var base_depth := w.generator.position.distance_to(w.grid.center(26, 30))
	var hold := w.generator.position + Vector2(70, -40)
	var max_inv := 0.0
	var inv_at := {}
	var last_print := -99.0
	var t0 := Time.get_ticks_msec()
	for f in 60 * 130:
		for c: Commander in w.commanders:
			if c.dead:
				continue
			var to := hold - c.position
			c.in_move = to.normalized() if to.length() > 24.0 else Vector2.ZERO
			var t = w.pick_target(c, 360.0)
			c.in_fire = t != null
			c.in_strafe = t != null
			c.in_grenade = false
			if t != null:
				c.face = (t.position - c.position).angle()
				w.bug_hash.query(t.position, 80.0, w.tmp_b)
				c.in_grenade = w.tmp_b.size() >= 4 and c.grenade_cd <= 0.0
			var squad := 0
			for sd in w.soldiers:
				if not sd.dead and sd.pid == c.pid:
					squad += 1
			if w.support_state("airstrike", c) == "ok" and w.bugs.size() > 40:
				c.in_support = "airstrike"
			elif c.grenades < 2 and w.support_state("grenades", c) == "ok":
				c.in_support = "grenades"
			elif squad < 6 and w.support_state("squad", c) == "ok":
				c.in_support = "squad"
		w.update(1.0 / 60.0)
		var md := INF
		var inside := 0
		for b in w.bugs:
			if b.dead or b.kind == "sentinel":
				continue
			var d: float = b.position.distance_to(w.generator.position)
			md = minf(md, d)
			if b.position.x < 26.5 * Bal.TILE and b.position.y > 21.5 * Bal.TILE:
				inside += 1
		var inv := clampf(1.0 - md / base_depth, 0.0, 1.0) if md < INF else 0.0
		max_inv = maxf(max_inv, inv)
		var st := int(w.time - w.siege_at)
		if st % 30 == 0 and st > 0 and not inv_at.has(st):
			inv_at[st] = roundi(max_inv * 100.0)
		if w.time - last_print >= 20.0 or w.outcome != "":
			last_print = w.time
			var rings := [0, 0, 0]
			for wi in w.walls.keys():
				var cc := Vector2i(int(wi) % w.grid.cols, int(wi) / w.grid.cols)
				var ring := 0 if (cc.y == 22 or cc.x == 26) else (1 if (cc.y == 27 or cc.x == 19) else 2)
				rings[ring] += 1
			print("  %s %s s%d cerco=%3.0f s insetos=%3d na base=%3d invasão=%3.0f%% reator=%3.0f%% muros(ext/meio/int)=%s tropas=%d" % [
				id, dk, seed_v, w.time - w.siege_at, w.bugs.size(), inside, max_inv * 100.0,
				w.generator.hp / w.generator.max_hp * 100.0, str(rings), w.troops])
		if w.outcome != "":
			break
	print("RESULTADO %s %s s%d: %s (%s) em %.0f s de cerco; invasão máxima %.0f%% (por 30 s: %s); reator %.0f%%; %.1f s de CPU" % [
		id, dk, seed_v, w.outcome, w.outcome_reason, w.time - w.siege_at, max_inv * 100.0, str(inv_at),
		w.generator.hp / w.generator.max_hp * 100.0, (Time.get_ticks_msec() - t0) / 1000.0])
	w.queue_free()


## ASSALTO (desembarque): o bot vai ao poleiro de pé mais perto (pelotão em Atacar), para a uma distância de
## granada com linha livre e joga granadas; sem poleiros, finca a bandeira e vai na casamata. Barra de apoio:
## tanque, granadas e esquadrão. Imprime a linha do tempo a cada 30 s.
## -- --test --probe-assault=mf [--probe-diff=facil|normal|dificil] [--probe-seeds=3]
func _probe_assault(id: String, dk: String, seed_v: int, players: int = 1) -> void:
	var w := _new_world(_idx(id), players, dk, seed_v)
	var nav := FlowField.new(w.grid, Grid.MODE_HUMAN)
	for c: Commander in w.commanders:
		w.set_order(c, "atacar")
	var flag: Prop = null
	for sw in w.switches:
		if sw.kind == "flag":
			flag = sw
	var last_print := -99.0
	var perch_times: Array = []
	var perches_prev := w.perches_total
	var goal := w.lz
	for f in 60 * 600:
		var c0: Commander = w.commanders[0]
		# alvo: poleiro de pé mais perto do P1; depois a bandeira; depois a casamata
		var target = null
		var bd := INF
		for n in w.nests:
			if n.dead or n.kind != "perch":
				continue
			var d: float = n.position.distance_to(c0.position)
			if d < bd:
				bd = d
				target = n
		var stand := false
		if target == null and flag != null and w.beachhead == null:
			goal = flag.position
			stand = true
		elif target == null:
			for n in w.nests:
				if not n.dead and n.kind == "bunker":
					target = n
		if target != null:
			goal = target.position
		if f % 20 == 0:
			nav.compute([goal])
		for c: Commander in w.commanders:
			if c.dead:
				continue
			var dist := c.position.distance_to(goal)
			var throw_ok: bool = target != null and dist < float(Bal.GRENADE.throw_dist) + 10.0 and dist > 60.0 \
				and w.grid.line_clear(c.position, goal, Grid.MODE_HUMAN)
			var dir := nav.dir_from(c.position) if dist > 30.0 else (goal - c.position).normalized()
			if stand and dist < 14.0:
				dir = Vector2.ZERO
			if throw_ok:
				dir = Vector2.ZERO
			c.in_move = dir
			c.in_fire = false
			c.in_strafe = false
			c.in_grenade = false
			var t = w.pick_target(c, 360.0)
			if throw_ok:
				c.face = (goal - c.position).angle()
				c.in_strafe = true
				c.in_grenade = c.grenade_cd <= 0.0 and c.grenades > 0
				c.in_fire = c.grenades == 0
			elif t != null and not stand:
				c.face = (t.position - c.position).angle()
				c.in_strafe = true
				c.in_fire = true
			# barra de apoio
			var squad := 0
			var my_tank := false
			for sd in w.soldiers:
				if not sd.dead and sd.pid == c.pid:
					squad += 1
			for rb in w.robots:
				if rb.pid == c.pid and not rb.dead:
					my_tank = true
			if c.grenades < 2 and w.support_state("grenades", c) == "ok":
				c.in_support = "grenades"
			elif not my_tank and w.support_state("tank", c) == "ok":
				c.in_support = "tank"
			elif squad < 4 and w.support_state("squad", c) == "ok":
				c.in_support = "squad"
		w.update(1.0 / 60.0)
		var alive := 0
		var bhp := 0.0
		for n in w.nests:
			if n.dead:
				continue
			if n.kind == "perch":
				alive += 1
			elif n.kind == "bunker":
				bhp = n.hp
		if alive < perches_prev:
			for k in perches_prev - alive:
				perch_times.append(roundi(w.time))
			perches_prev = alive
		if w.time - last_print >= 30.0 or w.outcome != "":
			last_print = w.time
			var c1: Commander = w.commanders[0]
			print("  %s %s s%d t=%3.0f tropas=%2d navio=%2d soldados=%2d insetos=%3d poleiros=%d/%d casamata=%3.0f bandeira=%s P1=%s mérito=%d" % [
				id, dk, seed_v, w.time, w.troops, w.reserve, w.soldiers.size(), w.bugs.size(), alive, w.perches_total, bhp,
				"sim" if w.beachhead != null else "não", "morto" if c1.dead else str(w.grid.cell_of(c1.position)), w.merit])
		if w.outcome != "":
			break
	print("RESULTADO %s %s s%d: %s (%s) em %.0f s; poleiros caíram em %s; abates %d, tropas perdidas %d" % [id, dk, seed_v,
		w.outcome, w.outcome_reason, w.time, str(perch_times), w.stats.kills, w.stats.troops_lost])
	w.queue_free()


## SEGUIR nas cavernas: sem inimigos e sem teias, o comandante dá uma volta pelo mapa (pausa de 2 s em cada
## ponto) com o pelotão e o tanque em Seguir. Mede quanto tempo cada soldado fica longe (> 220 px), onde soldados e
## tanque ficam parados querendo andar, e quantas vezes o tanque desiste (held).
## -- --test --probe-follow=md,me [--probe-seeds=2] [--probe-players=2]
func _probe_follow(id: String, seed_v: int, players: int = 1) -> Dictionary:
	var w := _new_world(_idx(id), players, "normal", seed_v)
	w.debug_kill_nests()
	for wi in w.webs.keys():
		w.damage_web(int(wi), 999.0)
	w.settings["webs_regrow"] = 0.0
	var nav := FlowField.new(w.grid, Grid.MODE_HUMAN)
	for c: Commander in w.commanders:
		w.set_order(c, "seguir")
	# volta: pontos caminháveis espalhados (cantos e meio), na ordem, voltando ao começo
	var tour: Array = []
	for cc in [Vector2i(10, 4), Vector2i(16, 10), Vector2i(24, 4), Vector2i(35, 4), Vector2i(35, 10), Vector2i(34, 16),
			Vector2i(20, 16), Vector2i(4, 16), Vector2i(4, 4), Vector2i(20, 13), Vector2i(3, 10)]:
		var wc := w.grid.nearest_walkable(cc, Grid.MODE_HUMAN)
		tour.append(w.grid.center(wc.x, wc.y))
	var leg := 0
	var pause := 0.0
	var lost_t := 0.0 # soma de soldado-segundos longe
	var lost_by := {} # ordem -> soldado-segundos longe
	var soldier_t := 0.0
	var stuck_cells := {} # célula -> segundos parados querendo andar
	var tank_stuck := {}
	var tank_far_t := 0.0
	var held_n := 0
	var was_held := false
	var last := {}
	var frames := 60 * 360
	for f in frames:
		for b in w.bugs.duplicate():
			if not b.dead:
				w.kill_enemy(b)
		var c0: Commander = w.commanders[0]
		if leg >= tour.size():
			break
		var goal: Vector2 = tour[leg]
		if f % 15 == 0:
			nav.compute([goal])
		for c: Commander in w.commanders:
			c.in_fire = false
			if c.dead:
				continue
			var d := c.position.distance_to(goal)
			c.in_move = Vector2.ZERO
			if pause > 0.0:
				continue
			if c == c0:
				c.in_move = nav.dir_from(c.position) if d > 40.0 else (goal - c.position).normalized()
			else:
				var to := c0.position - c.position
				c.in_move = to.normalized() if to.length() > 60.0 else Vector2.ZERO
		if pause > 0.0:
			pause -= 1.0 / 60.0
		elif c0.position.distance_to(goal) < 14.0:
			leg += 1
			pause = 2.0
		w.update(1.0 / 60.0)
		if f % 60 == 59:
			for s in w.soldiers:
				if s.dead or s.drop_t > 0.0:
					continue
				var cmd: Commander = w.commanders[s.pid]
				soldier_t += 1.0
				var dc: float = s.position.distance_to(cmd.position)
				if dc > 220.0:
					lost_t += 1.0
					lost_by[s.order] = int(lost_by.get(s.order, 0)) + 1
				var prev: Vector2 = last.get(s, s.position)
				if s.order == "seguir" and dc > 90.0 and s.position.distance_to(prev) < 12.0:
					var cell := w.grid.cell_of(s.position)
					stuck_cells[cell] = int(stuck_cells.get(cell, 0)) + 1
				last[s] = s.position
			for rb in w.robots:
				if rb.dead:
					continue
				var cmd2: Commander = w.commanders[rb.pid]
				var dr: float = rb.position.distance_to(cmd2.position)
				if dr > 300.0:
					tank_far_t += 1.0
				var prev2: Vector2 = last.get(rb, rb.position)
				if dr > 120.0 and rb.position.distance_to(prev2) < 12.0:
					var cell2 := w.grid.cell_of(rb.position)
					tank_stuck[cell2] = int(tank_stuck.get(cell2, 0)) + 1
				last[rb] = rb.position
		for rb in w.robots:
			if rb.held and not was_held:
				held_n += 1
			was_held = rb.held
			if _main_args().has("probe-trace") and f % 30 == 0 and not rb.dead:
				var cm: Commander = w.commanders[rb.pid]
				print("  t=%5.1f tanque %s %s  cmd %s %s  dest %s wp %s held=%s stuck=%.1f" % [w.time, w.grid.cell_of(rb.position),
					str(rb.position.round()), w.grid.cell_of(cm.position), str(cm.position.round()), str(cm.trail_point(64.0).round()),
					str(rb._wp.round()) if rb._wp != Vector2.INF else "INF", rb.held, rb._stuck_t])
	var top := func(d: Dictionary) -> String:
		var ks := d.keys()
		ks.sort_custom(func(a, b): return d[a] > d[b])
		var parts: Array = []
		for k in ks.slice(0, 8):
			parts.append("%s:%d" % [str(k), d[k]])
		return " ".join(parts)
	var res := { legs = leg, total = tour.size(), lost = lost_t / maxf(1.0, soldier_t), tank_far = tank_far_t,
		held = held_n, time = w.time }
	print("SEGUIR %s s%d: volta %d/%d em %.0f s; soldados longe %.0f%% do tempo; tanque longe %.0f s, desistiu %d vezes" % [
		id, seed_v, leg, tour.size(), w.time, res.lost * 100.0, tank_far_t, held_n])
	print("  soldados parados: ", top.call(stuck_cells), "   longe por ordem: ", lost_by)
	print("  tanque parado:    ", top.call(tank_stuck))
	w.queue_free()
	return res


func _probe_defense(id: String, dk: String = "normal", seed_v: int = 21, players: int = 1, kill_at: float = -1.0) -> void:
	var w := _new_world(_idx(id), players, dk, seed_v)
	var limit: float = float(w.mission.objective.get("time", 400.0)) + 5.0
	var frames := int(limit * 60.0)
	var escort := not w.convoy_path.is_empty() # comboio: o bot acompanha o gerador com o pelotão em SEGUIR
	if escort:
		for c: Commander in w.commanders:
			w.set_order(c, "seguir")
	var to_gen := FlowField.new(w.grid, Grid.MODE_HUMAN) # caminho até o transporte (o cânion tem rochas no meio)
	for f in frames:
		for c: Commander in w.commanders:
			if c.dead:
				continue
			var home := w.lz
			var to_home := home - c.position
			c.in_move = to_home.normalized() if to_home.length() > 60.0 else Vector2.ZERO
			if escort and w.generator != null:
				if f % 20 == 0:
					to_gen.compute([w.generator.position])
				c.in_move = to_gen.dir_from(c.position) if c.position.distance_to(w.generator.position) > 56.0 else Vector2.ZERO
			var t = w.pick_target(c, 400.0)
			c.in_strafe = true
			c.in_fire = t != null
			if t != null:
				c.face = (t.position - c.position).angle()
				w.bug_hash.query(t.position, 80.0, w.tmp_b)
				c.in_grenade = w.tmp_b.size() >= 4 and c.grenade_cd <= 0.0
		if kill_at >= 0.0 and w.time >= kill_at:
			kill_at = -1.0
			w.debug_kill_nests()
		if escort and _main_args().has("probe-trace") and f % 120 == 0 and w.generator != null:
			var near := 0
			for b in w.bugs:
				if not b.dead and b.position.distance_to(w.generator.position) < 60.0:
					near += 1
			var wall_hp := -1.0
			if w.convoy_i < w.convoy_cells.size():
				var nc: Vector2i = w.convoy_cells[w.convoy_i]
				wall_hp = w.grid.hp[w.grid.idx(nc.x, nc.y)] if w.grid.kind[w.grid.idx(nc.x, nc.y)] == Grid.WALL else -1.0
			print("  t=%3d %-9s casa %2d/%d  gerador %3d  insetos perto %2d  barricada %.0f  humanos %d" % [int(w.time),
				w.convoy_state, w.convoy_i, w.convoy_path.size(), roundi(w.generator.hp), near, wall_hp, w.humans_alive().size()])
		w.update(1.0 / 60.0)
		if w.outcome != "":
			break
	var gp := 0
	if w.generator != null:
		gp = roundi(w.generator.hp / w.generator.max_hp * 100.0)
	print("SONDA %s %s %dj semente %d (%s): %s em %ds · %s · gerador %d%% · abates %d · tropas %d · matriarcas %d · hordas %d%s" % [
		id, dk, players, seed_v, w.mission.name, w.outcome if w.outcome != "" else "sem fim", int(w.time), w.outcome_reason, gp,
		w.stats.kills, w.troops, w.stats.mothers, w.horde_count,
		(" · comboio %d%%" % roundi(w.convoy_progress() * 100.0)) if escort else ""])
	w.queue_free()


## Depuração de balanceamento (--timeline=m3): estado da defesa segundo a segundo, bot parado no gerador.
func _timeline(id: String) -> void:
	var w := _new_world(_idx(id), 1, "normal", 21)
	var c: Commander = w.commanders[0]
	for f in 60 * 300: # até o fim da missão (para no resultado)
		var t = w.pick_target(c, 400.0)
		c.in_move = Vector2.ZERO
		c.in_strafe = true
		c.in_fire = t != null
		if t != null:
			c.face = (t.position - c.position).angle()
		w.update(1.0 / 60.0)
		if f % 60 == 0 and w.generator != null:
			var near := 0
			for b in w.bugs:
				if b.position.distance_to(w.generator.position) < 100.0:
					near += 1
			print("t=%2d gerador=%3d muros=%d insetos=%d perto_do_gerador=%d matriarcas=%d soldados=%d" % [
				int(w.time), int(w.generator.hp), w.walls.size(), w.bugs.size(), near, w.mothers.size(), w.soldiers.size()])
		if w.outcome != "":
			print("FIM ", w.outcome, " — ", w.outcome_reason, " t=", int(w.time))
			break
	w.queue_free()


# =============================================================================
# rede — fase 0
# =============================================================================

func _test_cmd_input_roundtrip() -> void:
	var c := CmdInput.new()
	c.move = Vector2(cos(PI / 4.0), sin(PI / 4.0))
	c.fire = true
	c.strafe = true
	c.grenade_n = 200
	c.order_n = 7
	c.order_set = 2
	c.order_set_n = 9
	c.seq = 65534
	var d := CmdInput.decode(c.encode())
	check(c.encode().size() == CmdInput.SIZE and CmdInput.SIZE == 11, "CmdInput não tem 11 bytes")
	check(d.seq == 65534, "CmdInput: número de sequência não sobreviveu")
	check(CmdInput.seq_newer(1, 65534) and not CmdInput.seq_newer(65534, 1) and not CmdInput.seq_newer(5, 5),
		"CmdInput: comparação cíclica de sequência errada")
	check(d.move.distance_to(c.move) < 0.08 and d.fire and d.strafe, "CmdInput: movimento/botões não sobreviveram")
	check(d.grenade_n == 200 and d.order_n == 7 and d.order_set == 2 and d.order_set_n == 9, "CmdInput: contadores não sobreviveram")
	# contador mudou => aperto aplicado uma vez
	var w := _new_world(0)
	var cm: Commander = w.commanders[0]
	var prev := d.copy()
	d.grenade_n = 201
	d.apply_to(cm, prev)
	check(cm.in_grenade, "CmdInput: aperto de granada não disparou")
	w.queue_free()


## Muros: dano e queda vão como evento "wall" (só quando o nível muda) e a réplica aplica.
func _test_wall_events() -> void:
	var sim := _new_world(_idx("m5"), 1, "normal", 5)
	sim.present = false
	sim.recording = true
	var rep_world := _new_world(_idx("m5"), 1, "normal", 5)
	var rep := Replica.new(rep_world)
	var cells: Array = sim.walls.keys()
	check(cells.size() >= 2, "muros: missão sem muros")
	var a: int = cells[0]
	var b: int = cells[1]
	var mx: float = sim.grid.max_hp[a]
	sim.grid.damage_tile(a % sim.grid.cols, a / sim.grid.cols, mx * 0.5)
	sim._record_wall(a, false)
	sim._record_wall(a, false) # mesmo nível: não grava de novo
	var broke := sim.grid.damage_tile(b % sim.grid.cols, b / sim.grid.cols, 9999.0)
	sim._record_wall(b, broke)
	var n := 0
	for ev in sim.net_events:
		if ev[1] == "wall":
			n += 1
	check(n == 2, "muros: %d eventos (esperado 2)" % n)
	rep.push_snapshot(Snapshot.encode(sim))
	rep.push_events(sim.net_events.duplicate())
	rep.catch_up()
	check(absf(rep_world.grid.hp[a] - sim.grid.hp[a]) <= mx / World.WALL_LEVELS + 0.01, "muros: vida não replicada")
	check(not rep_world.walls.has(b) and rep_world.grid.kind[b] == Grid.GROUND, "muros: queda não replicada")
	sim.queue_free()
	rep_world.queue_free()


## Previsão: o cliente anda na hora; com atraso de 6 quadros em cada sentido e 15% de perda dos pacotes de
## comandos, o host aplica todos os comandos (redundância) e no fim a previsão coincide com o host.
func _test_prediction() -> void:
	var host := _new_world(_idx("m3"), 2, "normal", 9)
	host.present = false
	host.recording = true
	var rep_world := _new_world(_idx("m3"), 2, "normal", 9)
	var rep := Replica.new(rep_world)
	var pr := Predictor.new(rep_world, 1)
	rep.predictor = pr
	var old_roster: Dictionary = Net.roster
	Net.roster = { 7: 1 }
	Net._reset_inputs()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var LAG := 6
	var to_host: Array = [] # [quadro de chegada, bytes]
	var to_client: Array = []
	var c: Commander = host.commanders[1]
	var moved_now := true
	var max_err := 0.0
	var frames := 60 * 8
	for f in frames + 40:
		# cliente: comando do quadro (anda em direções que mudam, encosta em muros)
		var cmd := CmdInput.new()
		if f < frames:
			var a := floorf(f / 45.0) * 1.3
			cmd.move = Vector2(cos(a), sin(a))
			cmd.fire = f % 50 < 20
		var before := pr.pos
		pr.next_cmd(cmd)
		if f > 30 and f < frames and pr.ready and pr.pos.distance_to(before) < 0.01 and cmd.move != Vector2.ZERO:
			# parado só se encostou num muro; confere com a regra de movimento
			var probe := Node2D.new()
			probe.position = before
			Commander.step_move(rep_world, probe, pr.face, cmd.move, false, false, Bal.COMMANDER.radius, 1.0 / 60.0)
			if probe.position.distance_to(before) > 0.01:
				moved_now = false
			probe.free()
		var b := PackedByteArray()
		for i in mini(Net.INPUT_REDUNDANCY, pr.history.size()):
			b.append_array((pr.history[pr.history.size() - 1 - i] as CmdInput).encode())
		if rng.randf() >= 0.15:
			to_host.append([f + LAG, b])
		# host: recebe, aplica um comando por quadro, simula
		while not to_host.is_empty() and int(to_host[0][0]) <= f:
			Net.on_input_bytes(7, to_host.pop_front()[1])
		Net.apply_remote(c)
		host.update(1.0 / 60.0)
		if f % 2 == 0:
			to_client.append([f + LAG, Snapshot.encode(host, Net.acked)])
			rep.push_events(host.net_events.duplicate())
			host.net_events.clear()
		while not to_client.is_empty() and int(to_client[0][0]) <= f:
			rep.push_snapshot(to_client.pop_front()[1])
		rep.render(1.0 / 60.0)
		if f > 60 and f < frames and pr.ready:
			max_err = maxf(max_err, pr.err_avg)
	var end_d := pr.pos.distance_to(c.position)
	print("previsão: erro médio máx %.2f px, distância final %.2f px, %d comandos pendentes" % [max_err, end_d, pr.history.size()])
	check(moved_now, "previsão: o comandante local não andou no mesmo quadro do comando")
	check(end_d < 1.0, "previsão: no fim a posição prevista difere do host em %.1f px" % end_d)
	check(max_err < 6.0, "previsão: erro médio de %.1f px com rede ruim" % max_err)
	check(not c.dead and c.position.distance_to(host.lz) > 40.0, "previsão: o comandante do host não andou")
	Net.roster = old_roster
	Net._reset_inputs()
	pr.free_nodes()
	host.queue_free()
	rep_world.queue_free()


## Online por WebRTC: extensão carregada, endereço do servidor, canais das @rpc e o filtro do teste de relay.
func _test_room_client() -> void:
	check(Net.webrtc_available(), "webrtc: extensão webrtc-native carregada")
	var conn := WebRTCPeerConnection.new()
	check(conn.initialize({ iceServers = [{ urls = ["stun:stun.cloudflare.com:3478"] }] }) == OK,
		"webrtc: conexão inicializa com servidores ICE")
	conn.close()
	check(RoomClient.normalize("salas.exemplo.dev/") == "https://salas.exemplo.dev", "sala: URL sem protocolo")
	check(RoomClient.normalize(" http://127.0.0.1:8787 ") == "http://127.0.0.1:8787", "sala: URL local")
	check(RoomClient.is_relay_candidate("candidate:1 1 UDP 1 104.30.1.2 3478 typ relay raddr 0.0.0.0 rport 0")
		and not RoomClient.is_relay_candidate("candidate:2 1 UDP 2 192.168.0.5 5000 typ host"), "sala: candidato relay")
	# um canal extra por transfer_channel usado nas @rpc (1..4), com o mesmo modo
	var names := { unreliable = MultiplayerPeer.TRANSFER_MODE_UNRELIABLE,
		unreliable_ordered = MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED,
		reliable = MultiplayerPeer.TRANSFER_MODE_RELIABLE }
	var re := RegEx.create_from_string('@rpc[(][^)]*"(unreliable_ordered|unreliable|reliable)"[ ]*,[ ]*([0-9]+)[)]')
	var modes := {}
	for m in re.search_all(FileAccess.get_file_as_string("res://autoload/net.gd")):
		modes[int(m.get_string(2))] = names[m.get_string(1)]
	var ok := not modes.is_empty()
	for ch in modes:
		ok = ok and ch <= Net.RTC_CHANNELS.size() and int(Net.RTC_CHANNELS[ch - 1]) == modes[ch]
	check(ok, "webrtc: canais extras batem com as @rpc")


func _count_ents(w: World) -> int:
	var n := 0
	for arr in [w.soldiers, w.robots, w.bugs, w.nests, w.flowers, w.pickups, w.vehicles]:
		for u in arr:
			if not u.dead:
				n += 1
	return n


func _test_snapshot_roundtrip() -> void:
	var w := _new_world(_idx("m4"), 2)
	w.apply_pickup("airstrike", w.commanders[0])
	_run(w, 6.0)
	var bytes := Snapshot.encode(w, { 0: 4321, 1: 65535 })
	var s := Snapshot.decode(bytes)
	print("snapshot: %d bytes, %d entidades, %d projéteis" % [bytes.size(), s.ents.size(), s.proj.size()])
	check(s.tick == w.frame and is_equal_approx(s.time, w.time), "snapshot: tick/tempo")
	check(s.ents.size() == _count_ents(w), "snapshot: %d entidades (mundo tem %d)" % [s.ents.size(), _count_ents(w)])
	check(s.turrets.size() == w.turrets.size(), "snapshot: torretas")
	check(s.cmds[0].ack == 4321 and s.cmds[1].ack == 65535, "snapshot: ack dos comandos")
	var own_ok := true
	for i in mini(s.proj.size(), w.projectiles.list.size()):
		if int(s.proj[i].pid) != int(w.projectiles.list[i].get("pid", -1)):
			own_ok = false
	check(own_ok, "snapshot: dono dos projéteis")
	check(s.cmds.size() == 2 and s.cmds[0].p.distance_to(w.commanders[0].position) <= 0.5, "snapshot: comandantes")
	check(L.tp(s.objective) == w.objective_text(), "snapshot: texto do objetivo")
	var ok_pos := true
	for e in s.ents:
		var found := false
		for arr in [w.soldiers, w.bugs, w.nests]:
			for u in arr:
				if u.uid == e.uid:
					found = true
					if u.position.distance_to(e.p) > 0.5:
						ok_pos = false
		if not found:
			continue
	check(ok_pos, "snapshot: posição com erro > 0,5 px")
	w.queue_free()


func _sim_hash(w: World) -> String:
	var acc := 0.0
	for b in w.bugs:
		acc += b.position.x * 1.3 + b.position.y * 0.7 + b.hp
	for s in w.soldiers:
		acc += s.position.x * 0.9 + s.position.y * 1.1 + s.hp
	return "%d|%d|%d|%d|%.2f|%.2f" % [w.frame, w.troops, w.stats.kills, w.bugs.size(), acc, w.commanders[0].position.x]


## SEGUIR (e as outras ordens) só alcança soldados perto do comandante; quem está longe (ex.: numa
## metralhadora) continua no posto.
func _test_order_radius() -> void:
	var w := _new_world(_idx("m5"), 1, "normal", 3)
	var c: Commander = w.commanders[0]
	var near := 0
	var far := 0
	for s in w.soldiers:
		if s.position.distance_to(c.position) <= Bal.SOLDIER.order_radius:
			near += 1
		else:
			far += 1
	w.set_order(c, "seguir")
	var near_ok := true
	var far_ok := true
	for s in w.soldiers:
		var d: float = s.position.distance_to(c.position)
		if d <= Bal.SOLDIER.order_radius and s.order != "seguir":
			near_ok = false
		if d > Bal.SOLDIER.order_radius and s.order != "normal":
			far_ok = false
	check(near > 0 and far > 0, "ordem: cenário sem soldados perto e longe (%d/%d)" % [near, far])
	check(near_ok, "ordem: soldado perto não recebeu SEGUIR")
	check(far_ok, "ordem: soldado longe recebeu SEGUIR")
	w.queue_free()


## Inseto que nasce dentro de uma rocha (ou é empurrado para dentro) sai ou se desfaz; não trava a missão.
func _test_stuck_bug() -> void:
	var w := _new_world(_idx("m1"), 1, "normal", 5)
	var rock := -1
	for i in w.grid.kind.size():
		var cx := i % w.grid.cols
		var cy := i / w.grid.cols
		if w.grid.kind[i] == Grid.ROCK and cx > 1 and cy > 1 and cx < w.grid.cols - 2 and cy < w.grid.rows - 2:
			var all_rock := true
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if w.grid.kind[w.grid.idx(cx + o.x, cy + o.y)] != Grid.ROCK:
					all_rock = false
			rock = i
			if all_rock:
				break
	check(rock >= 0, "preso: mapa sem rocha")
	var b := w.spawn_bug("bug", w.grid.center_i(rock), 0.0)
	var kills_before: int = w.stats.kills
	for f in 60 * 5:
		w.update(1.0 / 60.0)
		if b.dead or not w.grid.overlaps_blocked(b.position, b.r, Grid.MODE_BUG):
			break
	check(b.dead or not w.grid.overlaps_blocked(b.position, b.r, Grid.MODE_BUG), "preso: inseto continuou dentro da rocha")
	check(w.stats.kills == kills_before, "preso: autodestruição não conta abate")
	w.queue_free()


## Quem usa qual aparelho: o jogador principal sempre pode usar controle quando há um sobrando.
func _test_input_assignments() -> void:
	var pad_a := false
	for e in InputMap.action_get_events("ui_accept"):
		if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_A:
			pad_a = true
	check(pad_a, "botão A do controle não confirma nos menus (ui_accept)")
	var I := InputSetup
	var a1: Array = I.assignments(1, 1)
	check(a1.size() == 1 and a1[0].has(I.KB_WASD) and a1[0].has(I.KB_ARROWS) and a1[0].has(I.PAD0), "entrada: 1 jogador usa teclado e controle")
	var a2: Array = I.assignments(2, 1)
	check(a2[0] == [I.KB_WASD, I.PAD0] and a2[1] == [I.KB_ARROWS], "entrada: 2 jogadores e 1 controle -> controle do P1 (%s)" % str(a2))
	var a4: Array = I.assignments(4, 1)
	check(a4[0] == [I.KB_WASD, I.PAD0] and a4[2].is_empty() and a4[3].is_empty(), "entrada: 4 jogadores e 1 controle -> P1 (%s)" % str(a4))
	var a4c: Array = I.assignments(4, 2)
	check(a4c[2] == [I.PAD0] and a4c[3] == [I.PAD0 + 1] and a4c[0] == [I.KB_WASD], "entrada: 4 jogadores e 2 controles -> P3 e P4 (%s)" % str(a4c))
	var a4b: Array = I.assignments(4, 4)
	check(a4b[0].has(I.PAD0 + 2) and a4b[1].has(I.PAD0 + 3) and a4b[2] == [I.PAD0] and a4b[3] == [I.PAD0 + 1], "entrada: 4 jogadores e 4 controles (%s)" % str(a4b))
	var a3: Array = I.assignments(3, 2)
	check(a3[2] == [I.PAD0] and a3[0] == [I.KB_WASD, I.PAD0 + 1] and a3[1] == [I.KB_ARROWS], "entrada: 3 jogadores e 2 controles (%s)" % str(a3))


## Toda chave usada no código e nos dados tem texto no idioma ativo (i18n/strings.csv).
## Chave sem texto aparece na tela como "MENU_ALGUMA_COISA": o teste pega antes.
func _test_i18n_keys() -> void:
	var prev := TranslationServer.get_locale()
	TranslationServer.set_locale("pt_BR")
	var loaded := TranslationServer.get_loaded_locales()
	for code in Game.LANGUAGES:
		check(loaded.has(code), "i18n: tradução %s não carregada" % code)
	var keys := {}
	var re := RegEx.create_from_string('L[.]t[(]"([A-Z0-9_]+)"')
	for dir in ["res://scripts", "res://autoload"]:
		_collect_keys(dir, re, keys)
	for i in Missions.count():
		var m := Missions.get_mission(i)
		keys[m.name] = true
		keys[m.objective.text] = true
		for line in m.briefing:
			keys[line] = true
	for w in Bal.WEAPONS.values():
		keys[w.label] = true
	for d in Bal.DIFFICULTY.values():
		keys[d.label] = true
	for o in Bal.ORDER_LABELS.values():
		keys[o] = true
	for pk in World.PICKUP_INFO.values():
		keys[pk.label] = true
	for g in Game.GFX_LABELS:
		keys[g] = true
	for pg in FieldManual.PAGES:
		keys[pg] = true
	var missing: Array = []
	for key in keys:
		if String(TranslationServer.translate(key)) == key:
			missing.append(key)
	check(keys.size() > 200, "i18n: poucas chaves encontradas (%d)" % keys.size())
	check(missing.is_empty(), "i18n: chaves sem texto: %s" % str(missing))
	check(L.t("TOAST_ORDER", {p = 2, order = "@ORDER_ATACAR"}) == "P2 · ORDEM: Atacar", "i18n: parâmetros e chave aninhada")
	check(L.tp(JSON.parse_string(JSON.stringify(["HUD_RESPAWN", {s = 7}]))) == "VOLTA EM 7s", "i18n: número que passou pela rede")
	# cada idioma: mesmos {valores} que o pt-BR em todas as frases
	var ph := RegEx.create_from_string("[{]([a-z_]+)[}]")
	var bad: Array = []
	var pt_obj := TranslationServer.get_translation_object("pt_BR")
	for code in Game.LANGUAGES:
		var tro := TranslationServer.get_translation_object(code)
		for key in keys:
			var pt := String(pt_obj.get_message(key)) if pt_obj != null else ""
			var tx := String(tro.get_message(key)) if tro != null else ""
			if tx == "" or pt == "":
				continue
			var a1: Array = []
			var a2: Array = []
			for m in ph.search_all(pt):
				a1.append(m.get_string(1))
			for m in ph.search_all(tx):
				a2.append(m.get_string(1))
			a1.sort()
			a2.sort()
			if a1 != a2:
				bad.append("%s/%s" % [code, key])
	check(bad.is_empty(), "i18n: {valores} diferentes do pt-BR: %s" % str(bad))
	TranslationServer.set_locale("en_US")
	check(L.t("MENU_LANGUAGE", {name = "English"}) == "LANGUAGE: English", "i18n: troca de idioma")
	check(Game.system_language() in Game.LANGUAGES, "i18n: idioma do sistema fora da lista")
	TranslationServer.set_locale(prev)


func _collect_keys(dir: String, re: RegEx, keys: Dictionary) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			for m in re.search_all(FileAccess.get_file_as_string(dir + "/" + f)):
				keys[m.get_string(1)] = true
	for d in DirAccess.get_directories_at(dir):
		_collect_keys(dir + "/" + d, re, keys)


## Partículas e decalques não podem gastar world.rng: um mundo que apresenta e um fantasma
## (só simula, como o do host em --loopback) têm de chegar ao mesmo estado.
## Também confere o respingo do tiro: poucas gotas na aranha, mais na matriarca.
func _test_effects_keep_sim() -> void:
	var i := _idx("m3")
	var shown := _new_world(i, 1, "normal", 19)
	var ghost := World.new()
	add_child(ghost)
	ghost.present = false
	ghost.setup(i, "normal", 1, 19)
	_run(shown, 25.0)
	_run(ghost, 25.0)
	check(shown.stats.kills > 0, "efeitos: o bot não matou nada em 25 s")
	check(_sim_hash(shown) == _sim_hash(ghost), "efeitos: apresentar mudou a simulação (%s x %s)" % [_sim_hash(shown), _sim_hash(ghost)])
	var fx := shown.fx
	fx.drops.clear()
	fx.hit(Vector2(200, 200), 0.0, 1.0)
	var small := fx.drops.size()
	fx.hit(Vector2(200, 200), 0.0, 2.0)
	var big := fx.drops.size() - small
	check(small >= 2 and small <= 4, "efeitos: respingo de aranha deveria ter 2 a 4 gotas (%d)" % small)
	check(big > small, "efeitos: a matriarca deveria espirrar mais gosma (%d x %d)" % [big, small])
	for k in 240:
		fx.tick(1.0 / 60.0)
	check(fx.drops.is_empty() and fx.pops.is_empty(), "efeitos: gotas não sumiram depois de 4 s")
	shown.queue_free()
	ghost.queue_free()


## A parte visual (luz, sombra, relevo) só lê o estado: com ela ligada, a simulação tem de dar
## exatamente o mesmo resultado. Também confere os limites do conjunto de luzes.
func _test_visuals() -> void:
	var i := _idx("m5")
	var plain := _new_world(i, 1, "normal", 31)
	World.headless_visuals = true
	var lit := _new_world(i, 1, "normal", 31)
	World.headless_visuals = false
	check(not plain.lights.active and plain.shadows == null, "visual: mundo sem janela não deveria criar luzes")
	check(lit.lights.active and lit.shadows != null, "visual: luzes e sombras não foram criadas")
	check(lit.lights.fixed.size() >= 10, "visual: poucas luzes fixas na fortaleza (%d)" % lit.lights.fixed.size())
	_run(plain, 30.0)
	_run(lit, 30.0)
	check(_sim_hash(plain) == _sim_hash(lit), "visual: ligar luz e sombra mudou a simulação (%s x %s)" % [_sim_hash(plain), _sim_hash(lit)])
	var L := lit.lights
	L.update(2.0) # apaga os clarões que sobraram do combate
	check(L.flashes.is_empty(), "visual: clarões não apagaram")
	for k in 3:
		L.flash(Vector2(300, 300), Color.WHITE, 60.0, 1.0, 5.0, "t")
	check(L.flashes.size() == 1, "visual: clarões próximos do mesmo tipo deveriam se fundir (%d)" % L.flashes.size())
	for k in 60:
		L.flash(Vector2(40 + k * 20, 500), Color.WHITE, 60.0, 1.0, 5.0)
	check(L.flashes.size() <= Lighting.MAX_FLASH, "visual: clarões passaram do limite (%d)" % L.flashes.size())
	var lamp = null
	for f in L.fixed:
		if f.kind == "lamp":
			lamp = f
			break
	check(lamp != null, "visual: fortaleza sem postes")
	if lamp != null:
		var wl: Prop = lamp.owner
		lit.walls.erase(wl.cell)
		wl.queue_free()
		lit.walls_version += 1
		L.update(1.0 / 60.0)
		check(not lamp.l.enabled, "visual: o poste continuou aceso depois de o muro cair")
	plain.queue_free()
	lit.queue_free()


## Mundo-fantasma simula e grava; mundo-réplica só recebe snapshots + eventos (como um cliente).
## Réplica das fases de cristal: tanque (dono e ordem), sentinelas (acordadas), teias e sacos de areia chegam ao cliente.
## Treinamento em rede: o cliente vê o mesmo passo, o marcador e o "muito bem!" do host; pedras do teto do templo
## chegam ao cliente como granadas com a marca de pedra.
func _test_loopback_tutorial() -> void:
	var sim := _new_world(Missions.TUTORIAL_INDEX, 2, "facil", 3)
	sim.present = false
	sim.recording = true
	var rep_world := _new_world(Missions.TUTORIAL_INDEX, 2, "facil", 3)
	var rep := Replica.new(rep_world)
	_god(sim)
	var c: Commander = sim.commanders[0]
	var steps_seen := {}
	for f in 60 * 8:
		if sim.tutorial.step == 0 and sim.tutorial.target != Vector2.INF:
			c.position = sim.tutorial.target # passo 1: chega ao marcador
		sim.update(1.0 / 60.0)
		if f % 2 == 0:
			rep.push_snapshot(Snapshot.encode(sim))
			rep.push_events(sim.net_events.duplicate())
			sim.net_events.clear()
		rep.render(1.0 / 60.0)
		steps_seen[rep_world.tutorial.step] = true
	rep.push_snapshot(Snapshot.encode(sim))
	rep.catch_up()
	check(rep_world.tutorial.step == sim.tutorial.step and sim.tutorial.step >= 1,
		"réplica (treinamento): passo %d no host, %d no cliente" % [sim.tutorial.step, rep_world.tutorial.step])
	check(rep_world.tutorial.target.distance_to(sim.tutorial.target) < 2.0 or sim.tutorial.target == Vector2.INF,
		"réplica (treinamento): marcador diferente")
	check(steps_seen.has(1), "réplica (treinamento): cliente não viu o passo 2")
	sim.queue_free()
	rep_world.queue_free()
	# pedra do teto: a marca sobrevive ao snapshot
	var w := _new_world(_idx("me"), 1, "normal", 4)
	w.projectiles.drop_rock(w.lz, 1.0)
	var dec := Snapshot.decode(Snapshot.encode(w))
	var rock_ok := false
	for gr in dec.gren:
		if gr.rock:
			rock_ok = true
	check(rock_ok, "réplica: pedra do teto perdeu a marca no snapshot")
	w.queue_free()


## Desembarque em rede: lancha, arqueiras (com o aviso), poleiros, casamata e a reserva do navio chegam ao cliente.
func _test_loopback_landing() -> void:
	var sim := _new_world(_idx("mf"), 1, "normal", 9)
	sim.present = false
	sim.recording = true
	var rep_world := _new_world(_idx("mf"), 1, "normal", 9)
	var rep := Replica.new(rep_world)
	_god(sim)
	var saw_boat := false
	var saw_warn := false
	for f in 60 * 6:
		sim.update(1.0 / 60.0)
		if f % 2 == 0:
			rep.push_snapshot(Snapshot.encode(sim))
			rep.push_events(sim.net_events.duplicate())
			sim.net_events.clear()
		rep.render(1.0 / 60.0)
		for v in rep_world.vehicles:
			if v.kind == "boat" and v.visible:
				saw_boat = true
		for b in rep_world.bugs:
			if b.kind == "archer" and b.warn_t > 0.0:
				saw_warn = true
	rep.push_snapshot(Snapshot.encode(sim))
	rep.catch_up()
	var kinds := {}
	for n in rep_world.nests:
		kinds[n.kind] = int(kinds.get(n.kind, 0)) + 1
	var archers := 0
	for b in rep_world.bugs:
		if b.kind == "archer":
			archers += 1
	check(saw_boat, "réplica (praia): lancha não apareceu no cliente")
	check(saw_warn, "réplica (praia): o aviso da arqueira não chegou")
	check(int(kinds.get("perch", 0)) == sim.perches_total and int(kinds.get("bunker", 0)) == 1,
		"réplica (praia): poleiros/casamata %s" % [kinds])
	check(archers > 0, "réplica (praia): nenhuma arqueira no cliente")
	check(rep_world.reserve == sim.reserve, "réplica (praia): navio %d no host, %d no cliente" % [sim.reserve, rep_world.reserve])
	sim.queue_free()
	rep_world.queue_free()


func _test_loopback_caves() -> void:
	var sim := _new_world(_idx("me"), 2, "normal", 12)
	sim.present = false
	sim.recording = true
	var rep_world := _new_world(_idx("me"), 2, "normal", 12)
	var rep := Replica.new(rep_world)
	check(rep.nodes.size() == _count_ents(sim), "réplica (templo): uids iniciais diferem (%d x %d)" % [rep.nodes.size(), _count_ents(sim)])
	_god(sim)
	var c: Commander = sim.commanders[0]
	sim.set_order(c, "seguir")
	for f in 60 * 12:
		_bot(sim)
		if f == 60:
			sim.wake_sentinels(sim.altar.position, 9999.0, 0.0)
		if f == 120:
			c.in_move = Vector2.ZERO
			c.position = sim.grid.center(6, 9)
			c.face = 0.0
			c.in_build = true
		if f > 120 and f < 220:
			c.in_move = Vector2.ZERO
			c.in_fire = false
			c.position = sim.grid.center(6, 9)
		sim.update(1.0 / 60.0)
		if f % 2 == 0:
			rep.push_snapshot(Snapshot.encode(sim))
			rep.push_events(sim.net_events.duplicate())
			sim.net_events.clear()
		rep.render(1.0 / 60.0)
	rep.push_snapshot(Snapshot.encode(sim))
	rep.push_events(sim.net_events.duplicate())
	rep.catch_up()
	check(sim.sandbag_cells.size() > 0 and rep_world.sandbag_cells.size() == sim.sandbag_cells.size(),
		"réplica (templo): sacos %d no host, %d no cliente" % [sim.sandbag_cells.size(), rep_world.sandbag_cells.size()])
	check(rep_world.webs.size() == sim.webs.size(), "réplica (templo): teias %d x %d" % [rep_world.webs.size(), sim.webs.size()])
	var tanks_ok := rep_world.robots.size() == sim.robots.size()
	for rb in sim.robots:
		var rr = rep.nodes.get(rb.uid)
		if rr == null or rr.pid != rb.pid or rr.order != rb.order:
			tanks_ok = false
	check(tanks_ok, "réplica (templo): tanques com dono/ordem diferentes")
	var awake_ok := true
	for b in sim.bugs:
		if b.kind == "sentinel":
			var rb2 = rep.nodes.get(b.uid)
			if rb2 == null or rb2.awake != b.awake:
				awake_ok = false
	check(awake_ok, "réplica (templo): sentinela acordada não chegou")
	check(rep_world.commanders[0].sandbag_kits == c.sandbag_kits, "réplica (templo): kits do comandante")
	sim.queue_free()
	rep_world.queue_free()


func _test_loopback_replica() -> void:
	var seed_v := 77
	var sim := World.new()
	add_child(sim)
	sim.present = false
	sim.recording = true
	sim.setup(_idx("m3"), "normal", 2, seed_v)
	var rep_world := World.new()
	add_child(rep_world)
	rep_world.setup(_idx("m3"), "normal", 2, seed_v)
	var rep := Replica.new(rep_world)
	check(rep.nodes.size() == _count_ents(sim), "loopback: uids iniciais diferem (%d x %d)" % [rep.nodes.size(), _count_ents(sim)])
	var events_seen := 0
	for f in 60 * 20:
		_bot(sim)
		sim.update(1.0 / 60.0)
		if f % 2 == 0:
			rep.push_snapshot(Snapshot.encode(sim))
			events_seen += sim.net_events.size()
			rep.push_events(sim.net_events.duplicate())
			sim.net_events.clear()
		rep.render(1.0 / 60.0)
	rep.push_snapshot(Snapshot.encode(sim))
	rep.push_events(sim.net_events.duplicate())
	rep.catch_up()
	check(events_seen > 50, "loopback: poucos eventos gravados (%d)" % events_seen)
	check(rep_world.bugs.size() == sim.bugs.size() and rep_world.soldiers.size() == sim.soldiers.size(),
		"loopback: réplica com %d insetos/%d soldados, host com %d/%d" % [rep_world.bugs.size(), rep_world.soldiers.size(), sim.bugs.size(), sim.soldiers.size()])
	check(rep_world.walls.size() == sim.walls.size(), "loopback: muros destruídos não replicados")
	check(rep_world.troops == sim.troops and rep_world.objective_text() == sim.objective_text(), "loopback: HUD (tropas/objetivo)")
	var maxd := 0.0
	for b in sim.bugs:
		var rb = rep.nodes.get(b.uid)
		if rb != null:
			maxd = maxf(maxd, rb.position.distance_to(b.position))
	check(maxd <= 0.5, "loopback: posição de inseto difere %.2f px" % maxd)
	check(rep_world.decal_layer.decal_count() > 0, "loopback: decalques não chegaram à réplica")
	print("loopback: %d eventos, réplica %d insetos, %d decalques" % [events_seen, rep_world.bugs.size(), rep_world.decal_layer.decal_count()])
	sim.queue_free()
	rep_world.queue_free()
