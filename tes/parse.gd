extends SceneTree
func _init():
  var c = "game_state terrain_math world "
  c += "flora controls scenery houses "
  c += "ranau destinations extras warga "
  c += "story social view ui/shell "
  c += "perf/perf_log settings"
  for n in c.split(" "):
    print("CEK ", n)
    load("res://scripts/%s.gd" % n)
  quit()
