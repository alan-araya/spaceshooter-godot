extends Node
## Estado global entre telas: jogadores, dificuldade, missão atual, méritos e progresso salvo.

const SAVE_PATH := "user://enxame2199.cfg"

var players := 1 # jogadores neste PC na partida (1 em SINGLEPLAYER, local_players no co-op)
var local_players := 2 # escolha do co-op neste PC (MULTIPLAYER), 2 a 4
var difficulty := "normal"
var mission_index := 0
var merit_total := 0
## Progresso por id de missão (a ordem da campanha pode ganhar missões no meio sem bagunçar o que já foi jogado).
var completed := {} # id -> true
var unlocked_ids := {} # id -> true (liberadas além da regra "a anterior foi concluída")
## Saves antigos (formato 1) guardavam o índice na ordem original de 6 missões.
const OLD_ORDER := ["m1", "m2", "m3", "m4", "m5", "m6"]
const SAVE_FORMAT := 2
var tutorial_seen := false # manual de campo já mostrado antes da primeira missão
var tutorial_offered := false # a pergunta "quer fazer o treinamento?" já foi respondida
var tutorial_done := false # fase de treinamento concluída
var language := "" # código de LANGUAGES; vazio = ainda não escolhido (usa DEFAULT_LANGUAGE)
const DEFAULT_LANGUAGE := "en_US"

## Idiomas do jogo, na ordem do botão IDIOMA, com o nome no próprio idioma (não se traduz).
## Colunas de i18n/strings.csv. Frase sem tradução num idioma cai no pt-BR (locale/fallback).
const LANGUAGES := ["en_US", "pt_BR", "pt_PT", "es", "de", "ja", "zh_CN"]
const LANGUAGE_NAMES := {
	pt_BR = "Português (Brasil)", en_US = "English", es = "Español", pt_PT = "Português (Portugal)",
	de = "Deutsch", ja = "日本語", zh_CN = "简体中文",
}
## Qualidade gráfica: 2 = alto (tudo), 1 = médio (menos luzes), 0 = baixo (sem luzes dinâmicas nem brilho).
var gfx := 2
## Volumes (0..1) dos canais de áudio: geral, música, efeitos do jogo e sons da interface (Sfx.apply_volumes).
var volume := { master = 1.0, music = 0.6, sfx = 0.75, ui = 0.8 }
const VOLUME_KEYS := ["master", "music", "sfx", "ui"]
var room_server := "" # servidor de salas do modo online (URL); vazio = Net.ROOM_SERVER_DEFAULT
var last_room := "" # último código de sala digitado

const GFX_LABELS := ["GFX_LOW", "GFX_MEDIUM", "GFX_HIGH"] # chaves de i18n
const GFX_KEYS := { baixo = 0, medio = 1, alto = 2 }


func _ready() -> void:
	load_save()
	set_language(language if language != "" else DEFAULT_LANGUAGE)


func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	merit_total = cfg.get_value("progress", "merit", 0)
	load_progress(cfg)

	players = cfg.get_value("options", "players", 1)
	local_players = clampi(int(cfg.get_value("options", "local_players", maxi(2, players))), 2, 4)
	difficulty = cfg.get_value("options", "difficulty", "normal")
	gfx = clampi(cfg.get_value("options", "gfx", 2), 0, 2)
	tutorial_seen = cfg.get_value("progress", "tutorial_seen", false)
	tutorial_offered = cfg.get_value("progress", "tutorial_offered", false)
	tutorial_done = cfg.get_value("progress", "tutorial_done", false)
	language = cfg.get_value("options", "language", "")
	room_server = cfg.get_value("options", "room_server", "")
	last_room = cfg.get_value("options", "last_room", "")
	for k in VOLUME_KEYS:
		volume[k] = clampf(float(cfg.get_value("audio", k, volume[k])), 0.0, 1.0)


## Progresso (missões concluídas e liberadas). Converte saves do formato 1 (índice na ordem antiga de 6 missões).
func load_progress(cfg: ConfigFile) -> void:
	var fmt: int = cfg.get_value("progress", "format", 1)
	var raw_completed: Dictionary = cfg.get_value("progress", "completed", {})
	if fmt < 2:
		completed = {}
		for k in raw_completed:
			if typeof(k) == TYPE_INT and int(k) >= 0 and int(k) < OLD_ORDER.size():
				completed[OLD_ORDER[int(k)]] = true
		unlocked_ids = {}
		var n_unlocked: int = cfg.get_value("progress", "unlocked", 1)
		for i in mini(n_unlocked, OLD_ORDER.size()):
			unlocked_ids[OLD_ORDER[i]] = true
	else:
		completed = raw_completed
		unlocked_ids = cfg.get_value("progress", "unlocked_ids", {})


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "merit", merit_total)
	cfg.set_value("progress", "format", SAVE_FORMAT)
	cfg.set_value("progress", "completed", completed)
	cfg.set_value("progress", "unlocked_ids", unlocked_ids)
	cfg.set_value("options", "players", players)
	cfg.set_value("options", "local_players", local_players)
	cfg.set_value("options", "difficulty", difficulty)
	cfg.set_value("options", "gfx", gfx)
	cfg.set_value("progress", "tutorial_seen", tutorial_seen)
	cfg.set_value("progress", "tutorial_offered", tutorial_offered)
	cfg.set_value("progress", "tutorial_done", tutorial_done)
	cfg.set_value("options", "language", language)
	cfg.set_value("options", "room_server", room_server)
	cfg.set_value("options", "last_room", last_room)
	for k in VOLUME_KEYS:
		cfg.set_value("audio", k, volume[k])
	cfg.save(SAVE_PATH)


## Primeira vez: sem histórico de jogo e sem ter respondido à pergunta do treinamento.
func first_run() -> bool:
	return not tutorial_offered and not tutorial_done and completed.is_empty() and merit_total == 0


func mission_won(index: int, merit: int) -> void:
	merit_total += merit
	if index >= 0 and index < Missions.count():
		completed[Missions.get_mission(index).id] = true
		if index + 1 < Missions.count():
			unlocked_ids[Missions.get_mission(index + 1).id] = true
	save()


func is_completed(index: int) -> bool:
	return index >= 0 and index < Missions.count() and completed.has(Missions.get_mission(index).id)


## Liberada: a primeira, as já liberadas ou concluídas e a que vem depois de uma concluída (uma missão nova
## inserida na campanha abre sozinha para quem já passou da anterior).
func is_unlocked(index: int) -> bool:
	if index <= 0:
		return true
	if index >= Missions.count():
		return false
	var id: String = Missions.get_mission(index).id
	return unlocked_ids.has(id) or completed.has(id) or completed.has(Missions.get_mission(index - 1).id)


func add_merit(merit: int) -> void:
	merit_total += merit
	save()


func spend_merit(amount: int) -> bool:
	if merit_total < amount:
		return false
	merit_total -= amount
	save()
	return true


## Idioma do sistema mapeado para um dos idiomas do jogo. Hoje a primeira execução abre em DEFAULT_LANGUAGE
## (inglês); fica aqui para um futuro "usar o idioma do sistema".
static func system_language() -> String:
	var loc := OS.get_locale() # ex.: "pt_BR", "pt_PT", "es_MX", "de_AT", "ja_JP", "zh_CN", "zh_TW"
	var lang := OS.get_locale_language()
	if loc == "pt_PT":
		return "pt_PT"
	match lang:
		"pt":
			return "pt_BR"
		"es":
			return "es"
		"de":
			return "de"
		"ja":
			return "ja"
		"zh":
			return "zh_CN"
		"en":
			return "en_US"
	return "en_US"


func set_language(code: String) -> void:
	if not LANGUAGES.has(code):
		code = DEFAULT_LANGUAGE
	language = code
	TranslationServer.set_locale(code)


func cycle_language() -> void:
	set_language(LANGUAGES[(LANGUAGES.find(language) + 1) % LANGUAGES.size()])
	save()
