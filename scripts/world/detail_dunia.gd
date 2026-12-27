extends "res://scripts/scenery.gd"
# Phase 10.2: tebing bersegi, beringin, kaca jendela, detail rumah, jembatan, tepi jalan dan tepi danau.
# Tidak menyentuh permukaan jalan, medan, atau fisika.

# benda miring: yaw lalu roll di bidang hadapnya
func _putar(list: Array, p: Vector3, h: float, o: Vector3, s: Vector3, c: String, roll := 0.0) -> void:
	var b := Basis(Vector3.UP,h)
	list.append([Transform3D(b*Basis(Vector3.BACK,roll)*Basis.from_scale(s),p+b*o),Color(c)])

# balok yang menyambung dua titik (rel, gelagar)
func _batang_antara(list: Array, a: Vector3, z: Vector3, tebal: float, tinggi: float, c: String) -> void:
	var d := z-a
	if d.length() < 0.1: return
	list.append([Transform3D(Basis.looking_at(d.normalized())*Basis.from_scale(Vector3(tebal,tinggi,d.length())),(a+z)*0.5),Color(c)])

# ---- tebing dan tajuk (mengisi ruang bola satuan yang dipakai sebelumnya) ----
func mesh_tebing() -> ArrayMesh:
	var b := Merge.bucket()
	var k := 0
	for s: Array in [[-0.76,0.95,0.3],[-0.36,0.98,0.27],[0.04,0.84,0.29],[0.42,0.9,0.25],[0.74,0.66,0.28]]:
		var t: float = 1.0 if k%2 == 0 else 0.84
		var geser := Vector3((hash2(k,3)-0.5)*0.24,s[0],(hash2(k,4)-0.5)*0.24)
		gumpal(b,geser,Vector3(s[1],s[2],s[1]*0.9),Color(t,t*0.97,t*0.93),91.0+k*5.0,0.42,1,k >= 3)
		k += 1
	return Merge.commit([b])

func mesh_tajuk() -> ArrayMesh:
	var b := Merge.bucket()
	var k := 0
	for o: Vector3 in [Vector3(0,0.1,0),Vector3(0.55,-0.1,0.15),Vector3(-0.5,-0.05,-0.2),Vector3(0.1,-0.15,-0.55),Vector3(-0.15,-0.1,0.55)]:
		gumpal(b,o,Vector3(0.6,0.55,0.6),Color.WHITE,41.0+k*3.0,0.5)
		k += 1
	return Merge.commit([b])

# daun: [pusat relatif, jari-jari, warna]
func beringin(daun: Array) -> ArrayMesh:
	var b := Merge.bucket()
	var kayu_ := [[cylinder(0.7,1.3,8.0,9),Vector3.UP*4.0,"4a3a2c"]]
	for k in 6:  # akar papan
		var arah := Vector3(cos(k*TAU/6.0+0.3),0,sin(k*TAU/6.0+0.3))
		kayu_.append(limb(Vector3(0,1.7,0)+arah*0.5,arah*2.1,0.36,"4a3a2c",0.35))
	for k in daun.size():
		if k%2 == 0: kayu_.append(limb(Vector3(0,6.0,0),daun[k][0],0.24,"4a3a2c",0.4))
	_batang(b,kayu_)
	for k in daun.size():
		var r: float = daun[k][1]
		gumpal(b,daun[k][0],Vector3(r,1.7,r),Color(daun[k][2]),k*4.7,0.45)
	return Merge.commit([b])

# ---- kaca: panel tipis yang lebar dipisah dari lampu ----
func batch_kaca(box: Mesh, lamps: Array) -> void:
	var kaca := []; var lampu := []
	for e in lamps:
		var uk: Vector3 = e[0].basis.get_scale().abs()
		var urut := [uk.x,uk.y,uk.z]; urut.sort()
		if urut[0] <= 0.06 and urut[1] >= 0.6: kaca.append(e)
		else: lampu.append(e)
	kaca_mat.albedo_color = Color("5c7684"); kaca_mat.roughness = 0.15; kaca_mat.metallic = 0.25
	kaca_mat.emission_enabled = true; kaca_mat.emission = Color("ffb347")
	batch(box,lamp_mat,lampu)
	batch(box,kaca_mat,kaca)

# ---- detail rumah ----
func detail_atap(p: Vector3, h: float, front: float, base: float, top: float, rise: float, cz: float, long: float, layout: Array, pelana: bool, i: int) -> void:
	if pelana:  # lisplang miring di kedua ujung atap, dan papan talang
		var panjang := Vector2(2.32,rise).length(); var sudut := atan2(rise,2.32)
		for z: float in [cz-(long+0.8)*0.5,cz+(long+0.8)*0.5]:
			for s: float in [-1.0,1.0]: _putar(fine,p,h,Vector3(s*1.16,top+rise*0.5,z),Vector3(panjang,0.14,0.07),"efe6d0",-s*sudut)
		for x: float in [-2.3,2.3]: _putar(fine,p,h,Vector3(x,top+0.02,cz),Vector3(0.07,0.12,long+0.86),"5b3b25")
	for x: float in [-1.755,1.755]: _putar(fine,p,h,Vector3(x,base+0.14,cz),Vector3(0.02,0.28,long),"8a7d68")  # kaki dinding kusam
	for z: float in [cz-long*0.5-0.005,cz+long*0.5+0.005]: _putar(fine,p,h,Vector3(0,base+0.14,z),Vector3(3.5,0.28,0.02),"8a7d68")
	for z: float in layout:  # ambang jendela
		for x: float in [-1.83,1.83]: _putar(fine,p,h,Vector3(x,base+0.92,cz+z*long/5.0),Vector3(0.14,0.07,0.98),"c9c0ac")
	if i%4 == 1:  # tumpukan kayu bakar
		for baris in 3:
			for n in 5-baris:
				_putar(fine,p,h,Vector3(-0.6+n*0.25+baris*0.12,0.12+baris*0.2,cz-long*0.5-0.32),Vector3(0.22,0.2,0.5),"7a5a3a" if (n+baris)%2 == 0 else "8a6a44")

func tong_sampah(p: Vector3, h: float, o: Vector3) -> void:
	_putar(fine,p,h,o+Vector3(0,0.36,0),Vector3(0.48,0.72,0.48),"3f6b4a")
	_putar(fine,p,h,o+Vector3(0,0.76,0),Vector3(0.56,0.08,0.56),"2c4a34")
	_putar(fine,p,h,o+Vector3(0,0.52,0),Vector3(0.5,0.05,0.5),"2c4a34")

# saung istirahat: lantai papan, empat tiang, atap pelana, dua bangku
func saung(boxes: Array, roofs: Array, p: Vector3, h: float, front: float) -> void:
	part(boxes,p,h,Vector3(0,0.15,0),Vector3(3.0,0.3,3.0),"77736b")
	for k in 9: _putar(fine,p,h,Vector3(-1.2+k*0.3,0.33,0),Vector3(0.27,0.06,2.8),"8a6440" if k%2 == 0 else "7a5838")
	for x: float in [-1.3,1.3]:
		for z: float in [-1.3,1.3]: _putar(fine,p,h,Vector3(x,1.45,z),Vector3(0.14,2.3,0.14),"6b4a2f")
		_putar(fine,p,h,Vector3(x,2.55,0),Vector3(0.14,0.14,2.8),"5b3b25")
	part(roofs,p,h,Vector3(0,3.15,0),Vector3(3.7,1.1,3.6),"6f5a3a")
	var belakang := -front
	_putar(fine,p,h,Vector3(belakang*1.25,0.95,0),Vector3(0.08,0.12,2.6),"6b4a2f")  # sandaran
	for z: float in [-0.9,0.9]:
		_putar(fine,p,h,Vector3(belakang*0.85,0.72,z),Vector3(0.45,0.08,1.0),"8a6440")
		_putar(fine,p,h,Vector3(belakang*0.85,0.52,z),Vector3(0.1,0.36,0.8),"4a3320")
	tong_sampah(p,h,Vector3(front*1.2,0.3,1.75))
	add_box(Vector2(p.x,p.z),h,Vector2(1.5,1.5),2.5)

# ---- jembatan: hanya struktur di bawah dan di ujung; lantai dan tabrakan tidak diubah ----
func detail_jembatan(boxes: Array) -> void:
	var step := 3.0/rr(RIVER_A)
	for k in range(-8,8):
		var a := RIVER_A+k*step
		var titik := func(sudut: float, sisi: float, turun: float) -> Vector3:
			return Vector3(cos(sudut)*(rr(sudut)+sisi),ry(sudut)-turun,sin(sudut)*(rr(sudut)+sisi))
		for sisi: float in [-4.6,0.0,4.6]:  # gelagar memanjang
			_batang_antara(boxes,titik.call(a,sisi,0.95),titik.call(a+step,sisi,0.95),0.35,0.5,"6a655c")
		_batang_antara(boxes,titik.call(a,-5.5,0.85),titik.call(a,5.5,0.85),0.3,0.35,"77736b")  # balok melintang
		for sisi: float in [-5.97,5.97]:  # noda aliran air di tepi lantai
			if hash2(k,sisi) > 0.5: _batang_antara(fine,titik.call(a+step*0.2,sisi,0.45),titik.call(a+step*0.5,sisi,0.45),0.02,0.5,"625f56")
		if k%4 == 0:  # penopang miring di pilar
			for sisi: float in [-5.6,5.6]:
				for arah: float in [-1.0,1.0]:
					_batang_antara(boxes,titik.call(a,sisi,3.0),titik.call(a+step*arah*0.9,sisi,0.9),0.22,0.22,"6a655c")
	for k: int in [-8,8]:  # kepala jembatan
		var a := RIVER_A+k*step
		for sisi: float in [-6.3,6.3]:
			var p := Vector3(cos(a)*(rr(a)+sisi),ry(a),sin(a)*(rr(a)+sisi))
			part(boxes,p,-a,Vector3(0,-0.9,0),Vector3(0.9,2.6,1.1),"8d887c",false)
			part(boxes,p,-a,Vector3(0,0.5,0),Vector3(0.7,0.2,0.9),"a8a292",false)

# ---- tepi jalan menurut bentuk tanah ----
func _sampel(path: PackedVector2Array, jarak: float) -> PackedVector2Array:
	var out := PackedVector2Array(); var sisa := 0.0
	for i in path.size()-1:
		var d := path[i+1]-path[i]; var panjang := d.length()
		if panjang < 0.05: continue
		while sisa < panjang:
			out.append(path[i]+d*(sisa/panjang)); sisa += jarak
		sisa -= panjang
	return out

func _boleh(q: Vector2, jauh: float) -> bool:
	if road_dist(q.x,q.y) < jauh or lake_d(q) < 90.0 or at_sea(q.x,q.y,30.0): return false
	if reserved(q.x,q.y,0.4) or cleared(q,0.3): return false
	return absf(wrapf(q.angle()-RIVER_A,-PI,PI))*q.length() > 55.0  # jembatan punya pagar sendiri

func _rambu(at: Vector3, yaw: float, kanan: float) -> void:
	_putar(fine,at,yaw,Vector3(0,0.85,-0.03),Vector3(0.09,1.9,0.09),"8a8e92")
	_putar(fine,at,yaw,Vector3(0,1.95,-0.005),Vector3(0.7,0.7,0.035),"26241f",PI/4.0)
	_putar(fine,at,yaw,Vector3(0,1.95,0.012),Vector3(0.62,0.62,0.035),"f0c22e",PI/4.0)
	_putar(fine,at,yaw,Vector3(-0.03*kanan,1.95,0.035),Vector3(0.3,0.07,0.015),"26241f")
	for atas: float in [-1.0,1.0]:
		_putar(fine,at,yaw,Vector3(0.08*kanan,1.95+atas*0.065,0.035),Vector3(0.2,0.07,0.015),"26241f",-atas*kanan*PI/4.0)

func tepi_jalan() -> void:
	var batu := []; var semak := []
	var paths := road_net()
	for id in paths.size():
		var s := _sampel(paths[id],4.0)
		var rel_lalu := [Vector3.INF,Vector3.INF]
		var tikung_lalu := false; var rambu_i := -100
		for i in range(6,s.size()-6):
			if work_full():
				await get_tree().process_frame
				work_begin()
			var a := s[i]
			var type := road_type(id,a)
			if type >= 5:
				rel_lalu = [Vector3.INF,Vector3.INF]; continue
			var w: float = HALF[type]
			var arah := (s[i+1]-s[i-1]).normalized(); var kiri := arah.orthogonal()
			var h := atan2(arah.x,arah.y)
			# rambu tikungan: di kiri jalan (lalu lintas Indonesia), menghadap pengendara yang datang
			var belok := (s[i]-s[i-3]).angle_to(s[i+3]-s[i])
			var tikung := absf(belok) > 0.22
			if tikung != tikung_lalu and i-rambu_i > 15:
				var maju := 1.0 if tikung else -1.0  # awal tikungan untuk arah maju, akhir untuk arah balik
				var j := i-6 if tikung else i+6
				var d := (s[mini(j+1,s.size()-1)]-s[maxi(j-1,0)]).normalized()*maju
				var q := s[j]+d.orthogonal()*(w+1.5)
				var putar := (s[i+3]-s[i]).angle_to(s[i+6 if i+6 < s.size() else s.size()-1]-s[i+3]) if tikung else (s[i-3]-s[i-6]).angle_to(s[i]-s[i-3])
				if absf(putar) > 0.05 and _boleh(q,w+1.2):
					_rambu(road_v(q,-0.25),atan2(-d.x,-d.y),signf(putar)*maju)
					rambu_i = i
			tikung_lalu = tikung
			var dasar: float = road_v(a).y
			for k in 2:
				var sisi := kiri*(1.0 if k == 0 else -1.0)
				var luar := a+sisi*(w+8.0)
				var beda := hgt(luar.x,luar.y)-dasar
				var q := a+sisi*(w+1.75)
				if beda < -2.6 and _boleh(q,w+1.4):  # jurang: pagar rel
					var kaki := road_v(q,-0.35)
					_putar(fine,kaki,h,Vector3(0,0.4,0),Vector3(0.12,0.85,0.12),"8f9498")
					if i%2 == 0: _putar(fine,kaki,h,Vector3(0,0.86,0),Vector3(0.14,0.08,0.14),"d8462c")
					var lalu: Vector3 = rel_lalu[k]
					if lalu != Vector3.INF and lalu.distance_to(kaki) < 7.0:
						_batang_antara(fine,lalu+Vector3.UP*0.68,kaki+Vector3.UP*0.68,0.07,0.24,"c4c9cc")
					rel_lalu[k] = kaki
					continue
				rel_lalu[k] = Vector3.INF
				if noise(a.x/55.0+k*7.0,a.y/55.0) < 0.5: continue
				if beda > 3.2 and i%2 == 0:  # dinding batu alam
					var besar := 1.2+hash2(a.x,a.y+k)*1.4
					var t := a+sisi*(w+1.9+0.86*besar)
					if not _boleh(t,w+1.5): continue
					var y := footing(t.x,t.y,besar*0.6)-0.15*besar
					var basis_b := Basis(Vector3.UP,hash2(t.x,t.y)*TAU)*Basis.from_scale(Vector3(besar,besar*(0.9+hash2(t.y,t.x)*0.7),besar))
					batu.append([Transform3D(basis_b,Vector3(t.x,y,t.y)),Color(["7d776c","6f6a60","87796a"][i%3])])
					block_rock(t,besar*0.6)
					if i%6 == 0:
						semak.append([Transform3D(Basis.from_scale(Vector3.ONE*(0.5+besar*0.3)),Vector3(t.x,y+besar*0.9,t.y)),Color.WHITE])
				elif beda > 1.3 and beda <= 3.2:  # dinding penahan pasangan batu
					var t := a+sisi*(w+2.5)
					if not _boleh(t,w+2.2): continue
					var kaki := Vector3(t.x,footing(t.x,t.y,0.3),t.y)
					part(boxes_tepi,kaki,h,Vector3(0,0.3,0),Vector3(0.45,1.2,4.1),"8a857a" if i%2 == 0 else "7d786e",false)
					_putar(fine,kaki,h,Vector3(0,0.96,0),Vector3(0.56,0.12,4.15),"a8a292")
					for n in 3: _putar(fine,kaki,h,Vector3(0,0.45,-1.4+n*1.4),Vector3(0.47,0.9,0.04),"5f5b53")
	road_y.clear()
	var tm := StandardMaterial3D.new(); tm.vertex_color_use_as_albedo = true; tm.vertex_color_is_srgb = true; tm.roughness = 1.0
	batch(singkapan(),tm,batu,"detail")
	batch(bush(0),tm,semak,"clutter")

var boxes_tepi: Array = []  # menunjuk ke daftar boxes selama pembangunan

# saung di beberapa titik istirahat, di luar desa
func titik_istirahat(boxes: Array, roofs: Array) -> void:
	var calon := []
	for k in 16:
		var a := 0.33+k*TAU/16.0
		if VILLAGES.any(func(v): return absf(wrapf(a-v[0],-PI,PI))*rr(a) < v[1]*14.0): continue
		var off := 10.5 if k%2 == 0 else -10.5
		calon.append([road_point(a,off),-a,-signf(off)])
	for t: float in [0.8,2.1,3.3,4.9]:  # tepi danau, di luar jalan lingkar danau
		var q: Vector2 = lake_point(t,LAKE_ROAD+10.0)
		var ke := (LAKE-q).normalized()
		calon.append([Vector3(q.x,hgt(q.x,q.y),q.y),atan2(-ke.y,ke.x),1.0])
	for c: Array in calon:
		var p: Vector3 = c[0]
		if not can_place(p.x,p.z,2.6,0.22): continue
		saung(boxes,roofs,p,c[1],c[2])
		round_blocks.append([Vector2(p.x,p.z),1.6])

# batu dan dahan di garis air
func tepi_danau() -> void:
	var batu := []; var dahan := []
	for i in 260:
		if work_full():
			await get_tree().process_frame
			work_begin()
		var t := i*TAU/260.0+hash2(i,61)*0.015
		if noise(i/9.0,3.0) < 0.42: continue
		var r := 76.0
		var q: Vector2 = lake_point(t,r)
		while r > 38.0 and hgt(q.x,q.y) > -1.9:
			r -= 1.5; q = lake_point(t,r)
		if r <= 38.0 or r >= 76.0: continue
		q = lake_point(t,r+1.0+hash2(i,62)*1.5)
		if Rect2(-48,48,64,80).has_point(q) or road_dist(q.x,q.y) < 7.0: continue
		var y := hgt(q.x,q.y)
		for n in 1+int(hash2(i,63)*3.0):
			var c := q+Vector2.from_angle(n*2.4+i)*(0.5*n)
			var k := 0.25+hash2(i,64+n)*0.55
			batu.append([Transform3D(Basis(Vector3.UP,hash2(n,i)*TAU)*Basis.from_scale(Vector3.ONE*k),Vector3(c.x,hgt(c.x,c.y),c.y)),Color("6f6a5e")])
		if i%11 == 0: dahan.append([Transform3D(Basis(Vector3.UP,t*3.0),Vector3(q.x,y+0.02,q.y)),Color.WHITE])
	var tm := StandardMaterial3D.new(); tm.vertex_color_use_as_albedo = true; tm.vertex_color_is_srgb = true; tm.roughness = 1.0
	batch(stone(4,0.4,0.6),tm,batu,"clutter")
	batch(ranting(),tm,dahan,"clutter")

func detail_dunia(boxes: Array, roofs: Array) -> void:
	detail_jembatan(boxes)
	titik_istirahat(boxes,roofs)
	boxes_tepi = boxes
	await tepi_jalan()
	await tepi_danau()
