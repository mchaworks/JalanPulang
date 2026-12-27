extends "res://scripts/destinations.gd"
# Suara dari sumbernya, kabut pagi, sinkron cuaca/waktu, kendaraan warga, detail danau dan SPBU.

var sources := []  # [player, 0 selalu, 1 siang, 2 malam, 3 juga saat hujan; db penuh; kuat 0..1]
var traffic := []  # [node, penghalang, arah, laju, awal]
var clock_t := 0.0; var seen := 0

func scenery_start() -> void:
	await super()
	build_sources()
	build_warung_sound()
	build_traffic()
	build_extra_detail()

func source(file: String, at: Vector3, far: float, db: float, when := 0, parent: Node = self) -> AudioStreamPlayer3D:
	var path := "res://audio/%s.ogg" % file
	if not ResourceLoader.exists(path): return null
	var stream = load(path); stream.loop = true
	var p := AudioStreamPlayer3D.new(); p.stream = stream; p.position = at
	p.unit_size = 6.0; p.max_distance = far; p.volume_db = -80.0; parent.add_child(p)
	sources.append([p,when,db,0.0,-80.0])
	return p

# warung di desa: obrolan dan denting gelas, nada tiap warung sedikit beda
func build_warung_sound() -> void:
	for s in sites():
		if s["kind"] != "house" or not s.has("side") or s["i"]%3 != 0: continue
		var p: Vector3 = road_point(s["a"],s["off"])
		var player := source("warung",p+Vector3.UP*1.4,28.0,-5.0)
		if player: player.pitch_scale = 0.9+hash2(s["i"],151)*0.2

# fade halus; pemutar di luar jangkauan dimatikan supaya hemat CPU
func update_sources(dt: float) -> void:
	var hour := int(day_t/DAY_STEP)
	var ear := cam.global_position
	for s in sources:
		var player: AudioStreamPlayer3D = s[0]
		var on: bool = loaded and (s[1] == 3 or (weather != 2 and (s[1] == 0 or (s[1] == 1 and hour < 4) or (s[1] == 2 and hour >= 4))))
		var near: bool = player.global_position.distance_to(ear) < player.max_distance+(8.0 if player.playing else 0.0)
		s[3] = move_toward(s[3],1.0 if on else 0.0,dt*0.5)
		var db: float = s[2]+linear_to_db(maxf(s[3],0.0001))
		# volume hanya ditulis kalau benar-benar berubah: puluhan sumber 3D tiap frame
		# berarti puluhan pengaturan ulang mixer audio yang tidak ada gunanya
		if absf(db-s[4]) > 0.05:
			s[4] = db; player.volume_db = db
		if near and s[3] > 0.0:
			if not player.playing: player.play(randf()*player.stream.get_length())
		elif player.playing: player.stop()

func build_sources() -> void:
	source("kota",Vector3(-11,3,112),45.0,-6.0,1)  # warung danau
	source("danau",Vector3(-70,-1,90),60.0,0.0)
	source("jangkrik",Vector3(-30,2,66),50.0,-4.0,2)
	var fire_at := LAKE+(Vector2(602,0)-LAKE).normalized()*150
	source("unggun",Vector3(fire_at.x,2.2,fire_at.y),18.0,0.0)
	for v in VILLAGES:
		var p: Vector3 = road_point(v[0],r2(v[0])+14.0-rr(v[0]))
		source("kota",p+Vector3.UP*2.0,70.0,-7.0,1)
		source("jangkrik",p+Vector3.UP,60.0,-6.0,2)
	var a := SEA_A-0.06
	for k in [-20.0,20.0]:
		var p: Vector2 = Vector2(cos(a),sin(a))*(r2(a)+90.0)+Vector2(-sin(a),cos(a))*k
		source("ombak",Vector3(p.x,SEA_Y+1.0,p.y),90.0,0.0)
	source("burung",Vector3(-230,14,-230),90.0,-3.0,1)
	source("angin",Vector3(60,36,360),90.0,0.0)

func build_traffic() -> void:
	var paint := ["c8382e","4f6fa8","e8e2d0","355b3d","d9a53f","333333"]
	for i in 6:
		var car := i%3 == 0
		var parts_list := []
		var box := func(size: Vector3, at: Vector3, c: String):
			var m := BoxMesh.new(); m.size = size; parts_list.append([m,at,c])
		if car:
			box.call(Vector3(1.6,0.7,3.4),Vector3(0,0.75,0),paint[i])
			box.call(Vector3(1.45,0.6,1.7),Vector3(0,1.38,-0.3),"9fc4d8")
		else:
			box.call(Vector3(0.3,0.35,1.2),Vector3(0,0.65,0),paint[i])
			box.call(Vector3(0.45,0.7,0.3),Vector3(0,1.2,-0.15),paint[(i+2)%6])
			box.call(Vector3(0.3,0.3,0.3),Vector3(0,1.72,-0.1),"222222")
		for x in ([-0.75,0.75] if car else [0.0]):
			for z in ([-1.1,1.1] if car else [-0.65,0.65]): box.call(Vector3(0.2,0.6,0.6),Vector3(x,0.3,z),"1c1c1c")
		var o := inst(solid_mesh(parts_list),null,true)
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; o.material_override = m
		o.visibility_range_end = 350.0
		var entry := [Vector2(99999,0),1.3 if car else 0.7]
		round_blocks.append(entry)
		var motor := source("mobil" if car else "motor_mid",Vector3.UP,40.0 if car else 34.0,-6.0 if car else -11.0,3,o)
		if motor: motor.pitch_scale = 0.9+(i%3)*0.1
		traffic.append([o,entry,1.0 if i%2 == 0 else -1.0,7.0+(i%3)*1.5,i*TAU/6.0])

func build_extra_detail() -> void:
	var rocks := []; var tall := []; var wood := []
	for i in 420:  # batu dan semak di garis air
		var t := wrapf(i*TAU/420.0,-PI,PI)
		if absf(t) < 0.22 or noise(i/7.0,11.0) < 0.45: continue
		var p := lake_point(t,52.0-shore_warp(t)+hash2(i,141)*5.0)
		var k := 0.4+hash2(i,142)*1.1
		part(rocks if i%3 else tall,Vector3(p.x,hgt(p.x,p.y),p.y),hash2(i,143)*TAU,Vector3(0,k*0.25,0),Vector3(k,k*0.7,k) if i%3 else Vector3(k,k*1.6,k),"7d776c" if i%3 else "355b3d",i%3 != 0)
	var plain := StandardMaterial3D.new(); plain.vertex_color_use_as_albedo = true; plain.vertex_color_is_srgb = true; plain.roughness = 0.95
	batch(call("stone",4,0.3,0.6),plain,rocks,"clutter")
	batch(call("bush",0),plain,tall,"clutter")
	for s in sites():  # pelengkap SPBU
		if s["kind"] != "spbu": continue
		var p: Vector3 = road_point(s["a"],s["off"]); var h: float = s["h"]
		part(wood,p,h,Vector3(-2.6,0.55,8.0-2.3),Vector3(0.5,0.09,1.8),"72503a")
		for s_: float in [-1.0,1.0]:  # papan nama menempel di atap kanopi
			part(wood,p,h,Vector3(s_*3.92,5.2,0),Vector3(0.05,0.75,4.2),"b23a2e")
			call("papan",p,h,Vector3(s_*3.95,5.2,0),s_,4.2,0.75,"SPBU SIMPANG","b23a2e","ffffff")
			get_child(get_child_count()-1).visibility_range_end = 120.0
	batch(BoxMesh.new(),plain,wood)

func scenery(dt: float) -> void:
	super(dt)
	update_sources(dt)
	# posisi dihitung dari jam, jadi sama di semua HP
	var now := fmod(Time.get_unix_time_from_system(),100000.0)
	for v in traffic:
		var a := fmod(v[4]+v[2]*now*v[3]/920.0,TAU)
		var p: Vector2 = Vector2(cos(a),sin(a))*(r2(a)+v[2]*2.8)  # lajur kiri
		var q: Vector2 = Vector2(cos(a+v[2]*0.01),sin(a+v[2]*0.01))*(r2(a+v[2]*0.01)+v[2]*2.8)
		v[0].position = Vector3(p.x,road_info(p.x,p.y).y+0.14,p.y)
		v[0].rotation.y = atan2(q.x-p.x,q.y-p.y)
		v[1][0] = p
	sync_clock(dt)

func sync_clock(dt: float) -> void:  # tuan rumah menyamakan jam dan cuaca
	if net == null or not net.online() or not convoy.i_host(): return
	clock_t += dt
	if clock_t < 20.0 and mates.size() <= seen:
		seen = mates.size(); return
	clock_t = 0.0; seen = mates.size()
	call("send_event",{"k":"clock","v":int(day_t)})
	call("send_event",{"k":"wx","v":weather})

func remote_event(kind: String, v: int) -> void:
	if kind == "clock": day_t = clampf(v,0.0,DAY_STEP*TIMES.size()-1.0)
	elif kind == "wx" and clampi(v,0,3) != weather:
		weather = clampi(v,0,3); set_weather()
