extends RefCounted
# Gaya dan animasi UI bersama.

const PAPER := Color("f2e8cf")
const INK := Color("38291c")
const BRICK := Color("a8432f")
const DARK := Color(0.09,0.07,0.06,0.82)

const GOLD := Color("e8c583")
const GLASS := Color(0.07,0.055,0.05,0.42)

static func box(c: Color, radius := 14, pad := 12, edge := true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new(); s.bg_color = c; s.set_corner_radius_all(radius)
	s.content_margin_left = pad; s.content_margin_right = pad
	s.content_margin_top = pad*0.55; s.content_margin_bottom = pad*0.55
	if edge:
		s.border_color = Color(GOLD,0.38); s.set_border_width_all(1)
	return s

static func serif() -> SystemFont:
	var f := SystemFont.new(); f.font_names = PackedStringArray(["serif","Noto Serif"])
	return f

static func theme() -> Theme:
	var t := Theme.new(); t.default_font_size = 15
	t.set_stylebox("normal","Button",box(GLASS))
	t.set_stylebox("hover","Button",box(GLASS))
	t.set_stylebox("pressed","Button",box(Color(BRICK,0.9)))
	for k in ["font_color","font_hover_color","font_pressed_color"]: t.set_color(k,"Button",PAPER)
	t.set_stylebox("panel","PanelContainer",box(Color(0.07,0.055,0.05,0.8),18,16))
	t.set_stylebox("normal","LineEdit",box(Color(1,1,1,0.08),12))
	t.set_stylebox("focus","LineEdit",StyleBoxEmpty.new())
	t.set_color("font_color","LineEdit",PAPER)
	t.set_color("font_color","Label",PAPER)
	t.set_color("font_shadow_color","Label",Color(0,0,0,0.45))
	t.set_constant("separation","VBoxContainer",8)
	t.set_constant("separation","HBoxContainer",8)
	return t

static func primary(b: Button) -> void:
	for k in ["normal","hover"]: b.add_theme_stylebox_override(k,box(Color(BRICK,0.88)))

static func chip(l: Label, size := 13) -> void:
	l.add_theme_stylebox_override("normal",box(GLASS,12,12))
	l.add_theme_font_size_override("font_size",size)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

static func title(l: Label, size: int) -> void:
	l.add_theme_font_override("font",serif()); l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",GOLD)

# panel samping: menempel di kanan supaya pemandangan tetap kelihatan
static func drawer(c: Control, width: float) -> void:
	c.set_meta("drawer",width)
	c.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	c.offset_left = -width; c.offset_right = 0; c.offset_top = 0; c.offset_bottom = 0

static func bounce(b: Button) -> void:
	var to := func(s: float, time: float):
		b.pivot_offset = b.size*0.5
		b.create_tween().tween_property(b,"scale",Vector2.ONE*s,time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	b.button_down.connect(func(): to.call(0.92,0.08))
	b.button_up.connect(func(): to.call(1.0,0.22))

# muncul: panel samping bergeser masuk, lainnya membesar halus
static func appear(c: Control) -> void:
	c.visible = true; c.modulate.a = 0.0
	var t := c.create_tween().set_parallel()
	t.tween_property(c,"modulate:a",1.0,0.2)
	if c.has_meta("drawer"):
		var w: float = c.get_meta("drawer")
		c.offset_left = -w+70; c.offset_right = 70
		t.tween_property(c,"offset_left",-w,0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(c,"offset_right",0.0,0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		c.scale = Vector2.ONE*0.94; c.pivot_offset = Vector2(c.size.x*0.5,0)
		t.tween_property(c,"scale",Vector2.ONE,0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

static func toggle(c: Control) -> void:
	if not c.visible:
		appear(c); return
	var t := c.create_tween()
	t.tween_property(c,"modulate:a",0.0,0.12)
	t.tween_callback(c.hide)
