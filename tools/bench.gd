extends "res://tools/ss.gd"
# Ukur beban render per lokasi dan preset. Hanya memakai API yang sudah ada sejak fase J,
# jadi bisa dijalankan di kode lama untuk perbandingan.
# godot --rendering-driver opengl3 --resolution 844x390 -s tools/bench.gd
# Draw call dan segitiga berlaku di semua perangkat; ms di PC/CI bukan ms di HP.

func spots() -> Array:
	var coast: float = g.SEA_A-0.06
	return [["danau",Vector2(-20,75),2.6],["jalan_ring",Vector2(cos(0.45),sin(0.45))*g.rr(0.45),2.0],
		["kota",Vector2(cos(0.95),sin(0.95))*g.r2(0.95),2.5],["hutan",g.ZONES[2][1],0.0],
		["pantai",Vector2(cos(coast),sin(coast))*(g.r2(coast)+20.0),1.2]]

func run() -> void:
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.loaded or g.gen_veg < 1.0 or not g.chunk_queue.is_empty() or g.terrain_task >= 0: await process_frame
	for c in g.get_children():
		if c is CanvasLayer and c.get_script() and c.get_script().resource_path.ends_with("splash.gd"): c.queue_free()
	var keep: int = g.level
	g.enter_game(); g.note.visible = false
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("| preset | lokasi | kamera | draw call | segitiga | objek | ms |")
	print("|---|---|---|---|---|---|---|")
	for level in 4:
		for s in spots():
			for cam_mode in 2:
				g.apply_quality(level); Engine.max_fps = 0; g.day_t = g.DAY_STEP+1.0
				var p: Vector2 = s[1]
				g.foot = false; g.mesin = true; g.fallen = false; g.vel = Vector2.ZERO; g.vy = 0.0; g.yaw = s[2]; g.cam_yaw = s[2]
				g.pos = Vector3(p.x,g.ground(p.x,p.y),p.y); g.ppos = g.pos; g.cam_mode = cam_mode; g.look = Vector2.ZERO
				await frames(90)  # rumput dan lampu menyusul
				var calls := 0.0; var tris := 0.0; var objs := 0.0
				var t0 := Time.get_ticks_usec()
				for i in 60:
					await process_frame
					calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
					tris += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
					objs += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
				var ms := (Time.get_ticks_usec()-t0)/60000.0
				print("| %d | %s | %s | %d | %dk | %d | %.1f |" % [level,s[0],["belakang","depan"][cam_mode],calls/60.0,tris/60000.0,objs/60.0,ms])
	g.apply_quality(keep)
	quit()
