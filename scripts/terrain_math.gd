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

func river_dist(x: float, z: float) -> float:  # jarak menyamping dari garis sungai
	return absf(wrapf(atan2(z,x)-RIVER_A,-PI,PI))*Vector2(x,z).length()
func on_river(x: float, z: float) -> bool:
	return river_dist(x,z) < 22 and absf(Vector2(x,z).length()-rr(atan2(z,x))) < 95

func add_site(a: float, off: float, kind: String, idx: int) -> void:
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
		if (Vector2(cos(a),sin(a))*(rr(a)+off)).distance_to(LAKE) < 75: continue
		add_site(a,off,"house",i)
	add_site(SPBU_A,14.0,"spbu",0)
	var spots := [[0.6,60.0],[1.7,-80.0],[3.6,90.0],[5.1,-70.0]]
	for i in spots.size(): add_site(spots[i][0],spots[i][1],"spot",i)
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

func road_dist(x: float, z: float) -> float: return absf(Vector2(x,z).length()-rr(atan2(z,x)))

func forest(x: float, z: float) -> bool: return (x < -40 and z < 0) or noise(x/90+7,z/90) > 0.72

func hgt(x: float, z: float) -> float:
	var r := Vector2(x,z).length(); var a := atan2(z,x)
	var h := noise(x/130,z/130)*30+noise(x/23,z/23)*3-4+smoothstep(950.0,1250.0,r)*(60+noise(x/110,z/110)*150)
	h = lerpf(ry(a),h,smoothstep(14.0,55.0,absf(r-rr(a))))
	var bank := maxf(smoothstep(10.0,22.0,river_dist(x,z)),smoothstep(60.0,95.0,absf(r-rr(a))))
	h = lerpf(ry(a)-5.0,h,bank)
	return lerpf(-4.0,h,smoothstep(38.0,70.0,Vector2(x,z).distance_to(LAKE)))

func ground(x: float, z: float) -> float:
	return ry(atan2(z,x))+0.14 if road_dist(x,z) < 6 else hgt(x,z)
