# Mulut goa low poly: tebing batu berlubang lengkung, lorong gelap, kusen kayu, reruntuhan.
const N := 12

static func _titik(game, at: Vector3, i: int, rx: float, ry: float, z: float, acak: float, benih: int) -> Vector3:
	var t := PI*i/N
	var k: float = 1.0+(game.hash2(i,benih)-0.5)*acak
	var y := sin(t)*ry*k
	if i == 0 or i == N: y = -0.6
	return at+Vector3(cos(t)*rx*k,y,z+(game.hash2(benih,i)-0.5)*acak*2.0)

static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, warna: Color) -> void:
	for v in [a,b,c]:
		st.set_color(warna); st.add_vertex(v)

static func build(game, at: Vector3) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	# [radius x, tinggi, z, ketidakteraturan, warna] dari ujung lorong ke punggung tebing
	var cincin := [[1.1,2.0,-6.0,0.1,"050403"],[1.5,2.5,-3.0,0.15,"100d0a"],[1.75,2.8,-0.8,0.12,"2a241d"],
		[2.0,3.1,0.5,0.12,"565047"],[3.2,4.4,0.9,0.3,"77736a"],[4.8,5.6,-0.2,0.35,"6a665c"],[6.2,6.4,-2.5,0.35,"5d5a50"],[6.8,5.0,-6.5,0.3,"55524a"]]
	var baris := []
	for r in cincin.size():
		var c: Array = cincin[r]; var deret := []
		for i in N+1: deret.append(_titik(game,at,i,c[0],c[1],c[2],c[3],r*7+3))
		baris.append(deret)
	for r in cincin.size()-1:
		for i in N:
			var warna: Color = Color(cincin[r+1][4])
			for half in 2:
				var a: Vector3 = baris[r][i]
				var b: Vector3 = baris[r+1][i] if half else baris[r+1][i+1]
				var c: Vector3 = baris[r+1][i+1] if half else baris[r][i+1]
				var rona: float = 0.85+game.hash2(r*13+half,i)*0.3
				var w := Color(warna.r*rona,warna.g*rona,warna.b*rona)
				if r >= 4 and r <= 5 and game.hash2(i,r+half*5) > 0.68: w = Color("4d6b32")  # lumut
				_tri(st,a,b,c,w)
	for i in N: _tri(st,baris[0][i],baris[0][i+1],at+Vector3(0,0,-6.0),Color("030202"))
	# reruntuhan batu di kaki mulut goa
	for i in 16:
		var sisi := -1.0 if i%2 else 1.0
		var p := at+Vector3(sisi*(2.2+game.hash2(i,5)*3.0),0.0,0.4+game.hash2(i,6)*1.8)
		var u: float = 0.25+game.hash2(i,7)*0.6
		var puncak := p+Vector3(game.hash2(i,8)*0.3,u,0)
		var alas := []
		for k in 5: alas.append(p+Vector3(cos(k*TAU/5.0)*u,-0.1,sin(k*TAU/5.0)*u*0.8))
		for k in 5: _tri(st,alas[k],puncak,alas[(k+1)%5],Color("77736a").darkened(game.hash2(i,k)*0.3))
	st.generate_normals()
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	m.roughness = 1.0; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	game.inst(st.commit(),m)
	var kayu := StandardMaterial3D.new(); kayu.albedo_color = Color("4a3626")
	var daun := StandardMaterial3D.new(); daun.albedo_color = Color("3f6b32")
	var balok := []  # [ukuran, posisi, material]
	for x: float in [-1.55,1.55]: balok.append([Vector3(0.28,2.7,0.28),Vector3(x,1.3,-0.3),kayu])
	balok.append([Vector3(3.6,0.3,0.34),Vector3(0,2.7,-0.3),kayu])
	for i in 14:  # sulur menggantung di bibir goa
		var x: float = -1.8+i*0.28
		var panjang: float = 0.3+game.hash2(i,9)*1.0
		balok.append([Vector3(0.05,panjang,0.05),Vector3(x,3.0*sqrt(maxf(0.0,1.0-x*x/4.4))-panjang*0.5+0.15,0.75),daun])
	for b: Array in balok:
		var bm := BoxMesh.new(); bm.size = b[0]
		var o: MeshInstance3D = game.inst(bm,b[2]); o.position = at+b[1]
