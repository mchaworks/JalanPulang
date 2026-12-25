extends SceneTree
# godot --headless -s tes/ranau.gd : peta kedalaman dan penempatan benda di Danau Ranau
var fails := 0

func _init() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	print(("LULUS " if ok else "GAGAL ")+what)
	if not ok: fails += 1

func run() -> void:
	var g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.loaded: await process_frame
	var life = null
	for c in g.get_children():
		if c.get_script() and c.get_script().resource_path.ends_with("ranau_life.gd"): life = c
	check(life != null,"komponen danau terpasang")
	var img: Image = life.depth_image
	var mid := Vector2i((g.LAKE-life.MAP_ORIGIN)/life.MAP_SIZE*Vector2(img.get_size()))
	check(img.get_pixelv(mid).r > 0.9,"tengah danau dalam")
	check(img.get_pixel(img.get_width()-1,img.get_height()/2).r < 0.05,"tepi timur darat")
	var aground := 0
	for lane in 2:
		for i in 180:
			var p: Vector2 = life.boat_spot(i*TAU/180.0,lane)
			if g.hgt(p.x,p.y) > -2.6 or g.DOCK.grow(3.0).has_point(p): aground += 1
	check(aground == 0,"jalur perahu wisata di air, tidak menabrak dermaga (%d titik salah)" % aground)
	var bad := 0
	for p: Vector2 in life.spots:
		if g.hgt(p.x,p.y) < -2.0 or g.road_dist(p.x,p.y) < 6.0 or g.ranau_paved(p): bad += 1
	check(life.spots.size() > 8 and bad == 0,"%d benda darat: tidak di air, jalan, atau parkiran (%d salah)" % [life.spots.size(),bad])
	print("GAGAL: ",fails)
	quit(1 if fails else 0)
