extends Node3D
# Spion real time: dua SubViewport kecil, bergantian tiap frame, hanya di orang pertama.
var game
var views := []
var cams := []
var turn := 0
var needle: Node3D
var info: Label3D

func _ready() -> void:
	dasbor()
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded; uniform sampler2D t : source_color; void fragment(){ if (distance(UV,vec2(0.5))>0.5) discard; ALBEDO = texture(t,vec2(1.0-UV.x,UV.y)).rgb; }"
	for s in [-1,1]:
		var v := SubViewport.new(); v.size = Vector2i(256,256); v.msaa_3d = Viewport.MSAA_2X; add_child(v)
		var c := Camera3D.new(); c.fov = 45; c.near = 0.3; c.far = 250; c.cull_mask = 0xFFFFF & ~2; v.add_child(c); c.current = true
		var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("t",v.get_texture())
		var q := MeshInstance3D.new(); var quad := QuadMesh.new(); quad.size = Vector2(0.094,0.094)
		q.mesh = quad; q.material_override = m; q.layers = 2; q.position = Vector3(s*0.41,1.27,-0.101); q.rotation.y = PI; add_child(q)
		views.append(v); cams.append([c,q,s])

func _process(_dt: float) -> void:
	var on: bool = game.cam_mode == 1 and not game.foot and not game.in_menu
	var low: bool = game.level == 0
	# tiap frame = satu render tambahan dari seluruh dunia. Di HP kelas bawah itu
	# setengah beban gambar, jadi spionnya diperbarui lebih jarang di sana.
	var every: int = [8,4,2,2][game.level]
	turn = (turn+1)%every
	var kmh: float = 0.0 if game.foot else game.vel.length()*3.6
	needle.rotation.z = deg_to_rad(225.0-clampf(kmh,0,160)/160.0*270.0)
	var t := Time.get_time_dict_from_system()
	info.text = "%d km/h\n%02d:%02d" % [kmh,t.hour,t.minute]
	for i in 2:
		views[i].render_target_update_mode = SubViewport.UPDATE_ONCE if on and i == turn else SubViewport.UPDATE_DISABLED
		var px := 128 if low else 256
		if views[i].size.x != px: views[i].size = Vector2i(px,px)
		var c: Camera3D = cams[i][0]
		views[i].msaa_3d = Viewport.MSAA_2X if game.level >= 3 else Viewport.MSAA_DISABLED
		c.far = 110.0 if low else 250.0
		if not on: continue  # tidak terlihat: posisinya tidak perlu dihitung
		c.global_position = cams[i][1].global_position
		c.global_basis = game.body.global_basis*Basis(Vector3.UP,-0.2*cams[i][2])

func tulis(induk: Node3D, teks: String, at: Vector2, ukuran: int, warna := Color.WHITE) -> Label3D:
	var l := Label3D.new(); l.text = teks; l.font_size = ukuran; l.pixel_size = 0.00035; l.outline_size = 0
	l.modulate = warna; l.position = Vector3(at.x,at.y,0.006); induk.add_child(l)
	return l

func dasbor() -> void:
	var d := Node3D.new(); add_child(d)
	d.transform = Transform3D(Basis(Vector3(-1,0,0),Vector3(0,0.8,0.6),Vector3(0,0.6,-0.8)),Vector3(0,1.17,-0.02))
	for i in 9:
		var a := deg_to_rad(225.0-i*33.75)
		tulis(d,str(i*20),Vector2(cos(a),sin(a))*0.058,34,Color("ff6a3d") if i >= 7 else Color.WHITE)
	info = tulis(d,"",Vector2(0,-0.036),28)
	needle = Node3D.new(); d.add_child(needle)
	var j := MeshInstance3D.new(); var box := BoxMesh.new(); box.size = Vector3(0.066,0.0035,0.002)
	var m := StandardMaterial3D.new(); m.albedo_color = Color("ff3020"); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	j.mesh = box; j.material_override = m; j.position = Vector3(0.026,0,0.008); needle.add_child(j)
