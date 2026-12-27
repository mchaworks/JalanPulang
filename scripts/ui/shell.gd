extends CanvasLayer
# Menu utama, pengaturan, cara main, dan jurnal. Satu layar aktif, tombol Kembali selalu di tempat sama.
const Ui := preload("res://scripts/ui/ui.gd")
var game
var root := Control.new()
var screen := ""
var scroll_y := 0; var scroller: ScrollContainer

func _ready() -> void:
	layer = 8; add_child(root); root.theme = Ui.theme(); root.visible = false
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func label(parent: Node, t: String, size := 15, alpha := 1.0) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size",size); l.modulate.a = alpha
	parent.add_child(l); return l

func button(parent: Node, t: String, f: Callable, main := false, width := 0) -> Button:
	var b: Button = game.button(parent,t,f); b.custom_minimum_size = Vector2(width,46)
	if main: Ui.primary(b)
	return b

func open(page: String) -> void:
	var same := screen == page  # ganti setelan tidak perlu animasi ulang
	scroll_y = scroller.scroll_vertical if same and is_instance_valid(scroller) else 0
	screen = page
	for c in root.get_children():
		root.remove_child(c); c.queue_free()
	root.visible = true
	if not same:
		root.modulate.a = 0.0; root.create_tween().tween_property(root,"modulate:a",1.0,0.2)
	var shade := ColorRect.new(); shade.color = Color(0.07,0.05,0.04,0.0 if page == "main" else 0.2)
	root.add_child(shade); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if page == "main": build_main()
	else: build_page(page,not same)

func close() -> void:
	screen = ""; root.visible = false

func build_main() -> void:
	var g := Gradient.new(); g.set_color(0,Color(0.07,0.05,0.04,0.8)); g.set_color(1,Color(0.07,0.05,0.04,0.0))
	var tex := GradientTexture2D.new(); tex.gradient = g
	var side := TextureRect.new(); side.texture = tex; side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	root.add_child(side); side.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE); side.offset_right = 400
	var col := VBoxContainer.new(); root.add_child(col); col.position = Vector2(48,22)
	Ui.title(label(col,"Jalan Pulang"),46)
	var line := ColorRect.new(); line.color = Color(Ui.GOLD,0.7); line.custom_minimum_size = Vector2(56,2)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN; col.add_child(line)
	label(col,"Pelan-pelan saja. Ada yang menunggu.",14,0.75)
	var items := [
		["Lanjutkan perjalanan" if float(game.journal["km"]) > 0.05 else "Mulai perjalanan",func(): game.enter_game()],
		["Riding bareng",ride],
		["Jurnal",func(): open("journal")],
		["Pengaturan",func(): open("settings")],
		["Cara main",func(): open("help")]]
	for i in items.size():
		var b := button(col,items[i][0],items[i][1],i == 0,260)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var st := Ui.box(Color(Ui.BRICK,0.85) if i == 0 else Color(0,0,0,0.12),8,16,false)
		st.border_color = Ui.GOLD; st.border_width_left = 3 if i == 0 else 1
		for k in ["normal","hover"]: b.add_theme_stylebox_override(k,st)
		b.modulate.a = 0.0  # tombol muncul berurutan
		b.create_tween().tween_property(b,"modulate:a",1.0,0.25).set_delay(0.06*i)

func build_page(page: String, animate: bool) -> void:
	var panel := PanelContainer.new(); root.add_child(panel)
	Ui.drawer(panel,404)
	if animate: Ui.appear(panel)
	var col := VBoxContainer.new(); col.custom_minimum_size.x = 372; panel.add_child(col)
	col.add_theme_constant_override("separation",6)
	var head := HBoxContainer.new(); col.add_child(head)
	button(head,"‹ Kembali",back,false,110)
	Ui.title(label(head,{"settings":"Pengaturan","help":"Cara main","journal":"Jurnal"}[page]),24)
	match page:
		"settings":
			scroller = ScrollContainer.new(); col.add_child(scroller)
			scroller.size_flags_vertical = Control.SIZE_EXPAND_FILL
			scroller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			var list := VBoxContainer.new(); scroller.add_child(list)
			list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; list.add_theme_constant_override("separation",6)
			build_settings(list)
			scroller.set_deferred("scroll_vertical",scroll_y)
		"help":
			for item in [["Bergerak","Stik kiri. Geser layar untuk melihat sekeliling."],["Motor","Dekati motor lalu ketuk Naik. Panggil memanggil motor."],["Berkendara","Gas, Rem, Drift, dan Angkat ada di kanan."],["Riding bareng","Buat room, bagikan kodenya, tahan Bicara untuk ngobrol."],["Camping","Di tepi danau, ketuk Istirahat di sini."]]:
				label(col,item[0],15).modulate = Color("e8b04a")
				label(col,item[1],13,0.85)
		"journal":
			var j: Dictionary = game.journal
			label(col,"%.1f km ditempuh   ·   %d istirahat   ·   %d foto" % [j["km"],int(j["rests"]),int(j["photos"])],16)
			label(col,"Tempat rahasia",14,0.7)
			var found: Array = j["spots"].map(func(x): return int(x))
			for i in 4: label(col,"★  "+game.SPOT_NAMES[i] if i in found else "☆  Belum ditemukan",16,1.0 if i in found else 0.5)
			var visited: Array = j["wisata"]
			label(col,"Wisata dikunjungi: %d" % visited.size(),14,0.7)
			for nama in visited: label(col,"★  "+str(nama),16)

func row(col: Node, t: String) -> HBoxContainer:
	var h := HBoxContainer.new(); col.add_child(h)
	label(h,t).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return h

func toggle_row(col: Node, t: String, value: bool, set_value: Callable) -> void:
	var b := button(row(col,t),"Nyala" if value else "Mati",Callable(),value,100)
	b.custom_minimum_size.y = 32
	b.pressed.connect(flip.bind(set_value,not value))

func slider_row(col: Node, t: String, lo: float, hi: float, step: float, value: float, set_value: Callable) -> void:
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = step; s.value = value
	s.custom_minimum_size = Vector2(200,32)
	s.value_changed.connect(set_value)
	s.drag_ended.connect(func(_c): game.save_settings())
	row(col,t).add_child(s)

func ride() -> void:
	game.enter_game(); Ui.appear(game.room_ui.panel)

func set_quality(i: int) -> void:
	game.apply_quality(i); open("settings")

func flip(set_value: Callable, to: bool) -> void:
	set_value.call(to); game.save_settings(); open("settings")

func build_settings(col: Node) -> void:
	var g := row(col,"Grafik")
	for i in 4:
		button(g,["Rendah","Sedang","Tinggi","Ultra"][i],set_quality.bind(i),game.level == i,66)
	var slider := HSlider.new(); slider.max_value = 1.0; slider.step = 0.05; slider.value = game.volume
	slider.custom_minimum_size = Vector2(250,32)
	slider.value_changed.connect(func(v): game.set_volume(v))
	slider.drag_ended.connect(func(_c): game.save_settings())
	row(col,"Volume").add_child(slider)
	toggle_row(col,"Suara teman",not game.voice.deaf,func(v): game.voice.deaf = not v)
	toggle_row(col,"Mic otomatis",game.voice.vad,func(v): game.set_mic(v))
	toggle_row(col,"Bantuan setir",game.assist,func(v): game.assist = v)
	label(col,"Kamera",15).modulate = Color("e8b04a")
	slider_row(col,"Jarak kamera",3.2,7.0,0.2,game.cam_dist,func(v): game.cam_dist = v)
	slider_row(col,"Sudut pandang",60,85,1,game.fov_base,func(v): game.fov_base = v)
	slider_row(col,"Getar kamera",0.0,1.5,0.1,game.shake_amt,func(v): game.shake_amt = v)
	label(col,"Kontrol sentuh",15).modulate = Color("e8b04a")
	slider_row(col,"Kepekaan stik",0.6,1.6,0.1,game.steer_sens,func(v): game.steer_sens = v)
	slider_row(col,"Ukuran tombol",0.85,1.2,0.05,game.btn_scale,func(v): game.btn_scale = v)
	slider_row(col,"Ketebalan tombol",0.4,1.0,0.05,game.btn_alpha,func(v): game.btn_alpha = v)
	toggle_row(col,"Mode kidal (tukar sisi)",game.left_handed,func(v): game.left_handed = v)
	toggle_row(col,"Redupkan HUD otomatis",game.hud_fade,func(v): game.hud_fade = v)
	toggle_row(col,"Statistik performa",game.stats.visible,func(v): game.stats.visible = v)

func back() -> void:
	if game.in_menu: open("main")
	else:
		close(); Ui.appear(game.menu)

func _notification(what: int) -> void:  # tombol Back Android
	if what != NOTIFICATION_WM_GO_BACK_REQUEST: return
	if screen == "main": get_tree().quit()
	elif screen != "": back()
	elif game.photo: game.set_photo(false)
	elif game.room_ui.panel.visible: game.room_ui.panel.visible = false
	else: game.toggle_pause()
