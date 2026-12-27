extends Node3D
# Spion real time: dua SubViewport kecil, bergantian tiap frame, hanya di orang pertama.
var game
var views := []
var cams := []
var turn := 0
var _gas := 0.0
var jalu: Array[Node3D] = []
var tangan: Array[Node3D] = []

func _ready() -> void:
	var spd := preload("res://scripts/speedometer.gd").new(); spd.game = game; add_child(spd)
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded; uniform sampler2D t : source_color; void fragment(){ if (distance(UV,vec2(0.5))>0.5) discard; ALBEDO = texture(t,vec2(1.0-UV.x,UV.y)).rgb; }"
	for s in [-1,1]:
		var v := SubViewport.new(); v.size = Vector2i(256,256); v.msaa_3d = Viewport.MSAA_2X; add_child(v); v.add_to_group("spion_vp")
		var c := Camera3D.new(); c.fov = 45; c.near = 0.3; c.far = 250; c.cull_mask = 0xFFFFF & ~2; v.add_child(c); c.current = true
		var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("t",v.get_texture())
		var q := MeshInstance3D.new(); var quad := QuadMesh.new(); quad.size = Vector2(0.086,0.086)
		q.mesh = quad; q.material_override = m; q.layers = 2; q.position = Vector3(s*0.47,1.09,-0.027); q.rotation.y = PI; add_child(q)
		views.append(v); cams.append([c,q,s])

func _process(_dt: float) -> void:
	if jalu.is_empty():
		for nama in ["spion_l","spion_r","tangan_l","tangan_r"]:
			var n := get_parent().find_child(nama,true,false) as Node3D
			if n: (jalu if nama.begins_with("spion") else tangan).append(n)
	for i in 2:
		if i >= jalu.size(): break
		var sisi := 1.0 if i == 0 else -1.0
		var ujung: Vector3 = jalu[i].position  # titik asal node = ujung stang
		# model dasar menggantung; ke atas = diputar setengah lingkaran lewat sisi luar
		var putar := Basis(Vector3.BACK,PI*sisi*(1.0-game.spion_p(i)))
		jalu[i].basis = putar
		var kaca := ujung+putar*Vector3(0.038*sisi,-0.1,0.003)
		cams[1 if i == 0 else 0][1].position = kaca
		var pg = game.parts["pengendara"]
		pg.kaca[i] = kaca+Vector3(0,0,0.017); pg.arah[i] = putar*Vector3(-0.94*sisi,-0.35,0); pg.raih[i] = game.spion_raih(i)
		pg.tenaga[i] = game.spion_tenaga(i)
		get_parent().rotation.y += 0.03*sisi*game.spion_tenaga(i)  # setang ikut ketarik
		if i < tangan.size():
			var r: float = game.spion_raih(i)
			tangan[i].position = (kaca+Vector3(-0.072*sisi,-0.02,-0.025)-Vector3(0.406*sisi,1.026,-0.122))*r+Vector3.UP*0.05*sin(r*PI)
			if i == 1:  # tangan kanan memutar gas (orang pertama)
				_gas = game.throttle
				var basis_gas := Basis(Vector3.RIGHT,-0.45*_gas*(1.0-r))
				var poros := Vector3(-0.42,1.12,-0.12)
				tangan[i].basis = basis_gas
				tangan[i].position += poros-basis_gas*poros
	var on: bool = game.cam_mode == 1 and not game.foot and not game.in_menu and not game.spion_mati
	var low: bool = game.level == 0
	# tiap frame = satu render tambahan dari seluruh dunia. Di HP kelas bawah itu
	# setengah beban gambar, jadi spionnya diperbarui lebih jarang di sana.
	var every: int = [8,4,2,2][game.level]
	turn = (turn+1)%every
	for i in 2:
		views[i].render_target_update_mode = SubViewport.UPDATE_ONCE if on and i == turn else SubViewport.UPDATE_DISABLED
		var px := 128 if low else 256
		if views[i].size.x != px: views[i].size = Vector2i(px,px)
		var c: Camera3D = cams[i][0]
		views[i].msaa_3d = Viewport.MSAA_2X if game.level >= 3 and RenderingServer.get_current_rendering_method() != "mobile" else Viewport.MSAA_DISABLED
		c.far = 110.0 if low else 170.0 if game.level == 1 else 250.0
		if not on: continue  # tidak terlihat: posisinya tidak perlu dihitung
		c.global_position = cams[i][1].global_position
		c.global_basis = game.body.global_basis*Basis(Vector3.UP,-0.2*cams[i][2])
