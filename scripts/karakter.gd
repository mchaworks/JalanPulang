extends Node3D
# Karakter reusable: satu mesh halus per orang (satu draw call). Dipakai pemain, petugas, dan warga.
# Pakai: var k := Karakter.new(); k.tampilan = Karakter.tampil({"baju":"c4202c","gaya":"topi"}); add_child(k)
# Gaya kepala: pendek, panjang, sanggul, peci, topi, hijab, helm. Warna alpha 0 = warna dari instance.
const DASAR := {"kulit":"c68c64","pipi":"bd7c5a","rambut":"241a15","baju":"3f7a8c","celana":"2e3a55","sabuk":"241c18","sepatu":"33261f","topi":"c4202c","strip":"","gaya":"pendek","panjang":false}
const PEMAIN := {"baju":"6e4a32","celana":"34496b","panjang":true,"topi":"e9ece8","sepatu":"2a1d14"}
const WARGA := [
	{"kulit":"c99a76","pipi":"bd8262","gaya":"pendek"},
	{"kulit":"b5835e","pipi":"a86f50","gaya":"hijab","topi":"e8dcc8","panjang":true},
	{"kulit":"a06f4e","pipi":"935f42","gaya":"peci","celana":"5a4632","panjang":true},
	{"kulit":"d8ae8a","pipi":"d09074","gaya":"sanggul"}]
static var _simpan := {}
static var _bahan: StandardMaterial3D

class Bentuk:
	var v := PackedVector3Array(); var n := PackedVector3Array()
	var c := PackedColorArray(); var u := PackedVector2Array(); var i := PackedInt32Array()

	func segitiga(a: int, b: int, d: int) -> void:
		var nn := (v[b]-v[a]).cross(v[d]-v[a])
		for k in [a,b,d]:
			n[k] -= nn; i.append(k)

	# tabung halus berpenampang elips mengikuti titik-titik; dasar semua bagian badan
	func loft(titik: Array, jari: Array, warna: Color, sisi := 10, zmax := [], tegak := false) -> void:
		var awal := v.size()
		for r in titik.size():
			var t: Vector3 = (titik[mini(r+1,titik.size()-1)]-titik[maxi(r-1,0)]).normalized()
			var samping := Vector3.RIGHT-t*t.x
			if tegak or samping.length() < 0.3: samping = Vector3.UP-t*t.y
			samping = samping.normalized()
			var lain := t.cross(samping)
			for k in sisi:
				var p: Vector3 = titik[r]+samping*cos(TAU*k/sisi)*jari[r].x+lain*sin(TAU*k/sisi)*jari[r].y
				if r < zmax.size(): p.z = minf(p.z,zmax[r])
				v.append(p); n.append(Vector3.ZERO); c.append(Color(warna,1.0)); u.append(Vector2(warna.a,0))
		for r in titik.size()-1:
			for k in sisi:
				var a: int = awal+r*sisi+k
				var b: int = awal+r*sisi+(k+1)%sisi
				segitiga(a,a+sisi,b); segitiga(b,a+sisi,b+sisi)
		var akhir := v.size()-sisi
		for k in range(1,sisi-1):
			segitiga(awal,awal+k,awal+k+1); segitiga(akhir,akhir+k+1,akhir+k)

	# seperti loft, tapi arah lebarnya tetap sehingga tidak melintir di tikungan
	func pita(titik: Array, jari: Array, samping: Vector3, warna: Color, sisi := 12) -> void:
		var awal := v.size()
		for r in titik.size():
			var t: Vector3 = (titik[mini(r+1,titik.size()-1)]-titik[maxi(r-1,0)]).normalized()
			var s := (samping-t*samping.dot(t)).normalized()
			var l := t.cross(s)
			for k in sisi:
				v.append(titik[r]+s*cos(TAU*k/sisi)*jari[r].x+l*sin(TAU*k/sisi)*jari[r].y)
				n.append(Vector3.ZERO); c.append(Color(warna,1.0)); u.append(Vector2(warna.a,0))
		for r in titik.size()-1:
			for k in sisi:
				var a: int = awal+r*sisi+k
				var d: int = awal+r*sisi+(k+1)%sisi
				segitiga(a,a+sisi,d); segitiga(d,a+sisi,d+sisi)
		var akhir := v.size()-sisi
		for k in range(1,sisi-1):
			segitiga(awal,awal+k,awal+k+1); segitiga(akhir,akhir+k+1,akhir+k)

	func bola(pusat: Vector3, s: Vector3, warna: Color, sisi := 8) -> void:
		var titik := []; var jari := []
		for k in 7:
			var a := PI*k/6.0
			titik.append(pusat+Vector3(0,-s.y*cos(a),0)); jari.append(Vector2(s.x,s.z)*sin(a)+Vector2(0.001,0.001))
		loft(titik,jari,warna,sisi)

	func jadi() -> ArrayMesh:
		for k in n.size(): n[k] = n[k].normalized()
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = u; a[Mesh.ARRAY_INDEX] = i
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		return m

static func tampil(ubah := {}) -> Dictionary:
	var t := DASAR.duplicate(); t.merge(ubah,true); return t

static func bahan() -> StandardMaterial3D:
	if _bahan == null:
		_bahan = StandardMaterial3D.new(); _bahan.vertex_color_use_as_albedo = true
		_bahan.vertex_color_is_srgb = true; _bahan.roughness = 0.85
	return _bahan

# ---- pose (menghadap +z, kiri = +x) ----
static func berdiri() -> Dictionary:
	return {"pinggul":Vector3(0,0.9,0),"bungkuk":0.03,"kaki":[Vector3(0.1,0.08,0),Vector3(-0.1,0.08,0)],"tangan":[Vector3(0.25,0.83,0.03),Vector3(-0.25,0.83,0.03)]}
static func jalan(f: float, ayun := 1.0) -> Dictionary:
	var p := berdiri(); p["pinggul"] = Vector3(0,0.9-0.01*ayun+absf(sin(f))*0.03*ayun,0); p["bungkuk"] = 0.03+0.05*ayun
	for k in 2:
		var x := 1.0 if k == 0 else -1.0
		var g := f+k*PI
		p["kaki"][k] = Vector3(x*0.095,0.08+maxf(0.0,cos(g))*0.11*ayun,sin(g)*0.27*ayun)
		p["tangan"][k] = Vector3(x*0.25,0.83+absf(sin(g))*0.07*ayun,-sin(g)*0.2*ayun+0.03)
	return p
static func duduk() -> Dictionary:
	return {"pinggul":Vector3(0,0.6,0),"bungkuk":0.06,"kaki":[Vector3(0.12,0.08,0.42),Vector3(-0.12,0.08,0.42)],"tangan":[Vector3(0.13,0.68,0.3),Vector3(-0.13,0.68,0.3)],"lutut":Vector3.UP}
static func naik_motor() -> Dictionary:
	return {"pinggul":Vector3(0,0.96,-0.17),"bungkuk":0.42,"lebar":1.05,"kaki":[Vector3(0.28,0.46,-0.08),Vector3(-0.28,0.46,-0.08)],"tangan":[Vector3(0.42,1.04,0.38),Vector3(-0.42,1.04,0.38)],"lutut":Vector3(0,0.4,1),"genggam":[Vector3(0.42,1.02,0.43),Vector3(-0.42,1.02,0.43)]}

const NAIK := [
	[0.25,Vector3(0.62,0.9,-0.12),0.03,Vector3(0.72,0.08,-0.12),Vector3(0.52,0.08,-0.12),Vector3(0.87,0.83,-0.09),Vector3(0.37,0.83,-0.09)],
	[0.45,Vector3(0.5,0.9,-0.18),0.6,Vector3(0.56,0.08,-0.14),Vector3(0.38,0.08,-0.16),Vector3(0.42,1.04,0.38),Vector3(0.25,0.95,0.1)],
	[0.62,Vector3(0.3,1.02,-0.25),0.72,Vector3(0.35,0.08,-0.12),Vector3(0.08,1.08,-0.72),Vector3(0.42,1.04,0.38),Vector3(0,1.05,0.15)],
	[0.8,Vector3(0.1,1.02,-0.25),0.62,Vector3(0.35,0.1,-0.1),Vector3(-0.32,0.45,-0.25),Vector3(0.42,1.04,0.38),Vector3(-0.42,1.04,0.38)],
	[1.0,Vector3(0.04,0.93,-0.17),0.42,Vector3(0.4,0.12,-0.1),Vector3(-0.28,0.46,-0.08),Vector3(0.42,1.04,0.38),Vector3(-0.42,1.04,0.38)],
]

# pose naik/turun motor; s 0.25 = berdiri di samping, 1 = duduk. sisi -1 = dari kanan
static func pose_naik(s: float, sisi: float) -> Dictionary:
	var n := 0
	while n < NAIK.size()-2 and s > NAIK[n+1][0]: n += 1
	var w := clampf((s-NAIK[n][0])/(NAIK[n+1][0]-NAIK[n][0]),0.0,1.0)
	var ambil := func(j: int) -> Vector3:
		var a: Vector3 = NAIK[maxi(n-1,0)][j]; var d: Vector3 = NAIK[mini(n+2,NAIK.size()-1)][j]
		return NAIK[n][j].cubic_interpolate(NAIK[n+1][j],a,d,w)
	var cermin := func(v: Vector3) -> Vector3: return v if sisi > 0.0 or s >= 0.999 else v*Vector3(-1,1,1)
	var p := naik_motor()
	p["pinggul"] = cermin.call(ambil.call(1)); p["bungkuk"] = lerpf(NAIK[n][2],NAIK[n+1][2],w)
	var kaki := [cermin.call(ambil.call(3)),cermin.call(ambil.call(4))]
	var tangan := [cermin.call(ambil.call(5)),cermin.call(ambil.call(6))]
	var pegang := [s >= 0.45, s >= 0.8]
	if sisi < 0.0 and s < 0.999:
		kaki.reverse(); tangan.reverse(); pegang.reverse()
	p["kaki"] = kaki; p["tangan"] = tangan
	for k in 2: p["genggam"][k] = tangan[k]+Vector3(0,-0.02,0.05) if pegang[k] else Vector3.INF
	return p

static func sendi(a: Vector3, b: Vector3, l: float, kutub: Vector3) -> Array:  # [siku/lutut, ujung]
	var d := b-a
	var j := clampf(d.length(),0.05,l*2.0-0.005)
	var m := d.normalized()
	var p := (kutub-m*kutub.dot(m)).normalized()
	return [a+m*j*0.5+p*sqrt(maxf(0.0,l*l-j*j*0.25)), a+m*j]

static func _v2(daftar: Array) -> Array:
	var out := []
	for r in daftar: out.append(Vector2(r,r))
	return out

static func _anggota(b: Bentuk, a: Vector3, m: Vector3, z: Vector3, r: Array, atas: Color, bawah: Color) -> void:
	var p := a+(m-a)*0.82
	var q := z+(m-z)*0.82
	var t := [a+(a-m)*0.2,a+(a-m)*0.14,a,a+(m-a)*0.5,p,(p+m*2.0+q)/4.0,q,z+(m-z)*0.5,z]
	var j := [r[0]*0.1,r[0]*0.6,r[0]*0.95,r[0]*0.9,r[1],r[1],r[1],r[1]*0.9,r[2]]
	if atas == bawah: b.loft(t,_v2(j),atas)
	else:
		b.loft(t.slice(0,6),_v2(j.slice(0,6)),atas)
		b.loft(t.slice(5),_v2(j.slice(5).map(func(x): return x*0.86)),bawah)

# daftar cincin [y, rx, rz, z pusat, batas depan] relatif pusat kepala
static func _cangkang(b: Bentuk, k: Vector3, data: Array, warna: Color) -> void:
	var t := []; var j := []; var z := []
	for d in data:
		t.append(k+Vector3(0,d[0],d[3])); j.append(Vector2(d[1],d[2]))
		z.append(k.z+(d[4] if d.size() > 4 else 1.0))
	b.loft(t,j,warna,16,z)

static func _kepala(b: Bentuk, k: Vector3, L: Dictionary) -> void:
	var kulit := Color(L["kulit"]); var rambut := Color(L["rambut"]); var topi := Color(L["topi"]); var pipi := Color(L["pipi"])
	var g: String = L["gaya"]
	if g == "helm":
		_helm(b,k+Vector3(0,0,-0.005),topi)
		return
	_cangkang(b,k,[[-0.132,0.03,0.028,0.03],[-0.115,0.07,0.066,0.018],[-0.07,0.103,0.098,0.006],[0.0,0.118,0.112,0.0],[0.06,0.116,0.11,0.0],[0.11,0.088,0.084,0.0],[0.14,0.03,0.028,0.0]],kulit)
	for s: float in [-1.0,1.0]:
		b.bola(k+Vector3(s*0.044,-0.004,0.106),Vector3(0.015,0.022,0.012),Color("1d1512"))
		b.bola(k+Vector3(s*0.039,0.005,0.117),Vector3(0.005,0.006,0.003),Color.WHITE,6)
		b.loft([k+Vector3(s*0.022,0.036,0.11),k+Vector3(s*0.047,0.044,0.11),k+Vector3(s*0.072,0.036,0.098)],_v2([0.005,0.006,0.003]),rambut,6)
		b.bola(k+Vector3(s*0.116,-0.008,0),Vector3(0.018,0.03,0.022),kulit)
		b.bola(k+Vector3(s*0.068,-0.042,0.088),Vector3(0.017,0.01,0.004),pipi)
	b.bola(k+Vector3(0,-0.03,0.114),Vector3(0.014,0.018,0.016),pipi)
	b.loft([k+Vector3(-0.03,-0.064,0.103),k+Vector3(0,-0.074,0.111),k+Vector3(0.03,-0.064,0.103)],_v2([0.004,0.006,0.004]),Color("8a3b36"),6)
	if g in ["pendek","panjang","sanggul","peci","topi"]:
		_cangkang(b,k,[[-0.02,0.118,0.09,-0.05],[0.04,0.127,0.115,-0.028],[0.085,0.12,0.122,-0.014],[0.13,0.092,0.098,-0.008],[0.158,0.04,0.045,-0.006],[0.165,0.004,0.004,-0.006]],rambut)
	if g == "panjang": _cangkang(b,k,[[-0.24,0.08,0.03,-0.085],[-0.17,0.135,0.055,-0.075],[-0.05,0.138,0.075,-0.055],[0.05,0.125,0.08,-0.05]],rambut)
	if g == "sanggul": b.bola(k+Vector3(0,0.05,-0.14),Vector3(0.058,0.055,0.05),rambut)
	if g == "peci": _cangkang(b,k,[[0.082,0.123,0.126,-0.012],[0.13,0.113,0.12,-0.014],[0.175,0.1,0.112,-0.016],[0.182,0.06,0.075,-0.016],[0.183,0.002,0.002,-0.016]],Color("17171b"))
	if g == "topi":
		_cangkang(b,k,[[0.072,0.129,0.132,-0.012],[0.115,0.116,0.118,-0.012],[0.155,0.08,0.082,-0.012],[0.178,0.004,0.004,-0.012]],topi)
		b.loft([k+Vector3(0,0.082,0.08),k+Vector3(0,0.074,0.15),k+Vector3(0,0.066,0.185)],[Vector2(0.085,0.008),Vector2(0.075,0.008),Vector2(0.04,0.006)],topi)
	if g == "hijab": _cangkang(b,k,[[-0.25,0.175,0.12,-0.015],[-0.17,0.115,0.105,-0.005],[-0.12,0.118,0.115,-0.008,0.088],[-0.05,0.137,0.13,-0.012,0.07],[0.04,0.14,0.138,-0.012,0.072],[0.095,0.127,0.132,-0.01,0.098],[0.14,0.088,0.098,-0.012],[0.168,0.004,0.004,-0.012]],topi)

# [y, rx, rz depan, rz belakang]
const HELM := [[-0.125,0.108,0.145,0.102],[-0.108,0.128,0.165,0.122],[-0.07,0.146,0.176,0.148],[-0.032,0.154,0.172,0.164],[0.01,0.157,0.17,0.171],[0.052,0.155,0.167,0.17],[0.07,0.152,0.163,0.167],[0.108,0.138,0.146,0.153],[0.143,0.109,0.112,0.12],[0.17,0.066,0.068,0.073],[0.182,0.002,0.002,0.002]]

static func _helm(b: Bentuk, k: Vector3, cat: Color) -> void:
	const S := 32
	var t := []; var nr := []
	for r in HELM.size():
		var d: Array = HELM[r]
		for i in S:
			var a := TAU*i/S
			t.append(k+Vector3(d[1]*sin(a),d[0],(d[2] if cos(a) > 0.0 else d[3])*cos(a)))
	for r in HELM.size():
		for i in S:
			var naik: Vector3 = t[mini(r+1,HELM.size()-1)*S+i]-t[maxi(r-1,0)*S+i]
			var putar: Vector3 = t[r*S+(i+1)%S]-t[r*S+(i+S-1)%S]
			nr.append(putar.cross(naik).normalized() if r < HELM.size()-1 else Vector3.UP)
	for r in HELM.size()-1:
		for i in S:
			var a := wrapf(360.0*(i+0.5)/S,-180.0,180.0)
			var w := cat
			if r == 0: w = Color("17181a")  # list karet bawah
			elif r >= 3 and r <= 4 and absf(a) < 68.0:  # kaca
				w = Color("5d7486") if r == 4 and a > 12.0 and a < 46.0 else Color("151c26")
			elif r >= 3 and r <= 5 and absf(a) < 80.0: w = Color("222428")  # bingkai kaca
			elif r == 1 and absf(a) < 17.0: w = Color("222428")  # ventilasi dagu
			elif r >= 6 and (absf(a) < 12.0 or absf(a) > 168.0): w = Color("c4202c")  # garis tengah
			var awal := b.v.size()
			for q in [r*S+i,(r+1)*S+i,r*S+(i+1)%S,(r+1)*S+(i+1)%S]:
				b.v.append(t[q]); b.n.append(nr[q]); b.c.append(w); b.u.append(Vector2(1,0))
			b.i.append_array(PackedInt32Array([awal,awal+1,awal+2,awal+2,awal+1,awal+3]))
	b.loft([k+Vector3(0,-0.123,0.012),k+Vector3(0,-0.118,0.012)],[Vector2(0.11,0.12),Vector2(0.11,0.12)],Color("101012"),16)
	for x: float in [-1.0,1.0]:
		b.bola(k+Vector3(x*0.154,-0.012,0.03),Vector3(0.008,0.027,0.027),Color("2b2e33"),12)

# kepalan melingkari grip; gas 1 = pergelangan memutar, -1 = telunjuk ke tuas rem
static func _genggam(b: Bentuk, w: Vector3, G: Vector3, luar: Vector3, gas: int, k: int, kulit: Color) -> void:
	var maju := luar.cross(Vector3.UP).normalized()*(1.0 if k == 0 else -1.0)
	var putar := -0.09*gas if gas > 0 and k == 1 else 0.0  # digulung ke arah pengendara
	var t := []
	for s in 7:
		var a := -0.5+putar+s*0.65
		t.append(G+(Vector3.UP*cos(a)+maju*sin(a))*0.031)
	b.loft([w,w.lerp(t[0],0.6),t[0]],[Vector2(0.026,0.022),Vector2(0.038,0.022),Vector2(0.04,0.016)],kulit,10)
	b.loft(t,_v2([0.0,0,0,0,0,0,0]).map(func(_v): return Vector2(0.04,0.014)),kulit,10)
	b.loft([w.lerp(G,0.5)-luar*0.035,G-luar*0.04-Vector3.UP*0.028,G-luar*0.012-Vector3.UP*0.034],_v2([0.016,0.013,0.01]),kulit,8)
	if gas < 0:
		b.loft([t[1]-luar*0.025,G+maju*0.06,G+maju*0.068-Vector3.UP*0.02],_v2([0.012,0.01,0.008]),kulit,8)

# jari di muka spion, jempol di belakang; tidak ada yang menembus piringan (jari-jari 5,3 cm)
static func _jepit(b: Bentuk, w: Vector3, J: Vector3, tepi: Vector3, kulit: Color) -> void:
	var samping := tepi.cross(Vector3.BACK).normalized(); var z := Vector3.BACK
	var K := J+tepi*0.082
	b.pita([w,K,J+tepi*0.072+z*0.03,J+tepi*0.032+z*0.029],[Vector2(0.028,0.023),Vector2(0.04,0.017),Vector2(0.037,0.013),Vector2(0.03,0.01)],samping,kulit)
	b.pita([w.lerp(K,0.5),J+tepi*0.072-z*0.031,J+tepi*0.036-z*0.031],_v2([0.018,0.015,0.011]),samping,kulit)

static func mesh(tamp: Dictionary, p: Dictionary) -> ArrayMesh:
	var L := tampil(tamp)
	var b := Bentuk.new()
	var baju := Color(1,1,1,0) if L["baju"] is Color else Color(L["baju"])
	var kulit := Color(L["kulit"]); var celana := Color(L["celana"]); var sepatu := Color(L["sepatu"])
	var h: Vector3 = p["pinggul"]
	var u := Vector3(0,cos(p["bungkuk"]),sin(p["bungkuk"]))
	var badan := func(ys: Array, rs: Array, warna: Color):
		b.loft(ys.map(func(y): return h+u*y),rs,warna,14)
	badan.call([-0.085,-0.04,0.03,0.09],[Vector2(0.07,0.06),Vector2(0.145,0.1),Vector2(0.148,0.102),Vector2(0.128,0.092)],celana)
	badan.call([0.065,0.14,0.27,0.38,0.45,0.49,0.515],[Vector2(0.14,0.102),Vector2(0.132,0.096),Vector2(0.165,0.115),Vector2(0.184,0.11),Vector2(0.172,0.096),Vector2(0.1,0.07),Vector2(0.05,0.048)],baju)
	badan.call([0.062,0.092],[Vector2(0.143,0.105),Vector2(0.143,0.105)],Color(L["sabuk"]))
	if L["strip"] != "": badan.call([0.27,0.32],[Vector2(0.17,0.12),Vector2(0.177,0.12)],Color(L["strip"]))
	badan.call([0.49,0.6],[Vector2(0.046,0.046),Vector2(0.046,0.046)],kulit)
	var awal_kepala := b.v.size()
	_kepala(b,h+u*0.52+Vector3(0,0.14,0.012),L)
	if p.get("noleh",0.0) != 0.0:  # kepala menoleh ke spion
		var leher := h+u*0.52; var q := Basis(Vector3.UP,p["noleh"])
		for i in range(awal_kepala,b.v.size()):
			b.v[i] = leher+q*(b.v[i]-leher); b.n[i] = q*b.n[i]
	for k in 2:
		var x := 1.0 if k == 0 else -1.0
		var pangkal := h+Vector3(x*0.078,0,0)
		var kaki := sendi(pangkal,p["kaki"][k],0.42,p.get("lutut",Vector3.BACK)+Vector3(x*p.get("lebar",0.0),0,0))
		var f: Vector3 = kaki[1]
		_anggota(b,pangkal,kaki[0],f,[0.084,0.064,0.047],celana,celana)
		b.loft([f+Vector3(0,-0.02,-0.075),f+Vector3(0,-0.02,-0.04),f+Vector3(0,-0.03,0.05),f+Vector3(0,-0.04,0.135),f+Vector3(0,-0.045,0.16)],
			[Vector2(0.02,0.02),Vector2(0.052,0.05),Vector2(0.058,0.045),Vector2(0.052,0.03),Vector2(0.02,0.012)],sepatu)
		var bahu := h+u*0.41+Vector3(x*0.15,0,0)
		var pegang: bool = p.has("genggam") and p["genggam"][k] != Vector3.INF
		var G: Vector3 = p["genggam"][k] if pegang else Vector3.ZERO
		var jepit: bool = p.has("jepit") and p["jepit"][k] != Vector3.INF
		var tepi: Vector3 = p["tepi"][k] if jepit else Vector3.UP  # ujung piringan yang dipegang (jauh dari batang)
		var J: Vector3 = p["jepit"][k] if jepit else Vector3.ZERO
		var telapak := J+tepi*0.085
		var lengan := sendi(bahu,telapak+(bahu-telapak).normalized()*0.065 if jepit else G+Basis(Vector3.RIGHT,-0.09*maxf(0.0,p.get("gas",0))*(1 if k == 1 else 0))*Vector3(0,0.025,-0.05) if pegang else p["tangan"][k],0.27,Vector3(x*0.8,-0.5,-0.6))
		var w: Vector3 = lengan[1]
		var d: Vector3 = (w-lengan[0]).normalized()
		_anggota(b,bahu,lengan[0],w,[0.066,0.046,0.033],baju,baju if L["panjang"] else kulit)
		if jepit: _jepit(b,w,J,tepi,kulit)
		elif pegang: _genggam(b,w,G,x*p.get("sumbu",Vector3.RIGHT),p.get("gas",0) if k == 1 else (-1 if p.get("gas",0) < 0 else 0),k,kulit)
		else:
			b.loft([w,w+d*0.028,w+d*0.066,w+d*0.092],[Vector2(0.026,0.022),Vector2(0.04,0.027),Vector2(0.034,0.023),Vector2(0.012,0.01)],kulit)
			b.loft([w+d*0.02+Vector3(-x*0.028,0,0.008),w+d*0.055+Vector3(-x*0.047,0,0.02)],_v2([0.015,0.009]),kulit,8)
	return b.jadi()

static func frame_jalan(tamp: Dictionary) -> Array:  # 8 langkah siap pakai, dibuat sekali
	var kunci := str(tamp)
	if not _simpan.has(kunci):
		var f := []
		for k in 8: f.append(mesh(tamp,jalan(TAU*k/8.0)))
		f.append(mesh(tamp,berdiri()))
		_simpan[kunci] = f
	return _simpan[kunci]

static func pasang_pengendara(rider: Node3D, ubah := {}) -> Node3D:
	for anak in rider.get_children(): anak.queue_free()
	var t := tampil(PEMAIN); t.merge({"gaya":"helm"},true); t.merge(ubah,true)
	var i := MeshInstance3D.new(); i.set_script(load("res://scripts/pengendara.gd")); i.tampang = t
	i.material_override = bahan(); i.visibility_range_end = 600.0; rider.add_child(i)
	return i

# ---- node ----
var tampilan := {}
var otomatis := false  # melangkah sendiri mengikuti perpindahan node
var badan_mesh: MeshInstance3D
var _lalu := Vector3.INF
var _fase := 0.0
var _laju := 0.0
var _frame := []

func _ready() -> void:
	badan_mesh = MeshInstance3D.new(); badan_mesh.material_override = bahan()
	badan_mesh.visibility_range_end = 150.0; add_child(badan_mesh)
	if otomatis:
		_frame = frame_jalan(tampilan); badan_mesh.mesh = _frame[8]
	set_process(otomatis)

func atur(p: Dictionary) -> void: badan_mesh.mesh = mesh(tampilan,p)

func _process(dt: float) -> void:
	var kini := global_position
	var jarak := 0.0 if _lalu == Vector3.INF else Vector2(kini.x-_lalu.x,kini.z-_lalu.z).length()
	_lalu = kini
	if jarak > 2.0: jarak = 0.0  # pindah tempat
	_laju = lerpf(_laju,jarak/maxf(dt,0.001),minf(1.0,dt*8.0))
	_fase = fposmod(_fase+jarak*PI/0.55,TAU)
	badan_mesh.mesh = _frame[int(_fase/TAU*8.0)%8 if _laju > 0.25 else 8]
