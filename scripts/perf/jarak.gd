extends RefCounted
# Benda kecil tidak digambar bila sudah tinggal beberapa piksel (hemat draw call).
# Tidak menghapus apa pun: benda muncul lagi begitu didekati.
static func pasang(root: Node) -> int:
	var n := 0
	for c in root.get_children():
		n += pasang(c)
	var o := root as MeshInstance3D
	# yang sudah punya aturan jarak atau masuk grup diatur skrip lain
	if o == null or o.mesh == null or o.visibility_range_end > 0.0 or o.visibility_range_begin > 0.0 or not o.get_groups().is_empty():
		return n
	var besar := (o.global_transform*o.get_aabb()).get_longest_axis_size()
	if besar <= 6.0:
		o.visibility_range_end = maxf(200.0,besar*400.0)
		o.visibility_range_end_margin = 12.0
		n += 1
	return n
