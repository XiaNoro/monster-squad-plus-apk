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


func _clear_popups() -> void:
	for c in main.current.get_children():
		if c is ColorRect and c.z_index >= 50:
			c.queue_free()
	await get_tree().process_frame


func _run() -> void:
	Save.data.tower_floor = 330
	main.go("tower", {})
	await _shot("tier7")
	main.current._show_tiers()
	await _shot("tiers_list")
	await _clear_popups()
	main.current._pick_tier(6)
	main.current.floor_sel = 296
	main.current._refresh_info()
	main.current._show_tip_popup()
	await _shot("tip_three_traits")
	for fl in [75, 150, 225, 300, 400]:
		main.current._pick_tier(SkyTower.tier_of(fl))
		main.current.floor_sel = fl
		main.current._refresh_info()
		await _shot("heat_%d" % fl)
	Mail.send("Sky Tower", {"pick": ["park_ilpyo", "yu_mira", "jin_mori", "han_daewi"]}, "Tier IV · Floor 50 cleared! Choose one monster.", true)
	main.go("hub", {})
	await get_tree().create_timer(0.5).timeout
	MailBox._choose(main.current, Layout.load_into(Control.new(), "R_d_message"), Mail.inbox()[0])
	await _shot("mail_pick")
	get_tree().quit()
