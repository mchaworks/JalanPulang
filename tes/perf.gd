extends SceneTree
# godot --headless -s tes/perf.gd : batch harus kompak (supaya culling bekerja) dan tidak hilang di dekat pemain
var fails := 0

func _init() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	print(("LULUS " if ok else "GAGAL ")+what)
	if not ok: fails += 1

func run() -> void:
	var g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.loaded or g.gen_veg < 1.0: await process_frame
	for level in 4:
		g.apply_quality(level)
		var worst := 0.0; var no_meta := 0; var hidden := 0; var total := 0
		for group in ["clutter","detail","trees_far"]:
			for n: GeometryInstance3D in get_nodes_in_group(group):
				total += 1
				if not n.has_meta("r"):
					if group == "clutter": no_meta += 1
					continue
				var r: float = n.get_meta("r")
				worst = maxf(worst,r)
				if n.visibility_range_end < r+100.0: hidden += 1
		check(total > 0,"preset %d: %d batch" % [level,total])
		check(worst <= 110.0,"preset %d: petak kompak (radius terbesar %.0f m)" % [level,worst])
		check(no_meta == 0,"preset %d: semua clutter punya radius" % level)
		check(hidden == 0,"preset %d: tidak ada batch yang hilang dalam 100 m" % level)
		check(g.get_viewport().msaa_3d == (Viewport.MSAA_DISABLED if level == 0 else Viewport.MSAA_2X if level == 1 else Viewport.MSAA_4X),"preset %d: MSAA" % level)
	# benda berdiri di tanah yang digambar, bukan di rumus aslinya
	var gap := 0.0
	for c in [Vector2i(3,4),Vector2i(6,6),Vector2i(8,7)]:
		var x0: float = -1350.0+c.x*225; var z0: float = -1350.0+c.y*225
		var h := PackedFloat32Array(); h.resize(33*33)
		for i in 33:
			for j in 33: h[i*33+j] = g.hgt_raw(x0+(i-1)*7.5,z0+(j-1)*7.5)
		var mesh: Array = g.chunk_arrays(h,x0,z0,1,6.0)
		var v: PackedVector3Array = mesh[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = mesh[Mesh.ARRAY_INDEX]
		for t in range(0,30*30*6,3):  # segitiga permukaan saja, tanpa rok tepi
			var mid: Vector3 = (v[idx[t]]+v[idx[t+1]]+v[idx[t+2]])/3.0
			if g.road_dist(mid.x,mid.z) >= 6.0: gap = maxf(gap,absf(g.hgt(mid.x,mid.z)-mid.y))
	check(gap < 0.05,"tinggi benda sama dengan tanah yang digambar (selisih %.3f m)" % gap)
	g.apply_quality(1)
	print("GAGAL: ",fails)
	quit(1 if fails else 0)
