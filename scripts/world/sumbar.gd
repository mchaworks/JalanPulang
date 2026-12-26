extends RefCounted
# Ranah Minang, di utara peta: Kelok mendaki, Ngarai Sianok, Danau Ateh & Bawah, kebun teh, sawit.
const TOP := 90.0
const LAKES := [[Vector2(-190,2040),120.0,86.0],[Vector2(190,2090),95.0,74.0]]  # pusat, radius, muka air

# lahan kosong sekitar bangunan: x, z, radius
const CLEAR := [Vector3(12,1598,30),Vector3(18,1650,26),Vector3(57,1578,20),Vector3(-26,1590,16),Vector3(-70,1862,17),Vector3(105,1900,23)]

const MOSQUE := Vector2(105,1900)
const NAGARI := Vector2(-85,1526)
const RIVER_Y := 10.4

# tepi danau tidak bulat sempurna: teluk dan tanjung
static func lake_warp(n: int, a: float) -> float:
	return 1.0+0.07*sin(3.0*a+n*2.0)+0.035*sin(5.0*a+1.3+n)+0.02*sin(9.0*a)

static func lake_d(n: int, p: Vector2) -> float:
	var v: Vector2 = p-LAKES[n][0]
	return v.length()/lake_warp(n,v.angle())

static func in_lake(p: Vector2, k := 1.22) -> bool:
	return lake_d(0,p) < LAKES[0][1]*k or lake_d(1,p) < LAKES[1][1]*k

# muka air sungai/danau di titik itu, -999 bila darat
static func water(x: float, z: float) -> float:
	if z < 1400.0: return -999.0
	if x < 48.0 and x > -505.0 and absf(z-river_z(x)) < 15.0: return RIVER_Y
	for n in 2:
		if lake_d(n,Vector2(x,z)) < LAKES[n][1]*1.2: return LAKES[n][2]
	return -999.0

# pecah garis jadi ruas pendek (grid jalan butuh ruas < 64 m)
static func dense(pts: Array, step := 8.0) -> PackedVector2Array:
	var out := PackedVector2Array([pts[0]])
	for i in pts.size()-1:
		var n := maxi(1,int(ceil(pts[i].distance_to(pts[i+1])/step)))
		for k in range(1,n+1): out.append(pts[i].lerp(pts[i+1],float(k)/n))
	return out

static func circle(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n+1: out.append(c+Vector2.from_angle((i%n)*TAU/n)*r)
	return out

static func flat(h: float, line: PackedVector2Array) -> Array:
	var a := []; a.resize(line.size()); a.fill(h)
	return [line,a]
const PATHS := [Vector2(52,1575),Vector2(105,1891),Vector2(-70,1868),Vector2(-190,1912)]

static func near_road(g: Node, to: Vector2) -> Vector2:
	var best := Vector2.ZERO; var d := INF
	for line in g.branches:
		for i in line.size()-1:
			var q := Geometry2D.get_closest_point_to_segment(to,line[i],line[i+1])
			if to.distance_to(q) < d: d = to.distance_to(q); best = q
	return best

static func covers(x: float, z: float) -> bool:
	return z > 960.0 and absf(x) < 520.0

# turunan tetap, tapi awal dan akhirnya melengkung: tidak ada patahan di puncak dan kaki
static func eased(k: float, e := 0.1) -> float:
	if k < e: return k*k/(2.0*e*(1.0-e))
	if k > 1.0-e: return 1.0-(1.0-k)*(1.0-k)/(2.0*e*(1.0-e))
	return (k-e*0.5)/(1.0-e)

# Tikungan patah dibulatkan (radius minimal), ujung jalan tetap di tempatnya, tinggi ikut panjang jalan.
# Tanpa ini tepi dalam tikungan saling silang: garis tepi putus, bahu runcing, pagar melayang.
static func rounded(line: PackedVector2Array, hs: Array = [], rmin := 17.0, step := 4.0) -> Array:
	var cum := [0.0]
	for i in line.size()-1: cum.append(cum[i]+line[i].distance_to(line[i+1]))
	var n := maxi(2,roundi(cum[-1]/step))
	var pts := PackedVector2Array(); var h := []; var j := 0
	for k in n+1:
		var s: float = cum[-1]*k/n
		while j < line.size()-2 and cum[j+1] < s: j += 1
		var t := clampf((s-cum[j])/maxf(0.001,cum[j+1]-cum[j]),0.0,1.0)
		pts.append(line[j].lerp(line[j+1],t))
		if not hs.is_empty(): h.append(lerpf(hs[j],hs[j+1],t))
	for again in 4000:
		var moved := false
		for i in range(1,pts.size()-1):
			var a := pts[i-1]; var b := pts[i]; var c := pts[i+1]
			if absf((b-a).angle_to(c-b))*rmin > (a.distance_to(b)+b.distance_to(c))*0.5:
				pts[i] = b.lerp((a+c)*0.5,0.5); moved = true
		if not moved: break
	return [pts,h]

# ujung jalan cabang ditempel persis ke jalan utama yang sudah dibulatkan
static func on_line(q: Vector2) -> Vector2:
	var line := road_line(); var best := q; var d := 8.0
	for i in line.size()-1:
		var c := Geometry2D.get_closest_point_to_segment(q,line[i],line[i+1])
		if q.distance_to(c) < d: d = q.distance_to(c); best = c
	return best

static var _line := PackedVector2Array()
static var _sides: Array = []

static func road_line() -> PackedVector2Array:
	if not _line.is_empty(): return _line
	var p := PackedVector2Array([Vector2(0,920.0+40.0*sin(TAU+1.0))])
	for i in range(1,141):  # kelokan patah, makin ke atas makin tinggi
		var t := i/140.0
		p.append(Vector2(sin(t*TAU*3.0)*110.0*sin(t*PI),lerpf(p[0].y,1500.0,t)))
	for q in [Vector2(70,1540),Vector2(170,1610),Vector2(200,1720),Vector2(150,1830),Vector2(40,1890),Vector2(0,1990),Vector2(20,2120),Vector2(40,2165),Vector2(96,2184)]:
		var a := p[p.size()-1]
		for i in range(1,10): p.append(a.lerp(q,i/9.0))
	_line = rounded(p)[0]
	return _line

# jalan tambahan: [garis, tinggi tiap titik]
static func side_roads() -> Array:
	if not _sides.is_empty(): return _sides
	var down := PackedVector2Array(); var dh := []  # turun menyusuri tebing ke dasar ngarai
	var kaki := -150.0  # turunan menyentuh dasar di sini; jalan dasar tidak boleh menumpuk di bawahnya
	for i in 61:
		var t := i/60.0; var x := lerpf(170.0,kaki,t)
		down.append(Vector2(x,lerpf(1610.0,river_z(x)-22.0,smoothstep(0.3,1.0,t)))); dh.append(lerpf(TOP,13.0,eased(clampf((t-0.07)/0.93,0.0,1.0))))  # rata dulu di simpang
	var low := PackedVector2Array(); var lh := []
	for i in 51:
		var x := lerpf(-260.0,kaki,i/50.0); low.append(Vector2(x,river_z(x)-22.0)); lh.append(13.0)
	# ujung barat dasar ngarai: bundaran putar balik, bukan jalan buntu
	low.insert(0,Vector2(-265.5,1638.0)); lh.insert(0,13.0)
	down[0] = on_line(down[0])
	var out := [rounded(down,dh),rounded(low,lh),flat(13.0,circle(Vector2(-278,1630),15.0,40))]
	# lingkar penuh mengelilingi kedua danau
	for l in LAKES: out.append(flat(l[2]+1.5,circle(l[0],l[1]*1.4,120)))
	var con := dense([on_line(Vector2(8,2040)),Vector2(-22,2040)],3.0); var ch := []
	# datar di kedua pertigaan, turunnya di tengah
	for i in con.size(): ch.append(lerpf(TOP,LAKES[0][2]+1.5,smoothstep(0.2,0.8,float(i)/(con.size()-1))))
	out.append([con,ch])
	var tea := PackedVector2Array(); var th := []  # jalan kebun teh
	for i in 46:
		var x := lerpf(40.0,-330.0,i/45.0); var k := smoothstep(0.0,90.0,40.0-x)
		tea.append(Vector2(x,lerpf(1890.0,1840.0+8.0*sin(x/60.0),k))); th.append(TOP)
	# diteruskan sampai lingkar Danau Ateh supaya jadi rute keliling
	var more := dense([tea[tea.size()-1],Vector2(-350,1858),Vector2(-348,1890),LAKES[0][0]+Vector2.from_angle(PI*1.25)*LAKES[0][1]*1.4])
	for i in range(1,more.size()):
		tea.append(more[i]); th.append(lerpf(TOP,LAKES[0][2]+1.5,float(i)/(more.size()-1)))
	tea[0] = on_line(tea[0])
	out.append(rounded(tea,th))
	# Nagari Gadang: jalan masuk dan lingkar alun-alun
	out.append(flat(TOP,rounded(dense([on_line(Vector2(0,1500)),Vector2(-30,1497),NAGARI+Vector2.from_angle(-PI/4)*30.0]))[0]))
	out.append(flat(TOP,circle(NAGARI,30.0,48)))
	_sides = out
	return _sides

static func in_mosque(p: Vector3) -> bool:
	return absf(p.x-MOSQUE.x) < 8.0 and absf(p.z-MOSQUE.y) < 7.0

static func river_z(x: float) -> float:
	return 1700.0+55.0*sin(x/95.0)+22.0*sin(x/37.0)

# lebar dasar ~70 m, dinding curam sampai dataran atas; ujung timur menutup
static func canyon(x: float, z: float) -> float:
	return (1.0-smoothstep(38.0,72.0,absf(z-river_z(x))))*(1.0-smoothstep(40.0,130.0,x))

static func height(t: Node, x: float, z: float, core: float) -> float:
	var h: float = TOP+t.noise(x/140,z/140)*16.0+t.noise(x/31,z/31)*2.0-9.0
	h += smoothstep(330.0,500.0,absf(x))*(50.0+t.noise(x/90,z/90)*60.0)  # punggung bukit di tepi
	var c := canyon(x,z)
	var floor_y: float = 12.0-3.0*(1.0-smoothstep(5.0,11.0,absf(z-river_z(x))))  # alur Batang Sianok
	h = lerpf(h,floor_y+t.noise(x/7,z/19)*(9.0 if c < 0.97 else 0.4),c)  # tebing beralur
	for l in LAKES:
		var d: float = lake_d(LAKES.find(l),Vector2(x,z))
		h = lerpf(l[2]-9.0,h,smoothstep(l[1]*0.7,l[1]*1.25,d))
	var w := smoothstep(960.0,1150.0,z)*(1.0-smoothstep(430.0,520.0,absf(x)))
	h = lerpf(core,h,w)
	var road: Vector2 = t.road_info(x,z)
	var out := lerpf(road.y,h,smoothstep(15.0,46.0,road.x))
	var pad := (1.0-smoothstep(16.0,32.0,Vector2(x,z).distance_to(MOSQUE)))*smoothstep(6.0,12.0,road.x)
	pad = maxf(pad,(1.0-smoothstep(58.0,76.0,Vector2(x,z).distance_to(NAGARI)))*smoothstep(8.0,24.0,road.x))
	out = lerpf(out,TOP,pad)  # lahan masjid dan nagari rata
	if c > 0.5:  # palung sungai digali terakhir: jalan di sebelahnya tidak boleh menimbun air
		out = minf(out,lerpf(8.6,out,smoothstep(10.0,19.0,absf(z-river_z(x)))))
	return out

static func color(t: Node, x: float, z: float, y: float, steep: float) -> Color:
	if canyon(x,z) > 0.02:
		if absf(z-river_z(x)) < 16.0 and y < 12.5: return Color("8a7f62")
		if y < 16.0: return Color("5f8f22") if int(floorf(x/14)+floorf(z/11))%2 == 0 else Color("c4b23e")  # sawah petak
	for l in LAKES:
		if y < l[2]+0.9 and lake_d(LAKES.find(l),Vector2(x,z)) < l[1]*1.35: return Color("c2ad7a") if y > l[2]-1.0 else Color("5a5140")
	if steep > 0.3: return Color("7f6a48").darkened(0.35*absf(sin(y*0.4+t.noise(x/9,z/9)*3.0))).lerp(Color("2f4a22"),clampf(t.noise(x/13,y/9)*2.4-0.9,0.0,1.0))  # cadas berlumut
	return Color("4a7a2a").lerp(Color("71902f"),t.noise(x/40,z/40))

# posisi warung kelok, dipakai juga supaya pohon tidak menutupinya
static func kelok_spots(g: Node) -> Array:
	var line := road_line(); var out_ := []; var last := Vector2(0,960)
	for i in range(8,line.size()-2,3):
		var p := line[i]
		if p.distance_to(last) < 75.0: continue
		var out := (line[i+1]-p).normalized().orthogonal()
		for s in [1.0,-1.0]:
			var q: Vector2 = p+out*12.0*s
			if g.road_dist(q.x,q.y) < 9.5 or absf(g.hgt(q.x,q.y)-g.road_info(p.x,p.y).y) > 1.6 or water(q.x,q.y) > -900.0 or q.distance_to(NAGARI) < 70.0 or q.distance_to(MOSQUE) < 30.0: continue
			out_.append([q,p]); last = p
	return out_

static func build(g: Node) -> void:
	var meshes := [g.pine(0),g.pine(2),g.broad(0),g.broad(2),g.palm(0),g.bush(0),g.palm(1),g.tuft(12,0.7,0.6,0.07,"5f8a22","e0c94f",0.3)]
	meshes[4] = oil_palm()
	var cells := {}
	var trails := PATHS.map(func(p): return [near_road(g,p),p])
	var spots := kelok_spots(g)
	spots.append([Vector2(-303,1634)]); spots.append([Vector2(-222,river_z(-222.0)-39.0)])
	var put := func(kind: int, x: float, z: float, s: float):
		if spots.any(func(k): return k[0].distance_to(Vector2(x,z)) < 11.0): return
		var at := Vector2(x,z)
		if CLEAR.any(func(q): return at.distance_to(Vector2(q.x,q.y)) < q.z) or g.road_dist(x,z) < 9.0 or trails.any(func(s): return at.distance_to(Geometry2D.get_closest_point_to_segment(at,s[0],s[1])) < 4.0) or in_lake(at,1.25) or at.distance_to(NAGARI) < 66.0 or g.cleared(at,1.0): return
		var key := Vector3i(floori(x/150),floori(z/150),kind)
		if not cells.has(key): cells[key] = []
		cells[key].append(Transform3D(Basis(Vector3.UP,g.hash2(x,z)*TAU).scaled(Vector3.ONE*s),Vector3(x,g.footing(x,z,s*0.4)-0.15,z)))
		if kind != 5 and kind != 7: g.trees[Vector2i(floori(x/4),floori(z/4))] = at
	for i in range(-48,49):  # hutan alami: bergerombol, ada celah
		for j in range(108,224):
			var x: float = i*9.0+g.hash2(i,j)*8.0; var z: float = j*10.0+g.hash2(j,i)*9.0
			if g.noise(x/75+5,z/75) < 0.43 or g.hash2(i+7,j) > 0.9: continue
			if canyon(x,z) > 0.02: continue  # dinding ngarai terlalu curam, pohon jadi melayang
			var hs := [g.hgt(x-4,z),g.hgt(x+4,z),g.hgt(x,z-4),g.hgt(x,z+4)]
			if hs.max()-hs.min() > 5.0: continue
			if (x > 240.0 and z < 1620.0) or (absf(x) < 420.0 and z > 1800.0 and z < 1975.0): continue  # sawit & teh
			put.call(int(g.hash2(i,j+3)*3.99),x,z,0.75+g.hash2(i+1,j+1)*0.8)
	for i in 14:  # kebun sawit: barisan rapi
		for j in 24: put.call(4,250.0+i*13.0+(j%2)*6.5,1300.0+j*13.0,0.85)
	tea_field(g,trails)
	for i in 150:  # rumpun padi di dasar ngarai
		for j in 14:
			var x: float = -440.0+i*3.5+g.hash2(i,j)*2.0; var side := -1.0 if j < 7 else 1.0
			var z: float = river_z(x)+side*(16.0+(j%7)*4.0)
			if canyon(x,z) > 0.9 and int(floorf(x/14)+floorf(z/11))%3 != 0: put.call(7,x,z,1.0+g.hash2(j,i)*0.5)
	g.tree_cells(cells,func(key): return meshes[key.z],"detail")
	g.sign_at(Vector3(12,g.hgt(12,1500)+3.0,1500),"Ngarai Sianok")
	g.sign_at(Vector3(14,g.hgt(14,1990)+3.0,1990),"Danau Ateh · Danau Bawah")

# sawit: batang pendek gemuk, pelepah lebat melengkung, tandan jingga
static func oil_palm() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(c: String, a: Vector3, b: Vector3, d: Vector3):
		for v in [a,b,d]:
			st.set_color(Color(c)); st.set_normal(Vector3.UP); st.add_vertex(v)
	for k in 7:
		var p := Vector3(cos(k*TAU/7.0),0,sin(k*TAU/7.0))*0.45; var q := Vector3(cos((k+1)*TAU/7.0),0,sin((k+1)*TAU/7.0))*0.45
		var up := Vector3.UP*3.4; var c := "5a4a35" if k%2 == 0 else "6e5c42"
		tri.call(c,p,q,p+up); tri.call(c,q,q+up,p+up)
	var top := Vector3(0,3.5,0)
	for k in 16:
		var d := Vector3(cos(k*2.4),0,sin(k*2.4)); var side := Vector3(-d.z,0,d.x)
		var last := top
		for n in range(1,5):
			var t := n/4.0
			var now := top+d*(3.6*t)+Vector3.UP*((2.2-(k%4)*0.55)*sin(t*2.4)-1.1*t*t)
			for sgn: float in [-1.0,1.0]: tri.call("2f6b24" if (k+n)%2 == 0 else "4a8a2e",last,now,last.lerp(now,0.8)+side*sgn*0.9*(1.0-t*0.7)+Vector3.DOWN*0.3)
			last = now
	for k in 4:
		var d := Vector3(cos(k*1.6),0,sin(k*1.6))
		tri.call("c8641e",top+d*0.3,top+d*0.9+Vector3.DOWN*0.4,top+d.rotated(Vector3.UP,0.8)*0.45+Vector3.DOWN*0.65)
	return st.commit()

# larik teh: pagar perdu menyambung mengikuti kontur, ada lorong petik
static func tea_field(g: Node, trails: Array) -> void:
	var m: StandardMaterial3D = g.mat(Color.WHITE,true)
	var profile := [Vector2(-1.05,-0.35),Vector2(-0.95,0.65),Vector2(-0.45,0.98),Vector2(0.45,0.98),Vector2(0.95,0.65),Vector2(1.05,-0.35)]
	var shade := ["1f4a1c","3d7a24","6fae33","69a630","33691f"]
	var built := {}  # (kolom, baris) yang ada perdunya, untuk menutup ujung
	for cx in range(-6,5):
		for r in 62:
			for i in 40:
				var x := cx*70.0+i*1.75
				if posmod(int(floorf(x/1.75)),24) == 0: continue  # lorong petik
				var z := 1800.0+r*2.8+9.0*sin(x/47.0)+4.0*sin(x/19.0)
				var z2 := 1800.0+r*2.8+9.0*sin((x+1.75)/47.0)+4.0*sin((x+1.75)/19.0)
				var at := Vector2(x,z)
				if z > 1985.0 or g.road_dist(x,z) < 16.0 or canyon(x,z) > 0.02 or at.distance_to(MOSQUE) < 22.0 or at.distance_to(Vector2(-70,1862)) < 18.0 or in_lake(at,1.25): continue
				var end := Vector2(x+1.75,z2)
				if trails.any(func(s): return [at,(at+end)*0.5,end].any(func(p): return p.distance_to(Geometry2D.get_closest_point_to_segment(p,s[0],s[1])) < 3.4)): continue  # jalan setapak bersih
				if [at,(at+end)*0.5,end].any(func(p): return g.cleared(p,1.2)): continue  # warung, lantai, bangunan
				built[Vector2i(cx*40+i,r)] = [Vector3(x,g.hgt(x,z)-0.1,z),Vector3(x+1.75,g.hgt(x+1.75,z2)-0.1,z2)]
	for key: Vector2i in built.keys():  # sisa satu potong sendirian di tepi lahan dibuang
		if not built.has(key+Vector2i(-1,0)) and not built.has(key+Vector2i(1,0)): built.erase(key)
	var cells := {}
	for key: Vector2i in built:
		var id := floori(key.x/40.0)
		if not cells.has(id): cells[id] = SurfaceTool.new(); cells[id].begin(Mesh.PRIMITIVE_TRIANGLES)
		var st: SurfaceTool = cells[id]
		var p: Vector3 = built[key][0]; var q: Vector3 = built[key][1]
		# tinggi dihitung per sambungan supaya perdu bersebelahan menyatu tanpa celah
		var h0: float = 0.9+g.hash2(key.x,key.y)*0.25; var h1: float = 0.9+g.hash2(key.x+1,key.y)*0.25
		var at0 := func(k: int) -> Vector3: return p+Vector3(0,profile[k].y*h0,profile[k].x)
		var at1 := func(k: int) -> Vector3: return q+Vector3(0,profile[k].y*h1,profile[k].x)
		var tri := func(c: Color, n: Vector3, verts: Array):
			for v in verts:
				st.set_color(c); st.set_normal(n); st.add_vertex(v)
		for k in 5:
			var a: Vector2 = profile[k]; var b: Vector2 = profile[k+1]
			var n := Vector3(0,b.x-a.x,a.y-b.y).normalized()
			var c := Color(shade[k]).darkened(g.hash2(key.x,key.y+k)*0.18)
			tri.call(c,n,[at0.call(k),at1.call(k),at0.call(k+1),at1.call(k),at1.call(k+1),at0.call(k+1)])
		for k in range(1,5):
			if not built.has(key+Vector2i(-1,0)): tri.call(Color(shade[1]),Vector3.LEFT,[at0.call(0),at0.call(k),at0.call(k+1)])
			if not built.has(key+Vector2i(1,0)): tri.call(Color(shade[1]),Vector3.RIGHT,[at1.call(0),at1.call(k),at1.call(k+1)])
	for st: SurfaceTool in cells.values(): g.inst(st.commit(),m)
