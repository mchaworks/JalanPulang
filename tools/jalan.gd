extends SceneTree
# godot --headless -s tools/jalan.gd : tulis ulang tools/jalan.txt (dipakai tools/erosi.py).
# Jalankan setiap kali jalan cabang berubah, lalu jalankan erosi.py.
func _init() -> void:
	var t = load("res://scripts/world.gd").new()
	t.build_branches()
	var f := FileAccess.open("res://tools/jalan.txt", FileAccess.WRITE)
	var seen := {}
	for key in t.join_grid:
		for s in t.join_grid[key]:
			if not seen.has(s):
				seen[s] = true
				f.store_line("%f,%f,%f,%f" % [s[0].x,s[0].y,s[1].x,s[1].y])
	f.close()
	quit()
