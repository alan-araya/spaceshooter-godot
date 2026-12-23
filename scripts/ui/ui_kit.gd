class_name UiKit
extends RefCounted
## Tema e helpers de interface (metal escuro com rebites, destaque âmbar). Tudo em código
## para ser fácil trocar por um Theme .tres depois.

const AMBER := Color("ffc94a")
const TEXT := Color("f2ead8")
const DIM := Color("9a958a")
const PANEL := Color(0.09, 0.09, 0.11, 0.92)
const METAL := Color("2c3038")
const METAL_HI := Color("4a505b")

static var _theme: Theme


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font_size = 18
	var normal := _box(METAL, METAL_HI, 2)
	var hover := _box(Color("3a3f49"), AMBER, 2)
	var pressed := _box(Color("22252b"), AMBER, 2)
	var disabled := _box(Color("1d1f24"), Color("33363d"), 2)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb: StyleBox = normal
		match st:
			"hover", "focus":
				sb = hover
			"pressed":
				sb = pressed
			"disabled":
				sb = disabled
		t.set_stylebox(st, "Button", sb)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", AMBER)
	t.set_color("font_focus_color", "Button", AMBER)
	t.set_color("font_pressed_color", "Button", AMBER)
	t.set_color("font_disabled_color", "Button", Color("5c5a55"))
	t.set_font_size("font_size", "Button", 20)
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", Color(0, 0, 0, 0.85))
	t.set_constant("outline_size", "Label", 4)
	t.set_stylebox("panel", "PanelContainer", _box(PANEL, METAL_HI, 2, 14))
	# controles deslizantes (menu ÁUDIO): trilho escuro, parte cheia em âmbar, contorno âmbar quando em foco
	var track := StyleBoxFlat.new()
	track.bg_color = Color("15171b")
	track.border_color = METAL_HI
	track.set_border_width_all(1)
	track.set_corner_radius_all(3)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = AMBER.darkened(0.25)
	var fill_hi := track.duplicate() as StyleBoxFlat
	fill_hi.bg_color = AMBER
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = AMBER
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(4)
	focus.expand_margin_left = 6
	focus.expand_margin_right = 6
	focus.expand_margin_top = 4
	focus.expand_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill_hi)
	t.set_stylebox("focus", "HSlider", focus)
	_theme = t
	return t


static func _box(bg: Color, border: Color, bw: int, margin: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = margin + 8
	sb.content_margin_right = margin + 8
	sb.content_margin_top = margin
	sb.content_margin_bottom = margin
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 4
	return sb


static func label(text: String, size: int = 18, color: Color = TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l


## Texto que quebra a linha dentro de `width`. Use em toda frase longa: uma `label` comum não quebra e estica o
## painel para fora da tela. A largura já fica aplicada, então a altura pode ser medida na hora (sem esperar o layout).
static func paragraph(text: String, width: float, size: int = 18, color: Color = TEXT) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	l.size = Vector2(width, 0)
	return l


static func button(text: String, cb: Callable, min_w: int = 360) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(min_w, 46)
	b.pressed.connect(cb)
	b.focus_entered.connect(func(): Sfx.play("ui_move"))
	return b


## Botão da opção escolhida numa linha de opções (dificuldade, jogadores): fundo âmbar escuro e borda âmbar grossa.
static func mark_selected(b: Button) -> void:
	var sel := _box(Color("4a3a16"), AMBER, 3)
	for st in ["normal", "hover", "focus", "pressed"]:
		b.add_theme_stylebox_override(st, sel)
	for fc in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(fc, AMBER)


static func full_rect(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
