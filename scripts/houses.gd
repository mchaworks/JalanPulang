extends "res://scripts/scenery.gd"
# Phase B: lima siluet rumah. Semua muat di tapak 3.5 x 5 supaya collision di solid() tetap pas.
# 0 pelana, 1 limasan, 2 panggung, 3 sayap samping, 4 dua lantai

var hips: Array = []

func hip_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	var a := Vector3(-0.5,-0.5,-0.5); var b := Vector3(0.5,-0.5,-0.5); var c := Vector3(0.5,-0.5,0.5); var d := Vector3(-0.5,-0.5,0.5)
	var r := Vector3(0,0.5,-0.22); var s := Vector3(0,0.5,0.22)
	for v in [a,r,b, b,r,s, b,s,c, c,s,d, d,s,r, d,r,a]: st.add_vertex(v)
	st.generate_normals()
	return st.commit()

# pondasi turun sampai titik tanah terendah, supaya rumah tidak melayang di lereng
func plinth(boxes: Array, p: Vector3, h: float, front: float) -> void:
	var low := p.y
	for x in [-1.9,front*3.2]:
		for z in [-2.7,2.7]:
			var w := p+Basis(Vector3.UP,h)*Vector3(x,0,z)
			low = minf(low,hgt(w.x,w.z))
	var d := p.y-low+0.2
	part(boxes,p,h,Vector3(front*0.7,-d*0.5+0.02,0),Vector3(5.1,d,5.2),"77736b")

func house(boxes: Array, roofs: Array, lamps: Array, p: Vector3, h: float, front: float, i: int) -> void:
	var t := int(hash2(i,31)*5.0)%5
	var mat_id := int(hash2(i,32)*4.0)%4  # plester, papan, bata, bambu
	var wall: String = [["d8cdb4","a9bdb0","c9a39a","b7c4d4"],["8a6440","a0784c","6f5238","957050"],["a85a3e","b46a48","9c5038","bd7650"],["c2a366","b39558","cfb176","a88a50"]][mat_id][int(hash2(i,33)*4.0)%4]
	var roof: String = ["8a3f2c","985642","7a4436","8c8f8c","5c5f63","4f6f78"][int(hash2(i,34)*6.0)%6]
	var q := func(o: Vector3, s: Vector3, c: String): part(fine,p,h,o,s,c)
	var base: float = 0.9 if t == 2 else 0.0
	var high: float = 4.6 if t == 4 else 2.5 if t == 2 else 2.8
	var long: float = 3.4 if t == 3 else 5.0
	var cz: float = -0.8 if t == 3 else 0.0
	var top := base+high
	plinth(boxes,p,h,front)
	part(boxes,p,h,Vector3(0,base+high*0.5,cz),Vector3(3.5,high,long),wall)
	var rise: float = 1.8 if t == 1 else 1.3
	part(hips if t == 1 or (t == 4 and i%2 == 0) else roofs,p,h,Vector3(0,top+rise*0.5,cz),Vector3(4.6,rise,long+0.8),roof)
	if t == 3:  # sayap lebih rendah
		part(boxes,p,h,Vector3(-front*0.25,1.1,1.7),Vector3(3.0,2.2,1.6),wall)
		part(hips,p,h,Vector3(-front*0.25,2.6,1.7),Vector3(3.7,0.8,2.2),roof)
	if t == 2:  # kolong, tiang, tangga
		for x in [-1.6,1.6]:
			for z in [-2.3,0.0,2.3]: q.call(Vector3(x,0.45,z),Vector3(0.2,0.9,0.2),"4a3320")
		for k in 4: q.call(Vector3(front*(3.3-k*0.28),0.12+k*0.22,0),Vector3(0.32,0.1,1.1),"6b4a2f")
	# tekstur dinding
	for x in [-1.76,1.76]:
		if mat_id == 1 or mat_id == 3:
			var gap: float = 0.55 if mat_id == 1 else 0.28
			for n in int(long/gap): q.call(Vector3(x,base+high*0.5,cz-long*0.5+gap*(n+0.5)),Vector3(0.02,high,0.03),"5b4028")
		elif mat_id == 2:
			for n in int(high/0.35): q.call(Vector3(x,base+0.2+n*0.35,cz),Vector3(0.02,0.03,long),"d8c8b0")
	# jendela: jumlah dan letak berbeda, di tiap lantai
	var layout: Array = [[-1.2,1.2],[-1.5,-0.7,1.3],[-1.35]][int(hash2(i,35)*3.0)%3]
	for floor_ in (2 if t == 4 else 1):
		for z in layout:
			for x in [-1.79,1.79]:
				var wy: float = base+1.45+floor_*2.0
				q.call(Vector3(x,wy,cz+z*long/5.0),Vector3(0.06,0.95,0.8),"efe6d0")
				part(lamps,p,h,Vector3(x*1.015,wy,cz+z*long/5.0),Vector3(0.05,0.78,0.64),"ffd27a")
				q.call(Vector3(x*1.03,wy,cz+z*long/5.0),Vector3(0.03,0.8,0.05),"5b3b25")
	var door_z: float = [0.0,0.45,-0.2][int(hash2(i,36)*3.0)%3]
	if layout.size() == 1: door_z = 0.7
	q.call(Vector3(front*1.8,base+0.9,door_z),Vector3(0.1,1.8,0.8),["5b3b25","3f6f68","7a2f28"][i%3])
	# teras: 0 penuh, 1 setengah, 2 kanopi kecil tanpa tiang
	var porch := int(hash2(i,37)*3.0)%3
	if t == 2: porch = 0
	var wide: float = [5.0,2.6,1.6][porch]
	var pz: float = 0.0 if porch == 0 else door_z
	q.call(Vector3(front*2.45,base+2.3,pz),Vector3(1.5 if porch < 2 else 0.8,0.1,wide),roof)
	if porch < 2:
		q.call(Vector3(front*2.45,base+0.06,pz),Vector3(1.5,0.14,wide),"8a7a68")
		for z in [-wide*0.48,wide*0.48]:
			q.call(Vector3(front*3.1,(base+2.3)*0.5,pz+z),Vector3(0.11,base+2.3,0.11),"6b4a2f")
	part(lamps,p,h,Vector3(front*2.0,base+2.05,door_z),Vector3(0.18,0.2,0.18),"ffb050")
	# tanda dihuni
	if i%3 == 1:
		for z in [-1.9,1.9]:
			q.call(Vector3(front*2.6,0.2,z),Vector3(0.3,0.35,0.3),"b5603a")
			q.call(Vector3(front*2.6,0.55,z),Vector3(0.45,0.4,0.45),"4f8a3a")
	elif i%2 == 0:  # jemuran
		q.call(Vector3(0,1.6,3.3),Vector3(3.0,0.03,0.03),"333333")
		for x in [-1.5,1.5]: q.call(Vector3(x,0.8,3.3),Vector3(0.07,1.6,0.07),"6b4a2f")
		for k in 4: q.call(Vector3(-1.1+k*0.72,1.25,3.3),Vector3(0.5,0.65,0.04),["c94f4f","e8e2d0","4f6fa8","d9a53f"][k])

# warung 1: kedai bambu terbuka; 2: toko tertutup dengan ruang makan beratap di samping
func warung(boxes: Array, lamps: Array, p: Vector3, h: float, front: float, i: int, style: int) -> void:
	var q := func(o: Vector3, s: Vector3, c: String): part(fine,p,h,o,s,c)
	q.call(Vector3(0,0.08,0),Vector3(3.8,0.2,5.2),"8a7a68")
	var open_len: float = 5.0 if style == 1 else 2.4
	var open_z: float = 0.0 if style == 1 else 1.3
	for x in [-1.65,1.65]:
		for z in [-open_len*0.5,open_len*0.5]: q.call(Vector3(x,1.35,open_z+z),Vector3(0.14,2.7,0.14),"a88a50")
	if style == 1:
		part(boxes,p,h,Vector3(-front*1.65,0.9,0),Vector3(0.15,1.8,5),"b39558")
		for n in 17: q.call(Vector3(-front*1.56,0.9,-2.4+n*0.3),Vector3(0.03,1.8,0.04),"7a6238")
		part(hips,p,h,Vector3(0,3.45,0),Vector3(4.8,1.5,6.2),"6f5a3a")
	else:
		part(boxes,p,h,Vector3(0,1.4,-1.25),Vector3(3.5,2.8,2.5),"a9bdb0")
		part(hips,p,h,Vector3(0,3.4,-1.25),Vector3(4.4,1.2,3.3),"8a3f2c")
		q.call(Vector3(0,2.75,1.3),Vector3(3.9,0.12,2.8),"2f5c8a")
		part(lamps,p,h,Vector3(front*1.77,1.4,-1.25),Vector3(0.05,1.0,1.5),"ffd27a")
	q.call(Vector3(front*1.6,0.65,open_z),Vector3(0.45,0.95,open_len*0.75),"8a6038")  # meja saji
	for n in int(open_len*2): q.call(Vector3(front*1.6,1.27,open_z-open_len*0.33+n*0.34),Vector3(0.2,0.3,0.2),["d9433a","f0b429","5aa05a"][(n+i)%3])
	for z in [-0.6,0.6]:  # bangku di depan meja
		q.call(Vector3(front*2.35,0.45,open_z+z),Vector3(0.35,0.08,0.9),"6b4a2f")
		q.call(Vector3(front*2.35,0.22,open_z+z),Vector3(0.12,0.45,0.6),"4a3320")
	part(lamps,p,h,Vector3(0,2.45,open_z),Vector3(0.3,0.25,0.3),"ffb050")
