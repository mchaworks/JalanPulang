extends SceneTree
# Potret otomatis: godot --rendering-driver opengl3 --resolution 844x390 -s tools/ss.gd -- folder_hasil
var g
var out := "user://"

func _init() -> void:
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await process_frame

func place(a: float) -> void:  # taruh motor di jalan lingkar pada sudut a
	var p: Vector2 = Vector2(cos(a),sin(a))*g.rr(a)
	var q: Vector2 = Vector2(cos(a+0.01),sin(a+0.01))*g.rr(a+0.01)
	g.foot = false; g.mesin = true; g.fallen = false
	g.yaw = atan2(q.x-p.x,q.y-p.y)
	g.pos = Vector3(p.x,g.ground(p.x,p.y),p.y)
	g.vel = Vector2.ZERO; g.vy = 0.0; g.look = Vector2.ZERO; g.cam_yaw = g.yaw

func shot(name: String) -> void:
	await frames(8)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name+".png"))
	print("SS ",name," ",Time.get_ticks_msec()/1000," dtk")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.loaded: await process_frame
	await frames(25)  # tunggu splash hilang dan tanah jadi
	for c in g.get_children():  # buang splash kalau masih ada
		if c is CanvasLayer and c.get_script() and c.get_script().resource_path.ends_with("splash.gd"): c.queue_free()
	g.enter_game(); g.note.visible = false
	place(0.45); g.cam_mode = 0; await frames(30); await shot("1_belakang")
	g.cam_mode = 1; await shot("2_orang_pertama")
	g.cam_mode = 0; g.toggle_pause(); g.call("pause_to","settings"); await frames(5)
	g.shell.scroller.scroll_vertical = 250; await shot("3_pengaturan")
	g.shell.close(); g.menu.visible = false
	g.left_handed = true; g.btn_scale = 1.2; g.cam_dist = 6.0;
	await frames(10); await shot("4_kidal_besar")
	quit()
