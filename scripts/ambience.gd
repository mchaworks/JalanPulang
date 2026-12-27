extends Node
# Suara dari res://audio/ (dibuat oleh tools/suara.py, boleh diganti rekaman asli).
const NAMES := ["angin","burung","jangkrik","hutan","danau","ombak","kota","hujan","unggun","kodok","pagi"]
var game
var tracks := {}  # nama -> AudioStreamPlayer
var motors := []  # [player, rpm acuan]
var tone_rpm := 1200.0

func _ready() -> void:
	for layer in [["motor",1300.0],["motor_mid",4000.0],["motor_high",7500.0]]:
		var file := "res://audio/%s.ogg" % layer[0]
		if not ResourceLoader.exists(file): continue
		var stream = load(file); stream.loop = true
		var m := AudioStreamPlayer.new(); m.stream = stream; m.volume_db = -80.0; add_child(m)
		motors.append([m,layer[1]])
	game.real_engine = motors.size() == 3
	for n in NAMES:
		for ext in ["ogg","mp3","wav"]:
			var path := "res://audio/%s.%s" % [n,ext]
			if not ResourceLoader.exists(path): continue
			var p := AudioStreamPlayer.new(); p.stream = load(path)
			if "loop" in p.stream: p.stream.loop = true
			p.volume_db = -80.0; add_child(p)
			p.finished.connect(p.play)  # ulang terus, juga untuk file tanpa loop
			tracks[n] = p
			break
	if tracks.has("hujan"): game.rain_audio = null  # ganti desis hujan sintesis

func near(a: Vector2, b: Vector2, full: float, fade: float) -> float:
	return 1.0-smoothstep(full,fade,a.distance_to(b))

# Peramban jarak tidak perlu disetel tiap frame: suara bergerak jauh lebih lambat
# daripada frame, dan ini menghemat puluhan panggilan per frame di HP.
var mix_t := 0.0

func _process(dt: float) -> void:
	if not game.loaded: return
	if game.real_engine: drive_sound(dt)
	mix_t -= dt
	if mix_t > 0.0: return
	mix_t = 0.1
	dt = 0.1  # selang tetap: peramban volume tidak perlu dihitung tiap frame
	var at: Vector3 = game.ppos if game.foot else game.pos
	var p := Vector2(at.x,at.z)
	var hour := int(game.day_t/game.DAY_STEP)
	var night: bool = hour >= 4
	var rain: bool = game.weather == 2
	var woods: float = near(p,game.ZONES[2][1],60.0,170.0)
	if game.forest(p.x,p.y): woods = maxf(woods,0.7)
	var lake: float = 1.0-smoothstep(75.0,120.0,game.lake_d(p))
	var sea: float = game.coast(p.x,p.y)*smoothstep(-90.0,20.0,p.length()-game.r2(p.angle()))
	var town: float = near(p,game.Sumbar.NAGARI,40.0,120.0)
	if game.Sumbar.in_lake(p,1.6): lake = maxf(lake,0.8)  # Danau Ateh dan Bawah
	for v in game.VILLAGES:
		town = maxf(town,near(p,Vector2(cos(v[0]),sin(v[0]))*game.r2(v[0]),40.0,120.0))
	var speed: float = 0.0 if game.foot else game.vel.length()
	var want := {
		"angin": 0.25+0.5*smoothstep(10.0,45.0,at.y)+0.4*smoothstep(8.0,28.0,speed),
		"burung": 0.0 if night or rain or hour == 0 else 0.3+0.25*woods-0.2*town,
		"pagi": 0.5 if hour == 0 and not rain else 0.0,
		"kodok": maxf(lake,town*0.5) if night or rain else 0.0,
		"jangkrik": 0.6 if night and not rain else 0.0,
		"hutan": woods*0.8, "danau": lake*0.85, "ombak": sea, "kota": town*0.6,
		"hujan": 0.8 if rain else 0.0,
		"unggun": near(p,Vector2(game.camp.x,game.camp.z),3.0,18.0)}
	for n in tracks:
		var player: AudioStreamPlayer = tracks[n]
		var target: float = clampf(want[n],0.0,1.0)*(0.3 if game.in_menu else 1.0)
		var vol := move_toward(db_to_linear(player.volume_db),target,dt*0.4)
		player.volume_db = linear_to_db(maxf(vol,0.0001))
		if vol > 0.005 and not player.playing: player.play(randf()*player.stream.get_length())
		elif vol <= 0.005 and player.playing: player.stop()

func drive_sound(dt: float) -> void:
	var on: bool = game.mesin and not game.foot and not game.in_menu
	var load_v: float = lerpf(0.55,0.95,game.throttle)*(0.7 if game.shift > 0.12 else 1.0) if on else 0.0
	if on and game.starter_t > 0.5: load_v = 0.35+0.25*sin(game.starter_t*40.0)  # bunyi starter
	tone_rpm = lerpf(tone_rpm,maxf(600.0,game.rpm),minf(1.0,dt*14.0))
	var rpm: float = tone_rpm
	for i in motors.size():
		var m: AudioStreamPlayer = motors[i][0]
		var ref: float = motors[i][1]
		# campur tiga lapis sesuai RPM supaya nada tidak jadi cempreng
		var mix := 0.0
		if rpm <= ref: mix = 1.0 if i == 0 else clampf(log(rpm/motors[i-1][1])/log(ref/motors[i-1][1]),0.0,1.0)
		else: mix = 1.0 if i == 2 else clampf(log(motors[i+1][1]/rpm)/log(motors[i+1][1]/ref),0.0,1.0)
		var vol := move_toward(db_to_linear(m.volume_db),load_v*sqrt(mix),dt*5.0)
		m.volume_db = linear_to_db(maxf(vol,0.0001))
		m.pitch_scale = clampf(rpm/ref,0.6,1.9)
		if on and not m.playing: m.play()
		elif not on and vol <= 0.005 and m.playing: m.stop()
