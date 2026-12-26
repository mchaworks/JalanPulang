extends RefCounted
# Bangku Titik Pandang: papan kayu satu-satu, rangka besi, pelat, baut, kepala pondasi beton.
# Lokal: x = arah sandaran (menjauhi jalan), z = panjang bangku, y = 0 di muka pondasi.
# Mesh dibuat sekali lalu dipakai semua bangku. Baut dipisah supaya bisa hilang saat jauh.

const RANGKA_Z := [-0.78,0.0,0.78]
const KAKI_X := [-0.17,0.19]
const REBAH := 0.21  # rad, sandaran rebah ke belakang
const KAYU := ["955f31","875530","9e6a39","80522c"]
const SERAT := "56361c"
const BESI := "343b40"
const PELAT := "454d53"
const BETON := "847f74"

static var _badan: ArrayMesh
static var _baut: ArrayMesh

static func badan() -> ArrayMesh:
	if not _badan: _susun()
	return _badan

static func baut() -> ArrayMesh:
	if not _baut: _susun()
	return _baut

static func _mat(metal: float, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	m.metallic = metal; m.roughness = rough
	return m

static func _baru() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func _acak(a: float, b: float) -> float:
	return fposmod(sin(a*12.9898+b*78.233)*43758.5453,1.0)

# Godot: sisi depan searah jarum jam
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color) -> void:
	if (b-a).cross(c-a).dot(n) > 0.0:
		var t := b; b = c; c = t
	for p in [a,b,c]:
		st.set_color(col); st.set_normal(n); st.add_vertex(p)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
	_tri(st,a,b,c,n,col); _tri(st,a,c,d,n,col)

# kotak bersudut tumpul (chamfer): tepinya menangkap cahaya sehingga tiap potongan terbaca
static func _kotak(st: SurfaceTool, at: Vector3, size: Vector3, color: String, basis := Basis(), bevel := 0.006) -> void:
	var h := size*0.5
	var k := minf(bevel,minf(h.x,minf(h.y,h.z))*0.6)
	var col := Color(color)
	var v := func(s: Vector3, axis: int) -> Vector3:
		var p := Vector3(s.x*(h.x-k),s.y*(h.y-k),s.z*(h.z-k))
		p[axis] = s[axis]*h[axis]
		return at+basis*p
	for axis in 3:
		var u := (axis+1)%3; var w := (axis+2)%3
		for s: float in [-1.0,1.0]:  # 6 muka
			var pts := []
			for e: Array in [[-1.0,-1.0],[1.0,-1.0],[1.0,1.0],[-1.0,1.0]]:
				var c := Vector3(); c[axis] = s; c[u] = e[0]; c[w] = e[1]
				pts.append(v.call(c,axis))
			var n := Vector3(); n[axis] = s
			_quad(st,pts[0],pts[1],pts[2],pts[3],basis*n,col)
		for su: float in [-1.0,1.0]:  # 12 tepi, sejajar sumbu "axis"
			for sw: float in [-1.0,1.0]:
				var a := Vector3(); a[axis] = -1.0; a[u] = su; a[w] = sw
				var b := a; b[axis] = 1.0
				var n := Vector3(); n[u] = su; n[w] = sw
				_quad(st,v.call(a,u),v.call(b,u),v.call(b,w),v.call(a,w),basis*n.normalized(),col)
	for sx: float in [-1.0,1.0]:  # 8 pojok
		for sy: float in [-1.0,1.0]:
			for sz: float in [-1.0,1.0]:
				var s := Vector3(sx,sy,sz)
				_tri(st,v.call(s,0),v.call(s,1),v.call(s,2),basis*s.normalized(),col)

# besi batang di bidang x-y, dari titik ke titik
static func _batang(st: SurfaceTool, a: Vector2, b: Vector2, z: float, tebal: float, lebar: float, color: String) -> void:
	var d := b-a; var m := (a+b)*0.5
	_kotak(st,Vector3(m.x,m.y,z),Vector3(d.length(),tebal,lebar),color,Basis(Vector3.BACK,d.angle()),0.004)

# silinder bersisi n dengan tutup di ujung
static func _prisma(st: SurfaceTool, base: Vector3, axis: Vector3, r: float, t: float, n: int, color: String) -> void:
	var u := axis.cross(Vector3.RIGHT if absf(axis.y) > 0.9 else Vector3.UP).normalized()
	var w := axis.cross(u)
	var col := Color(color); var top := base+axis*t
	for i in n:
		var a := (u*cos(TAU*i/n)+w*sin(TAU*i/n))*r
		var b := (u*cos(TAU*(i+1)/n)+w*sin(TAU*(i+1)/n))*r
		_tri(st,top,top+a,top+b,axis,col)
		_quad(st,base+a,base+b,top+b,top+a,(a+b).normalized(),col)

# ring + kepala segi enam + lubang kunci L
static func _sekrup(st: SurfaceTool, at: Vector3, dir: Vector3, r := 0.013) -> void:
	_prisma(st,at,dir,r*1.65,r*0.3,10,"8b9298")
	_prisma(st,at+dir*r*0.3,dir,r,r*0.7,6,"cfd4d8")
	_prisma(st,at+dir*r,dir,r*0.45,0.0008,6,"25282b")

static func _susun() -> void:
	var kayu := _baru(); var besi := _baru(); var sk := _baru()
	var naik := Vector3(sin(REBAH),cos(REBAH),0)      # arah tiang sandaran
	var muka := Vector3(-cos(REBAH),sin(REBAH),0)     # arah hadap sandaran
	var miring := Basis(Vector3.BACK,-REBAH)
	var pangkal := Vector3(0.225,0.40,0)

	# papan dudukan: 4 potong, celah 14 mm, serat dan ujung kayu
	for i in 4:
		var x := -0.19+i*0.114
		_kotak(kayu,Vector3(x,0.43,0),Vector3(0.1,0.04,1.8),KAYU[i])
		for j in 5:
			var p := Vector3(x-0.032+_acak(i,j)*0.064,0.4507,-0.72+j*0.34+_acak(j,i)*0.12)
			var half := Vector3(0.0018,0,0.05+_acak(i+7,j)*0.11)
			_quad(kayu,p+Vector3(-half.x,0,-half.z),p+Vector3(half.x,0,-half.z*0.6),p+Vector3(half.x,0,half.z),p+Vector3(-half.x,0,half.z*0.6),Vector3.UP,Color(SERAT))
		for s: float in [-1.0,1.0]:
			_kotak(kayu,Vector3(x,0.43,s*0.901),Vector3(0.084,0.026,0.004),SERAT,Basis(),0.001)
		for z: float in RANGKA_Z:  # papan depan: baut ujung digeser, ada tiang sandaran tangan
			var bx := -0.218 if i == 0 and absf(z) > 0.5 else x
			_sekrup(sk,Vector3(bx,0.45,z),Vector3.UP)

	# papan sandaran: 3 potong di muka tiang
	for i in 3:
		var at := pangkal+naik*(0.17+i*0.13)+muka*0.0395
		_kotak(kayu,at,Vector3(0.034,0.105,1.8),KAYU[(i+1)%4],miring)
		for j in 4:
			var p := at+muka*0.0177+naik*(-0.035+_acak(i+3,j)*0.07)+Vector3(0,0,-0.62+j*0.4+_acak(j,i+5)*0.1)
			var t := naik*0.0018; var l := Vector3(0,0,0.05+_acak(j+2,i)*0.1)
			_quad(kayu,p-t-l,p+t-l*0.6,p+t+l,p-t+l*0.6,muka,Color(SERAT))
		for s: float in [-1.0,1.0]:
			_kotak(kayu,at+Vector3(0,0,s*0.901),Vector3(0.022,0.09,0.004),SERAT,miring,0.001)
		for z: float in RANGKA_Z: _sekrup(sk,at+muka*0.017+Vector3(0,0,z),muka)

	for z: float in RANGKA_Z:
		var ujung := absf(z) > 0.5
		_kotak(kayu,Vector3(0.01,-0.03,z),Vector3(0.6,0.06,0.24),BETON,Basis(),0.012)
		for x: float in KAKI_X:  # pelat kaki + 4 angkur, lalu kaki
			_kotak(besi,Vector3(x,0.006,z),Vector3(0.132,0.012,0.132),PELAT,Basis(),0.003)
			for dx: float in [-0.044,0.044]:
				for dz: float in [-0.044,0.044]: _sekrup(sk,Vector3(x+dx,0.012,z+dz),Vector3.UP,0.012)
			_kotak(besi,Vector3(x,0.022,z),Vector3(0.064,0.02,0.064),PELAT)  # dudukan las
			_kotak(besi,Vector3(x,0.19,z),Vector3(0.045,0.36,0.045),BESI)
		_kotak(besi,Vector3(0.0075,0.39,z),Vector3(0.475,0.04,0.045),BESI)  # balok dudukan
		_kotak(besi,Vector3(0.01,0.13,z),Vector3(0.315,0.03,0.03),BESI)     # palang bawah
		_batang(besi,Vector2(-0.15,0.15),Vector2(0.17,0.36),z,0.024,0.018,BESI)  # pengaku diagonal
		var atas := pangkal+naik*0.5
		_batang(besi,Vector2(pangkal.x,0.375),Vector2(atas.x,atas.y),z,0.045,0.045,BESI)  # tiang sandaran
		_kotak(besi,atas+naik*0.006+Vector3(0,0,z),Vector3(0.054,0.012,0.054),PELAT,miring,0.004)
		if not ujung: continue
		var s := signf(z)
		var luar := Vector3(0,0,s)
		# pelat sambung di sisi luar
		_kotak(besi,Vector3(-0.17,0.355,z+s*0.0255),Vector3(0.07,0.09,0.006),PELAT,Basis(),0.002)
		_kotak(besi,Vector3(0.208,0.385,z+s*0.0255),Vector3(0.095,0.08,0.006),PELAT,Basis(),0.002)
		for p: Vector2 in [Vector2(-0.17,0.335),Vector2(-0.17,0.385),Vector2(0.19,0.37),Vector2(0.228,0.405)]:
			_sekrup(sk,Vector3(p.x,p.y,z+s*0.0285),luar,0.01)
		# sandaran tangan: tiang, strip besi, papan, baut
		_kotak(besi,Vector3(-0.17,0.515,z),Vector3(0.036,0.23,0.036),BESI)
		_kotak(besi,Vector3(0.02,0.628,z),Vector3(0.47,0.008,0.042),PELAT,Basis(),0.002)
		_kotak(kayu,Vector3(0.015,0.649,z),Vector3(0.49,0.034,0.075),KAYU[1],Basis(),0.01)
		for x: float in [-0.17,0.2]: _sekrup(sk,Vector3(x,0.666,z),Vector3.UP)
		# mur di ujung batang pengikat
		for x: float in KAKI_X:
			var muka_kaki := Vector3(x,0.245,z+s*0.0225)
			_prisma(sk,muka_kaki,luar,0.02,0.004,10,"8b9298")
			_prisma(sk,muka_kaki+luar*0.004,luar,0.0145,0.012,6,"cfd4d8")
			_prisma(sk,muka_kaki+luar*0.016,luar,0.0075,0.012,8,"9aa1a7")

	for x: float in KAKI_X:  # batang pengikat memanjang
		_prisma(besi,Vector3(x,0.245,-0.79),Vector3.BACK,0.008,1.58,8,"6a7278")

	kayu.set_material(_mat(0.0,0.85)); besi.set_material(_mat(0.35,0.45)); sk.set_material(_mat(0.35,0.35))
	_badan = kayu.commit()
	besi.commit(_badan)
	_baut = sk.commit()
