extends Node3D
# Pemain lain: model, label nama, dan penghalusan gerak.
const MAX_MATES := 7
const Merge := preload("res://scripts/perf/mesh_merge.gd")

var mates := {}
var names := {}
var pose := Callable()  # kemiringan jalan di bawah motor pemain lain

func apply_roster(players: Array, me: String) -> void:
	names.clear()
	for p in players:
		if str(p["sid"]) != me: names[str(p["sid"])] = str(p["name"]).left(16)
	for id in mates.keys():
		if not names.has(id): remove(id)
		else: mates[id]["tag"].text = names[id]

func receive(id: String, data: String) -> void:
	if not names.has(id): return
	var s = JSON.parse_string(Marshalls.base64_to_utf8(data))
	if not (s is Array and s.size() == 11): return
	for v in s:
		if not v is float or not is_finite(v) or absf(v) > 2000: return
	var fresh := not mates.has(id)
	if fresh:
		if mates.size() >= MAX_MATES: return
		mates[id] = _make(names[id])
	mates[id]["s"] = s; mates[id]["age"] = 0.0
	if fresh: _apply(mates[id],1.0)

func _make(nick: String) -> Dictionary:
	var root: Node3D = load("res://motor.glb").instantiate(); var holder := Node3D.new()
	holder.add_child(root); add_child(holder)
	var walker := preload("res://scripts/karakter.gd").new(); walker.tampilan = preload("res://scripts/karakter.gd").PEMAIN; walker.otomatis = true; add_child(walker)
	Merge.optimize(root,"motor")
	preload("res://scripts/karakter.gd").pasang_pengendara(root.find_child("rider",true,false))
	root.find_child("tangan",true,false).visible = false
	var tag := Label3D.new(); tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED; tag.position.y = 2.2
	tag.pixel_size = 0.006; tag.text = nick; holder.add_child(tag)
	return {"rider":root.find_child("rider",true,false),"tag":tag,"bike":holder,"body":root,"ped":walker,"s":[],"age":0.0}

func remove(id: String) -> void:
	if not mates.has(id): return
	mates[id]["bike"].queue_free(); mates[id]["ped"].queue_free()
	mates.erase(id)

func clear() -> void:
	names.clear()
	for id in mates.keys(): remove(id)

# posisi kepala pembicara, untuk suara 3D
func voice_position(id: String) -> Variant:
	if not mates.has(id): return null
	var m: Dictionary = mates[id]
	var node: Node3D = m["ped"] if m["s"][6] > 0.5 else m["bike"]
	return node.position+Vector3.UP*1.5

func _process(dt: float) -> void:
	for id in mates.keys():
		var mate: Dictionary = mates[id]
		mate["age"] += dt
		if mate["age"] > 10.0: remove(id)
		else: _apply(mate,1.0-exp(-12.0*dt))

func _apply(mate: Dictionary, w: float) -> void:
	var s: Array = mate["s"]
	var holder: Node3D = mate["bike"]; var root: Node3D = mate["body"]; var walker: Node3D = mate["ped"]
	var p := Vector3(s[0],s[1],s[2]); var q := Vector3(s[7],s[8],s[9])
	var on_foot: bool = s[6] > 0.5
	# lompatan jauh (spawn ulang) langsung dipindah, bukan digeser
	holder.position = p if holder.position.distance_to(p) > 20 else holder.position.lerp(p,w)
	holder.rotation.y = lerp_angle(holder.rotation.y,s[3],w)
	var tilt: Vector2 = pose.call(holder.position,holder.rotation.y) if pose.is_valid() else Vector2.ZERO
	root.rotation.x = lerpf(root.rotation.x,-s[5]-tilt.x,w)
	root.rotation.z = lerpf(root.rotation.z,-s[4],w)
	root.position.y = (0.68 if s[5] > 0 else 0.75)*sin(absf(s[5]))+tilt.y
	var rider: Node3D = mate["rider"]
	if rider: rider.visible = not on_foot
	walker.visible = on_foot
	walker.position = q if walker.position.distance_to(q) > 20 else walker.position.lerp(q,w)
	walker.rotation.y = lerp_angle(walker.rotation.y,s[10],w)
