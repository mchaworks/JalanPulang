extends "res://scripts/flora.gd"

const RoadGuide := preload("res://scripts/drive/road_guide.gd")
var road_guide := RoadGuide.new()

const LAMA_NAIK := 1.5  # detik

func titik_samping(jarak: float) -> Vector3:  # sisi kiri motor bila naik_sisi = 1
	var p := pos+Vector3(cos(yaw),0,-sin(yaw))*jarak*naik_sisi
	p.y = ground(p.x,p.z)
	return p

func act() -> void:
	if mengisi or naik_arah != 0 or spion_t >= 0.0: return
	look = Vector2.ZERO
	if foot and Vector2(ppos.x-pos.x,ppos.z-pos.z).length() < 3:
		foot = false; fallen = false; lean = 0; vel = Vector2.ZERO
		naik_sisi = 1.0 if (ppos-pos).dot(Vector3(cos(yaw),0,-sin(yaw))) >= 0.0 else -1.0
		naik_dari = ppos; naik = 0.0; naik_arah = 1
	elif not foot and vel.length() < 2:
		matikan_mesin(); vel = Vector2.ZERO; lean = 0; pyaw = yaw
		naik_sisi = 1.0; naik_dari = titik_samping(1.2); naik = 1.0; naik_arah = -1

func langkah_naik(dt: float) -> void:
	if naik_arah == 0 or in_menu: return
	naik = clampf(naik+naik_arah*dt/LAMA_NAIK,0.0,1.0)
	if naik_arah > 0 and naik >= 1.0: naik_arah = 0
	elif naik_arah < 0 and naik <= 0.0:
		naik_arah = 0; foot = true; ppos = naik_dari

func matikan_mesin() -> void:
	mesin = false; starter_t = 0.0

func toggle_mesin() -> void:
	if mengisi or foot or naik_arah != 0: return
	if not mesin:
		mesin = true; starter_t = 1.4
	elif vel.length() < 2.0: matikan_mesin()
	else: call("toast","Berhenti dulu sebelum mematikan mesin")

func toggle_spion() -> void:
	if foot or naik_arah != 0 or spion_t >= 0.0: return
	if vel.length() >= 2.0:
		call("toast","Berhenti dulu sebelum mengatur spion"); return
	jalu_bawah = not jalu_bawah; spion_t = 0.0
	call("toast","Spion jalu: "+("bawah" if jalu_bawah else "atas"))

func spawn() -> void:
	if not foot: return
	pos = ppos+Vector3(sin(pyaw),0,cos(pyaw))*2; pos.y = ground(pos.x,pos.z)+1.0; yaw = pyaw+1.57
	vel = Vector2.ZERO; lean = 0; fallen = false

func drive(dt: float) -> void:
	if spion_t >= 0.0 and not in_menu:
		spion_t += dt
		if spion_t >= LAMA_SPION*2.0: spion_t = -1.0
	var fwd := Vector2(sin(yaw),cos(yaw)); var side := Vector2(fwd.y,-fwd.x)
	var vf := vel.dot(fwd); var vs := vel.dot(side); var sp := absf(vf)
	# pinggir aspal ke tanah berubah bertahap, tidak mendadak
	var off_k := smoothstep(5.2,6.8,road_dist(pos.x,pos.z)); var off := off_k > 0.5
	var old_road := noise(pos.x/60.0,pos.z/60.0) > 0.6
	var mu := lerpf(0.88 if old_road else 0.95,0.55,off_k)*(0.7 if wet else 1.0)
	var on := not foot and not fallen and naik_arah == 0 and not mengisi
	var kx: float = hud.stick.x if on else 0.0
	kx = signf(kx)*maxf(0.0,absf(kx)-0.08)/0.92  # zona mati jempol
	var gas: bool = on and mesin and fuel > 0.0 and starter_t <= 0.0 and spion_t < 0.0 and hud.held("gas"); var brk: bool = on and hud.held("rem"); var rear: bool = on and hud.held("blk")
	var inp := -(0.45*kx+0.55*kx*kx*kx)
	if on and assist and absf(kx) < 0.12 and sp > 3 and vf > 0:
		if road_guide.paths.is_empty(): road_guide.build(road_net())
		var goal: Vector2 = road_guide.target(Vector2(pos.x,pos.z),fwd,8+sp*0.7)
		if goal != Vector2.INF:
			var e := wrapf(atan2(goal.x-pos.x,goal.y-pos.z)-yaw,-PI,PI)
			inp = clampf(e*4,-1,1)
			if sp > 27 and absf(e) > 0.06: vf -= 8*dt
	# setir lebih kalem saat ngebut, kembali ke tengah lebih cepat
	var rate := lerpf(5.5,3.0,clampf(sp/30.0,0.0,1.0))
	if absf(inp) < absf(steer): rate *= 1.5
	steer += (inp-steer)*minf(1,dt*rate)
	# gas dan rem masuk bertahap, bukan hidup-mati
	throttle = move_toward(throttle,1.0 if gas else 0.0,dt*(3.5 if gas else 8.0))
	brake_in = move_toward(brake_in,1.0 if brk else 0.0,dt*(5.0 if brk else 10.0))
	var vf_before := vf
	var ratio: float = [0,2.6,1.9,1.5,1.22,1.05,0.92][gear]
	if not mesin: rpm = move_toward(rpm,0.0,dt*3500.0)
	elif starter_t > 0.0:  # dinamo starter memutar, lalu mesin menyambar
		starter_t -= dt
		var tuju := 450.0+150.0*sin(starter_t*40.0) if starter_t > 0.5 else 2200.0
		rpm += (tuju-rpm)*minf(1,dt*12)
	else: rpm += ((4500.0 if gas and sp < 6 else maxf(1200,sp*ratio*190))-rpm)*minf(1,dt*12)
	shift -= dt
	if shift <= 0:
		if rpm > 8200 and gear < 6: gear += 1; shift = 0.3
		elif rpm < 3200 and gear > 1: gear -= 1; shift = 0.2
	var force := 0.0
	if gas and shift <= 0.12 and rpm < 9800: force = throttle*minf(mu*2550,850*ratio*(0.55+0.45*sin(minf(1,rpm/9000)*2.4)))
	var slope := (ground(pos.x+fwd.x,pos.z+fwd.y)-ground(pos.x-fwd.x,pos.z-fwd.y))/2
	vf += (force/260-0.0014*vf*sp-signf(vf)*9.81*lerpf(0.015,0.06,off_k)-9.81*slope/sqrt(1+slope*slope))*dt
	if not gas and sp > 2: vf = move_toward(vf,0,0.25*ratio*dt)  # engine brake, lebih terasa di gigi rendah
	var braking := (brake_in*mu*9.81*(0.45 if off else 0.8) if brk and vf > 0.5 else 0.0)+(mu*3.9 if rear else 0.0)
	if braking > 0: vf = move_toward(vf,0,braking*dt)
	if brk and vf <= 0.5: vf = move_toward(vf,-3,4*dt)
	if not gas and absf(vf) < 0.3: vf = 0
	var slide := rear and sp > 6
	if slide: yaw += steer*dt*1.3; vs += steer*sp*dt*0.5
	vs = move_toward(vs,0,mu*9.81*(0.35 if slide else 1.0)*dt)
	# grip ban terbagi: makin keras mengerem, makin sedikit yang tersisa untuk menikung
	var used := clampf(braking/(mu*9.81),0.0,1.0)
	var want := 1.35 if fallen else steer*minf(atan(mu),0.65)*sqrt(1.0-0.5*used*used)*smoothstep(1.0,12.0,sp)
	lean += (want-lean)*minf(1,dt*lerpf(4.2,3.0,clampf(sp/30.0,0.0,1.0)))  # lincah saat pelan, mantap saat ngebut
	var low := vf*tan(steer*lerpf(0.62,0.5,smoothstep(2.0,8.0,sp)))/1.4  # putar balik lebih gampang
	var high := 9.81*tan(lean)/maxf(sp,4)*signf(vf)
	if on: yaw += lerpf(low,high,smoothstep(3.0,10.0,sp))*dt
	var up: bool = gas and hud.held("angkat") and sp > 1 and sp < 28
	var stop := brk and sp > 14 and not off and not wet
	pw += ((5.0 if up and pit < 0.55 else 1.6 if up else 0.0)+(-3.2*cos(pit+0.5) if pit > 0.01 else 0.0)+(-2.2 if stop else 0.0)+(3.0 if pit < -0.01 else 0.0)-pw*2.5)*dt
	pit = maxf(-0.45,pit+pw*dt)
	if not up and not stop and absf(pit) < 0.03 and absf(pw) < 0.6: pit = 0; pw = 0
	vel = Vector2(sin(yaw),cos(yaw))*vf+Vector2(cos(yaw),-sin(yaw))*vs
	# periksa sepanjang lintasan, supaya tidak menembus tiang saat ngebut di HP yang frame-nya lambat
	var start := Vector2(pos.x,pos.z); var n := start; var hit := false
	var parts_n := maxi(1,ceili(vel.length()*dt/0.35))
	for i in parts_n:
		var next := start+vel*dt*float(i+1)/parts_n
		if blocked_at(next,n): hit = true; break
		n = next
	if (hit and sp > 18) or pit > 1.15:
		matikan_mesin(); fallen = true; foot = true; pit = 0; pw = 0; pyaw = yaw
		ppos = pos+Vector3(sin(yaw),0,cos(yaw))*(-3.0 if hit else 3.0); vel *= 0.2
	pos.x = n.x; pos.z = n.y  # berhenti di titik aman terakhir
	if hit: vel *= -0.2
	var wet_d := water_level(pos.x,pos.z)-pos.y
	if wet_d > 0.1: vel *= exp(-dt*(0.6+wet_d*2.0))
	var rear_wheel := Vector3(pos.x-sin(yaw)*0.7,pos.y+0.15,pos.z-cos(yaw)*0.7)
	if wet_d > 0.1: splash_at(Vector3(pos.x,pos.y+wet_d,pos.z),vel.length() > 1.5 and not foot)
	else: splash_at(rear_wheel,wet and not foot and vel.length() > 9.0)  # cipratan ban di aspal basah
	dust_at(rear_wheel,off and not wet and wet_d <= 0.1 and not foot and vel.length() > 4.0)
	var g := ground(pos.x,pos.z); var old := pos.y
	vy -= 9.81*dt; pos.y += vy*dt
	if pos.y <= g:
		if vy < -2.0: susp_fv += vy*0.12; susp_rv += vy*0.14  # mendarat
		vy = clampf((g-old)/dt,-12,12); pos.y = g
	suspension(dt,(vf-vf_before)/maxf(dt,0.001),off_k,absf(vf))

func blocked_at(n: Vector2, from: Vector2) -> bool:
	if absf(n.x-105.0) < 9.5 and absf(n.y-1899.0) < 9.0: return true  # motor berhenti di luar masjid
	if n.length() > 1150 and not (n.y > 0.0 and n.y < 2242.0 and absf(n.x) < 430.0): return true
	var road := road_info(n.x,n.y)
	# jauh dari aspal dan di luar jangkauan: tidak ada yang bisa ditabrak di sana
	if road.x > 30.0 and n.length() > 1150.0 and (n.y < -20.0 or n.y > 2260.0 or absf(n.x) > 460.0): return false
	if road.x < 24.0:
		var info := solid_info(n.x,n.y)
		if info.z > 0.0 and solid_info(from.x,from.y).z == 0.0: return true
		var maju := (n-from).normalized()*1.5  # tebing: naik > 1,8 m dalam 1,5 m
		if road.x > 8.0 and ground(from.x+maju.x,from.y+maju.y)-ground(from.x,from.y) > 1.8: return true
	var depth := depth_at(n.x,n.y)
	if depth > 1.1 and depth > depth_at(from.x,from.y): return true
	# batang pohon: hanya diperiksa di dekat jalan; di hutan lebat ini yang paling mahal
	if road.x < 24.0:
		var c := Vector2i(floori(n.x/4),floori(n.y/4))
		for i in range(-1,2):  # batang di petak sebelah juga dihitung
			for j in range(-1,2):
				var key := c+Vector2i(i,j)
				if trees.has(key) and n.distance_to(trees[key]) < 1.0 and n.distance_to(trees[key]) < from.distance_to(trees[key]): return true
	return false

var dust: CPUParticles3D

func dust_at(at: Vector3, on: bool) -> void:
	if dust == null:
		if not on: return
		dust = CPUParticles3D.new(); dust.amount = 24; dust.lifetime = 0.7; dust.local_coords = false
		var puff := BoxMesh.new(); puff.size = Vector3.ONE*0.11; puff.material = mat(Color("b59a74")); dust.mesh = puff
		dust.direction = Vector3.UP; dust.spread = 60.0; dust.gravity = Vector3(0,-1.5,0)
		dust.initial_velocity_min = 0.4; dust.initial_velocity_max = 1.4
		add_child(dust)
	dust.position = at
	dust.emitting = on

# kemiringan jalan di bawah motor: x = sudut, y = geser tegak supaya kedua roda menapak
func slope_pose(at: Vector3, heading: float) -> Vector2:
	var nose := Vector2(sin(heading),cos(heading))*0.7
	var front := ground(at.x+nose.x,at.z+nose.y); var back := ground(at.x-nose.x,at.z-nose.y)
	var mid := ground(at.x,at.z)
	if at.y-mid > 0.2 or absf(front-back) > 1.0: return Vector2.ZERO  # sedang melayang, atau di bibir dek
	return Vector2(atan2(front-back,1.4),(front+back)*0.5-mid)

func road_height(p: Vector2, rough: float, sp: float) -> float:
	return bump_at(p)+(noise(p.x*0.9,p.y*0.9)-0.5)*0.04*rough*minf(1.0,sp/6.0)

# pegas depan dan belakang terpisah: polisi tidur kena roda depan dulu, rem menekan garpu depan
func suspension(dt: float, accel: float, off_k: float, sp: float) -> void:
	var p := Vector2(pos.x,pos.z); var axle := Vector2(sin(yaw),cos(yaw))*0.7
	var rough := lerpf(0.3 if noise(p.x/60.0,p.y/60.0) > 0.6 else 0.06,1.0,off_k)  # aspal baru, aspal lama, tanah
	var shift_w := clampf(accel*0.0032,-0.032,0.022)  # perpindahan beban
	susp_fv += ((road_height(p+axle,rough,sp)+shift_w-susp_f)*170.0-susp_fv*16.0)*dt
	susp_rv += ((road_height(p-axle,rough,sp)-shift_w-susp_r)*215.0-susp_rv*21.0)*dt
	susp_f = clampf(susp_f+susp_fv*dt,-0.07,0.09); susp_r = clampf(susp_r+susp_rv*dt,-0.06,0.08)
	susp = (susp_f+susp_r)*0.5; susp_v = (susp_fv+susp_rv)*0.5
	dive = atan((susp_r-susp_f)/1.4)

func walk(dt: float) -> void:
	var m: Vector2 = hud.stick.limit_length(1)
	var f := Vector3(sin(pyaw),0,cos(pyaw)); var r := Vector3(-cos(pyaw),0,sin(pyaw))
	var swim := water_level(ppos.x,ppos.z)-ground(ppos.x,ppos.z)
	var next := ppos+(f*-m.y+r*m.x)*(2.5 if swim > 0.5 else 6.0)*dt
	var rise := ground(next.x,next.z)-ground(ppos.x,ppos.z)
	var steep := rise > 1.1*Vector2(next.x-ppos.x,next.z-ppos.z).length()+0.01
	if not steep and not near_trunk(next) and (not solid(Vector2(next.x,next.z)) or solid(Vector2(ppos.x,ppos.z))): ppos = next
	var level_y := water_level(ppos.x,ppos.z)
	ppos.y = maxf(ground(ppos.x,ppos.z),level_y-1.2)  # mengapung
	if level_y-ppos.y > 0.3 and m.length() > 0.2: splash_at(Vector3(ppos.x,level_y,ppos.z),true)

var spray: CPUParticles3D

func splash_at(at: Vector3, on: bool) -> void:
	if spray == null:
		if not on: return
		spray = CPUParticles3D.new(); spray.amount = 40; spray.lifetime = 0.6; spray.local_coords = false
		var drop := BoxMesh.new(); drop.size = Vector3.ONE*0.08; drop.material = mat(Color("d8f2ff")); spray.mesh = drop
		spray.direction = Vector3.UP; spray.spread = 55.0; spray.initial_velocity_min = 1.5; spray.initial_velocity_max = 3.5
		add_child(spray)
	spray.position = at
	spray.emitting = on

func near_trunk(next: Vector3) -> bool:
	var p := Vector2(next.x,next.z); var now := Vector2(ppos.x,ppos.z)
	var c := Vector2i(floori(p.x/4),floori(p.y/4))
	for i in range(-1,2):
		for j in range(-1,2):
			var key := c+Vector2i(i,j)
			if not trees.has(key): continue
			var t: Vector2 = trees[key]
			if p.distance_to(t) < 0.9 and p.distance_to(t) < now.distance_to(t): return true
	return false
