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


func _shot(name: String, wait := 0.8) -> void:
	await get_tree().create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _run() -> void:
	Save.data.seen["darkrake"] = true
	var t := Time.get_ticks_msec()
	var none := []
	for id in DB.ids_where(func(_m): return true, true):
		if MonsterSources.lines(id).is_empty():
			none.append(id)
	print("PROBE sources built in %d ms; %d with none: %s" % [Time.get_ticks_msec() - t, none.size(), none])
	for id in ["firepaw", "darkrake", "voidina", "caocao", "talmag", "fire_kong", "luxhopper", "ruburak"]:
		print("PROBE %s: %s" % [id, MonsterSources.lines(id)])
	main.go("book", {})
	await _shot("grid")
	main.current._toggle_star(6)
	await _shot("grid_6star")
	main.current._search = "747"
	main.current._refresh()
	await _shot("grid_search")
	main.current._show_detail("darkrake")
	await _shot("detail_seen")
	main.go("book", {})
	main.current._show_detail("caocao")
	await _shot("detail_hidden")
	get_tree().quit()
