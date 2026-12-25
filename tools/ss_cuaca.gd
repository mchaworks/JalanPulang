extends "res://tools/ss_h.gd"
# 24 potret jam x cuaca di Danau Ranau: ... -s tools/ss_cuaca.gd -- folder_hasil
func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.loaded: await process_frame
	await frames(10)
	for c in g.get_children():
		if c is CanvasLayer and c.get_script() and c.get_script().resource_path.ends_with("splash.gd"): c.queue_free()
	g.enter_game(); g.hud.visible = false; g.bar.visible = false
	for hour in 6:
		for wx in 4:  # memandang ke barat: danau dan Gunung Seminung
			await view("%d%d_%s_%s" % [hour,wx,["pagi","siang","sore","golden","senja","malam"][hour],["cerah","mendung","hujan","kabut"][wx]],Vector3(-15,7,100),Vector3(-170,8,95),hour,wx)
	await view("ranau_keramba",Vector3(-135,9,-5),Vector3(-195,-2,-35),1)
	await view("ranau_tepi",Vector3(-40,4,128),Vector3(-75,-2,100),3)
	await view("ranau_piknik",Vector3(-22,4,112),Vector3(-36,1,102),2)
	quit()
