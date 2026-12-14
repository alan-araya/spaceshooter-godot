class_name IntroPlayer
extends Control
## FILME DE ABERTURA (só na tela CRÉDITOS; antes do menu vem o splash do estúdio) e vídeos de "carregamento" das
## missões com intro (só um jogador, fora da rede):
## tela cheia, toca uma vez e some. Qualquer tecla, botão do controle ou clique pula (depois de 0,4 s, para o toque
## que abriu o vídeo não pular na hora). Os vídeos ficam em res://assets/video/intro_<nome>.ogv (Theora; gerados no
## fal.ai pelo tools/fal_video.py e convertidos com ffmpeg). O vídeo não tem texto: a legenda virá por chave de i18n.

signal finished

var player: VideoStreamPlayer
var hint: Label
var _t := 0.0
var _done := false


static func path_for(intro_name: String) -> String:
	return "res://assets/video/intro_%s.ogv" % intro_name


static func has_video(intro_name: String) -> bool:
	return ResourceLoader.exists(path_for(intro_name))


func setup(intro_name: String) -> void:
	name = "Intro"
	UiKit.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	UiKit.full_rect(bg)
	add_child(bg)
	player = VideoStreamPlayer.new()
	player.stream = load(path_for(intro_name))
	player.expand = true
	UiKit.full_rect(player)
	player.bus = "Music" # o volume da música (menu ÁUDIO) vale para a trilha do vídeo
	player.finished.connect(_finish)
	add_child(player)
	hint = UiKit.label(L.t("INTRO_SKIP"), 14, UiKit.DIM)
	hint.position = Vector2(1280 - 230, 720 - 34)
	hint.modulate.a = 0.0
	add_child(hint)
	player.play()


func _process(dt: float) -> void:
	_t += dt
	hint.modulate.a = clampf((_t - 1.0) * 2.0, 0.0, 0.8)


func _input(event: InputEvent) -> void:
	if _done or _t < 0.4:
		return
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventJoypadButton and event.pressed) \
		or (event is InputEventMouseButton and event.pressed)
	if press:
		get_viewport().set_input_as_handled()
		_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	player.stop()
	finished.emit()
	queue_free()
