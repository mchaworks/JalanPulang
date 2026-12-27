extends SceneTree
# godot --headless --audio-driver Dummy -s tes/audio.gd : tes transisi dan jarak suara
var g; var amb
var fails := 0

func _init() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	print(("LULUS " if ok else "GAGAL ")+what)
	if not ok: fails += 1

func step(n: int) -> void:
	for i in n:
		g.cam.global_position = here
		g.update_sources(1.0/60.0); amb._process(1.0/60.0)

var here := Vector3.ZERO

func playing() -> Array:
	return g.sources.filter(func(s): return s[0].playing)

func run() -> void:
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.loaded: await process_frame
	g.set_process(false); g.in_menu = false
	for c in g.get_children():
		if c.get_script() and c.get_script().resource_path.ends_with("ambience.gd"): amb = c
	amb.set_process(false)
	for n in ["kodok","pagi"]: check(amb.tracks.has(n),"ada lintasan "+n)
	var warung: Array = g.sources.filter(func(s): return s[0].stream.resource_path.ends_with("warung.ogg"))
	check(warung.size() > 0,"sumber warung: %d" % warung.size())
	here = warung[0][0].global_position
	g.foot = true; g.ppos = here; g.weather = 0; g.day_t = g.DAY_STEP+1.0
	step(180)
	check(warung[0][0].playing,"warung terdengar saat dekat")
	print("pemutar 3D aktif di desa: %d dari %d" % [playing().size(),g.sources.size()])
	var before: float = db_to_linear(warung[0][0].volume_db)
	g.weather = 2; step(1)
	var after: float = db_to_linear(warung[0][0].volume_db)
	check(warung[0][0].playing and before-after < 0.02,"hujan datang: memudar, tidak langsung putus")
	step(180)
	check(not warung[0][0].playing,"warung senyap saat hujan")
	g.weather = 0; g.day_t = 1.0; step(240)
	check(amb.tracks["pagi"].playing,"ayam berkokok pagi hari")
	g.day_t = g.DAY_STEP*5+1.0; step(240)
	check(amb.tracks["kodok"].playing and not amb.tracks["pagi"].playing,"malam: kodok, ayam diam")
	here = Vector3(0,500,0); step(10)
	check(playing().is_empty(),"jauh dari semua: tidak ada pemutar 3D aktif")
	g.foot = false; g.mesin = true; g.rpm = 1300.0; step(60)
	check(amb.motors.all(func(m): return m[0].playing),"tiga lapis mesin terus berputar")
	g.foot = true; step(120)
	check(amb.motors.all(func(m): return not m[0].playing),"turun dari motor: mesin mati")
	print("GAGAL: ",fails)
	quit(1 if fails else 0)
