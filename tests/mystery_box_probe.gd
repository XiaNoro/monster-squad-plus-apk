extends Node

var main: Node
var out := ""


func _ready() -> void:
	main = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--probe-out="):
			out = a.trim_prefix("--probe-out=")
	DirAccess.make_dir_recursive_absolute(out)
	_run.call_deferred()


func _shot(name: String, wait := 0.6) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _run() -> void:
	Save.data.erase("mystery_box")
	Save.data.gold = 1000000
	main.go("cubes", {})
	var scr: Node = main.current
	scr._show_tab("hot")
	var st: Dictionary = scr._box_state()
	var stars := {}
	for id in st.prizes:
		var s := int(DB.monster(id).stars)
		stars[s] = int(stars.get(s, 0)) + 1
	print("PROBE pool6 %d: %s" % [scr._pools[6].size(), scr._pools[6]])
	print("PROBE banner %s featured %s" % [st.banner, st.featured])
	print("PROBE banner stars %s" % [Array(st.banner).map(func(id): return int(DB.monster(id).stars))])
	print("PROBE prizes by stars %s total %d, fives %s" % [stars, Array(st.prizes).size(), st.ids])
	var costs := []
	for i in 4:
		costs.append(scr._reset_cost())
		scr._reset_box()
	var st2: Dictionary = scr._box_state()
	print("PROBE reset costs %s, featured now %s in banner %s, banner same %s" % [costs, st2.featured, Array(st2.banner).has(st2.featured), st2.banner == st.banner])
	for c in scr.get_children():
		if c is Control and (c as Control).z_index >= 80:
			c.queue_free()
	await _shot("hot", 1.5)
	get_tree().quit()
