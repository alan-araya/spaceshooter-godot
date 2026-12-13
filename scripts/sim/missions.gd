class_name Missions
extends RefCounted
## MISSÕES — 100% data-driven. Nova missão = novo dicionário aqui + validate() sem erros.
## Mapa: 40 colunas × 20 linhas (1 caractere = 1 tile de 32 px).
## Mapas de defesa com muros em camadas são gerados por tools/build_maps.py.
##
## TILES                        ENTIDADES (o tile embaixo vira o chão da missão)
##  .  chão                      C  zona de pouso (comandantes nascem aqui)
##  ,  chão variante             s  soldado aliado      b  aracnídeo
##  :  trilha                    M  matriarca
##  _  piso metálico             N  ninho               H  coração da colmeia
##  f  solo fértil (flores)      F  flor (vira solo fértil)
##  x  escombros                 S  relé/interruptor    G  gerador (defender)
##  #  rocha / platô             E  ponto de extração   T  metralhadora de ponto
##  ^  formação alienígena       1 reforço  2 ataque aéreo  3 blindado
##  ~  ácido (tiros passam)      4 lança-chamas  5 plasma  6 granadas
##  =  muro destrutível           D  sentinela (aranha dormente que cospe; Bal.SENTINEL)
##  +  portão (humanos passam,    R  tanque aliado que já começa em campo (em Seguir, um por comandante)
##     insetos derrubam)          K  cristal num altar (retrieve sem coração; pegar soa o alarme)
##  w  teia (humanos e o tanque não passam, insetos sim; tiros param nela e a ferem; Bal.WEB)
##  o  mar (ninguém anda; tiro e cuspe passam)   P  poleiro com arqueiras   Q  casamata da colmeia (alvo de demolish)
##                                                B  bandeira de avanço (cabeça de praia)   A  arqueira solta
##
## OBJETIVOS: eliminate | nests | switches | survive (tempo) | hold (cota de abates) | tutorial (TUTORIAL)
##   | retrieve (matar o coração 'H' ou pegar o cristal do altar 'K' e levá-lo até 'E')
##   | escort (levar o gerador 'G' pela estrada ':' até 'E'; Bal.CONVOY. Barricadas '=' na estrada seguram o comboio)
##   | demolish (derrubar a casamata 'Q'; só explosivos ferem de verdade: Bal.BUNKER.armor)
##   | reactor (pegar o cristal 'K', levá-lo ao reator 'G' e segurar a base até a contagem `time` acabar)
## settings.fog / reveal [x0, y0, x1, y1]: névoa nos mapas com rolagem (o mapa pode ser maior que 40×20); ninho em casa
##   nunca vista dorme. settings.hordes.siege: hordas do cerco do reator (spot_share pode ser por dificuldade).
## settings.landings / beach_pressure / bug_difficulty: desembarque (World._update_landings, _beach_k; Bal.LANDING).
## A ordem de LIST é a ordem da campanha; o progresso salvo usa o id (Game.completed), não o índice.
## settings.bloom_rate: multiplica a velocidade de abertura das flores (0.5 = abrem na metade do ritmo).
## settings.explosives_break_walls: granadas e plasma do jogador ferem muros '=' e portões '+' (só onde ligado).
## settings.hordes = { start, interval, size_min, size_max, edges = "nsew", mother_chance }: hordas pelas bordas
##   (depois de 60 s, mother_chance é a chance de uma matriarca vir junto).
##   Em defesas (survive/hold) vêm até o fim; nas outras, enquanto houver ninhos.
## name, briefing e objective.text são CHAVES de i18n/strings.csv (o texto fica lá, por idioma).
## ambience: clima visual (hora do dia), chave de Ambience.PRESETS; padrão "day". Não muda a simulação.
## settings.nest_rate: multiplicador da taxa dos ninhos da missão.
## settings.troops_bonus: tropas extras na contagem inicial. settings.hordes.growth: crescimento por minuto
##   (padrão Bal.HORDES.growth_per_min). settings.hordes.min_interval: menor intervalo entre hordas
##   (padrão Bal.HORDES.min_interval). settings.hordes.groups: grupos por onda, cada um por uma borda (padrão 1).
## settings.hordes.after_nests = { ...campos de hordes }: quando todos os ninhos caem, a colmeia se enfurece e
##   estes valores substituem os de hordes (ex.: fluxo contínuo por todas as bordas até o fim da defesa).
## settings.pressure = { normal = x, dificil = y }: multiplicador das hordas da missão por dificuldade
##   (frequência desde o início, crescimento por minuto e menor intervalo). Ausente = 1.
## settings.ease = { dificil = 0.85 }: alivia a dificuldade inteira da missão naquele nível: multiplica o ritmo
##   de nascimento (ninhos, hordas, matriarcas, cota de abates) e a escalada, e espaça as emboscadas. Ausente = 1.
## settings.hordes.after_crystal = { ...campos de hordes }: quando o cristal é pego, estes valores substituem os de
##   hordes (start conta a partir dali) e as hordas seguem até a extração. after_crystal.waves = { on, off }: ondas
##   de `on` s com `off` s de calma entre elas.
## settings.hordes.always: hordas a missão inteira (sem isso, fora das defesas elas param quando os ninhos acabam).
## settings.hordes.spots = [[x, y], ...] e spot_share: tocas dentro do mapa; cada grupo sai de uma delas com essa
##   chance (longe dos humanos), senão de uma borda.
## settings.hordes.mothers = { start, interval, after, edges, escort }: uma matriarca com escolta pelas bordas a cada
##   `interval` s (`after` depois do alarme do cristal).
## settings.webs_regrow: teia derrubada volta depois de N s, se não houver humano a 3 casas.
## settings.sandbags: libera os sacos de areia (tecla própria; Bal.SANDBAG).
## settings.extraction_wait: com o cristal na zona de 'E', a nave chega em N s (o portador espera na zona).

const LIST := [
	{
		id = "m1", name = "M1_NAME", theme = "desert", ambience = "dawn",
		briefing = [
			"M1_BRIEF_1",
			"M1_BRIEF_2",
			"M1_BRIEF_3",
			"M1_BRIEF_4",
		],
		objective = { type = "eliminate", text = "M1_OBJ" },
		settings = { max_flowers = 3, ambush = false, pickup_interval = 1.0, nest_rate = 1.25,
			hordes = { start = 30.0, interval = 14.0, size_min = 3, size_max = 5, edges = "ne" } },
		map = [
			"........,,,..........##.................",
			"..##.....,,.........###.........,,,.....",
			"..###.........................,,,,......",
			"...#.................,,,........ff......",
			"..........,,,........,,.........fFf..N..",
			".........,,,,...................ff......",
			"....................##..................",
			".............s..b..###..........,,......",
			"..........s.....b...#...................",
			"..C..........s..b.........1.............",
			"..........s......b.........,,,..........",
			".............s......#...................",
			"....##.............###..................",
			"...###..................ff..........,,..",
			"....#......,,,.........fFf..............",
			"..........,,,,..........ff..........N...",
			"...................,,...................",
			"..,,.........##...........###...........",
			".,,,........###............#............",
			".............#..........................",
		],
	},
	{
		id = "ma", name = "MA_NAME", theme = "swamp", ambience = "dawn",
		briefing = [
			"MA_BRIEF_1",
			"MA_BRIEF_2",
			"MA_BRIEF_3",
			"MA_BRIEF_4",
		],
		objective = { type = "nests", text = "MA_OBJ" },
		# brejo: 5 ninhos ao lado de canteiros; a pressão vem das matriarcas, não das bordas
		settings = { max_flowers = 7, ambush = false, pickup_interval = 1.0, nest_rate = 0.85,
			bloom_rate = 0.5, # flores do mapa abrem em ~28 s (não 14): janela para arrancar as do caminho
			hordes = { start = 45.0, interval = 18.0, size_min = 2, size_max = 4, edges = "ew", mother_chance = 0.0 },
			pressure = { facil = 0.85 } },
		map = [
			"~~~~~~~..........................~~~~~~~",
			"~~~~~~~..........................~~~~~~~",
			"...fff........~~~~~::~~~~~........fff...",
			"...fFf...N....~~........~~....N...fFf...",
			"...fff........~~...N....~~........fff...",
			"..............~~..fff...~~..............",
			"......~~~~....~~..fFf...~~....~~~~......",
			"......~~~~,.......fff........,~~~~......",
			"...................:....................",
			"..N.......fff.~~...:^...~~.fff.......N..",
			"..........fFf.~~...:....~~.fFf..........",
			"..........fff.~....:.....~.fff..........",
			".....~~~~..........:...........~~~~.....",
			".....~~~~........~~::~~........~~~~.....",
			"..fff...............:..............fff..",
			"..fFf...4..^^.......:...,,^^...5...fFf..",
			"..fff.......^..,,.s.:.s...^........fff..",
			"...............,....C...6...............",
			"~~~~~.............s.:.s............~~~~~",
			"~~~~~...............:..............~~~~~",
		],
	},
	{
		id = "m2", name = "M2_NAME", theme = "canyon", ambience = "noon",
		briefing = [
			"M2_BRIEF_1",
			"M2_BRIEF_2",
			"M2_BRIEF_3",
			"M2_BRIEF_4",
		],
		objective = { type = "switches", text = "M2_OBJ" },
		settings = { max_flowers = 3, ambush = true, pickup_interval = 0.9, nest_rate = 1.3,
			hordes = { start = 25.0, interval = 12.0, size_min = 4, size_max = 6, edges = "nsew" } },
		map = [
			"######.............#####..........######",
			"#####......:.......####.....S.....######",
			"###........:........##...........N..####",
			"##.........:...............#.........###",
			"#....S.....:..............###.........##",
			"#..........::::............#...........#",
			"##............:.....N..................#",
			"###...........:..............ff........#",
			"####..........:.....###.....fFf..##.....",
			"####..C.s.....:....#####.....ff####.....",
			"###...s.s.....:.....###.........##......",
			"##............:.........................",
			"#.............::::::........4...........",
			"#...................:..........N........",
			"##...####...........:..........,,.......",
			"###..####...........:...................",
			"####................:..........#####....",
			"#####..........S....:.........#######...",
			"######..............:..........#####..##",
			"#######.............:................###",
		],
	},
	{
		id = "m3", name = "M3_NAME", theme = "desert", ambience = "afternoon",
		briefing = [
			"M3_BRIEF_1",
			"M3_BRIEF_2",
			"M3_BRIEF_3",
			"M3_BRIEF_4",
		],
		objective = { type = "survive", time = 210.0, text = "M3_OBJ" },
		settings = { max_flowers = 2, ambush = true, pickup_interval = 0.8,
			hordes = { start = 40.0, interval = 13.0, size_min = 3, size_max = 5, edges = "nsew",
				# sem ninhos a missão ficava fácil: enxame contínuo por todas as bordas até a evacuação
				after_nests = { start = 0.0, interval = 3.0, min_interval = 1.1, size_min = 2, size_max = 4, groups = 2,
					growth = 0.3, mother_chance = 0.03 } } },
		map = [
			".......................^^...............",
			"..N...........,,,.................N.....",
			"....^^........,,,.......................",
			".........=========++=========,,,........",
			".........=..................=,,,........",
			".....fff.=.==............==.=...fff.....",
			".....fFf.=...===+====+===...=...fFf.....",
			".....fff.=...=__________=...=...fff.....",
			".........=...=__s____s__=...=...........",
			"..,,,....+...+___C__G___+...+...........",
			"..,,,....=...=__s____s__=...=.....^^....",
			".........=...=__________=...=......^....",
			".....fff.=...===+====+===...=...........",
			".....fFf.=.==............==.=...........",
			".....fff.=................6.=..fff......",
			".........=========++=========..fFf......",
			".....^.........................fff......",
			"....^^............,,,...................",
			"..N...............,,,............N......",
			"........................................",
		],
	},
	{
		id = "mb", name = "MB_NAME", theme = "canyon", ambience = "afternoon",
		briefing = [
			"MB_BRIEF_1",
			"MB_BRIEF_2",
			"MB_BRIEF_3",
			"MB_BRIEF_4",
		],
		objective = { type = "escort", text = "MB_OBJ" },
		settings = { max_flowers = 2, ambush = true, pickup_interval = 1.4, nest_rate = 0.8,
			explosives_break_walls = true, # granadas e plasma derrubam as barricadas '=' (só nesta missão)
			# escolta = defesa: hordas até o fim, pesadas (playtest 2026-12-08: no Soldado passava fácil); sem ninhos
			# ficam um pouco mais leves (recompensa por desviar da estrada); matriarcas pelo norte e pelo sul
			hordes = { start = 30.0, interval = 9.0, min_interval = 2.8, size_min = 3, size_max = 6, groups = 2,
				edges = "ns", mother_chance = 0.06, growth = 0.28,
				mothers = { start = 60.0, interval = 40.0, edges = "ns", escort = 3 },
				after_nests = { interval = 10.0, size_min = 3, size_max = 5, growth = 0.2, mother_chance = 0.0 } },
			pressure = { facil = 0.85, normal = 1.15, dificil = 1.4 } },
		map = [
			"########....#######...####...###########",
			"######........####.....##......#########",
			"####...........##...............###..###",
			"###..........N......,,..........^.....##",
			"##...N...................x.....^^......#",
			"#........::::=::::................N.....",
			".........:.......:...fff5...............",
			"......,,.:..###1.:...fFf................",
			"..Cs..,..:.####..:...fff...::::::::::E..",
			".s.......:.###...:..###....:..3.........",
			"..G:::::::.......:..####...=............",
			".s..s............=..####...:..####ff....",
			"......6..........:......,,.:..####fF....",
			".......xx........:.........:...###......",
			"....^^...........:::::::::::............",
			"##..^^^........................,,......#",
			"###...................N......x.......###",
			"####..........##........###........#####",
			"#####.......#####......#####......######",
			"#######....#######....########...#######",
		],
	},
	{
		id = "m4", name = "M4_NAME", theme = "desert", ambience = "storm",
		briefing = [
			"M4_BRIEF_1",
			"M4_BRIEF_2",
			"M4_BRIEF_3",
			"M4_BRIEF_4",
			"M4_BRIEF_5",
		],
		objective = { type = "hold", kills = 650, text = "M4_OBJ" },
		settings = { max_flowers = 3, ambush = false, pickup_interval = 0.8,
			pressure = { facil = 0.7 }, # Recruta mais leve; Soldado/Veterano no padrão
			ease = { dificil = 0.85 }, # Veterano 15% mais leve (playtest 2026-12-07)
			# enxame contínuo por várias frentes desde o começo (2 grupos por onda); sem ninhos, 3 grupos e mais rápido
			hordes = { start = 10.0, interval = 3.8, min_interval = 1.0, size_min = 3, size_max = 5, groups = 2,
				edges = "nwe", mother_chance = 0.1, growth = 0.315, # crescimento −10% (playtest 2026-11-23)
				after_nests = { interval = 2.4, min_interval = 0.8, groups = 3, growth = 0.405 } } },
		map = [
			"........................................",
			".....N.....^^.......N......^^...........",
			"............^..............^......N.....",
			"........fff....,,,...........fff........",
			"........fFf....,,,.....,,,...fFf........",
			"........fff............,,,...fff........",
			"##....................................##",
			"##====+======+======+=====+======+====##",
			"##..........T..............T..........##",
			"##.........s................s.........##",
			"##....................................##",
			"##==+=======+======+=======+=======+==##",
			".........T....................T.........",
			"...,,,,..........s....s.................",
			"...,,,,...s..................s...,,,....",
			"..............===+====+===.......,,,....",
			".....1........=____T_____=..............",
			"..............+_C___G____+........6.....",
			"..............=__________=..............",
			"..............============..............",
		],
	},
	{
		id = "md", name = "MD_NAME", theme = "cave", ambience = "cave",
		briefing = [
			"MD_BRIEF_1",
			"MD_BRIEF_2",
			"MD_BRIEF_3",
			"MD_BRIEF_4",
		],
		objective = { type = "retrieve", text = "MD_OBJ" },
		# labirinto de corredores de 2 casas (o tanque passa) e vãos de 1 (só infantaria), fechados por teias 'w'
		settings = { max_flowers = 2, ambush = false, pickup_interval = 1.8, nest_rate = 0.9, # poucos itens soltos
			webs_regrow = 45.0, # teia derrubada volta em 45 s sem humano a 3 casas: pesa na volta com o cristal
			sandbags = true, # os sacos de areia estreiam aqui (playtest de 2026-12-12)
			# playtest de 2026-12-12: nada nasce perto do pouso (sem emboscadas, sem horda pela boca da caverna). Até o
			# cristal, só os ninhos; com ele na mão, as hordas e as matriarcas sobem pela toca de baixo (borda sul,
			# colunas 25–26) e caçam quem volta para a boca da caverna
			hordes = { start = 99999.0, interval = 9.0, size_min = 3, size_max = 6, edges = "s", mother_chance = 0.0,
				after_crystal = { start = 0.0, interval = 4.0, min_interval = 1.6, size_min = 3, size_max = 6,
					groups = 3, edges = "s", growth = 0.3, mother_chance = 0.05,
					mothers = { start = 0.0, interval = 25.0, edges = "s", escort = 3 } } },
			# playtest de 2026-12-08: faltava horda no Soldado e no Veterano
			pressure = { facil = 0.85, normal = 1.3, dificil = 1.55 } },
		map = [
			"######################^^#..#############",
			"#^....#...........#....................#",
			"#...,.#.........,.#....................#",
			"#..#..#..####..#..#..#..N..##########..#",
			"#.....#...,.#ww#.....#...........,.....#",
			"#.....#...6.#..#.....#.................#",
			"#..#..#ww####..################w#####ww#",
			".........#......fF#w..........#........^",
			"..s..s...#..,...Nf#w..........#........#",
			"......####..^.....#..##########^.......#",
			"...C..#.......~~4.#.....#...5.#....H...#",
			".....s#.......~~..#.....#.....#........#",
			".E....#..####..#..####..#..####.....,..#",
			"...R......w.#..#....,......#,.w..N.....#",
			"....s.....w.#..#...........#..w........^",
			"#..##########..#..####.....#..#######ww#",
			"#.......,......#........N..#~~....fFf..#",
			"^..............#......^...^#.......f...#",
			"#########################..#############",
			"#########################..#############",
		],
	},
	{
		id = "m5", name = "M5_NAME", theme = "desert", ambience = "dusk",
		briefing = [
			"M5_BRIEF_1",
			"M5_BRIEF_2",
			"M5_BRIEF_3",
			"M5_BRIEF_4",
			"M5_BRIEF_5",
		],
		objective = { type = "survive", time = 240.0, text = "M5_OBJ" },
		settings = { max_flowers = 3, ambush = false, pickup_interval = 0.7, troops_bonus = 4,
			pressure = { normal = 1.3, dificil = 1.5 }, # Soldado +30% desde o início; Veterano bem acima
			ease = { dificil = 0.85 }, # Veterano 15% mais leve (playtest 2026-12-07)
			# enxame quase contínuo: grupos pequenos a cada ~2 s, que crescem e ficam mais frequentes com o tempo
			hordes = { start = 20.0, interval = 2.0, min_interval = 0.7, size_min = 2, size_max = 3, edges = "nsew",
				mother_chance = 0.04, growth = 0.42 } },
		map = [
			"....~~~~~~~~~~~~........~~~~~~~~~~~~....",
			"....===============++===============....",
			"....==.....,,,,...................==....",
			"~...=..T........................T..=...~",
			"~...=....=====+================....=...~",
			"~...=....=..........s.........=.f1f=...~",
			"~...=....+s........T.........s=.fFf=...~",
			"~...=....=....============....=.fff=...~",
			"....=....=....=_s_____s__=....=....=....",
			"....+....=.T..=_____G____+...s=....+....",
			"....+....=s...+__C_______=..T.=....+....",
			"....=....=....=_6______T_=....=....=....",
			"~...=fff.=....============....=....=...~",
			"~...=fFf.=s.........T........s+....=...~",
			"~...=fff.=.........s..........=....=...~",
			"~...=....================+=====....=...~",
			"~...=..T........................T..=...~",
			"....==...................,,,,.....==....",
			"....===============++===============....",
			"....~~~~~~~~~~~~........~~~~~~~~~~~~....",
		],
	},
	{
		id = "me", name = "ME_NAME", theme = "temple", ambience = "night",
		briefing = [
			"ME_BRIEF_1",
			"ME_BRIEF_2",
			"ME_BRIEF_3",
			"ME_BRIEF_4",
			"ME_BRIEF_5",
		],
		objective = { type = "retrieve", text = "ME_OBJ" }, # 'K': cristal no altar, sem coração
		settings = { max_flowers = 2, ambush = false, pickup_interval = 1.8, # poucos itens soltos
			sandbags = true, # libera os sacos de areia montáveis (daqui até o fim da campanha)
			extraction_wait = 45.0, # a nave chega 45 s depois de o cristal entrar na zona de 'E'
			# depois do alarme o templo se defende: o teto desaba em cima de quem está da coluna 18 para a direita
			# (Bal.COLLAPSE) e as sentinelas mortas brotam de novo nos nichos vazios (Bal.SENTINEL_REGROW)
			collapse = { from_col = 18 }, sentinel_regrow = true,
			# hordas a missão inteira (com ou sem ninhos), metade saindo do santuário em volta do cristal;
			# matriarcas pelas laterais (norte e sul); depois do alarme, ondas pesadas com pausas curtas
			hordes = { always = true, start = 20.0, interval = 8.0, min_interval = 2.5, size_min = 3, size_max = 5,
				groups = 2, edges = "nsw", growth = 0.3, mother_chance = 0.0,
				spots = [[37, 5], [37, 15], [38, 8], [38, 12]], spot_share = 0.5,
				mothers = { start = 40.0, interval = 32.0, after = 16.0, edges = "ns", escort = 4 },
				after_crystal = { start = 0.0, interval = 3.5, min_interval = 1.8, size_min = 3, size_max = 5,
					groups = 2, growth = 0.25, spot_share = 0.3,
					waves = { on = 25.0, off = 7.0 } } }, # ondas com pausa: a calma é a hora dos sacos de areia
			# playtest 2026-12-11: "mesmo no Soldado é super simples"
			pressure = { facil = 0.8, normal = 1.2, dificil = 1.5 } },
		map = [
			"^^^.....................................",
			"^^^.......##..N...######################",
			"......R...##......#___D___##############",
			"..s.C.xx.........._____________w___#####",
			".....s.........,,.#__#___#__######_____#",
			"...s..s...........#_________######_D___#",
			"...##...6..fxx....#D________######_____#",
			"...##.....fFf.....#__#___#__#D##D#_____#",
			"...........f......#_________w________D_#",
			".....,,...........__5_______w________^_#",
			"......:,::::::::::__________w_______K^_#",
			"......:...........__________w________^_#",
			"...:::...x...##...#_________w________D_#",
			"...:.........##.4.#__#___#__#D##D#_____#",
			"...:...1..........#D________######_____#",
			"...:.x.....,,.....#_________######_D___#",
			"...E..........xx..#__#___#__######_____#",
			"........##........#_____D______w___#####",
			"........##..N..^^^######################",
			"........................................",
		],
	},
	{
		# DESEMBARQUE NA PRAIA FERRUGEM (docs/ideias/FASE_DESEMBARQUE.md): o pelotão chega pelo mar ('o') sob o fogo
		# das arqueiras dos poleiros 'P' no penhasco, sobe pelas rampas e derruba a casamata 'Q'. A bandeira 'B'
		# leva a cabeça de praia para o planalto.
		id = "mf", name = "MF_NAME", theme = "beach", ambience = "overcast",
		briefing = [
			"MF_BRIEF_1",
			"MF_BRIEF_2",
			"MF_BRIEF_3",
			"MF_BRIEF_4",
			"MF_BRIEF_5",
		],
		objective = { type = "demolish", text = "MF_OBJ" },
		settings = { max_flowers = 0, ambush = false, pickup_interval = 1.6, nest_rate = 0.6, sandbags = true,
			bug_difficulty = "dificil", # difícil por padrão: insetos sempre no Veterano; a escolhida só muda o apoio
			beach_pressure = true, # hordas ×1,5 com os 6 poleiros de pé, ×0,5 sem nenhum (Bal.LANDING)
			# lanchas por dificuldade escolhida: o grosso do desembarque, reforço periódico da reserva e o tanque
			# playtest de 2026-12-12: fluxo de reforço mais constante enquanto houver poleiro de pé (lancha pequena a cada
			# poucos segundos, sem gastar o navio); com os poleiros no chão, o reforço passa a sair da reserva do navio
			landings = { first = { facil = 10, normal = 8, dificil = 6 },
				beach_interval = { facil = 7.0, normal = 8.0, dificil = 9.0 }, beach_size = 3,
				interval = { facil = 16.0, normal = 20.0, dificil = 24.0 }, size = { facil = 4, normal = 4, dificil = 3 },
				reserve = { facil = 48, normal = 40, dificil = 32 },
				tank_every = { facil = 55.0, normal = 70.0, dificil = 85.0 } },
			# a onda de abertura desce pelas rampas e pela ravina; depois, também pela entrada atrás da casamata
			hordes = { always = true, start = 6.0, interval = 8.0, min_interval = 2.6, size_min = 3, size_max = 6,
				groups = 2, edges = "e", growth = 0.15, mother_chance = 0.05,
				spots = [[21, 4], [21, 5], [21, 14], [21, 15], [22, 9]], spot_share = 0.6,
				mothers = { start = 50.0, interval = 45.0, edges = "e", escort = 3 } } },
		map = [
			"oo..............########################",
			"oo.........w....#####..........###.....#",
			"oo........=w....P####.N........###.....#",
			"oo.........w..=.#####..#.......###.#...#",
			"oo.....................#.......###.#...#",
			"oo..........=..w.......#....N..........#",
			"oo.=====.......w#####..#...............#",
			"oo..s..=...w....P####..........P##.....#",
			"oo.s.s.=...w....#####.....##...###......",
			"oo..CR.......=.w.........B.....###..Q...",
			"oo.............w#####..........###......",
			"oo.s.s.=...w....P####.....##...###......",
			"oo..s..=...w....#####..........P##.....#",
			"oo.=====....=..w#####..#...............#",
			"oo.............w.......#....N..........#",
			"oo.......=.............#.......###.#...#",
			"oo.........w..=.#####..#.......###.#...#",
			"oo........=w....P####.N........###.....#",
			"oo..............#####..........###.....#",
			"oo..............########################",
		],
	},
	{
		# O CRISTAL DO REATOR (docs/ideias/FASE_G_CRISTAL_DO_REATOR.md): o primeiro mapa maior que a tela (80×40, a
		# câmera rola). Base em 3 anéis de muro com portões de 2 casas na primeira tela; o reator 'G' no canto de baixo
		# à esquerda; o cristal 'K' no canto oposto. Entregar o cristal ao reator liga a contagem de 2 min do cerco.
		id = "mg", name = "MG_NAME", theme = "desert", ambience = "afternoon",
		briefing = [
			"MG_BRIEF_1",
			"MG_BRIEF_2",
			"MG_BRIEF_3",
			"MG_BRIEF_4",
			"MG_BRIEF_5",
		],
		objective = { type = "reactor", text = "MG_OBJ", time = 120.0 },
		settings = { fog = true, reveal = [1, 20, 27, 38], # névoa: só a base começa revelada; ninho no escuro dorme
			max_flowers = 2, ambush = false, pickup_interval = 1.4, nest_rate = 0.8, sandbags = true, troops_bonus = 4,
			webs_regrow = 60.0,
			# a busca: leve, pelas tocas das bordas (norte, leste e sul), enquanto houver ninho
			hordes = { start = 40.0, interval = 14.0, min_interval = 5.0, size_min = 3, size_max = 5, edges = "nes",
				growth = 0.1, mother_chance = 0.03,
				# a volta com o cristal: o alarme
				after_crystal = { start = 0.0, interval = 6.0, min_interval = 2.5, size_min = 3, size_max = 6, groups = 2,
					edges = "nes", growth = 0.2, mother_chance = 0.05 },
				# o cerco do reator (2 min): o ritmo do Bastião, mais tocas coladas na muralha (no Veterano, a maioria)
				siege = { start = 0.0, interval = 2.6, min_interval = 1.1, size_min = 3, size_max = 6, groups = 3,
					edges = "nes", growth = 0.45, mother_chance = 0.08,
					spots = [[30, 24], [30, 36], [20, 20], [8, 20], [31, 30]], spot_share = { facil = 0.25, normal = 0.4, dificil = 0.75 },
					mothers = { start = 0.0, interval = 22.0, after = 22.0, edges = "nes", escort = 4,
						spots = [[30, 24], [30, 36], [20, 20], [8, 20], [31, 30]], spot_share = { facil = 0.2, normal = 0.4, dificil = 0.8 } } } },
			# alvo (sonda --probe-siege=mg): no Recruta e no Soldado as hordas tomam ~90% da base até o fim da contagem
			pressure = { facil = 1.2, normal = 1.05, dificil = 1.25 }, reactor_hp = 300.0 },
		map = [
			"##############################...###########################...#################",
			"#.....................................####.....................................#",
			"#...fFff....................3.........####........................##...........#",
			"#...ffff......................##......####.......^................##..D........#",
			"#....................^........##......####......###...............##......K....#",
			"#...................####......##......####......###...............##...........#",
			"#.........N.........####......##......####........................##...........#",
			"#...................####......##.......................N..........##w..........#",
			"#.....................................w.............................w.......D..#",
			"#.......................~~~...........w.............................w..D........",
			"#.......................~~~................................^....................",
			"#.....................................####................####..........www.....",
			"#.......###...........................####..2.............####.................#",
			"#.......###................N..........####..........................N..........#",
			"#.....................................####.....................................#",
			"#.....................................####....................5................#",
			"#.....................................####.....................................#",
			"#.....................................####.....................................#",
			"############....##############################....####################....######",
			"############....##############################....####################....######",
			"#...................................................###...4....................#",
			"#...................................................###........................#",
			"#===========++=============.........................###......^............##...#",
			"#.........................=...................###...###.....###...........##...#",
			"#..6...........T..........=.....^.............###...###.....###...........##...#",
			"#.....................T...=....###..................###...................##...#",
			"#...................s.....=....###..................###.........N..............#",
			"#=====++============....s.=....###..............................................",
			"#..................=......=...........................w.........................",
			"#...T..............=s..R..=...........................w.........................",
			"#...............T..=......+.........N....^............................fFff..6..#",
			"#................s.=..C...+.............###.....................###...ffff.....#",
			"#=======++==.......=......=.............###.........###.~~~~....###............#",
			"#..........=..1....=.s..s.=.............###.........###.~~~~....###............#",
			"#......T...=.......+......=.............###.........###.~~~~...................#",
			"#..........=.......+......=.........................###.................N......#",
			"#...G......+.......=...T..=.......6..........N......###........................#",
			"#..........+..T....=......=.........................###........................#",
			"#..........=.......=......=.........................###........................#",
			"############################################...###################...###########",
		],
	},
	{
		id = "m6", name = "M6_NAME", theme = "hive", ambience = "hive",
		briefing = [
			"M6_BRIEF_1",
			"M6_BRIEF_2",
			"M6_BRIEF_3",
			"M6_BRIEF_4",
		],
		objective = { type = "retrieve", text = "M6_OBJ" },
		settings = { max_flowers = 4, ambush = true, pickup_interval = 0.8, nest_rate = 1.2,
			sandbags = true, # liberados no Templo das Sentinelas
			ease = { dificil = 0.85 } }, # Veterano 15% mais leve (playtest 2026-12-07)
		map = [
			"########################################",
			"#______#____,,,,______#______,,,,,_____#",
			"#______#____,,,_______#_____,,,,,,_____#",
			"#___E__#______________#_____,,N,,______#",
			"#______####_#####_____#______,,,,______#",
			"#______________,,_____##########_#######",
			"#__s___________,,,______________,,,,___#",
			"#_____________________________,,,,,,,__#",
			"___C____~~~~__________________,,,H,,,__#",
			"___s____~~~~____N_____________,,,,,,,__#",
			"________~~~~______3___________,,,,,,,__#",
			"#__s__________________##_#######,,,,___#",
			"#_______________,,____#_________,,_____#",
			"#####_######____,,,___#____N____,,_____#",
			"#______#____________________,,,________#",
			"#__,,__#___________###__________#______#",
			"#_,,,,______ff_____###______________ff_#",
			"#__,,__#__fFf_______________,,,,#__fFf_#",
			"#______#___ff_______________,,,,#___ff_#",
			"########################################",
		],
	},
]


## TREINAMENTO: fase guiada passo a passo (scripts/sim/tutorial.gd). Fica fora de LIST (não entra na seleção
## nem no lobby de rede); Game.mission_index = TUTORIAL_INDEX. Mapa inspirado na M1 (deserto ao amanhecer).
const TUTORIAL_INDEX := -1
const TUTORIAL := {
	id = "tutorial", name = "TUT_NAME", theme = "desert", ambience = "dawn",
	briefing = [],
	objective = { type = "tutorial", text = "TUT_OBJ" },
	# sem hordas, emboscadas, flores ou itens aleatórios: tudo aparece quando o passo pede
	settings = { max_flowers = 0, ambush = false, pickup_interval = 999.0, nest_rate = 0.3, troops_bonus = 20 },
	map = [
			"........,,,.................##..........",
			"..##.....,,..................#,,,.......",
			"..###.........................,,........",
			"...#.................,,,................",
			"..........,,,........,,...........fff...",
			".........,,,,.....................fff...",
			"....................##............fff...",
			"....................###.................",
			".....................#..................",
			"..........................,,,...........",
			"...C.................................S..",
			"........................................",
			"....##..................................",
			"...###.......................,,.....,,..",
			"....#.....,,,.....................fff...",
			"..........,,,,....................fff...",
			"...................,,.............fff...",
			"..,,.........##...........###...........",
			".,,,........###............#...........#",
			".............#........................##",
	],
}

static func count() -> int:
	return LIST.size()


static func get_mission(i: int) -> Dictionary:
	if i == TUTORIAL_INDEX:
		return TUTORIAL
	return LIST[clampi(i, 0, LIST.size() - 1)]


## Valida dimensões e caracteres. Retorna lista de erros (vazia = ok).
static func validate(m: Dictionary) -> Array:
	var errors := []
	var amb: String = m.get("ambience", "day")
	if not Ambience.PRESETS.has(amb):
		errors.append("%s: ambience desconhecido '%s'" % [m.id, amb])
	var allowed := ".,:_fx#^~=+CsbMNHFSGET123456wDRKoPQBA"
	var map: Array = m.map
	# o mapa pode ser maior que uma tela (rolagem), nunca menor; todas as linhas do mesmo tamanho
	var cols0: int = String(map[0]).length() if not map.is_empty() else 0
	if map.size() < Bal.ROWS or cols0 < Bal.COLS:
		errors.append("%s: mapa %d×%d menor que uma tela (%d×%d)" % [m.id, cols0, map.size(), Bal.COLS, Bal.ROWS])
	var joined := ""
	for y in map.size():
		var row: String = map[y]
		if row.length() != cols0:
			errors.append("%s: linha %d tem %d colunas (esperado %d)" % [m.id, y, row.length(), cols0])
		for ch in row:
			if allowed.find(ch) < 0:
				errors.append("%s: caractere inválido '%s' na linha %d" % [m.id, ch, y])
		joined += row
	var t: String = m.objective.type
	if joined.count("C") != 1:
		errors.append("%s: precisa de exatamente 1 'C'" % m.id)
	if (t == "eliminate" or t == "nests") and joined.count("N") == 0:
		errors.append("%s: objetivo '%s' sem ninhos" % [m.id, t])
	if (t == "switches" or t == "tutorial") and joined.count("S") == 0:
		errors.append("%s: objetivo 'switches' sem relés" % m.id)
	if (t == "survive" or t == "hold") and joined.count("G") != 1:
		errors.append("%s: objetivo '%s' precisa de 1 'G'" % [m.id, t])
	if t == "hold" and int(m.objective.get("kills", 0)) <= 0:
		errors.append("%s: objetivo 'hold' precisa de 'kills' > 0" % m.id)
	if t == "escort":
		if joined.count("G") != 1 or joined.count("E") != 1:
			errors.append("%s: objetivo 'escort' precisa de 1 'G' e 1 'E'" % m.id)
		elif road_path(map).is_empty():
			errors.append("%s: estrada ':' não liga 'G' a 'E'" % m.id)
	if t == "retrieve" and (joined.count("H") + joined.count("K") != 1 or joined.count("E") != 1):
		errors.append("%s: objetivo 'retrieve' precisa de 1 'E' e exatamente 1 'H' ou 1 'K'" % m.id)
	if t == "reactor" and (joined.count("K") != 1 or joined.count("G") != 1):
		errors.append("%s: objetivo 'reactor' precisa de 1 cristal 'K' e 1 reator 'G'" % m.id)
	if t == "demolish" and joined.count("Q") == 0:
		errors.append("%s: objetivo 'demolish' sem casamata 'Q'" % m.id)
	if joined.count("R") > 1:
		errors.append("%s: no máximo 1 'R' (o tanque inicial)" % m.id)
	var s: Dictionary = m.get("settings", {})
	if s.has("hordes"):
		var hz: Dictionary = s.hordes
		for k in ["start", "interval", "size_min", "size_max", "edges"]:
			if not hz.has(k):
				errors.append("%s: settings.hordes sem '%s'" % [m.id, k])
	return errors


## Estrada do comboio: casas (Vector2i) de 'G' até 'E' andando só por ':' e '=' (barricadas na estrada).
## Vazio se não houver ligação. Busca em largura (4 vizinhos): sempre o mesmo caminho para o mesmo mapa.
static func road_path(map: Array) -> Array:
	var start := Vector2i(-1, -1)
	var goal := Vector2i(-1, -1)
	for y in map.size():
		var row: String = map[y]
		for x in row.length():
			if row[x] == "G":
				start = Vector2i(x, y)
			elif row[x] == "E":
				goal = Vector2i(x, y)
	if start.x < 0 or goal.x < 0:
		return []
	var prev := { start: start }
	var queue: Array = [start]
	var dirs: Array = [Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0)]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		if c == goal:
			break
		for d in dirs:
			var n: Vector2i = c + d
			if n.y < 0 or n.y >= map.size() or n.x < 0 or n.x >= String(map[n.y]).length() or prev.has(n):
				continue
			var ch: String = String(map[n.y])[n.x]
			if ch == ":" or ch == "=" or ch == "E":
				prev[n] = c
				queue.append(n)
	if not prev.has(goal):
		return []
	var path: Array = [goal]
	var cur: Vector2i = goal
	while cur != start:
		cur = prev[cur]
		path.push_front(cur)
	return path
