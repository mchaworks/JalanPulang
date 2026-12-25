extends SceneTree
# godot --headless -s tes/nav.gd : rute harus tersambung dan selalu di atas jalan
var fails := 0

func _init() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	print(("LULUS " if ok else "GAGAL ")+what)
	if not ok: fails += 1

func off_road(paths: Array, p: Vector2) -> float:
	var d := INF
	for path in paths:
		for i in path.size()-1:
			d = minf(d,Geometry2D.get_closest_point_to_segment(p,path[i],path[i+1]).distance_to(p))
	return d

func run() -> void:
	var g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.loaded: await process_frame
	g.set_process(false)
	var paths: Array = g.road_net()
	var nav = g.hud.graph_ready()
	var seen := {0:true}; var todo := [0]
	while not todo.is_empty():
		for m in nav.adj[todo.pop_back()]:
			if not seen.has(m): seen[m] = true; todo.append(m)
	check(seen.size() == nav.pts.size(),"semua jalan tersambung: %d dari %d simpul" % [seen.size(),nav.pts.size()])
	var list: Array = g.hud.places()
	var missing := 0; var worst := 0.0; var gap := 0.0; var t0 := Time.get_ticks_usec(); var count := 0
	for a in list:
		for b in list:
			if a == b: continue
			var line: PackedVector2Array = nav.route(a[1],b[1]); count += 1
			if line.size() < 2: missing += 1; continue
			for i in line.size()-1:
				gap = maxf(gap,line[i].distance_to(line[i+1]))
				if i%5 == 0: worst = maxf(worst,off_road(paths,line[i].lerp(line[i+1],0.5)))
	print("rata-rata hitung rute (termasuk cek): %.1f ms" % ((Time.get_ticks_usec()-t0)/1000.0/count))
	check(missing == 0,"%d pasang tujuan punya rute" % count)
	check(worst < 6.0,"rute tetap di jalan (terjauh %.1f m)" % worst)
	check(gap < 16.0,"tidak ada lompatan (ruas terpanjang %.1f m)" % gap)
	var t1 := Time.get_ticks_usec()
	for i in 20: nav.route(list[0][1],list[7][1])
	print("satu rute: %.1f ms" % ((Time.get_ticks_usec()-t1)/20000.0))
	t1 = Time.get_ticks_usec(); var r: PackedVector2Array = nav.route(list[0][1],list[7][1]); nav.next_turn(r)
	print("rute + belokan: %.1f ms" % ((Time.get_ticks_usec()-t1)/1000.0))
	g.hud.open_map(); g.hud.pick(g.hud.map_buttons()["in"].get_center())
	check(g.hud.zoom > 1.0 and g.hud.big,"tombol zoom bekerja")
	g.hud.pick(g.hud.map_buttons()["close"].get_center())
	check(not g.hud.big,"tombol tutup bekerja")
	# pertigaan buatan: jalan ke timur, cabang ke +z (selatan) = belok kanan, ke -z = kiri
	for side in [[1.0,"kanan"],[-1.0,"kiri"]]:
		var t = load("res://scripts/nav.gd").new()
		t.build([PackedVector2Array([Vector2(0,0),Vector2(50,0),Vector2(100,0),Vector2(150,0)]),
			PackedVector2Array([Vector2(100,0),Vector2(100,40*side[0]),Vector2(100,80*side[0])])])
		var turn: Array = t.next_turn(t.route(Vector2(0,0),Vector2(100,80*side[0])))
		check(not turn.is_empty() and turn[1] == side[1],"arahan belok %s: %s" % [side[1],turn])
	print("GAGAL: ",fails)
	quit(1 if fails else 0)
