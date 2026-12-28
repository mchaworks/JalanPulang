extends "res://scripts/settings.gd"

func _ready() -> void:
	set_process(false)
	var splash := preload("res://scripts/ui/splash.gd").new(); splash.game = self; add_child(splash)
	online_start()
	# tampilkan splash dulu, baru kerja berat (mencegah layar hitam / "tidak merespons")
	await get_tree().process_frame
	await get_tree().process_frame
	var s := Sky.new(); s.sky_material = sky
	s.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY; env.sky = s  # kabut diatur fog_controller
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 6.0; env.tonemap_exposure = 0.85; env.adjustment_enabled = true; env.adjustment_saturation = 1.06; env.adjustment_contrast = 1.04; env.ambient_light_energy = 0.6
	grade = preload("res://scripts/env/grading.gd").new(); grade.game = self; add_child(grade)
	# bloom (setara UnrealBloomPass 0.32): lampu, lampion, dan kilau air berpendar
	env.glow_enabled = true; env.glow_intensity = 0.32; env.glow_strength = 1.0; env.glow_bloom = 0.0; env.glow_hdr_threshold = 0.9
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun.rotation_degrees = Vector3(-28,35,0); sun.shadow_enabled = true; sun.light_color = Color("ffe2ae")
	sun.directional_shadow_max_distance = 40; add_child(sun)
	# muat model dulu (paling berat, sekali), baru dunia: jatah per frame tidak dipakai model
	await get_tree().process_frame
	body = load("res://motor.glb").instantiate(); bike.add_child(body); add_child(bike)
	Merge.optimize(body,"motor")
	for n in ["fw","bw","front","rider","tangan"]: parts[n] = body.find_child(n,true,false)
	var orang := preload("res://scripts/karakter.gd").new(); orang.tampilan = preload("res://scripts/karakter.gd").PEMAIN; orang.otomatis = true; ped = orang; add_child(ped)
	parts["pengendara"] = preload("res://scripts/karakter.gd").pasang_pengendara(parts["rider"]); parts["pengendara"].game = self
	cam.fov = 72; cam.near = 0.12; cam.far = 2500; add_child(cam); cam.current = true
	anim_naik = preload("res://scripts/naik_motor.gd").new(); anim_naik.game = self; body.add_child(anim_naik)
	await get_tree().process_frame
	build_world(); set_weather()
	udara = preload("res://scripts/env/ao.gd").pasang(cam).mesh.surface_get_material(0)
	var spion := preload("res://scripts/spion.gd").new(); spion.game = self; parts["front"].add_child(spion)
	await get_tree().process_frame
	await scenery_start()
	rb_rebuild()  # tabrakan benda bundar siap sebelum pemain bisa berjalan
	drape_commit()
	var life := preload("res://scripts/world/ranau_life.gd").new(); life.game = self; add_child(life)
	var malam := preload("res://scripts/env/malam.gd").new(); malam.game = self; add_child(malam)
	var wisata := preload("res://scripts/wisata_aksi.gd").new(); wisata.game = self; add_child.call_deferred(wisata)
	var bensin := preload("res://scripts/bensin.gd").new()
	bensin.game = self
	hud = load("res://hud.gd").new(); hud.game = self
	var layer := CanvasLayer.new(); add_child(layer); layer.add_child(hud)
	var gen := AudioStreamGenerator.new(); gen.mix_rate = RATE; gen.buffer_length = 0.1
	var au := AudioStreamPlayer.new(); au.stream = gen; add_child(au); au.play(); engine = au.get_stream_playback()
	social_start()
	add_child(bensin)
	var amb := preload("res://scripts/ambience.gd").new(); amb.game = self; add_child(amb)
	settings_start()
	while grass.size() < 9:  # rumput sekitar titik awal
		update_grass(ppos)
		await get_tree().process_frame
	preload("res://scripts/perf/jarak.gd").pasang(self)  # setelah seluruh dunia jadi
	await preload("res://scripts/env/lowpoly.gd").terapkan(self)
	await warm_up()
	boot_heavy = false  # mulai sekarang cukup satu frame per langkah
	loaded = true
	set_process(true)

# gambar efek sekali di balik splash supaya shader-nya tidak dikompilasi saat bermain
func warm_up() -> void:
	update_camera(0.0,ppos)
	rain.position = cam.position+Vector3.UP*7
	rain.visible = true; rain.emitting = true; fireflies.emitting = true
	headlight.visible = true; headlight.light_energy = 1.0
	for i in 4: await get_tree().process_frame
	snap_light()

var anim_naik
var tilt := Vector2.ZERO  # motor ikut miring di tanjakan dan turunan

func _process(delta: float) -> void:
	var dt := minf(delta,0.05)
	drive(dt)
	langkah_naik(dt)
	if foot and not wisata_aktif: walk(dt)
	bike.position = pos; bike.rotation.y = yaw
	tilt = tilt.lerp(slope_pose(pos,yaw),minf(1.0,dt*12.0))
	body.rotation = Vector3(-pit-tilt.x+dive,0,-lean); body.position.y = (0.68 if pit > 0 else 0.75)*sin(absf(pit))+susp+tilt.y
	for n in ["fw","bw"]:
		var w: Node3D = parts[n]
		if w: w.rotate_x(vel.length()*dt/0.375)
	parts["front"].rotation.y = steer*0.35/(1+vel.length()/15)+susp_fv*0.012*shake_amt  # setang ikut bergetar halus
	var rider: Node3D = parts["rider"]
	rider.visible = not foot and (cam_mode != 1 or in_menu)
	parts["tangan"].visible = not foot and cam_mode == 1 and not in_menu and not photo
	ped.visible = foot and (cam_mode == 0 or in_menu); ped.position = ppos; ped.rotation.y = pyaw
	anim_naik.terapkan()
	var at := ppos if foot else pos
	var mulai := Time.get_ticks_usec()
	update_camera(dt,at)
	cam_us = Time.get_ticks_usec()-mulai
	terrain_step()
	update_grass(at)
	tree_step(cam.global_position)
	send_state(dt)
	scenery(dt)
	social(dt)
	settings(dt)
	engine_sound()

# ---- perakitan komponen online ----
const Net := preload("res://scripts/net/net_manager.gd")
const Players := preload("res://scripts/net/player_manager.gd")
const Voice := preload("res://scripts/voice/voice_manager.gd")
const Convoy := preload("res://scripts/social/convoy.gd")
const RoomPanel := preload("res://scripts/ui/room_panel.gd")

func online_start() -> void:
	net = Net.new(); players = Players.new(); voice = Voice.new(); convoy = Convoy.new(); room_ui = RoomPanel.new()
	mates = players.mates; players.pose = slope_pose
	voice.setup(net,players); convoy.setup(net); room_ui.setup(voice,convoy)
	for n in [net,players,convoy,voice,room_ui]: add_child(n)
	net.status_changed.connect(func(t): room_ui.status.text = t)
	net.left.connect(func(): voice.reset(); players.clear(); convoy.reset())
	net.message.connect(_on_net_message)
	room_ui.enter_requested.connect(func(code, create, nick):
		if code == "": net.leave()
		else: net.join(code,create,{"name":nick,"lk":"1" if Voice.livekit_supported() else "0"}))

func _on_net_message(op: int, from: String, data: String) -> void:
	match op:
		1: players.receive(from,data)
		2: voice.receive_relay(from,data)
		3: on_event(data)
		4, 5:
			var r = JSON.parse_string(Marshalls.base64_to_utf8(data))
			if not r is Dictionary: return
			if op == 4:
				players.apply_roster(r["players"],net.session_id)
				voice.set_mode(str(r["voice"]))
				convoy.apply_roster(r,net.session_id)
			else:
				voice.connect_livekit(str(r["url"]),str(r["token"]))
		7: net.leave("Kamu dikeluarkan dari room")

func send_state(dt: float) -> void:
	tick += dt
	if tick > 0.1:
		tick = 0
		net.send_json(1,[pos.x,pos.y,pos.z,yaw,lean,pit,1 if foot else 0,ppos.x,ppos.y,ppos.z,pyaw])
