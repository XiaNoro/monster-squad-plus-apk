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


func _run() -> void:
	print("PROBE owned %d seen %d" % [Save.data.owned.size(), Save.data.seen.size()])
	Save.data["dev_index_hidden"] = true
	main.go("book", {})
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/hidden.png")
	main.current._show_detail("firepaw")
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/hidden_detail.png")
	Save.data["dev_index_hidden"] = false
	print("PROBE after toggle off owned %d" % Save.data.owned.size())
	get_tree().quit()
