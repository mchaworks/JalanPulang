extends "res://tools/ss.gd"
# Potret Phase H: godot --rendering-driver opengl3 --resolution 844x390 -s tools/ss_h.gd -- folder_hasil

func view(name: String, at: Vector3, look: Vector3, hour: int, wx := 0) -> void:
	g.day_t = g.DAY_STEP*hour+1.0; g.weather = wx; g.set_weather()
	# pemain dipindah ke dekat lokasi supaya tanah dan rumput di sana tergambar
	g.foot = true; g.ppos = Vector3(at.x,g.ground(at.x,at.z),at.z); g.pos = g.ppos+Vector3(0,0,400)
	g.set_process(true); await frames(40)
	g.set_process(false); g.ped.visible = false
	for c in g.find_children("*","CanvasLayer",true,false): c.visible = false
	g.cam.position = at; g.cam.look_at(look); g.snap_light(); g.cam.position = at; g.cam.look_at(look)
	await frames(6); await shot(name)

func house_view(name: String, warung: bool, hour: int, skip := 0) -> void:
	for s in g.sites():
		if s["kind"] != "house" or not s.has("side") or (s["i"]%3 == 0) != warung or (not warung and s["i"]%4 != 1): continue
		if absf(s["side"]) > 15: continue
		if warung and int(g.hash2(s["i"],41)*3.0)%3 != 1: continue
		if skip > 0: skip -= 1; continue
		var p: Vector3 = g.road_point(s["a"],s["off"])
		var front := -1.0 if s["side"] > 0 else 1.0
		var b := Basis(Vector3.UP,s["h"])
		await view(name,p+b*Vector3(front*9.5,2.6,4.5),p+b*Vector3(front*1.5,1.1,0),hour)
		return

func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.loaded: await process_frame
	await frames(10)
	for c in g.get_children():
		if c is CanvasLayer and c.get_script() and c.get_script().resource_path.ends_with("splash.gd"): c.queue_free()
	g.enter_game(); g.hud.visible = false; g.bar.visible = false
	await house_view("1_warung_desa",true,1)
	await house_view("2_depan_rumah",false,2)
	await view("3_warung_ranau",Vector3(-22,4.2,101),Vector3(-11,1.8,109),1)
	await view("4_tepi_ranau",Vector3(-16,4.5,77),Vector3(-34,1.5,93),3)
	await house_view("5_warung_malam",true,5)
	var a: float = 0.95-0.03
	await view("6_jalan_desa",g.road_point(a,g.r2(a)-1.0-g.rr(a))+Vector3.UP*2.6,g.road_point(a+0.025,g.r2(a+0.025)-g.rr(a+0.025))+Vector3.UP,2)
	print("WARGA diam ",g.folk_n,", pejalan ",g.walkers.size())
	quit()
