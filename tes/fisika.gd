extends SceneTree
# godot --headless -s tes/fisika.gd : tes gas, rem, suspensi, dan setir
var g
var fails := 0

func _init() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	print(("LULUS " if ok else "GAGAL ")+what)
	if not ok: fails += 1

func reset() -> void:
	var a := 0.45
	var p: Vector2 = Vector2(cos(a),sin(a))*g.rr(a)
	var q: Vector2 = Vector2(cos(a+0.01),sin(a+0.01))*g.rr(a+0.01)
	g.foot = false; g.mesin = true; g.fallen = false; g.yaw = atan2(q.x-p.x,q.y-p.y)
	g.pos = Vector3(p.x,g.ground(p.x,p.y),p.y); g.vel = Vector2.ZERO; g.vy = 0.0
	g.steer = 0.0; g.lean = 0.0; g.gear = 1; g.throttle = 0.0; g.brake_in = 0.0
	g.hud.touches.clear(); g.hud.stick = Vector2.ZERO

func follow(p: Vector2, dir: Vector2, what: String) -> void:
	reset(); g.assist = true
	var at := p+dir.orthogonal()*1.5  # mulai agak menyamping
	g.pos = Vector3(at.x,g.ground(at.x,at.y),at.y); g.yaw = atan2(dir.x,dir.y)
	g.vel = dir*10.0; g.hud.touches = {0:"gas"}
	var worst := 0.0
	for i in 180:
		g.drive(1.0/60.0); worst = maxf(worst,g.road_dist(g.pos.x,g.pos.z))
	check(worst < 4.0 and not g.fallen,"bantuan setir di jalan "+what)

func run() -> void:
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.loaded: await process_frame
	g.set_process(false); g.assist = true; g.wet = false
	reset()
	g.hud.touches = {0:"gas"}
	var t := 0.0; var squat := 0.0
	while g.vel.length()*3.6 < 60.0 and t < 20.0:
		g.drive(1.0/60.0); t += 1.0/60.0; squat = minf(squat,g.dive)
	print("0-60 km/j: %.1f dtk" % t)
	check(t < 10.0,"motor bisa sampai 60 km/j")
	check(squat < -0.003,"gas: belakang jongkok")
	g.hud.touches = {0:"rem"}
	var from: Vector3 = g.pos; var nose := 0.0; t = 0.0
	while g.vel.dot(Vector2(sin(g.yaw),cos(g.yaw))) > 0.5 and t < 10.0:
		g.drive(1.0/60.0); t += 1.0/60.0; nose = maxf(nose,g.dive)
	print("rem dari 60: %.1f m, %.1f dtk" % [from.distance_to(g.pos),t])
	check(from.distance_to(g.pos) < 40.0,"jarak rem wajar")
	check(nose > 0.01,"rem: depan menunduk")
	reset()
	g.hud.touches = {0:"gas"}; g.hud.stick = Vector2(1,0); g.assist = false
	var y0: float = g.yaw
	for i in 90: g.drive(1.0/60.0)
	check(absf(wrapf(g.yaw-y0,-PI,PI)) > 0.3 and not g.fallen,"setir belok tanpa jatuh")
	for i in 300: g.drive(0.05)
	check(is_finite(g.susp) and absf(g.susp) <= 0.1,"suspensi stabil saat frame lambat")
	# bantuan setir di jalan penghubung dan jalan cabang, bukan cuma lingkar dalam
	var mid: float = (g.rr(1.75)+g.r2(1.75))/2.0
	var out := Vector2(cos(1.75),sin(1.75))
	follow(out*mid,out,"penghubung")
	var line: PackedVector2Array = g.branches[2]
	var i := line.size()/2
	follow(line[i],(line[i+1]-line[i]).normalized(),"cabang")
	# tiang tipis tidak boleh tertembus saat ngebut di frame lambat
	reset(); g.assist = false
	var fwd := Vector2(sin(g.yaw),cos(g.yaw))
	g.round_blocks.append([Vector2(g.pos.x,g.pos.z)+fwd*0.75,0.3])
	g.vel = fwd*30.0; g.drive(0.05)
	check(g.fallen,"tidak menembus tiang")
	g.round_blocks.pop_back()
	print("GAGAL: ",fails)
	quit(1 if fails else 0)
