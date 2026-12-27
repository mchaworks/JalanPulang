extends "res://tools/ss.gd"
# Potret tiap suasana: ... -s tools/ss_g.gd -- folder_hasil [awal] [jumlah]
const SETS := [  # [nama, jam, cuaca, tempat]
	["1_pagi",0,0,"danau"],["2_siang",1,0,"danau"],["3_sore",2,0,"jalan"],["4_golden",3,0,"danau"],
	["5_senja",4,0,"desa"],["6_malam",5,0,"desa"],["7_hujan",1,2,"jalan"],["8_kabut",0,3,"jalan"]]

func go(where: String) -> void:
	if where == "jalan": place(0.45)
	elif where == "desa": place_outer(0.15-0.05)
	else:
		g.foot = false; g.mesin = true; g.fallen = false
		var p := Vector2(-24,90)  # ujung dermaga, menghadap barat ke Seminung
		g.yaw = -PI/2.0; g.pos = Vector3(p.x,g.ground(p.x,p.y),p.y)
		g.vel = Vector2.ZERO; g.vy = 0.0; g.cam_yaw = g.yaw; g.look = Vector2.ZERO

func place_outer(a: float) -> void:
	var p: Vector2 = Vector2(cos(a),sin(a))*g.r2(a); var q: Vector2 = Vector2(cos(a+0.01),sin(a+0.01))*g.r2(a+0.01)
	g.foot = false; g.mesin = true; g.fallen = false; g.yaw = atan2(q.x-p.x,q.y-p.y)
	g.pos = Vector3(p.x,g.ground(p.x,p.y),p.y); g.vel = Vector2.ZERO; g.vy = 0.0; g.cam_yaw = g.yaw; g.look = Vector2.ZERO

func run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0]
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.loaded: await process_frame
	await frames(10)
	for c in g.get_children():
		if c is CanvasLayer and c.get_script() and c.get_script().resource_path.ends_with("splash.gd"): c.queue_free()
	g.enter_game(); g.hud.visible = false; g.bar.visible = false; g.cam_mode = 0
	var from := int(args[1]); var count := int(args[2])
	for s in SETS.slice(from,from+count):
		go(s[3]); g.day_t = g.DAY_STEP*s[1]+1.0; g.weather = s[2]; g.set_weather(); g.snap_light()
		await frames(30); g.note.visible = false; await shot(s[0])
	quit()
