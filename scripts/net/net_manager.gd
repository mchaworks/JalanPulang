extends Node
# Koneksi Nakama saja: login, gabung room, kirim dan terima. Tidak tahu soal game.
signal joined(sid: String)
signal left
signal message(op: int, from: String, data: String)
signal status_changed(text: String)

const HOST := "192.168.1.10"  # IP komputer/VPS yang menjalankan Nakama
const PORT := 7350
const SERVER_KEY := "defaultkey"  # hanya untuk tes, wajib diganti di server publik
const USE_SSL := false

var host := HOST
var id_file := "user://device_id"
var room := ""
var session_id := ""
var meta := {}
var ws: WebSocketPeer
var http := HTTPRequest.new()
var creating := false
var match_id := ""
var retry := 0.0

func _ready() -> void:
	http.timeout = 8.0; add_child(http)
	http.request_completed.connect(_on_auth)

func online() -> bool:
	return ws != null and match_id.length() > 1

func device_id() -> String:
	var id := FileAccess.get_file_as_string(id_file) if FileAccess.file_exists(id_file) else ""
	if id.length() < 10:
		id = Crypto.new().generate_random_bytes(16).hex_encode()
		var f := FileAccess.open(id_file,FileAccess.WRITE)
		if f: f.store_string(id)
	return id

func join(code: String, create := false, data := {}) -> void:
	room = ""; meta = data; creating = create
	http.cancel_request()
	if ws: ws.close()
	drop()
	room = code
	if room != "": login()

func leave(why := "Solo") -> void:
	join("")
	status_changed.emit(why)

func login() -> void:
	status_changed.emit("Menghubungkan...")
	var url := "%s://%s:%d/v2/account/authenticate/device?create=true" % ["https" if USE_SSL else "http",host,PORT]
	var headers := ["Content-Type: application/json","Authorization: Basic "+Marshalls.utf8_to_base64(SERVER_KEY+":")]
	if http.request(url,headers,HTTPClient.METHOD_POST,JSON.stringify({"id":device_id()})) != OK:
		drop()

func _on_auth(result: int, code: int, _headers: PackedStringArray, data: PackedByteArray) -> void:
	var r = JSON.parse_string(data.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	if not (r is Dictionary and r.has("token")):
		drop(); return
	ws = WebSocketPeer.new()
	var url := "%s://%s:%d/ws?format=json&token=%s" % ["wss" if USE_SSL else "ws",host,PORT,str(r["token"]).uri_encode()]
	if ws.connect_to_url(url) != OK: drop()

func drop() -> void:
	ws = null; match_id = ""; session_id = ""; retry = 3.0 if room != "" else 0.0
	left.emit()
	status_changed.emit("Offline, coba lagi..." if room != "" else "Solo")

func send(op: int, data: PackedByteArray) -> void:
	if not online(): return
	ws.send_text(JSON.stringify({"match_data_send":{"match_id":match_id,"op_code":str(op),"data":Marshalls.raw_to_base64(data)}}))

func send_json(op: int, v: Variant) -> void:
	send(op,JSON.stringify(v).to_utf8_buffer())

func _process(dt: float) -> void:
	if retry > 0:
		retry -= dt
		if retry <= 0: login()
		return
	if ws == null: return
	ws.poll()
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_CLOSED:
		drop(); return
	if st != WebSocketPeer.STATE_OPEN: return
	if match_id == "":
		match_id = "-"
		ws.send_text(JSON.stringify({"cid":"1","rpc":{"id":"join_room","payload":JSON.stringify({"code":room,"create":creating})}}))
	while ws != null and ws.get_available_packet_count() > 0:
		var msg = JSON.parse_string(ws.get_packet().get_string_from_utf8())
		if msg is Dictionary: _on_message(msg)

func _on_message(msg: Dictionary) -> void:
	if msg.has("error"):
		leave("Gagal: "+str(msg["error"].get("message","")))
	elif msg.has("rpc"):
		var r = JSON.parse_string(str(msg["rpc"].get("payload","")))
		if r is Dictionary and r.has("match_id"):
			ws.send_text(JSON.stringify({"cid":"2","match_join":{"match_id":r["match_id"],"metadata":meta}}))
		else:
			leave("Room tidak ditemukan")
	elif msg.has("match"):
		match_id = str(msg["match"]["match_id"])
		session_id = str(msg["match"]["self"]["session_id"])
		creating = false
		status_changed.emit("Online · room "+room)
		joined.emit(session_id)
	elif msg.has("match_data"):
		var m: Dictionary = msg["match_data"]
		var from := str(m.get("presence",{}).get("session_id",""))
		if from != "" and from == session_id: return
		message.emit(int(str(m.get("op_code","0"))),from,str(m.get("data","")))
