extends "res://scripts/game_state.gd"

func hash2(a: float, b: float) -> float:
	var v := sin(a*127.1+b*311.7)*43758.5453
	return v-floorf(v)

func noise(x: float, z: float) -> float:
	var i := floorf(x); var j := floorf(z)
	var u := smoothstep(0.0,1.0,x-i); var v := smoothstep(0.0,1.0,z-j)
	return lerpf(lerpf(hash2(i,j),hash2(i+1,j),u),lerpf(hash2(i,j+1),hash2(i+1,j+1),u),v)

func rr(a: float) -> float: return 600.0+140.0*sin(3*a)+60.0*sin(5*a)

func ry(a: float) -> float: return 4.0*sin(2*a)+3.0

const RIVER_A := 2.2
const SPBU_A := 1.0
var site_list := []; var site_grid := {}

const SPOKES := [0.45,1.75,3.45,5.15]  # jalan penghubung ke lingkar luar
# [sudut, setengah jumlah kolom rumah]; 4 = kota, 2 = desa
const VILLAGES := [[0.15,2],[0.95,4],[1.5,2],[2.75,2],[3.15,2],[3.9,4],[4.55,2],[5.65,4]]

func r2(a: float) -> float: return 920.0+40.0*sin(4*a+1.0)

func lake_d(p: Vector2) -> float:  # danau memanjang
	var q := p-LAKE
	return Vector2(q.x/2.2,q.y/3.6).length()

func on_spoke(a: float, r: float, w: float) -> bool:
	for s in SPOKES:
		if absf(wrapf(a-s,-PI,PI))*r < w: return true
	return false

func river_dist(x: float, z: float) -> float:  # jarak menyamping dari garis sungai
	return absf(wrapf(atan2(z,x)-RIVER_A,-PI,PI))*Vector2(x,z).length()
func on_river(x: float, z: float) -> bool:
	return river_dist(x,z) < 22 and absf(Vector2(x,z).length()-rr(atan2(z,x))) < 95

func add_site(a: float, off: float, kind: String, idx: int) -> void:
	if (kind == "house" or kind == "pole") and off > 0 and on_spoke(a,rr(a)+off,9.0): return
	var p := Vector2(cos(a),sin(a))*(rr(a)+off)
	var q := Vector2(cos(a+0.01),sin(a+0.01))*(rr(a+0.01)+off)
	var s := {"p":p,"h":atan2(q.x-p.x,q.y-p.y),"a":a,"off":off,"kind":kind,"i":idx}
	site_list.append(s)
	var c := Vector2i(floori(p.x/16),floori(p.y/16))
	if not site_grid.has(c): site_grid[c] = []
	site_grid[c].append(s)

func sites() -> Array:
	if not site_list.is_empty(): return site_list
	for i in 120:
		var a := i*TAU/120.0
		if absf(wrapf(a-RIVER_A,-PI,PI))*rr(a) > 24: add_site(a,7.5,"pole",i)
	for i in 36:
		var a := 0.03+i*TAU/36.0
		var off := -9.0 if i%2 == 0 else 9.0
		if absf(wrapf(a-RIVER_A,-PI,PI))*rr(a) < 60 or absf(wrapf(a-SPBU_A,-PI,PI))*rr(a) < 30: continue
		if lake_d((Vector2(cos(a),sin(a))*(rr(a)+off))) < 75: continue
		add_site(a,off,"house",i)
	add_site(SPBU_A,14.0,"spbu",0)
	var spots := [[0.6,60.0],[1.7,-80.0],[3.6,90.0],[5.1,-70.0]]
	for i in spots.size(): add_site(spots[i][0],spots[i][1],"spot",i)
	var n := 200
	for v in VILLAGES:
		var mid: float = v[0]
		var half: int = v[1]
		add_site(mid,r2(mid)+14.0-rr(mid),"air",n)
		for k in range(-half,half+1):
			if k == 0: continue
			var a := mid+k*9.0/r2(mid)
			for side in [-21.0,-11.0,11.0,21.0]:
				if half < 4 and absf(side) > 15: continue
				n += 1
				add_site(a,r2(a)+side-rr(a),"house",n)
				site_list[-1]["side"] = side
	return site_list

func near_sites(x: float, z: float) -> Array:
	sites()
	var out := []; var c := Vector2i(floori(x/16),floori(z/16))
	for i in range(-1,2):
		for j in range(-1,2):
			out.append_array(site_grid.get(c+Vector2i(i,j),[]))
	return out

func local_of(s: Dictionary, p: Vector2) -> Vector2:
	var d: Vector2 = p-s["p"]; var h: float = s["h"]
	return Vector2(d.x*cos(h)-d.y*sin(h),d.x*sin(h)+d.y*cos(h))

func reserved(x: float, z: float, margin: float) -> bool:  # area tanpa pohon/rumput
	if on_river(x,z): return true
	for s in near_sites(x,z):
		var r: float = 0.0 if s["kind"] == "pole" else 9.0 if s["kind"] == "spbu" else 3.5
		if r > 0 and s["p"].distance_to(Vector2(x,z)) < r+margin: return true
	return false

func solid(p: Vector2) -> bool:
	if at_sea(p.x,p.y,92.0): return true
	var edge := absf(p.length()-rr(p.angle()))
	if river_dist(p.x,p.y) < 22 and edge > 5.2 and edge < 8: return true  # pagar jembatan
	for s in near_sites(p.x,p.y):
		var l := local_of(s,p)
		if s["kind"] == "pole":
			if l.length() < 0.45: return true
		elif s["kind"] == "house":
			if absf(l.x) < 2.0 and absf(l.y) < 2.7: return true
		elif s["kind"] == "spbu":  # tiang kanopi dan pompa SPBU
			if absf(absf(l.x)-3.0) < 0.5 and absf(absf(l.y)-4.0) < 0.5: return true
			if absf(l.x) < 0.6 and absf(absf(l.y)-2.0) < 0.7: return true
	return false

const SEA_A := 5.15  # arah pantai
const SEA_Y := -14.0
const LAKE_ROAD := 82.0
const LINK_A := Vector2(10.4,90.0)  # jalan lurus dari tepi danau ke jalan utama
const LINK_B := Vector2(600,0)

func lake_point(t: float, d: float) -> Vector2:
	return LAKE+Vector2(cos(t)*d*2.2,sin(t)*d*3.6)

func coast(x: float, z: float) -> float:
	return 1.0-smoothstep(0.35,0.5,absf(wrapf(atan2(z,x)-SEA_A,-PI,PI)))

func at_sea(x: float, z: float, margin: float) -> bool:
	return coast(x,z) > 0.3 and Vector2(x,z).length() > r2(atan2(z,x))+margin

func road_info(x: float, z: float) -> Vector2:  # x = jarak ke jalan terdekat, y = tinggi jalan itu
	var p := Vector2(x,z); var r := p.length(); var a := atan2(z,x)
	var inner := rr(a); var outer := r2(a)
	var d := minf(absf(r-inner),absf(r-outer))
	if r > inner and r < outer:
		for s in SPOKES: d = minf(d,absf(wrapf(a-s,-PI,PI))*r)
	var h := ry(a)
	var dl := absf(lake_d(p)-LAKE_ROAD)*2.4
	if dl < d: d = dl; h = 1.2
	var c := Geometry2D.get_closest_point_to_segment(p,LINK_A,LINK_B)
	var ds := p.distance_to(c)
	if ds < d:
		d = ds; h = lerpf(1.2,ry(0.0),clampf((c.x-LINK_A.x)/(LINK_B.x-LINK_A.x),0.0,1.0))
	return Vector2(d,h)

func road_dist(x: float, z: float) -> float: return road_info(x,z).x

func forest(x: float, z: float) -> bool: return (x < -40 and z < 0) or noise(x/90+7,z/90) > 0.72

func hgt(x: float, z: float) -> float:
	var r := Vector2(x,z).length(); var a := atan2(z,x)
	var h := noise(x/130,z/130)*30+noise(x/23,z/23)*3-4+pow(noise(x/260+3,z/260),2.0)*60+smoothstep(1040.0,1330.0,r)*(90+noise(x/110,z/110)*240)
	var road := road_info(x,z)
	h = lerpf(road.y,h,smoothstep(14.0,55.0,road.x))
	var bank := maxf(smoothstep(10.0,22.0,river_dist(x,z)),smoothstep(60.0,95.0,absf(r-rr(a))))
	h = lerpf(ry(a)-5.0,h,bank)
	h = lerpf(-4.0,h,smoothstep(38.0,70.0,lake_d(Vector2(x,z))))
	var sea := coast(x,z)
	if sea > 0.0:  # tebing turun ke pantai, lalu dasar laut
		var edge := r-r2(a)
		h = lerpf(h,SEA_Y+1.3,smoothstep(10.0,48.0,edge)*sea)
		h = lerpf(h,SEA_Y-6.0,smoothstep(85.0,120.0,edge)*sea)
	return h

func ground(x: float, z: float) -> float:
	var road := road_info(x,z)
	return road.y+0.14 if road.x < 6 else hgt(x,z)
