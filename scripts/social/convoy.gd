extends Node
# Daftar anggota, tuan rumah, dan pemimpin convoy. Keputusan ada di server.
signal changed
signal kicked

var net: Node
var me := ""
var host := ""
var leader := ""
var members: Array = []  # [{"sid","name"}]

func setup(net_node: Node) -> void:
	net = net_node

func apply_roster(r: Dictionary, sid: String) -> void:
	me = sid; members = r["players"]; host = str(r["host"]); leader = str(r["leader"])
	changed.emit()

func reset() -> void:
	me = ""; host = ""; leader = ""; members = []
	changed.emit()

func i_lead() -> bool:
	return me != "" and leader == me

func i_host() -> bool:
	return me != "" and host == me

func toggle_lead() -> void:
	net.send_json(6,{"k":"lead","v":0 if i_lead() else 1})

func kick(sid: String) -> void:
	net.send_json(6,{"k":"kick","sid":sid})
