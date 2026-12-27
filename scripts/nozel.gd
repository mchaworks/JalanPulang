extends RefCounted
# Model nozzle pompa dan selang: pipa halus dibuat sekali, dipakai bersama.
const UJUNG := Vector3(0,-0.04,0.26)     # ujung corong
const PANGKAL := Vector3(0,-0.035,-0.11) # sambungan selang
static var _simpan := {}

static func bahan(warna: String, logam := 0.0, kasar := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = Color(warna); m.metallic = logam; m.roughness = kasar
	return m

static func pipa(titik: Array, jari: Array, sisi := 10) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cincin := []; var arah := []; var u := Vector3.RIGHT
	for i in titik.size():
		var t: Vector3 = (titik[mini(i+1,titik.size()-1)]-titik[maxi(i-1,0)]).normalized()
		u = u-t*u.dot(t)
		if u.length() < 0.01: u = t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.BACK)
		u = u.normalized(); var v := t.cross(u)
		var r: float = jari[mini(i,jari.size()-1)]
		var c := []
		for k in sisi:
			var n: Vector3 = u*cos(TAU*k/sisi)+v*sin(TAU*k/sisi)
			c.append([titik[i]+n*r,n])
		cincin.append(c); arah.append(t)
	var tx := func(p: Vector3, n: Vector3): st.set_normal(n); st.add_vertex(p)
	for i in titik.size()-1:
		for k in sisi:
			var j: int = (k+1)%sisi
			for q in [cincin[i][k],cincin[i+1][k],cincin[i][j],cincin[i][j],cincin[i+1][k],cincin[i+1][j]]: tx.call(q[0],q[1])
	for k in sisi:
		var j: int = (k+1)%sisi
		var a: Vector3 = arah[0]; var b: Vector3 = arah[-1]
		for p in [titik[0],cincin[0][k][0],cincin[0][j][0]]: tx.call(p,-a)
		for p in [titik[-1],cincin[-1][j][0],cincin[-1][k][0]]: tx.call(p,b)
	return st.commit()

static func _isi(induk: Node3D, mesh: Mesh, m: Material) -> void:
	var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = m
	i.visibility_range_end = 60.0; induk.add_child(i)

static func buat(warna: String) -> Node3D:
	if not _simpan.has(warna):
		var v := func(y: float, z: float) -> Vector3: return Vector3(0,y,z)
		_simpan[warna] = [
			# badan katup berlapis karet warna
			[pipa([v.call(0.025,0.03),v.call(0.04,0.06),v.call(0.047,0.1),v.call(0.047,0.125)],[0.022,0.033,0.031,0.024]), bahan(warna,0.0,0.45)],
			# corong logam melengkung ke bawah
			[pipa([v.call(0.047,0.12),v.call(0.048,0.17),v.call(0.04,0.205),v.call(0.018,0.235),v.call(-0.012,0.251),UJUNG],[0.0135,0.0135,0.013,0.0125,0.012,0.012]), bahan("d5d9dd",0.85,0.25)],
			# cincin penahan percikan
			[pipa([v.call(0.047,0.124),v.call(0.047,0.134),v.call(0.047,0.142)],[0.03,0.036,0.016]), bahan("1b1c1f")],
			# gagang dan pelindung pelatuk
			[pipa([v.call(0.03,0.04),v.call(0.012,-0.015),v.call(-0.012,-0.07)],[0.019,0.017,0.019]), bahan("202226",0.3,0.5)],
			[pipa([v.call(0.012,0.085),v.call(-0.045,0.085),v.call(-0.07,0.06),v.call(-0.072,0.0),v.call(-0.055,-0.045),v.call(-0.018,-0.068)],[0.0065],8), bahan(warna,0.0,0.45)],
			# pelatuk dan sambungan putar
			[pipa([v.call(0.0,0.055),v.call(-0.03,0.03),v.call(-0.045,-0.02)],[0.006],8), bahan("aab0b6",0.8,0.35)],
			[pipa([v.call(-0.01,-0.064),v.call(-0.022,-0.085),PANGKAL],[0.023,0.025,0.019]), bahan("c9a14a",0.8,0.35)]]
	var n := Node3D.new()
	for b in _simpan[warna]: _isi(n,b[0],b[1])
	return n

# selang lentur dari pompa (a) ke pangkal nozzle, menjuntai tapi tidak menembus lantai
static func selang(i: MeshInstance3D, a: Vector3, t: Transform3D, lantai: float, samping := Vector3.ZERO) -> void:
	var d := t*PANGKAL
	var b := a+Vector3(0,-0.75,0)+samping
	var c := d-t.basis.z.normalized()*0.22+Vector3(0,-0.55,0)+samping
	var titik := []
	for k in 21:
		var p := a.bezier_interpolate(b,c,d,k/20.0)
		p.y = maxf(p.y,lantai+0.025)
		titik.append(p-a)
	i.position = a; i.mesh = pipa(titik,[0.019],8)
