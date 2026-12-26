extends "res://scripts/warga.gd"
# Phase D: cerita tepi jalan. Satu kelompok tiap +-90 m sesuai wilayah, semua deterministik.

var st_box: Array = []
var st_roof: Array = []
var st_bangku: Array = []
const Bangku = preload("res://scripts/bangku.gd")
var story_spots: Array = []  # [jenis, posisi, arah jalan]

func build_extra_detail() -> void:
	super()
	build_story_roadside()

# kotak di koordinat lokal (x menjauhi jalan, z sejajar), menapak tanah di titiknya sendiri
func prop(c: Vector2, out: Vector2, o: Vector3, s: Vector3, col: String, list := st_box) -> void:
	var w := c+out*o.x+out.orthogonal()*o.z
	part(list,Vector3(w.x,hgt(w.x,w.y),w.y),atan2(-out.y,out.x),Vector3(0,o.y,0),s,col)

func lay_prop(c: Vector2, out: Vector2, o: Vector3, s: Vector3, col: String) -> void:
	var w := c+out*o.x+out.orthogonal()*o.z
	drape(st_box,Vector3(w.x,0,w.y),atan2(-out.y,out.x),Vector3(0,o.y,0),s,col)

func build_story_roadside() -> void:
	var count := {}; var palms := []
	var paths := road_net()
	for id in paths.size():
		var path: PackedVector2Array = paths[id]
		var walked := 40.0
		for i in path.size()-1:
			var a: Vector2 = path[i]
			walked += a.distance_to(path[i+1])
			var normal := (path[i+1]-a).normalized().orthogonal()
			if i%3 == 0: road_edge(a,normal)
			if walked < 90.0: continue
			var side := 1.0 if hash2(a.x,a.y) > 0.5 else -1.0
			var out := normal*side; var c := a+out*13.0
			if not can_place(c.x,c.y,5.0,0.3): continue
			if story_spots.any(func(s): return s[1].distance_to(c) < 45.0): continue
			walked = 0.0
			var kind := "pantai" if coast(c.x,c.y) > 0.7 and c.length() > 750.0 else "gunung" if hgt(c.x,c.y) > 10.0 else "hutan" if forest(c.x,c.y) else "desa"
			var n: int = count.get(kind,0); count[kind] = n+1
			story_spots.append([kind,c,out])
			call("story_"+kind,c,out,n)
			add_clearing(c,8.0,false)
			if kind == "pantai":
				for k in 5:
					var q := c+out.orthogonal()*(k*3.5-7.0)+out*(3.0+hash2(k,n)*5.0)
					if can_place(q.x,q.y,0.5): palms.append([q,hash2(q.x,q.y)])
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.roughness = 0.95
	batch(BoxMesh.new(),m,st_box,"clutter"); batch(PrismMesh.new(),m,st_roof,"detail")
	batch(Bangku.badan(),null,st_bangku,"detail",1); batch(Bangku.baut(),null,st_bangku,"detail",0,30.0)
	for v in 2:
		var entries := []
		for e in palms:
			if int(e[1]*2.0)%2 != v: continue
			var at := Vector3(e[0].x,hgt(e[0].x,e[0].y)-0.1,e[0].y)
			entries.append([Transform3D(Basis(Vector3.UP,e[1]*TAU),at),Color.WHITE])
			round_blocks.append([e[0],0.4])
		batch(call("palm",v),tree_mat(),entries,"",0,400.0)

# pagar pengaman di sisi turun, dinding penahan di sisi naik
func road_edge(a: Vector2, normal: Vector2) -> void:
	var road := road_info(a.x,a.y).y
	if road < 6.0: return
	for s: float in [-1.0,1.0]:
		var out := normal*s
		var probe := a+out*16.0
		var rise := hgt(probe.x,probe.y)-road
		var q := a+out*7.0
		if absf(rise) < 2.0 or road_dist(q.x,q.y) < 6.5 or reserved(q.x,q.y,0.5): continue
		var h := atan2(-out.y,out.x)
		var at := Vector3(q.x,road,q.y)
		if rise < 0.0:
			part(st_box,at,h,Vector3(0,0.4,0),Vector3(0.16,0.85,0.16),"8f9498")
			part(st_box,at,h,Vector3(0,0.68,0),Vector3(0.08,0.22,3.0),"c4c9cc")
		else:
			part(st_box,at,h,Vector3(0.6,0.6,0),Vector3(0.7,1.7,3.0),["8a8478","7d776c"][int(hash2(q.x,q.y)*2.0)])
		block_rock(q,0.9)

func story_desa(c: Vector2, out: Vector2, n: int) -> void:
	match n%4:
		0:  # petak sawah dengan pematang dan saluran irigasi
			for i in range(-2,3):
				for j in range(-4,5): prop(c,out,Vector3(i*1.8,0.22,j*1.1),Vector3(0.25,0.45,0.25),"8fb23f" if i%2 == 0 else "b7c24a")
			for j in range(-5,6):
				lay_prop(c,out,Vector3(-5.2,0.04,j),Vector3(0.9,0.08,1.02),"4f8fa0")
				for x in [-5.75,-4.65,5.0]: lay_prop(c,out,Vector3(x,0.1,j),Vector3(0.25,0.22,1.02),"6b5a3a")
		1:  # bensin eceran
			for x in [-0.6,0.6]:
				for z in [-1.2,1.2]: prop(c,out,Vector3(x-3.0,1.1,z),Vector3(0.1,2.2,0.1),"6b4a2f")
			prop(c,out,Vector3(-3,2.4,0),Vector3(1.8,0.5,3.0),"3f6f68",st_roof)
			for y in [0.7,1.25]:
				prop(c,out,Vector3(-3,y,0),Vector3(0.45,0.07,2.0),"8a6038")
				for k in 6: prop(c,out,Vector3(-3,y+0.22,k*0.3-0.75),Vector3(0.14,0.36,0.14),"6fbf6a" if y < 1.0 else "f0b429")
			var w := c-out*3.6
			sign_at(Vector3(w.x,hgt(w.x,w.y)+2.9,w.y),"Bensin Eceran")
			round_blocks.append([c-out*3.0,1.3])
		2:  # kebun pisang berpagar
			for k in 12:
				var x := (k%3)*2.4-2.4; var z := (k/3)*2.6-3.9
				prop(c,out,Vector3(x,0.9,z),Vector3(0.22,1.8,0.22),"7a8a3a")
				for d in [Vector3(1.5,0.1,0.4),Vector3(0.4,0.1,1.5)]: prop(c,out,Vector3(x,1.85+d.x*0.1,z),d,"4f9a3a")
			for k in range(-5,6):
				prop(c,out,Vector3(-4,0.45,k),Vector3(0.1,0.9,0.1),"b49a62")
				lay_prop(c,out,Vector3(-4,0.65,k),Vector3(0.06,0.08,1.0),"c8ad72")
		3:  # pos ronda dengan kentongan
			prop(c,out,Vector3(-2,0.5,0),Vector3(2.2,0.14,2.6),"8a6038")
			for x in [-3.0,-1.0]:
				for z in [-1.2,1.2]: prop(c,out,Vector3(x,1.2,z),Vector3(0.14,2.4,0.14),"72503a")
			prop(c,out,Vector3(-2,2.75,0),Vector3(3.0,0.8,3.2),"8a3f2c",st_roof)
			prop(c,out,Vector3(-3.1,1.6,0),Vector3(0.28,0.9,0.28),"b9794a")
			round_blocks.append([c-out*2.0,1.6])

func story_hutan(c: Vector2, out: Vector2, n: int) -> void:
	for k in 3:  # batang tumbang dan ranting
		var at := Vector3(hash2(n,k)*6.0-3.0,0.28,k*3.0-3.0)
		prop(c,out,at,Vector3(3.8,0.45,0.45),"4f3a28")
		prop(c,out,at+Vector3(0.8,0.3,0.4),Vector3(0.14,0.14,1.4),"5c4630")
		block_rock(c+out*at.x+out.orthogonal()*at.z,1.2)
	for k in 6:  # tunggul di bukaan kecil
		prop(c,out,Vector3(3.0+hash2(k,n)*3.0,0.2,k*1.7-4.0),Vector3(0.5,0.42,0.5),"6b5034")
	prop(c,out,Vector3(-5.5,0.5,0),Vector3(0.2,1.0,0.2),"eee8d8")
	prop(c,out,Vector3(-5.5,1.05,0),Vector3(0.22,0.2,0.22),"c8382e")

# Dek beton Titik Pandang: lapisan nat, panel cor 4x6, kanstin per balok, kerikil, retak.
# x = menjauhi jalan (-6 .. 1), z = sejajar jalan (-4,6 .. 4,6); muka dek 0,325 m di atas tanah.
func dek_pandang(c: Vector2, out: Vector2, n: int) -> void:
	var lebar := 6.64/4.0; var panjang := 8.84/6.0
	for i in 4:
		for j in 6:
			var x := -5.82+lebar*(i+0.5); var z := -4.42+panjang*(j+0.5)
			var s := Vector3(lebar-0.025,0.1,panjang-0.025)
			lay_prop(c,out,Vector3(x,0.25,z),Vector3(lebar,0.1,panjang),"45423b")  # dasar nat: kisi sama dengan panel
			lay_prop(c,out,Vector3(x,0.275,z),s,["747066","6d695f","7b776d","67635a"][int(hash2(i+n,j)*4.0)%4])
			for k in 12:  # kerikil yang menyembul
				var u := 0.05+hash2(i*31+k,j*17+n)*0.9; var v := 0.05+hash2(j*29+k,i*13+n)*0.9
				var r := 0.008+hash2(k,i+j*7)*0.016
				var at := Vector2(x+(u-0.5)*s.x,z+(v-0.5)*s.z)
				tempel(c,out,Vector2(x,z),s,[at+Vector2(-r,0),at+Vector2(0,-r*0.7),at+Vector2(r,0),at+Vector2(0,r*0.7)],["4c483f","98948a","575044"][k%3])
			if hash2(i*5+n,j*3) > 0.8:  # retak rambut
				var p := Vector2(x-s.x*0.45,z+(hash2(i,j+n)-0.5)*s.z*0.4)
				for k in 10:
					var q := p+Vector2(s.x*0.07,(hash2(k+i,j+n)-0.5)*0.13)
					var t := (q-p).orthogonal().normalized()*(0.008-k*0.0006)
					tempel(c,out,Vector2(x,z),s,[p-t,q-t*0.8,q+t*0.8,p+t],"35322c")
					p = q
	for sisi: float in [-5.91,0.91]:  # kanstin panjang (sisi jalan dan belakang)
		for j in 15:
			lay_prop(c,out,Vector3(sisi,0.24,-4.6+9.2/15.0*(j+0.5)),Vector3(0.18,0.28,9.2/15.0-0.02),["8a867b","7f7b70"][j%2])
	for sisi: float in [-4.51,4.51]:  # kanstin samping
		for i in 11:
			lay_prop(c,out,Vector3(-5.82+6.64/11.0*(i+0.5),0.24,sisi),Vector3(6.64/11.0-0.02,0.28,0.18),["8a867b","7f7b70"][i%2])

# bidang tipis yang menempel di panel: tingginya mengikuti segitiga panel yang sama dengan drape()
func tempel(c: Vector2, out: Vector2, pusat: Vector2, s: Vector3, pts: Array, col: String) -> void:
	var b := Basis(Vector3.UP,atan2(-out.y,out.x))
	var dunia := func(p: Vector2) -> Vector3: return Vector3(c.x,0,c.y)+b*Vector3(p.x,0,p.y)
	var nx := maxi(1,ceili(s.x)); var nz := maxi(1,ceili(s.z))
	var v := []
	for p: Vector2 in pts:
		var f := Vector2(clampf((p.x-pusat.x)/s.x+0.5,0,1)*nx,clampf((p.y-pusat.y)/s.z+0.5,0,1)*nz)
		var i := mini(int(f.x),nx-1); var j := mini(int(f.y),nz-1); f -= Vector2(i,j)
		var h := []
		for e: Array in [[0,0],[1,0],[1,1],[0,1]]:
			var w: Vector3 = dunia.call(pusat+Vector2(s.x*(float(i+e[0])/nx-0.5),s.z*(float(j+e[1])/nz-0.5)))
			h.append(hgt(w.x,w.z))
		var y: float = h[0]+(h[1]-h[0])*f.x+(h[2]-h[1])*f.y if f.x >= f.y else h[0]+(h[3]-h[0])*f.y+(h[2]-h[3])*f.x
		var at: Vector3 = dunia.call(p)
		v.append(Vector3(at.x,y+0.329,at.z))
	var o: Vector3 = dunia.call(pusat)
	var key := Vector2i(floori(o.x/CELL),floori(o.z/CELL))  # panel ini sudah membuat petaknya
	if drape_tools.has(key): drape_quad(drape_tools[key],v,Vector3.UP,Color(col))

# bangku datar di atas tanah miring: tiap rangka punya pondasi beton setinggi yang dibutuhkan
func bangku_pandang(c: Vector2, out: Vector2, z: float) -> void:
	var h := atan2(-out.y,out.x); var b := Basis(Vector3.UP,h)
	var o := Vector3(c.x,0,c.y)+b*Vector3(0,0,z)
	var muka := func(x: float, dz: float) -> float:
		var p := o+b*Vector3(x,0,dz)
		return hgt(p.x,p.z)+0.325
	var alas := -1e9
	for x: float in Bangku.KAKI_X:
		for dz: float in Bangku.RANGKA_Z: alas = maxf(alas,muka.call(x,dz))
	alas += 0.06
	o.y = alas
	st_bangku.append([Transform3D(b,o),Color.WHITE])
	for dz: float in Bangku.RANGKA_Z:
		var bawah := minf(muka.call(-0.25,dz),muka.call(0.27,dz))-0.15
		var t := alas-0.06-bawah
		part(st_box,o,h,Vector3(0.01,-0.06-t*0.5,dz),Vector3(0.52,t,0.18),"69655c",false)

func story_gunung(c: Vector2, out: Vector2, n: int) -> void:
	if n%2 == 0:  # tempat berhenti dengan bangku
		add_clearing(c-out*2.5,6.0)  # lantainya bersih dari rumput
		dek_pandang(c,out,n)
		for z: float in [-2.0,2.0]:
			bangku_pandang(c,out,z)
			round_blocks.append([c+out.orthogonal()*z,0.8])
		var w := c-out*2.0
		sign_at(Vector3(w.x,hgt(w.x,w.y)+2.4,w.y),"Titik Pandang")
	else:  # formasi batu
		for k in 7:
			var q := c+out*(hash2(k,n)*5.0)+out.orthogonal()*(k*1.6-5.0)
			var s := 0.9+hash2(n,k)*2.2
			prop(c,out,Vector3((q-c).dot(out),s*0.3,(q-c).dot(out.orthogonal())),Vector3(s,s,s*0.8),["7d776c","6d6a66","8a8478"][k%3])
			block_rock(q,s*0.65)

func story_pantai(c: Vector2, out: Vector2, n: int) -> void:
	for x in [-1.0,1.0]:  # para-para jemur ikan
		for z in [-2.5,0.0,2.5]: prop(c,out,Vector3(x,0.45,z),Vector3(0.12,0.9,0.12),"72503a")
	prop(c,out,Vector3(0,0.92,0),Vector3(2.2,0.08,5.2),"b49a62")
	for k in 24: prop(c,out,Vector3((k%4)*0.5-0.75,1.0,(k/4)*0.8-2.0),Vector3(0.36,0.06,0.14),"b8c4c8")
	prop(c,out,Vector3(-3.0,0.4,0),Vector3(1.3,0.5,4.2),["4f6fa8","c8382e","e8e2d0"][n%3])
	prop(c,out,Vector3(-3.0,0.72,0),Vector3(1.5,0.12,4.4),"72503a")
	round_blocks.append([c,2.0]); round_blocks.append([c-out*3.0,1.6])
