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


func _shot(name: String) -> void:
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, name])


func _run() -> void:
	Save.data.gems = 500
	Save.data.gold = 5000000
	var m: Dictionary = Save.data.monsters[0]
	Save.unlock_third_slot(int(m.uid))
	var a := Save.add_stone({"type": "destruction", "rank": 5, "variant": 2})
	var b := Save.add_stone({"type": "thunder", "rank": 5, "variant": 1})
	var c := Save.add_stone({"type": "blessed", "rank": 4, "variant": 2})
	Save.add_stone({"type": "spirit", "rank": 4, "variant": 1})
	Save.add_stone({"type": "windfury", "rank": 6, "variant": 2})
	Save.equip_stone(int(m.uid), 0, int(a.uid))
	main.go("stones", {"uid": int(m.uid)})
	await _shot("one_stone")
	main.current._slot = 1
	for st in Save.stone_stacks(Save.free_stones()):
		if String(st.key).begins_with("spirit"):
			main.current._pick = String(st.key)
	main.current._refresh_equip()
	await _shot("pick_spirit")
	Save.equip_stone(int(m.uid), 1, int(b.uid))
	Save.equip_stone(int(m.uid), 2, int(c.uid))
	main.current._pick = ""
	main.current._slot = 0
	main.current._refresh_equip()
	await _shot("three_stones")
	var d := Save.add_stone({"type": "time", "rank": 5, "variant": 1})
	main.current._slot = 2
	main.current._pick = Save.stone_stacks([d])[0].key
	main.current._refresh_equip()
	await _shot("five_effects")
	get_tree().quit()
