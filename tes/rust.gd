extends SceneTree
# godot --headless -s tes/rust.gd : hasil Rust harus sama dengan GDScript, lalu dibandingkan waktunya
func _init() -> void:
	var t = load("res://scripts/world.gd").new()
	t.build_branches()
	if t.native == null:
		print("GAGAL library Rust belum terpasang"); quit(1); return
	var rust = t.native
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var points := []
	for i in 20000: points.append(Vector2(rng.randf_range(-1340,1340),rng.randf_range(-1340,1340)))
	var results := []
	var times := []
	for use in [null,rust]:
		t.native = use
		var out := []
		var start := Time.get_ticks_usec()
		for p in points: out.append(Vector3(t.hgt_raw(p.x,p.y),t.road_info(p.x,p.y).x,t.road_info(p.x,p.y).y))
		times.append((Time.get_ticks_usec()-start)/1000.0)
		results.append(out)
	var worst := 0.0
	for i in points.size(): worst = maxf(worst,results[0][i].distance_to(results[1][i]))
	print("selisih terbesar: ",worst)
	print("GDScript %.0f ms, Rust %.0f ms" % times)
	var bad := 0
	var mesh_times := [0, 0]
	for cx in 12:
		for cz in 12:
			var meshes := []
			for k in 2:
				t.native = [null,rust][k]
				var start := Time.get_ticks_usec()
				var d: Dictionary = t.chunk_data(cx,cz)
				mesh_times[k] += Time.get_ticks_usec()-start
				meshes.append(d)
			# klipmap: yang dipakai game adalah tinggi dan warna tiap titik
			var ta: PackedFloat32Array = meshes[0]["tinggi"]; var tb: PackedFloat32Array = meshes[1]["tinggi"]
			var wa: PackedColorArray = meshes[0]["warna"]; var wb: PackedColorArray = meshes[1]["warna"]
			if ta.size() != tb.size() or wa.size() != wb.size():
				bad += 1; continue
			for i in ta.size():
				if absf(ta[i]-tb[i]) > 0.01: bad += 1
			for i in wa.size():
				if absf(wa[i].r-wb[i].r)+absf(wa[i].g-wb[i].g)+absf(wa[i].b-wb[i].b) > 0.01: bad += 1
	print("titik mesh berbeda: ",bad)
	print("144 petak: GDScript %.0f ms, Rust %.0f ms" % [mesh_times[0]/1000.0, mesh_times[1]/1000.0])
	var ok := worst < 0.01 and bad == 0
	print("LULUS" if ok else "GAGAL")
	t.free()
	quit(0 if ok else 1)
