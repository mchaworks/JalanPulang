extends "res://scripts/story.gd"

# Menu sosial: foto, camping, convoy, radio, jurnal, destinasi tersembunyi.
const Ui := preload("res://scripts/ui/ui.gd")
const SPOT_NAMES := ["Batu Senja","Lembah Sunyi","Bukit Angin","Tugu Lama"]
const STATIONS := ["mati","Sore","Malam","Jalanan"]
const LOG_PATH := "user://journey.json"

var journal := {"km":0.0,"spots":[],"wisata":[],"rests":0,"photos":0}
var menu: PanelContainer
var wisata_list: Array = []
var menu_grid: GridContainer
var note_tween: Tween
var photo_bar: HBoxContainer
var info: Label
var note: Label
var rest_btn: Button
var leader_btn: Button
var radio_btn: Button
var radio: AudioStreamGeneratorPlayback
var station := 0; var radio_phase := 0.0; var radio_sample := 0
var bar: HBoxContainer; var last_leader := ""
var camp := Vector3.ZERO; var fire: OmniLight3D
var photo := false; var old_cam := 1
const Kamera := preload("res://scripts/ui/kamera.gd")
var kamera: Control; var jepret_sibuk := false; var jari := {}
var note_t := 0.0; var save_t := 0.0; var known_mates := 0

func button(parent: Node, t: String, f: Callable) -> Button:
	return preload("res://scripts/ui/room_panel.gd").button(parent,t,f)

func social_start() -> void:
	load_journal()
	bar = room_ui.bar
	convoy.changed.connect(on_convoy)
	var layer := CanvasLayer.new(); layer.layer = 4; add_child(layer)
	rest_btn = button(layer,"Istirahat di sini",rest)
	rest_btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	rest_btn.grow_horizontal = Control.GROW_DIRECTION_BOTH; rest_btn.offset_top = 124
	menu = PanelContainer.new(); menu.visible = false; layer.add_child(menu)
	Ui.drawer(menu,308)
	var col := VBoxContainer.new(); menu.add_child(col)
	var title := Label.new(); title.text = "Jeda"; Ui.title(title,24); col.add_child(title)
	var box := GridContainer.new(); box.columns = 2; col.add_child(box); menu_grid = box
	box.add_theme_constant_override("h_separation",8); box.add_theme_constant_override("v_separation",8)
	Ui.primary(button(box,"Lanjut",func(): Ui.toggle(menu)))
	button(box,"Kamera",func(): set_photo(true))
	leader_btn = button(box,"Pimpin convoy",convoy.toggle_lead)
	radio_btn = button(box,"Radio: mati",func():
		set_station((station+1)%STATIONS.size())
		send_event({"k":"radio","v":station}))
	button(box,"Jurnal",func(): pause_to("journal"))
	button(box,"Pengaturan",func(): pause_to("settings"))
	var again := button(box,"Ulang dari awal",Callable())
	again.pressed.connect(func():
		if again.text == "Yakin ulang?": get_tree().reload_current_scene()
		else: again.text = "Yakin ulang?")
	menu.visibility_changed.connect(func(): again.text = "Ulang dari awal")
	button(box,"Menu utama",func():
		net.leave()
		call("open_main_menu"))
	info = Label.new(); layer.add_child(info)
	info.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	info.grow_horizontal = Control.GROW_DIRECTION_BOTH; info.offset_top = -40
	note = Label.new(); layer.add_child(note)
	note.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); note.offset_top = 54
	note.grow_horizontal = Control.GROW_DIRECTION_BOTH; note.grow_vertical = Control.GROW_DIRECTION_BOTH
	photo_bar = HBoxContainer.new(); photo_bar.visible = false; layer.add_child(photo_bar)
	photo_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	photo_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH; photo_bar.offset_top = -52
	kamera = Kamera.new(); kamera.visible = false; layer.add_child(kamera); layer.move_child(kamera,0)
	kamera.jepret.connect(snap); kamera.selesai.connect(func(): set_photo(false))
	var gen := AudioStreamGenerator.new(); gen.mix_rate = RATE; gen.buffer_length = 0.15
	var p := AudioStreamPlayer.new(); p.stream = gen; p.volume_db = -12; add_child(p); p.play()
	radio = p.get_stream_playback()
	var skin := Ui.theme()
	for c in [menu,info,note,photo_bar,rest_btn,kamera]: c.theme = skin
	Ui.primary(rest_btn); Ui.chip(info); Ui.chip(note,16)
	info.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	info.grow_horizontal = Control.GROW_DIRECTION_BOTH; info.offset_top = 92
	info.visible = false; note.visible = false
	for c in menu_grid.get_children(): c.custom_minimum_size = Vector2(134,44)
	convoy.set_meta("menu",menu)
	build_places()

func glow(color: String) -> StandardMaterial3D:
	var m := mat(Color(color)); m.emission_enabled = true; m.emission = Color(color)
	return m

func build_places() -> void:
	var dir := (Vector2(602,0)-LAKE).normalized()
	var c := LAKE+dir*150
	camp = Vector3(c.x,hgt(c.x,c.y),c.y)
	var tent := PrismMesh.new(); tent.size = Vector3(2.6,1.6,2.8)
	inst(tent,mat(Color("c1663d"))).position = camp+Vector3(3,0.8,1)
	var flame := CylinderMesh.new(); flame.top_radius = 0; flame.bottom_radius = 0.35; flame.height = 0.9
	inst(flame,glow("ff8a2a")).position = camp+Vector3(0,0.45,0)
	fire = OmniLight3D.new(); fire.light_color = Color("ff9a45"); fire.omni_range = 12
	fire.position = camp+Vector3(0,1.2,0); add_child(fire)
	for s in sites():
		if s["kind"] != "spot": continue
		var p: Vector2 = s["p"]
		var stone := BoxMesh.new(); stone.size = Vector3(0.8,2.4,0.8)
		inst(stone,mat(Color("8b8780"))).position = Vector3(p.x,hgt(p.x,p.y)+1.2,p.y)
		var tip := SphereMesh.new(); tip.radius = 0.35; tip.height = 0.7
		inst(tip,glow("7fe0d0")).position = Vector3(p.x,hgt(p.x,p.y)+2.8,p.y)

func toast(t: String) -> void:
	note.text = t; note_t = 4.0 if t.length() > 40 else 2.0
	note.offset_left = 0; note.offset_right = 0
	if note_tween: note_tween.kill()
	note.visible = true; note.modulate.a = 0.0
	note_tween = note.create_tween()
	note_tween.tween_property(note,"modulate:a",1.0,0.2)
	note_tween.tween_interval(note_t-0.6)
	note_tween.tween_property(note,"modulate:a",0.0,0.4)
	note_tween.tween_callback(note.hide)

func ui_blocks(p: Vector2) -> bool:
	for c in [menu,room_ui.panel,room_ui.bar,room_ui.talk_btn,rest_btn,photo_bar]:
		if c.is_visible_in_tree() and c.get_global_rect().has_point(p): return true
	return false

func toggle_room() -> void:
	menu.visible = false
	Ui.toggle(room_ui.panel)

func here() -> Vector3:
	return ppos if foot else pos

func load_journal() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string(LOG_PATH)) if FileAccess.file_exists(LOG_PATH) else null
	if d is Dictionary: journal.merge(d,true)

func save_journal() -> void:
	var f := FileAccess.open(LOG_PATH,FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(journal))

func pause_to(page: String) -> void:
	menu.visible = false
	get("shell").open(page)

func send_event(e: Dictionary) -> void:
	net.send_json(3,e)

func on_event(data: String) -> void:
	var e = JSON.parse_string(Marshalls.base64_to_utf8(data))
	if not (e is Dictionary and e.get("v") is float): return
	var v := int(e["v"])
	match e.get("k"):
		"radio": set_station(clampi(v,0,STATIONS.size()-1))
		"clock", "wx": remote_event(e["k"],v)
		"time":
			day_t = DAY_STEP*posmod(v,TIMES.size())

func on_convoy() -> void:
	leader_btn.text = "Berhenti memimpin" if convoy.i_lead() else "Pimpin convoy"
	if convoy.leader != last_leader and convoy.leader != "": toast("Convoy dimulai")
	last_leader = convoy.leader

func set_station(v: int) -> void:
	station = v; radio_btn.text = "Radio: "+STATIONS[v]

func rest() -> void:
	var next := (int(day_t/DAY_STEP)+1)%TIMES.size()
	day_t = DAY_STEP*next
	journal["rests"] = int(journal["rests"])+1; save_journal()
	send_event({"k":"time","v":next})
	toast("Istirahat sebentar... sekarang "+HOUR_NAMES[next])

func set_photo(on: bool) -> void:
	if on == photo: return
	photo = on; menu.visible = false; room_ui.panel.visible = false
	if on:
		old_cam = cam_mode; cam_mode = 1; kamera.atur_zoom(1.0)
	else: cam_mode = old_cam
	look = Vector2.ZERO
	hud.visible = not on; bar.visible = not on; room_ui.status.visible = not on
	info.visible = false; photo_bar.visible = on; kamera.visible = on; jari.clear()
	if on: Ui.appear(photo_bar)
	hud.set_process_input(not on); hud.touches.clear()
	hud.stick = Vector2.ZERO; hud.stick_id = -1; hud.look_id = -1

# satu jari menoleh, dua jari cubit untuk zoom
func _input(e: InputEvent) -> void:
	if not photo: return
	if e is InputEventScreenTouch:
		if e.pressed and not kamera.kena(e.position): jari[e.index] = e.position
		else: jari.erase(e.index)
	elif e is InputEventScreenDrag and jari.has(e.index):
		if jari.size() >= 2:
			var titik := jari.values()
			var lama: float = titik[0].distance_to(titik[1])
			jari[e.index] = e.position
			titik = jari.values()
			if lama > 1.0: kamera.atur_zoom(kamera.zoom*titik[0].distance_to(titik[1])/lama)
		else:
			look.x -= e.relative.x*0.006/kamera.zoom
			look.y = clampf(look.y-e.relative.y*0.005/kamera.zoom,-1,1)

func snap() -> void:
	if jepret_sibuk or not photo: return
	jepret_sibuk = true
	photo_bar.visible = false; note.visible = false; kamera.visible = false
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var layar := get_viewport().get_texture().get_image()
	kamera.bunyi.play()
	var flash := ColorRect.new(); flash.color = Color(1,1,1,0.8); flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.get_parent().add_child(flash); flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t := flash.create_tween(); t.tween_property(flash,"modulate:a",0.0,0.35); t.tween_callback(flash.queue_free)
	var hasil: Image = await kamera.cetak(layar)
	var pesan: String = kamera.simpan(hasil)
	photo_bar.visible = photo; kamera.visible = photo
	if pesan != "Foto gagal disimpan":
		journal["photos"] = int(journal["photos"])+1; save_journal()
	kamera.tampil(hasil)
	toast(pesan)
	jepret_sibuk = false

func play_radio() -> void:
	# nada dibentuk dari jam, jadi semua pemain mendengar bagian yang sama
	var tempo: float = [1.0,0.5,0.8,0.32][station]
	var steps := [0,2,4,7,9,12]
	var frames := radio.get_frames_available()
	if station == 0:
		silence(radio); return
	if frames <= 0: return
	var now := Time.get_unix_time_from_system()
	var buf := PackedVector2Array(); buf.resize(frames)
	# satu buffer sekali kirim; nada dan pembusukan diambil dari tabel per ketukan,
	# bukan dua hash + pow + exp untuk tiap sampel
	if radio_table.is_empty():
		radio_table.resize(256)
		for k in 256: radio_table[k] = exp(-3.0*k/256.0)
	var beat := -1; var freq := 0.0
	var step := 1.0/(tempo*RATE)
	var frac := fmod(now,tempo)/tempo
	for i in frames:
		var b := int((now+i/RATE)/tempo)
		if b != beat:
			beat = b
			var n: int = steps[int(hash2(b%64,station)*6.0)%6]
			var base := 220.0 if station != 2 else 165.0
			freq = base*pow(2.0,n/12.0)
			frac = fmod(now+i/RATE,tempo)/tempo
		radio_phase = fmod(radio_phase+freq/RATE,1.0)
		var idx := int(frac*256.0) & 255
		buf[i] = Vector2.ONE*(sin(radio_phase*TAU)*0.25*radio_table[idx])
		frac += step
	radio.push_buffer(buf)

var radio_table := PackedFloat32Array()  # pembusukan nada radio, dihitung sekali

var spot_sites: Array = []

func social(dt: float) -> void:
	var at := here()
	if not foot: journal["km"] = float(journal["km"])+vel.length()*dt/1000.0
	save_t += dt
	if save_t > 15: save_t = 0; save_journal()
	rest_btn.visible = not photo and not in_menu and foot and ppos.distance_to(camp) < 7
	fire.visible = cam.position.distance_to(camp) < 80.0
	fire.light_energy = 2.0+sin(Time.get_ticks_msec()*0.013)*0.3+randf()*0.2
	# hanya beberapa tempat istirahat; jangan menyisir ratusan situs tiap frame
	if spot_sites.is_empty(): spot_sites = sites().filter(func(x): return x["kind"] == "spot")
	for s in spot_sites:
		if s["i"] in journal["spots"].map(func(x): return int(x)): continue
		if Vector2(at.x,at.z).distance_to(s["p"]) < 8:
			journal["spots"].append(s["i"]); save_journal()
			toast("Tempat ditemukan: "+SPOT_NAMES[s["i"]])
	if wisata_list.is_empty(): wisata_list = preload("res://scripts/world/gapura.gd").spots(self)
	for w in wisata_list:
		var nama: String = w[0]; var pusat: Vector2 = w[1]; var jarak: float = w[2]
		if nama in journal["wisata"] or Vector2(at.x,at.z).distance_to(pusat) > jarak: continue
		journal["wisata"].append(nama); save_journal()
		toast("Wisata dikunjungi: %s (%d/%d)" % [nama,journal["wisata"].size(),wisata_list.size()])
	# pemain baru masuk: kirim ulang status radio dan convoy
	if mates.size() > known_mates:
		if station > 0: send_event({"k":"radio","v":station})
	known_mates = mates.size()
	info.text = ""
	if convoy.i_lead(): info.text = "Kamu memimpin convoy (%d anggota)" % mates.size()
	elif mates.has(convoy.leader):
		var mate: Dictionary = mates[convoy.leader]
		var to: Vector3 = mate["bike"].position-at
		var heading := pyaw if foot else yaw
		var turn := wrapf(atan2(to.x,to.z)-heading,-PI,PI)
		var arrow := "depan" if absf(turn) < 0.6 else "belakang" if absf(turn) > 2.5 else "kiri" if turn > 0 else "kanan"
		info.text = "Ikuti %s: %d m, %s" % [mate["tag"].text,int(to.length()),arrow]
	info.visible = info.text != "" and not photo and not in_menu
	info.offset_left = 0; info.offset_right = 0
	play_radio()
