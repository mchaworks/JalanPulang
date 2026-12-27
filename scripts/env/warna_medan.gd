# Warna medan low poly: hanya warna vertex; tinggi dan tabrakan tidak disentuh.
# Fungsi murni dari posisi dunia: aman di thread job, dan sambungan petak tetap sama.
const HANGAT := Color("9a9447")
const TEDUH := Color("3f5f42")
const BATU := Color("6f746a")
const PUNCAK := Color("7d8b86")

static func warnai(arr: Array, n: int, drop: float) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	for k in col.size():
		var p := v[k]
		var y := p.y + (drop if k >= n*n else 0.0)  # titik rok tepi sudah diturunkan
		if y < 2.0: continue  # pasir, tepi dan dasar air tetap
		var blok := acak(p.x/70.0, p.z/70.0)
		var c := col[k].lerp(HANGAT, smoothstep(0.55,0.75,blok)*0.22)
		c = c.lerp(TEDUH, smoothstep(0.45,0.25,blok)*0.22)
		c = c.lerp(BATU, smoothstep(0.82,0.66,nm[k].y)*smoothstep(12.0,40.0,y)*0.7)
		col[k] = c.lerp(PUNCAK, smoothstep(90.0,220.0,y)*0.45)
	arr[Mesh.ARRAY_COLOR] = col

static func _h(i: int, j: int) -> float:
	var n := (i*374761393 + j*668265263) & 0x7fffffff
	n = ((n ^ (n >> 13))*1274126177) & 0x7fffffff
	return float(n % 10007)/10006.0

static func acak(x: float, z: float) -> float:  # noise halus 0..1
	var i := floori(x); var j := floori(z)
	var fx := smoothstep(0.0,1.0,x-i); var fz := smoothstep(0.0,1.0,z-j)
	return lerpf(lerpf(_h(i,j),_h(i+1,j),fx), lerpf(_h(i,j+1),_h(i+1,j+1),fx), fz)
