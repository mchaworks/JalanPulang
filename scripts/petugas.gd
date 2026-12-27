extends "res://scripts/karakter.gd"
# Petugas SPBU: karakter umum dengan tangan yang mengikuti sasaran.
var _kunci := []
var _kanan := Vector3.ZERO

func _init() -> void:
	tampilan = {"baju":"c4202c","strip":"f2efe6","celana":"232c44","gaya":"topi"}

# kanan/kiri: sasaran tangan (koordinat dunia), Vector3.INF = lengan santai
func pose(langkah: float, ayun: float, bungkuk: float, kanan: Vector3, kiri: Vector3) -> void:
	var p := jalan(langkah,ayun); p["bungkuk"] = bungkuk
	var u := Vector3(0,cos(bungkuk),sin(bungkuk))
	var sasaran := [kiri,kanan]
	var h: Vector3 = p["pinggul"]
	for k in 2:
		var x := 1.0 if k == 0 else -1.0
		var bahu := h+u*0.41+Vector3(x*0.15,0,0)
		if sasaran[k] != Vector3.INF:
			var t: Vector3 = to_local(sasaran[k])
			p["tangan"][k] = t-(t-bahu).normalized()*0.045
		if k == 1:
			var s := sendi(bahu,p["tangan"][1],0.27,Vector3(-0.8,-0.5,-0.6))
			var ujung: Vector3 = s[1]
			_kanan = ujung+(ujung-s[0]).normalized()*0.045
	if p.values() != _kunci:
		_kunci = p.values().duplicate(true); atur(p)

func tangan_kanan() -> Vector3: return to_global(_kanan)
