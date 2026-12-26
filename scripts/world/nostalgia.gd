extends RefCounted
# tiang listrik kayu dengan kabel melendut di sepanjang jalan desa

static func build(g: Node) -> void:
	var m: StandardMaterial3D = g.mat(Color.WHITE,true)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cells := {}
	var glow := SurfaceTool.new(); glow.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lm: StandardMaterial3D = g.mat(Color("ffc66b"))
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var n := 0
	for path: PackedVector2Array in g.road_net():
		var last := Vector3.INF; var run := 30.0
		for i in path.size()-1:
			run += path[i].distance_to(path[i+1])
			if run < 30.0: continue
			run = 0.0
			var q := path[i]+(path[i+1]-path[i]).normalized().orthogonal()*7.5
			var y: float = g.hgt(q.x,q.y)
			if g.road_dist(q.x,q.y) < 6.5 or y < 0.3 or absf(y-g.road_info(path[i].x,path[i].y).y) > 2.5:
				last = Vector3.INF; continue
			var key := Vector2i(floori(q.x/225),floori(q.y/225))
			if not cells.has(key):
				var fresh := SurfaceTool.new(); fresh.begin(Mesh.PRIMITIVE_TRIANGLES); cells[key] = fresh
			var st: SurfaceTool = cells[key]
			g.add_box(q,0.0,Vector2(0.15,0.15),1.0)  # tiang tidak bisa ditembus; <1.6 supaya kamera tidak tersentak
			var top := Vector3(q.x,y+6.0,q.y)
			var along := Vector3(path[i+1].x-path[i].x,0,path[i+1].y-path[i].y).normalized()
			var side := along.cross(Vector3.UP)
			for d in [along*0.11,side*0.11]:
				_quad(g,st,Vector3(q.x,y,q.y)-d,Vector3(q.x,y,q.y)+d,top+d,top-d,Color("6b4a32"))
			_quad(g,st,top-side*0.8,top+side*0.8,top+side*0.8-Vector3(0,0.14,0),top-side*0.8-Vector3(0,0.14,0),Color("5a3d29"))
			if last != Vector3.INF and last.distance_to(top) < 45.0:
				for w in [-0.65,0.65]:
					var prev: Vector3 = last+side*w
					for k in range(1,7):
						var t := k/6.0
						var p: Vector3 = (last+side*w).lerp(top+side*w,t)-Vector3(0,sin(t*PI)*0.55,0)
						_quad(g,st,prev,p,p-Vector3(0,0.03,0),prev-Vector3(0,0.03,0),Color("2b2624"))
						prev = p
			last = top
			n += 1
			if n%3 == 0:  # lampu kuning kampung
				for d in [along*0.17,side*0.17]:
					_quad(g,glow,top-d-Vector3(0,0.55,0),top+d-Vector3(0,0.55,0),top+d-Vector3(0,0.25,0),top-d-Vector3(0,0.25,0),Color.WHITE)
			if n%5 == 0:  # bendera merah putih
				for f in [[1.0,"c8322b"],[1.45,"f4f1e8"]]:
					var h := top-Vector3(0,f[0],0)
					_quad(g,st,h,h+along*1.3,h+along*1.3-Vector3(0,0.45,0),h-Vector3(0,0.45,0),Color(f[1]))
	if n >= 3: g.inst(glow.commit(),lm)
	for st: SurfaceTool in cells.values():
		st.generate_normals()
		g.inst(st.commit(),m)

static func _quad(g: Node, st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	g.quad(st,a,b,c,d,col)
