extends Node3D
# Intercom: LiveKit (WebRTC) kalau tersedia, relay Nakama sebagai cadangan. Suara 3D.
const RATE := 8000
const CHUNK := 800  # 100 ms
const HEAR_NEAR := 8.0
const HEAR_FAR := 80.0

var net: Node
var players: Node
var mode := "relay"
var talking := false
var vad := false
var deaf := false
var muted := {}
var capture: AudioEffectCapture
var voices := {}  # sid -> {"player": AudioStreamPlayer3D, "stream": LiveKitAudioStream atau null}
var lk: Object  # LiveKitRoom
var lk_source: Object
var lk_ready := false
var vad_hold := 0.0
var pending := PackedByteArray()
var acc := 0.0; var acc_n := 0; var acc_t := 0.0
var mic_pcm := PackedFloat32Array()

static func livekit_supported() -> bool:
	return ClassDB.class_exists("LiveKitRoom")

func setup(net_node: Node, player_node: Node) -> void:
	net = net_node; players = player_node

func set_mode(v: String) -> void:
	if v == mode: return
	mode = v
	_clear_voices()
	if v != "livekit": _disconnect_livekit()

func connect_livekit(url: String, token: String) -> void:
	if not livekit_supported(): return
	_disconnect_livekit()
	lk = ClassDB.instantiate("LiveKitRoom")
	lk.connected.connect(_on_lk_connected)
	lk.track_subscribed.connect(_on_track)
	lk.track_unsubscribed.connect(_on_track_gone)
	lk.connection_failed.connect(func(e): push_warning("LiveKit gagal: "+str(e)))
	lk.connect_to_room(url,token,{})

func _on_lk_connected() -> void:
	var rate := int(AudioServer.get_mix_rate())
	lk_source = ClassDB.class_call_static("LiveKitAudioSource","create",rate,1,200)
	var track: Object = ClassDB.class_call_static("LiveKitLocalAudioTrack","create","mic",lk_source)
	lk.get_local_participant().publish_track(track,{"source":2})  # 2 = mikrofon
	lk_ready = true

func _on_track(track: Object, _publication: Object, participant: Object) -> void:
	if track.get_kind() != 1: return  # 1 = audio
	var id := str(participant.get_identity())
	_remove_voice(id)
	var stream: Object = ClassDB.class_call_static("LiveKitAudioStream","from_track",track)
	if stream == null: return
	_make_voice(id,stream.get_sample_rate(),stream)

func _on_track_gone(_track: Object, _publication: Object, participant: Object) -> void:
	_remove_voice(str(participant.get_identity()))

func _make_voice(id: String, rate: float, stream: Object) -> Dictionary:
	var gen := AudioStreamGenerator.new(); gen.mix_rate = rate; gen.buffer_length = 0.3
	var p := AudioStreamPlayer3D.new(); p.stream = gen
	p.unit_size = HEAR_NEAR; p.max_distance = HEAR_FAR; p.panning_strength = 1.2
	add_child(p); p.play()
	voices[id] = {"player":p,"stream":stream}
	return voices[id]

func _remove_voice(id: String) -> void:
	if not voices.has(id): return
	if voices[id]["stream"]: voices[id]["stream"].close()
	voices[id]["player"].queue_free()
	voices.erase(id)

func _clear_voices() -> void:
	for id in voices.keys(): _remove_voice(id)

func _disconnect_livekit() -> void:
	lk_ready = false; lk_source = null; mic_pcm.clear()
	if lk:
		_clear_voices()
		lk.disconnect_from_room()
		lk = null

func reset() -> void:
	_disconnect_livekit(); _clear_voices(); mode = "relay"; pending.clear()

func mic_start() -> void:
	if capture: return
	if OS.get_name() == "Android": OS.request_permission("RECORD_AUDIO")
	AudioServer.add_bus()
	var i := AudioServer.bus_count-1
	AudioServer.set_bus_name(i,"Mic"); AudioServer.set_bus_mute(i,true)
	capture = AudioEffectCapture.new(); AudioServer.add_bus_effect(i,capture)
	var p := AudioStreamPlayer.new(); p.stream = AudioStreamMicrophone.new(); p.bus = "Mic"
	add_child(p); p.play()

func set_talking(on: bool) -> void:
	if on:
		mic_start(); capture.clear_buffer()
	else:
		pending.clear(); mic_pcm.clear()
	talking = on

func _process(dt: float) -> void:
	for id in voices.keys():
		var v: Dictionary = voices[id]
		var p: AudioStreamPlayer3D = v["player"]
		var at = players.voice_position(id)
		# belum ada posisinya: jangan diputar di tengah peta
		p.volume_db = -80.0 if deaf or muted.has(id) or at == null else 0.0
		if at != null: p.position = at
		if v["stream"]: v["stream"].poll(p.get_stream_playback())
	if capture:
		var frames := capture.get_buffer(capture.get_frames_available())
		if vad:
			var peak := 0.0
			for f in frames: peak = maxf(peak,absf(f.x))
			vad_hold = 0.5 if peak > 0.06 else vad_hold-dt
		if talking or (vad and vad_hold > 0): feed(frames)

# frame mikrofon mentah (mix rate) -> transport yang sedang aktif
func feed(frames: PackedVector2Array) -> void:
	if not net.online(): return
	if mode == "livekit":
		if not lk_ready: return
		for f in frames: mic_pcm.append((f.x+f.y)*0.5)
		var rate := int(AudioServer.get_mix_rate())
		var n := rate/100  # 10 ms
		while mic_pcm.size() >= n:
			lk_source.capture_frame(mic_pcm.slice(0,n),rate,1,n)
			mic_pcm = mic_pcm.slice(n)
		return
	var step := AudioServer.get_mix_rate()/RATE
	for f in frames:
		acc += (f.x+f.y)*0.5; acc_n += 1; acc_t += 1.0
		if acc_t >= step:
			acc_t -= step
			pending.append(encode(acc/acc_n)); acc = 0.0; acc_n = 0
			if pending.size() >= CHUNK:
				net.send(2,pending); pending.clear()

# kompresi mu-law: 1 byte per sampel
func encode(x: float) -> int:
	var y := signf(x)*log(1.0+255.0*minf(absf(x),1.0))/log(256.0)
	return int(round((y+1.0)*127.5))

func decode(b: int) -> float:
	var y := b/127.5-1.0
	return signf(y)*(pow(256.0,absf(y))-1.0)/255.0

func receive_relay(id: String, data: String) -> void:
	if mode != "relay" or deaf or muted.has(id) or not players.mates.has(id) or data.length() > 2000: return
	var v: Dictionary = voices[id] if voices.has(id) else _make_voice(id,RATE,null)
	var out: AudioStreamGeneratorPlayback = v["player"].get_stream_playback()
	var bytes := Marshalls.base64_to_raw(data)
	if out.get_frames_available() < bytes.size(): return
	var buf := PackedVector2Array(); buf.resize(bytes.size())
	for i in bytes.size():
		var s := decode(bytes[i]); buf[i] = Vector2(s,s)
	out.push_buffer(buf)

func _exit_tree() -> void:
	_disconnect_livekit()
