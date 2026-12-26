extends RefCounted
# tiang listrik kayu dengan kabel melendut di sepanjang jalan desa

static func build(g: Node) -> void:
	var m: StandardMaterial3D = g.mat(Color.WHITE,true)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cells := {}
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
	for st: SurfaceTool in cells.values():
		st.generate_normals()
		g.inst(st.commit(),m)

static func _quad(g: Node, st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	g.quad(st,a,b,c,d,col)
