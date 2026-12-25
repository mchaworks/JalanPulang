extends "res://tools/ss.gd"
# Potret peta: ... -s tools/ss_j.gd -- folder_hasil
func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.loaded: await process_frame
	await frames(10)
	for c in g.get_children():
		if c is CanvasLayer and c.get_script() and c.get_script().resource_path.ends_with("splash.gd"): c.queue_free()
	g.enter_game(); place(0.45); await frames(20)
	g.hud.dest = 5; await frames(40); g.note.visible = false; await shot("1_minimap")
	g.hud.open_map(); await frames(5); await shot("2_peta_penuh")
	g.hud.zoom = 2.8; g.hud.pan = g.hud.here_2d()*0.6; await frames(5); await shot("3_peta_zoom")
	quit()
