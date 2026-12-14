class_name Splash
extends Control
## SPLASH antes do menu: logo do estúdio (Capturados Team) e "By Capturados Team with <3" em fundo preto. Aparece,
## fica parado e some (3 s no total); qualquer tecla, botão do controle ou clique adianta o fim. Não aparece sem
## janela (testes) nem com -- --no-intro. O filme de abertura não toca mais aqui: fica em CRÉDITOS.

signal finished

const LOGO := "res://assets/ui/studio_logo.png"
const FADE_IN := 0.6
const HOLD := 1.8
const FADE_OUT := 0.6
const HEART := "ff4060" # o "<3" da mensagem sai nesta cor

var _t := 0.0
var _out_at := -1.0 # quando começou a sumir
var _out_len := FADE_OUT
var _done := false
var _content: Control


func setup() -> void:
	name = "Splash"
	theme = UiKit.theme()
	UiKit.full_rect(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	UiKit.full_rect(bg)
	add_child(bg)
	var center := CenterContainer.new()
	UiKit.full_rect(center)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	center.add_child(box)
	if ResourceLoader.exists(LOGO):
		box.add_child(logo_rect(300))
	var by := RichTextLabel.new()
	by.bbcode_enabled = true
	by.fit_content = true
	by.scroll_active = false
	by.autowrap_mode = TextServer.AUTOWRAP_OFF
	by.custom_minimum_size = Vector2(900, 0)
	by.add_theme_font_size_override("normal_font_size", 24)
	by.add_theme_color_override("default_color", UiKit.TEXT)
	by.text = "[center]%s[/center]" % L.t("SPLASH_BY").replace("<3", "[color=#%s]<3[/color]" % HEART)
	box.add_child(by)
	_content = center
	_content.modulate.a = 0.0


## Logo do estúdio com `height` px de altura, centrado (também usado em CRÉDITOS).
static func logo_rect(height: float) -> TextureRect:
	var logo := TextureRect.new()
	logo.texture = load(LOGO)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, height)
	return logo


func _process(dt: float) -> void:
	if _done:
		return
	_t += dt
	if _out_at < 0.0 and _t >= FADE_IN + HOLD:
		_out_at = _t
	var a := clampf(_t / FADE_IN, 0.0, 1.0)
	if _out_at >= 0.0:
		var k := (_t - _out_at) / _out_len
		if k >= 1.0:
			_finish()
			return
		a = minf(a, 1.0 - k)
	_content.modulate.a = a


func _input(event: InputEvent) -> void:
	if _done or _t < 0.3:
		return
	var press: bool = (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventJoypadButton and event.pressed) \
		or (event is InputEventMouseButton and event.pressed)
	if press:
		get_viewport().set_input_as_handled()
		if _out_at < 0.0: # pular: some rápido a partir de onde está
			_out_at = _t
			_out_len = 0.25


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	queue_free()
