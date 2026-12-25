extends "res://scripts/world.gd"

func act() -> void:
	look = Vector2.ZERO
	if foot and Vector2(ppos.x-pos.x,ppos.z-pos.z).length() < 3:
		foot = false; fallen = false; lean = 0
	elif not foot and vel.length() < 2:
		foot = true; vel = Vector2.ZERO; pyaw = yaw; ppos = pos+Vector3(cos(yaw),0,-sin(yaw))*1.2

func spawn() -> void:
	if not foot: return
	pos = ppos+Vector3(sin(pyaw),0,cos(pyaw))*2; pos.y = ground(pos.x,pos.z)+1.0; yaw = pyaw+1.57
	vel = Vector2.ZERO; lean = 0; fallen = false

func drive(dt: float) -> void:
	var fwd := Vector2(sin(yaw),cos(yaw)); var side := Vector2(fwd.y,-fwd.x)
	var vf := vel.dot(fwd); var vs := vel.dot(side); var sp := absf(vf)
	var d := road_dist(pos.x,pos.z); var off := d > 6
	var mu := (0.55 if off else 0.95)*(0.7 if wet else 1.0)
	var on := not foot and not fallen
	var kx: float = hud.stick.x if on else 0.0
	var gas: bool = on and hud.held("gas"); var brk: bool = on and hud.held("rem"); var rear: bool = on and hud.held("blk")
	var inp := -(0.45*kx+0.55*kx*kx*kx)
	if on and assist and absf(kx) < 0.12 and absf(Vector2(pos.x,pos.z).length()-rr(atan2(pos.z,pos.x))) < 14 and sp > 3:
		var a := atan2(pos.z,pos.x)
		var dir := signf(fwd.y*cos(a)-fwd.x*sin(a))
		var q := a+dir*(8+sp*0.7)/rr(a)
		var e := wrapf(atan2(cos(q)*rr(q)-pos.x,sin(q)*rr(q)-pos.z)-yaw,-PI,PI)
		inp = clampf(e*4,-1,1)
		if sp > 27 and absf(e) > 0.06: vf -= 8*dt
	steer += (inp-steer)*minf(1,dt*4)
	var ratio: float = [0,2.6,1.9,1.5,1.22,1.05,0.92][gear]
	rpm += ((4500.0 if gas and sp < 6 else maxf(1200,sp*ratio*190))-rpm)*minf(1,dt*12); shift -= dt
	if shift <= 0:
		if rpm > 8200 and gear < 6: gear += 1; shift = 0.3
		elif rpm < 3200 and gear > 1: gear -= 1; shift = 0.2
	var force := 0.0
	if gas and shift <= 0.12 and rpm < 9800: force = minf(mu*2550,850*ratio*(0.55+0.45*sin(minf(1,rpm/9000)*2.4)))
	var slope := (ground(pos.x+fwd.x,pos.z+fwd.y)-ground(pos.x-fwd.x,pos.z-fwd.y))/2
	vf += (force/260-0.0014*vf*sp-signf(vf)*9.81*(0.06 if off else 0.015)-9.81*slope/sqrt(1+slope*slope))*dt
	var braking := (mu*9.81*(0.45 if off else 0.8) if brk and vf > 0.5 else 0.0)+(mu*3.9 if rear else 0.0)
	if braking > 0: vf = move_toward(vf,0,braking*dt)
	if brk and vf <= 0.5: vf = move_toward(vf,-3,4*dt)
	if not gas and absf(vf) < 0.3: vf = 0
	var slide := rear and sp > 6
	if slide: yaw += steer*dt*1.3; vs += steer*sp*dt*0.5
	vs = move_toward(vs,0,mu*9.81*(0.35 if slide else 1.0)*dt)
	var want := 1.35 if fallen else steer*minf(atan(mu),0.65)*smoothstep(1.0,12.0,sp)
	lean += (want-lean)*minf(1,dt*3.5)
	var low := vf*tan(steer*0.5)/1.4; var high := 9.81*tan(lean)/maxf(sp,4)*signf(vf)
	if on: yaw += lerpf(low,high,smoothstep(3.0,10.0,sp))*dt
	var up: bool = gas and hud.held("angkat") and sp > 1 and sp < 28
	var stop := brk and sp > 14 and not off and not wet
	pw += ((5.0 if up and pit < 0.55 else 1.6 if up else 0.0)+(-3.2*cos(pit+0.5) if pit > 0.01 else 0.0)+(-2.2 if stop else 0.0)+(3.0 if pit < -0.01 else 0.0)-pw*2.5)*dt
	pit = maxf(-0.45,pit+pw*dt)
	if not up and not stop and absf(pit) < 0.03 and absf(pw) < 0.6: pit = 0; pw = 0
	vel = Vector2(sin(yaw),cos(yaw))*vf+Vector2(cos(yaw),-sin(yaw))*vs
	var n := Vector2(pos.x,pos.z)+vel*dt
	var cell := Vector2i(floori(n.x/4),floori(n.y/4))
	var hit := n.length() > 1150 or (depth_at(n.x,n.y) > 1.1 and depth_at(n.x,n.y) > depth_at(pos.x,pos.z)) or (trees.has(cell) and n.distance_to(trees[cell]) < 1.0) or (solid(n) and not solid(Vector2(pos.x,pos.z)))
	if (hit and sp > 18) or pit > 1.15:
		fallen = true; foot = true; pit = 0; pw = 0; pyaw = yaw
		ppos = pos+Vector3(sin(yaw),0,cos(yaw))*(-3.0 if hit else 3.0); vel *= 0.2
	if hit: vel *= -0.2
	else: pos.x = n.x; pos.z = n.y
	var wet_d := water_level(pos.x,pos.z)-pos.y
	if wet_d > 0.1: vel *= exp(-dt*(0.6+wet_d*2.0))
	splash_at(Vector3(pos.x,pos.y+wet_d,pos.z),wet_d > 0.1 and vel.length() > 1.5 and not foot)
	var g := ground(pos.x,pos.z); var old := pos.y
	vy -= 9.81*dt; pos.y += vy*dt
	if pos.y <= g:
		vy = clampf((g-old)/dt,-12,12); pos.y = g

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
