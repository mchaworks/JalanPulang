extends RefCounted
# Titik tuju bantuan setir, dari semua jalan di road_net(): lingkar, penghubung, cabang, danau.

const CELL := 16.0
const REACH := 5.5  # lebih jauh dari ini dianggap sudah keluar jalan

var paths: Array = []
var grid := {}  # petak -> [[id jalan, indeks ruas]]
var current := -1  # jalan yang sedang diikuti, supaya tidak pindah-pindah di pertigaan

func build(list: Array) -> void:
	paths = list; grid.clear(); current = -1
	for id in paths.size():
		var p: PackedVector2Array = paths[id]
		for i in p.size()-1:
			var lo := p[i].min(p[i+1])-Vector2.ONE*REACH
			var hi := p[i].max(p[i+1])+Vector2.ONE*REACH
			for x in range(floori(lo.x/CELL),floori(hi.x/CELL)+1):
				for y in range(floori(lo.y/CELL),floori(hi.y/CELL)+1):
					var key := Vector2i(x,y)
					if not grid.has(key): grid[key] = []
					grid[key].append([id,i])

# titik sejauh `ahead` meter di depan mengikuti jalan; Vector2.INF bila tidak ada jalan searah
func target(at: Vector2, fwd: Vector2, ahead: float) -> Vector2:
	var best := INF; var id := -1; var seg := 0; var step := 1; var from := Vector2.ZERO
	for e in grid.get(Vector2i(floori(at.x/CELL),floori(at.y/CELL)),[]):
		var p: PackedVector2Array = paths[e[0]]
		var i: int = e[1]
		var q := Geometry2D.get_closest_point_to_segment(at,p[i],p[i+1])
		var d := at.distance_to(q)
		var align := fwd.dot((p[i+1]-p[i]).normalized())
		if d > REACH or absf(align) < 0.7: continue
		var score := d+(1.0-absf(align))*12.0-(1.5 if e[0] == current else 0.0)
		if score < best:
			best = score; id = e[0]; seg = i; from = q; step = 1 if align > 0.0 else -1
	current = id
	if id < 0: return Vector2.INF
	var line: PackedVector2Array = paths[id]
	var loop := line[0].distance_to(line[line.size()-1]) < 0.5
	var next := seg+1 if step > 0 else seg
	var left := ahead
	for n in line.size():
		var d := from.distance_to(line[next])
		if d >= left: return from.move_toward(line[next],left)
		left -= d; from = line[next]; next += step
		if next < 0 or next >= line.size():
			if not loop: break
			next = 1 if step > 0 else line.size()-2
	return from
