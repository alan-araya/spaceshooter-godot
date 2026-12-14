extends Node
## Grava um vídeo .ogv a partir de uma sequência de quadros + um WAV, com o Movie Maker do próprio Godot (o mesmo
## libtheora que o jogo usa para tocar; o Theora do ffmpeg 8.1 sai corrompido). Projeto à parte (tools/movie), chamado
## pelo tools/build_intro_video.py:
##   godot --path tools/movie --write-movie <saida.ogv> --fixed-fps 24 -- --frames=<pasta com 0001.jpg...> [--audio=<wav>]

var frames: PackedStringArray = []
var rect: TextureRect
var i := 0


func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv := a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1]
	var dir: String = args.get("frames", "")
	for f in DirAccess.get_files_at(dir):
		if f.get_extension().to_lower() in ["jpg", "jpeg", "png"]:
			frames.append(dir.path_join(f))
	frames.sort()
	rect = TextureRect.new()
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.size = Vector2(1280, 720)
	add_child(rect)
	if args.has("audio"):
		var snd := AudioStreamPlayer.new()
		snd.stream = AudioStreamWAV.load_from_file(String(args.audio))
		add_child(snd)
		snd.play()
	_show(0)


func _show(k: int) -> void:
	if k < frames.size():
		rect.texture = ImageTexture.create_from_image(Image.load_from_file(frames[k]))


func _process(_dt: float) -> void:
	i += 1
	if i >= frames.size():
		get_tree().quit()
		return
	_show(i)
