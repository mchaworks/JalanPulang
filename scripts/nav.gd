extends RefCounted
# Graf rute dari topologi jalan: simpul hanya disambung bila jalannya memang bertemu
# (berpotongan, atau ujung satu jalan menempel di jalan lain).

var pts := PackedVector2Array()
var adj: Array = []        # [simpul] -> daftar tetangga
var segs: Array = []       # [simpul a, simpul b]
var grid := {}             # petak 32 m -> indeks ruas

func build(paths: Array) -> void:
	var raw: Array = []  # [jalan, a, b]
	var cells := {}
	for id in paths.size():
		var p: PackedVector2Array = paths[id]
		for i in p.size()-1:
			var n := raw.size()
			raw.append([id,p[i],p[i+1]])
			for c in _cells(p[i],p[i+1],12.0):
				if not cells.has(c): cells[c] = []
				cells[c].append(n)
	var cuts := {}  # ruas -> [[t, titik]]
	var cut := func(n: int, p: Vector2) -> void:
		var a: Vector2 = raw[n][1]; var b: Vector2 = raw[n][2]
		if not cuts.has(n): cuts[n] = []
		cuts[n].append([a.distance_to(p)/maxf(0.001,a.distance_to(b)),p])
	var links: Array = []
	var done := {}
	for list in cells.values():
		for i in list:
			for j in list:
				if j <= i or raw[i][0] == raw[j][0] or done.has(Vector2i(i,j)): continue
				done[Vector2i(i,j)] = true
				var x = Geometry2D.segment_intersects_segment(raw[i][1],raw[i][2],raw[j][1],raw[j][2])
				if x != null: cut.call(i,x); cut.call(j,x)
	for id in paths.size():
		var p: PackedVector2Array = paths[id]
		if p[0].distance_to(p[p.size()-1]) < 0.5: continue  # jalan melingkar
		for end in [p[0],p[p.size()-1]]:
			var best := -1; var near := 9.0; var at := Vector2.ZERO
			for n in cells.get(Vector2i(floori(end.x/32),floori(end.y/32)),[]):
				if raw[n][0] == id: continue
				var q := Geometry2D.get_closest_point_to_segment(end,raw[n][1],raw[n][2])
				if q.distance_to(end) < near: near = q.distance_to(end); best = n; at = q
			if best >= 0:
				cut.call(best,at); links.append([end,at])
	var ids := {}
	var node := func(p: Vector2) -> int:
		var key := Vector2i(roundi(p.x*4),roundi(p.y*4))
		if not ids.has(key):
			ids[key] = pts.size(); pts.append(p); adj.append([])
		return ids[key]
	var join := func(a: int, b: int) -> void:
		if a == b or b in adj[a]: return
		adj[a].append(b); adj[b].append(a)
		var n := segs.size(); segs.append([a,b])
		for c in _cells(pts[a],pts[b],1.0):
			if not grid.has(c): grid[c] = []
			grid[c].append(n)
	for n in raw.size():
		var line: Array = cuts.get(n,[])
		line.sort_custom(func(x, y): return x[0] < y[0])
		var last: int = node.call(raw[n][1])
		for c in line:
			var next: int = node.call(c[1]); join.call(last,next); last = next
		join.call(last,node.call(raw[n][2]))
	for l in links: join.call(node.call(l[0]),node.call(l[1]))

func _cells(a: Vector2, b: Vector2, margin: float) -> Array:
	var out := []
	var lo := a.min(b)-Vector2.ONE*margin; var hi := a.max(b)+Vector2.ONE*margin
	for x in range(floori(lo.x/32),floori(hi.x/32)+1):
		for y in range(floori(lo.y/32),floori(hi.y/32)+1): out.append(Vector2i(x,y))
	return out

# titik jalan terdekat: [indeks ruas, titik]
func snap(p: Vector2) -> Array:
	var c := Vector2i(floori(p.x/32),floori(p.y/32))
	var best := -1; var near := INF; var at := p
	for r in range(1,100):
		for x in range(-r,r+1):
			for y in range(-r,r+1):
				if r > 1 and maxi(absi(x),absi(y)) != r: continue
				for n in grid.get(c+Vector2i(x,y),[]):
					var q := Geometry2D.get_closest_point_to_segment(p,pts[segs[n][0]],pts[segs[n][1]])
					if q.distance_to(p) < near: near = q.distance_to(p); best = n; at = q
		if best >= 0 and near < r*32.0: break
	return [best,at]

# Dijkstra dengan antrean biner; hasil: titik-titik rute di atas jalan
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var s := snap(from); var g := snap(to)
	if s[0] < 0 or g[0] < 0: return PackedVector2Array()
	if s[0] == g[0]: return PackedVector2Array([s[1],g[1]])
	var dist := {}; var prev := {}; var heap: Array = []
	for n in segs[s[0]]:
		dist[n] = s[1].distance_to(pts[n]); _push(heap,[dist[n],n])
	var goal: Array = segs[g[0]]; var best := INF; var tail := -1
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var d: float = top[0]; var n: int = top[1]
		if d >= best: break
		if d > dist[n]: continue
		if n in goal and d+pts[n].distance_to(g[1]) < best: best = d+pts[n].distance_to(g[1]); tail = n
		for m in adj[n]:
			var nd: float = d+pts[n].distance_to(pts[m])
			if nd < dist.get(m,INF):
				dist[m] = nd; prev[m] = n; _push(heap,[nd,m])
	if tail < 0: return PackedVector2Array()
	var out := PackedVector2Array([g[1]])
	while true:
		out.append(pts[tail])
		if not prev.has(tail): break
		tail = prev[tail]
	out.append(s[1]); out.reverse()
	return out

func _push(h: Array, v: Array) -> void:
	h.append(v)
	var i := h.size()-1
	while i > 0 and h[(i-1)/2][0] > v[0]:
		h[i] = h[(i-1)/2]; i = (i-1)/2
	h[i] = v

func _pop(h: Array) -> Array:
	var top: Array = h[0]; var v: Array = h.pop_back()
	var i := 0
	while i*2+1 < h.size():
		var c := i*2+1
		if c+1 < h.size() and h[c+1][0] < h[c][0]: c += 1
		if h[c][0] >= v[0]: break
		h[i] = h[c]; i = c
	if not h.is_empty(): h[i] = v
	return top

static func length(line: PackedVector2Array) -> float:
	var d := 0.0
	for i in line.size()-1: d += line[i].distance_to(line[i+1])
	return d

# titik di jarak d sepanjang rute
static func along(line: PackedVector2Array, d: float) -> Vector2:
	for i in line.size()-1:
		var l := line[i].distance_to(line[i+1])
		if d <= l: return line[i].lerp(line[i+1],d/maxf(l,0.001))
		d -= l
	return line[line.size()-1]

# belokan pertama di pertigaan: [jarak, "kiri"/"kanan"] atau [] bila lurus terus
func next_turn(line: PackedVector2Array) -> Array:
	var d := 0.0
	for i in range(1,line.size()-1):
		d += line[i-1].distance_to(line[i])
		var s := snap(line[i])
		if s[0] < 0 or not segs[s[0]].any(func(n): return pts[n].distance_to(line[i]) < 1.0 and adj[n].size() > 2): continue
		var a := line[i]-along(line,maxf(0.0,d-18.0)); var b := along(line,d+18.0)-line[i]
		if a.length() < 6.0 or b.length() < 6.0: continue
		var turn := a.angle_to(b)
		if absf(turn) > 0.6: return [d,"kanan" if turn > 0 else "kiri"]
	return []
