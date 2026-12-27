extends SceneTree
# Tes 2 pemain lawan server asli. A = game lengkap (main.tscn), B = komponen saja.
const Net := preload("res://scripts/net/net_manager.gd")
const Players := preload("res://scripts/net/player_manager.gd")
const Voice := preload("res://scripts/voice/voice_manager.gd")
const Convoy := preload("res://scripts/social/convoy.gd")

var a; var bn; var bp; var bv; var bc
var fails := 0
var b_relay := 0
var b_status := ""

func check(ok: bool, what: String) -> void:
	print(("LULUS " if ok else "GAGAL ")+what)
	if not ok: fails += 1

func wait(f: Callable, sec := 10.0) -> bool:
	var end := Time.get_ticks_msec()+int(sec*1000)
	while Time.get_ticks_msec() < end:
		if f.call(): return true
		await process_frame
	return false

func tone() -> PackedVector2Array:
	var out := PackedVector2Array()
	var rate := AudioServer.get_mix_rate()
	for i in int(rate*0.02):
		var v := sin(i*TAU*440.0/rate)*0.4; out.append(Vector2(v,v))
	return out

func peak(c: AudioEffectCapture) -> float:
	var m := 0.0
	for f in c.get_buffer(c.get_frames_available()): m = maxf(m,absf(f.x))
	return m

func _init() -> void:
	run.call_deferred()

func run() -> void:
	var host := "127.0.0.1"
	var lk := Voice.livekit_supported()
	print("LiveKit ada: ",lk)
	a = load("res://main.tscn").instantiate(); root.add_child(a)
	await process_frame
	a.net.host = host; a.net.id_file = "user://tes_a"
	bn = Net.new(); bp = Players.new(); bv = Voice.new(); bc = Convoy.new()
	bv.setup(bn,bp); bc.setup(bn)
	for n in [bn,bp,bc,bv]: root.add_child(n)
	bn.host = host; bn.id_file = "user://tes_b"
	bn.status_changed.connect(func(t): b_status = t)
	bn.message.connect(func(op, from, data):
		if op == 1: bp.receive(from,data)
		elif op == 2: b_relay += 1; bv.receive_relay(from,data)
		elif op == 4 or op == 5:
			var r = JSON.parse_string(Marshalls.base64_to_utf8(data))
			if op == 4:
				bp.apply_roster(r["players"],bn.session_id); bv.set_mode(r["voice"]); bc.apply_roster(r,bn.session_id)
			else: bv.connect_livekit(r["url"],r["token"])
		elif op == 7: bn.leave("kicked"))
	var t := Timer.new(); t.wait_time = 0.1; t.autostart = true; root.add_child(t)
	t.timeout.connect(func(): bn.send_json(1,[603,3,1,0,0,0,1,603,3,1,0]))
	var cap := AudioEffectCapture.new(); AudioServer.add_bus_effect(0,cap)
	var meta := {"lk":"1" if lk else "0"}
	var code: String = a.room_ui.new_code()
	a.room_ui.enter_requested.emit(code,true,"Ayu")
	check(await wait(func(): return a.net.online(),60.0),"A buat room")
	await create_timer(2.0).timeout  # indeks match Nakama diperbarui tiap ~1 dtk
	bn.join(code,false,meta.merged({"name":"Budi"}))
	check(await wait(func(): return bn.online()),"B gabung pakai kode")
	check(await wait(func(): return a.convoy.members.size() == 2 and bc.members.size() == 2),"daftar 2 anggota")
	check(a.convoy.i_host() and not bc.i_host(),"A tuan rumah")
	check(await wait(func(): return bp.mates.size() == 1 and a.players.mates.size() == 1),"posisi saling terlihat")
	check(bp.mates.size() == 1 and bp.mates.values()[0]["tag"].text == "Ayu","nama dari server")

	bc.toggle_lead()
	check(await wait(func(): return bn.session_id != "" and a.convoy.leader == bn.session_id),"B memimpin")
	a.convoy.toggle_lead()
	check(await wait(func(): return a.net.session_id != "" and bc.leader == a.net.session_id),"tuan rumah mengambil alih")
	bc.toggle_lead(); await create_timer(0.5).timeout
	check(a.net.session_id != "" and bc.leader == a.net.session_id,"non-host tidak bisa merebut")
	bc.kick(a.net.session_id); await create_timer(0.5).timeout
	check(a.net.online(),"non-host tidak bisa mengeluarkan")

	var want := "livekit" if lk else "relay"
	check(await wait(func(): return a.voice.mode == want and bv.mode == want),"mode suara "+want)
	if lk:
		check(await wait(func(): return a.voice.lk_ready and bv.lk_ready,20),"tersambung ke LiveKit")
		check(await wait(func(): return a.voice.voices.has(bn.session_id) and bv.voices.has(a.net.session_id),20),"track suara diterima dua arah")
	await create_timer(1.0).timeout
	cap.clear_buffer(); await create_timer(0.05).timeout
	var quiet := peak(cap)
	var loud := 0.0
	for i in 150:
		a.voice.feed(tone()); bv.feed(tone())
		await create_timer(0.02).timeout
		loud = maxf(loud,peak(cap))
	print("puncak sebelum %.4f sesudah %.4f" % [quiet,loud])
	check(loud > quiet+0.02,"suara (bukan hening) benar-benar terdengar")
	if lk: check(b_relay == 0,"tidak ada audio lewat Nakama")

	# pemain tanpa LiveKit masuk -> semua pindah ke relay
	if lk:
		var cn = Net.new(); root.add_child(cn); cn.host = host; cn.id_file = "user://tes_c"
		cn.join(code,false,{"name":"Cici","lk":"0"})
		check(await wait(func(): return a.voice.mode == "relay" and bv.mode == "relay"),"ada HP tanpa LiveKit: semua relay")
		cn.leave()
		check(await wait(func(): return a.voice.mode == "livekit" and bv.lk_ready,20),"dia keluar: balik ke LiveKit")

	a.convoy.kick(bn.session_id)
	check(await wait(func(): return b_status == "kicked"),"tuan rumah mengeluarkan B")
	check(await wait(func(): return a.convoy.members.size() == 1 and a.players.mates.is_empty()),"B hilang dari daftar A")
	bn.join(code,false,meta)
	check(await wait(func(): return b_status.begins_with("Gagal")),"B yang dikeluarkan tidak bisa masuk lagi")
	bn.join("ZZZZZZ",false,meta)
	check(await wait(func(): return b_status == "Room tidak ditemukan"),"kode salah ditolak")
	print("GAGAL: ",fails)
	quit(1 if fails else 0)
