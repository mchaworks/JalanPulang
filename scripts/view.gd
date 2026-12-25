extends "res://scripts/social.gd"

func update_camera(dt: float, at: Vector3) -> void:
	if in_menu:  # kamera berputar pelan di belakang menu
		menu_t += dt*0.12
		cam.position = at+Vector3(sin(menu_t)*7.0,2.4,cos(menu_t)*7.0)
		cam.position.y = maxf(cam.position.y,hgt(cam.position.x,cam.position.z)+0.8)
		cam.look_at(at+Vector3.UP*1.1)
		return
	var a := (pyaw if foot else yaw)+look.x
	var f := Vector3(sin(a),0,cos(a))
	if cam_mode == 1 and not foot:  # mata pengendara, ikut badan motor
		cam.global_position = body.global_transform*Vector3(0,1.56,-0.02)
		cam.global_rotation = Vector3(-0.3+look.y+pit*0.7, yaw+PI+look.x, lean*0.45)
	elif cam_mode == 1:
		cam.position = at+Vector3.UP*1.72-(Vector3.ZERO if foot else f*0.5)
		cam.look_at(at+f*7+Vector3.UP*(1.7 if foot else 0.7))
		cam.rotate_object_local(Vector3.RIGHT,look.y+(0.0 if foot else pit*0.7))
		if not foot: cam.rotate_object_local(Vector3.BACK,lean*0.45)
	else:
		if cam_mode == 2: f = f.rotated(Vector3.UP,1.57)
		var dist := 2.3 if cam_mode == 2 else 4.6
		cam.position = at-f*dist+Vector3.UP*((1.1 if cam_mode == 2 else 2.1)-look.y*2)
		cam.position.y = maxf(cam.position.y,hgt(cam.position.x,cam.position.z)+0.5)
		cam.look_at(at+Vector3.UP*(0.65 if cam_mode == 2 else 1.0))
	if not foot and cam_mode != 2 and hud.look_id < 0 and vel.length() > 3: look *= exp(-dt*2.5)

func engine_sound() -> void:
	var hz := 0.0 if foot else rpm/65.0
	if foot or real_engine:
		silence(engine); return
	for i in engine.get_frames_available():
		phase = fmod(phase+hz/22050.0,1.0)
		var v := (phase-0.5)*(0.0 if foot else 0.12)
		engine.push_frame(Vector2(v,v))
