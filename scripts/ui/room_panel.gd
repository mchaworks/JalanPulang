extends CanvasLayer
# Tombol atas, panel room + daftar anggota, dan tombol bicara.
const Ui := preload("res://scripts/ui/ui.gd")
signal enter_requested(code: String, create: bool, nick: String)

const PROFILE := "user://profile.cfg"

var voice: Node
var convoy: Node
var bar := HBoxContainer.new()
var panel := PanelContainer.new()
var status := Label.new()
var name_box := LineEdit.new()
var code_box := LineEdit.new()
var member_box := VBoxContainer.new()
var talk_btn: Button
var talk_finger := -1
var last_status := ""

static func button(parent: Node, t: String, f: Callable) -> Button:
	var b := Button.new(); b.text = t; b.custom_minimum_size = Vector2(90,40)
	b.focus_mode = Control.FOCUS_NONE; parent.add_child(b)
	Ui.bounce(b)
	if f.is_valid(): b.pressed.connect(f)
	return b

func setup(voice_node: Node, convoy_node: Node) -> void:
	voice = voice_node; convoy = convoy_node
	convoy.changed.connect(refresh_members)

func _ready() -> void:
	layer = 3
	var skin := Ui.theme()
	for c in [status,bar,panel]: c.theme = skin
	Ui.chip(status,12)
	add_child(status); status.text = "Solo"
	status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	status.grow_horizontal = Control.GROW_DIRECTION_BOTH; status.offset_top = 14
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH; bar.offset_top = 10
	talk_btn = button(self,"Tahan: bicara",Callable()); talk_btn.theme = skin
	talk_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	talk_btn.offset_left = 22; talk_btn.offset_right = 158; talk_btn.offset_top = -218; talk_btn.offset_bottom = -170
	panel.visible = false; add_child(panel)
	Ui.drawer(panel,332)
	var scroll := ScrollContainer.new(); scroll.custom_minimum_size = Vector2(300,300); panel.add_child(scroll)
	var box := VBoxContainer.new(); box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; scroll.add_child(box)
	var head := HBoxContainer.new(); box.add_child(head)
	var title := Label.new(); title.text = "Riding bareng"; Ui.title(title,21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(title)
	button(head,"Tutup",func(): Ui.toggle(panel))
	name_box.placeholder_text = "Nama"; name_box.max_length = 16; box.add_child(name_box)
	code_box.placeholder_text = "Kode room"; code_box.max_length = 6
	var row := HBoxContainer.new(); box.add_child(row)
	code_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(code_box)
	button(row,"Gabung",func(): _enter(code_box.text.strip_edges().to_upper(),false))
	Ui.primary(button(box,"Buat room baru",func(): _enter(new_code(),true)))
	button(box,"Keluar (solo)",func(): _enter("",false))
	box.add_child(member_box)
	var cfg := ConfigFile.new()
	if cfg.load(PROFILE) == OK: name_box.text = str(cfg.get_value("me","name",""))

static func new_code() -> String:
	var chars := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"; var out := ""
	for v in Crypto.new().generate_random_bytes(6): out += chars[v % chars.length()]
	return out

func _enter(code: String, create: bool) -> void:
	if code != "" and code.length() != 6: return
	var nick := name_box.text.strip_edges()
	var cfg := ConfigFile.new(); cfg.set_value("me","name",nick); cfg.save(PROFILE)
	code_box.text = code; panel.visible = false
	enter_requested.emit(code,create,nick if nick != "" else "Rider")

func refresh_members() -> void:
	for c in member_box.get_children(): c.queue_free()
	for m in convoy.members:
		var sid := str(m["sid"])
		var row := HBoxContainer.new(); member_box.add_child(row)
		var tag := Label.new(); tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(tag)
		tag.text = str(m["name"]).left(16)+(" (kamu)" if sid == convoy.me else "")+(" ★" if sid == convoy.leader else "")
		if sid == convoy.me: continue
		var mute := button(row,"Bunyikan" if voice.muted.has(sid) else "Bisukan",Callable())
		mute.pressed.connect(func():
			if not voice.muted.erase(sid): voice.muted[sid] = true
			mute.text = "Bunyikan" if voice.muted.has(sid) else "Bisukan")
		if convoy.i_host(): button(row,"Keluarkan",func(): convoy.kick(sid))

func _input(e: InputEvent) -> void:
	# pakai event sentuh mentah supaya bisa bicara sambil menahan gas
	if not e is InputEventScreenTouch: return
	if e.pressed and talk_btn.is_visible_in_tree() and talk_btn.get_global_rect().has_point(e.position):
		talk_finger = e.index; voice.set_talking(true)
	elif not e.pressed and e.index == talk_finger:
		talk_finger = -1; voice.set_talking(false)

# tombol bicara selalu di atas stik, ikut ukuran dan sisi stik
func place_talk(k: float, mirrored: bool) -> void:
	talk_btn.anchor_left = 1.0 if mirrored else 0.0; talk_btn.anchor_right = talk_btn.anchor_left
	talk_btn.offset_left = -158.0 if mirrored else 22.0; talk_btn.offset_right = talk_btn.offset_left+136.0
	talk_btn.offset_top = -150.0*k-68.0; talk_btn.offset_bottom = -150.0*k-20.0

func _process(_dt: float) -> void:
	status.self_modulate.a = 0.0 if status.text == "Solo" else 1.0
	talk_btn.visible = convoy.me != "" and bar.visible
	talk_btn.text = "Mic terbuka" if voice.vad else "Bicara..." if talk_finger >= 0 else "Tahan: bicara"
	talk_btn.modulate = Color(1.0,0.75,0.65) if talk_finger >= 0 or voice.vad else Color.WHITE
	if status.text != last_status:
		last_status = status.text; status.offset_left = 0; status.offset_right = 0
		Ui.appear(status)
