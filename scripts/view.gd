extends "res://scripts/social.gd"

var pandang := 0.0  # sudut jalan di depan (rad): + menanjak, - menurun

# mata pemain saat naik/turun: melangkah ke samping, menunduk, lalu duduk
func kamera_naik() -> void:
	var maju := smoothstep(0.0,0.3,naik)
	var k := smoothstep(0.3,0.95,naik)
	var ayun := sin(k*PI)
	var berdiri := titik_samping(0.62)+Vector3.UP*1.72
	var duduk := body.global_transform*Vector3(0,1.56,-0.02)
	cam.global_position = (naik_dari+Vector3.UP*1.72).lerp(berdiri,maju).lerp(duduk,k)+Vector3.UP*ayun*0.1
	cam.global_rotation = Vector3(-0.4*k-0.5*ayun+look.y, lerp_angle(pyaw,yaw,maju)+PI+look.x, -0.12*naik_sisi*ayun)

var probe_t := 0.0; var probe_clear := 1.0; var probe_goal := Vector3.INF
var cam_us := 0

func update_camera(dt: float, at: Vector3) -> void:
	if in_menu:  # kamera berputar pelan di belakang menu
		menu_t += dt*0.12
		cam.position = at+Vector3(sin(menu_t)*7.0,2.4,cos(menu_t)*7.0)
		cam.position.y = maxf(cam.position.y,hgt(cam.position.x,cam.position.z)+0.8)
		cam.look_at(at+Vector3.UP*1.1)
		return
	if photo:  # mata kamera: berdiri atau di atas motor
		cam.global_position = ppos+Vector3.UP*1.6 if foot else body.global_transform*Vector3(0,1.56,-0.02)
		cam.global_rotation = Vector3(look.y,(pyaw if foot else yaw)+PI+look.x,0)
		cam.fov = kamera.fov()
		return
	if naik_arah != 0:
		if cam_mode == 1:
			kamera_naik(); return
		at = naik_dari.lerp(pos,smoothstep(0.0,1.0,naik))
	var jumped := cam.position.distance_to(at) > 15.0
	cam_yaw = yaw if jumped or foot else lerp_angle(cam_yaw,yaw,minf(1.0,dt*7.0))
	var speed := 0.0 if foot else vel.length()
	cam.fov = lerpf(cam.fov,fov_base+7.0*smoothstep(10.0,35.0,speed),minf(1.0,dt*3.0))
	var a := (pyaw if foot else cam_yaw if cam_mode == 0 else yaw)+look.x
	if naik_arah != 0: a = lerp_angle(pyaw,yaw,naik)+look.x
	var f := Vector3(sin(a),0,cos(a))
	if cam_mode == 1 and not foot:  # mata pengendara, ikut badan motor
		# pandangan ikut kemiringan motor dan tinggi jalan 10 m di depan (puncak, lembah)
		var depan := ground(pos.x+sin(yaw)*10.0,pos.z+cos(yaw)*10.0)
		var sudut := clampf(lerpf(slope_pose(pos,yaw).x,atan2(depan-pos.y,10.0),0.6),-0.45,0.45)
		pandang = lerpf(pandang,sudut,minf(1.0,dt*3.0))
		var miring := smoothstep(0.03,0.22,absf(pandang))
		cam.global_position = body.global_transform*Vector3(0,1.56+0.14*miring,-0.02)  # badan agak tegak
		var buzz := Time.get_ticks_msec()*0.001
		var amp := (0.0012*smoothstep(8.0,30.0,speed)+absf(susp_v)*0.004)*shake_amt
		var kiri := spion_raih(0); var kanan := spion_raih(1)  # melirik ke spion yang dipegang
		cam.global_rotation = Vector3(-0.4+0.08*miring+pandang-0.15*(kiri+kanan)+look.y+pit*0.7+sin(buzz*47.0)*amp, yaw+PI+look.x+0.28*(kiri-kanan), lean*0.35+sin(buzz*31.0)*amp*0.6)
	elif cam_mode == 1 or (foot and preload("res://scripts/world/sumbar.gd").in_mosque(ppos)):
		cam.position = at+Vector3.UP*1.72-(Vector3.ZERO if foot else f*0.5)
		cam.look_at(at+f*7+Vector3.UP*(1.7 if foot else 0.7))
		cam.rotate_object_local(Vector3.RIGHT,look.y+(0.0 if foot else pit*0.7))
		if not foot: cam.rotate_object_local(Vector3.BACK,lean*0.45)
	else:
		if cam_mode == 2: f = f.rotated(Vector3.UP,1.57)
		var dist := 2.3 if cam_mode == 2 else cam_dist
		var chase := cam_mode == 0 and not foot
		if chase: dist += 0.8*smoothstep(10.0,30.0,speed)  # mundur sedikit saat ngebut
		var goal := at-f*dist+Vector3.UP*((1.1 if cam_mode == 2 else 2.1*(0.55+0.45*cam_dist/4.6))-look.y*2)
		# kamera maju bila terhalang bangunan, pohon, atau bukit; mundurnya pelan supaya tidak melompat
		# sapuan mahal: paling cepat tiap 0,06 dtk saat kamera bergerak, 0,5 dtk saat diam
		probe_t += dt
		if jumped or probe_t >= 0.5 or (probe_t >= 0.06 and goal.distance_squared_to(probe_goal) > 0.02):
			probe_t = 0.0; probe_goal = goal
			var clear := 1.0
			# hgt() di jalur ini mahal: 9 titik tiap frame. Selang 0,3 m cukup, tinggi bukit
			# tidak berubah banyak dalam satu langkah sependek itu.
			var probe_prev := Vector3.INF
			var gy := 0.0
			for i in range(2,11):
				var probe := at.lerp(goal,i/10.0); var q := Vector2(probe.x,probe.z)
				if probe_prev == Vector3.INF or probe.distance_to(probe_prev) > 0.3: gy = hgt(q.x,q.y)
				probe_prev = probe
				var cell := Vector2i(floori(q.x/4),floori(q.y/4))
				# uji murah dulu: tanah, lalu pohon, baru bangunan (hasil sama)
				if probe.y < gy+0.25 or (probe.y < gy+3.5 and ((trees.has(cell) and q.distance_to(trees[cell]) < 0.7) or solid_tall(q))):
					clear = (i-1)/10.0; break
			probe_clear = clear
		cam_pull = probe_clear if jumped or probe_clear < cam_pull else move_toward(cam_pull,probe_clear,dt*0.8)
		goal = at.lerp(goal,cam_pull)
		var height := goal.y if jumped else lerpf(cam.position.y,goal.y,minf(1.0,dt*9.0))
		cam.position = Vector3(goal.x,height,goal.z)
		cam.position.y = maxf(cam.position.y,hgt(cam.position.x,cam.position.z)+0.5)
		var into := Vector3(cos(yaw),0,-sin(yaw))*steer*0.9*smoothstep(3.0,15.0,speed) if chase else Vector3.ZERO
		cam.look_at(at+into+Vector3.UP*(0.65 if cam_mode == 2 else 1.0))  # melirik ke arah tikungan
		if cam_mode == 0 and not foot: cam.rotate_object_local(Vector3.BACK,lean*0.12)
	if not foot and cam_mode != 2 and hud.look_id < 0 and vel.length() > 3: look *= exp(-dt*2.5)

func engine_sound() -> void:
	var hz := 0.0 if foot else rpm/65.0
	if foot or real_engine or not mesin:
		silence(engine); return
	var frames := engine.get_frames_available()
	if frames <= 0: return
	var buf := PackedVector2Array(); buf.resize(frames)
	# satu buffer sekali kirim, bukan satu panggilan per sampel
	var amp := 0.0 if foot else 0.12
	for i in frames:
		phase = fmod(phase+hz/RATE,1.0)
		buf[i] = Vector2.ONE*((phase-0.5)*amp)
	engine.push_buffer(buf)
