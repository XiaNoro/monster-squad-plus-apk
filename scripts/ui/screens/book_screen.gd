extends Screen

const TABS := {"all": "ID_btnAtt1", "fire": "ID_btnAtt2", "water": "ID_btnAtt3", "nature": "ID_btnAtt4", "normal": "ID_btnAtt5"}
const SORTS := ["All", "Owned", "Missing"]
const COLS := 7
const ROW_H := 48.0
const CHIP_H := 40.0

var lay: Layout
var _filter := "all"
var _sort := 0
var _number: Dictionary = {}
var _lv30: Dictionary = {}
var _stars: Array = []
var _search := ""
var _star_btns: Array = []


func build() -> void:
	brown_background()
	lay = Layout.load_into(self, "B_monBookPage")
	add_top_bar("2", "Index", "hub")
	for f in TABS:
		lay.on(TABS[f], _set_filter.bind(f))
	lay.on("ID_btnAlign", _next_sort)
	var hint := lay.text("ID_exText", "You will get 3~15 Gems in your Mailbox every time you get a monster to Lv. 30 for the first time!")
	UI.fit_text(hint, 18, 13, hint.get_meta("area").x)
	hint.set_deferred("size", hint.get_meta("area"))
	_number_monsters()
	_build_filter_row()
	_lv30 = Save.data.get("maxed", {}).duplicate()
	for m in Save.data.monsters:
		if int(m.level) >= DB.MAX_LEVEL:
			_lv30[String(m.id)] = true
	_set_filter("all")
	if args.has("detail"):
		_show_detail(String(args.detail))


func _number_monsters() -> void:
	for id in DB.monsters:
		_number[id] = DB.dex_number(id)


func _build_filter_row() -> void:
	var box: Control = lay.node("ID_9PATCH_5")
	var holder: Control = lay.node("ID_ID_arrayPosition")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.position = box.position + Vector2(2, 0)
	row.size = Vector2(box.size.x - 4, CHIP_H)
	box.position.y += ROW_H
	box.size.y -= ROW_H
	holder.size.y -= ROW_H
	box.get_parent().add_child(row)
	for s in range(0, 7):
		var b := Button.new()
		b.text = "All" if s == 0 else str(s)
		b.custom_minimum_size = Vector2(62 if s == 0 else 64, CHIP_H)
		b.focus_mode = FOCUS_NONE
		b.add_theme_font_size_override("font_size", 19)
		if s > 0:
			b.icon = Layout.texture("I_grade_01.png")
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 22)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			b.add_theme_constant_override("h_separation", 2)
		b.pressed.connect(_toggle_star.bind(s))
		row.add_child(b)
		_star_btns.append(b)
	var pill := PanelContainer.new()
	pill.size_flags_horizontal = SIZE_EXPAND_FILL
	pill.custom_minimum_size.y = CHIP_H
	pill.add_theme_stylebox_override("panel", _patch("9_Back_03.png", 18, 14, 6))
	row.add_child(pill)
	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 4)
	pill.add_child(inner)
	var glass := TextureRect.new()
	glass.texture = Layout.texture("K_search_01.png")
	glass.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glass.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glass.custom_minimum_size = Vector2(24, 24)
	inner.add_child(glass)
	var search := LineEdit.new()
	search.placeholder_text = "Name or No."
	search.size_flags_horizontal = SIZE_EXPAND_FILL
	search.clear_button_enabled = true
	search.add_theme_font_size_override("font_size", 19)
	search.add_theme_color_override("font_color", UI.CREAM)
	search.add_theme_color_override("font_placeholder_color", Color(1, 0.9, 0.7, 0.45))
	search.add_theme_color_override("caret_color", UI.CREAM)
	search.add_theme_color_override("clear_button_color", Color(1, 0.9, 0.7, 0.7))
	var empty := StyleBoxEmpty.new()
	for st in ["normal", "focus", "read_only"]:
		search.add_theme_stylebox_override(st, empty)
	search.text_changed.connect(func(t: String) -> void:
		_search = t.strip_edges().to_lower()
		_refresh())
	inner.add_child(search)
	_style_stars()


static func _patch(file: String, margin: float, pad_x: float, pad_y: float) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = Layout.texture(file)
	st.set_texture_margin_all(margin)
	st.content_margin_left = pad_x
	st.content_margin_right = pad_x
	st.content_margin_top = pad_y
	st.content_margin_bottom = pad_y
	return st


func _toggle_star(s: int) -> void:
	Sfx.play("click")
	if s == 0:
		_stars.clear()
	elif s in _stars:
		_stars.erase(s)
	else:
		_stars.append(s)
	_style_stars()
	_refresh()


func _style_stars() -> void:
	var on_box := StyleBoxFlat.new()
	on_box.bg_color = Color("f59a1c")
	on_box.border_color = Color("6a3208")
	on_box.set_border_width_all(3)
	on_box.border_width_bottom = 5
	on_box.set_corner_radius_all(20)
	on_box.content_margin_left = 8
	on_box.content_margin_right = 8
	var off_box := _patch("9_Back_08.png", 16, 8, 0)
	for i in _star_btns.size():
		var on: bool = _stars.is_empty() if i == 0 else i in _stars
		var b: Button = _star_btns[i]
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			b.add_theme_stylebox_override(st, on_box if on else off_box)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(c, Color.WHITE if on else UI.BROWN)
		b.add_theme_color_override("font_outline_color", Color("6a2a00") if on else Color(0, 0, 0, 0))
		b.add_theme_constant_override("outline_size", 5 if on else 0)


func _matches(id: String) -> bool:
	if _search == "":
		return true
	var q := _search.trim_prefix("no.").trim_prefix("no").trim_prefix("#").strip_edges()
	if q.is_valid_int():
		return str(int(_number[id])).begins_with(str(int(q))) or ("%03d" % int(_number[id])).begins_with(q)
	var visible: bool = Save.data.owned.has(id) or Save.data.seen.has(id)
	return visible and String(DB.monster(id).name).to_lower().contains(_search)


func _set_filter(f: String) -> void:
	_filter = f
	lay.select_tab(TABS.values(), TABS[f])
	_refresh()


func _next_sort() -> void:
	_sort = (_sort + 1) % SORTS.size()
	_refresh()


func _refresh() -> void:
	var ids := DB.ids_where(func(m): return (_filter == "all" or m.element == _filter) and (_stars.is_empty() or int(m.stars) in _stars), true)
	ids.sort_custom(func(a, b): return _number[a] < _number[b])
	var owned := 0
	for id in ids:
		if Save.data.owned.has(id):
			owned += 1
	lay.text("ID_numText", str(owned))
	lay.text("ID_maxText", "/%d" % ids.size())
	lay.text("ID_LABEL_4", SORTS[_sort]).add_theme_font_size_override("font_size", 20)
	match SORTS[_sort]:
		"Owned":
			ids = ids.filter(func(id): return Save.data.owned.has(id))
		"Missing":
			ids = ids.filter(func(id): return not Save.data.owned.has(id))
	ids = ids.filter(_matches)
	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for id in ids:
		grid.add_child(_cell(id))
	lay.list_into("ID_ID_arrayPosition", [grid])


func _cell(id: String) -> Control:
	var known: bool = Save.data.owned.has(id)
	var seen: bool = Save.data.seen.has(id)
	var box := Control.new()
	box.custom_minimum_size = Vector2(92, 92)
	box.mouse_filter = MOUSE_FILTER_STOP
	if known or seen:
		var c := UI.monster_card(id, 0, 0, Vector2(92, 92))
		c.mouse_filter = MOUSE_FILTER_IGNORE
		if not known:
			_grey(c)
		box.add_child(c)
		if _lv30.has(id):
			var badge := UI.image(Layout.texture("K_level30_01.png"), Vector2(36, 36))
			badge.size = Vector2(36, 36)
			badge.position = Vector2(56, 56)
			badge.mouse_filter = MOUSE_FILTER_IGNORE
			box.add_child(badge)
	else:
		var back := UI.image(UI.tex("betaUI00/B_monEmpty_03.png"), Vector2(92, 92))
		back.size = Vector2(92, 92)
		box.add_child(back)
	box.tooltip_text = "No.%03d  %s" % [int(_number[id]), String(DB.monster(id).name) if known or seen else "???"]
	box.gui_input.connect(_on_cell.bind(id))
	return box


static var _grey_mat: ShaderMaterial


static func _grey(c: CanvasItem) -> void:
	if _grey_mat == null:
		var sh := Shader.new()
		sh.code = "shader_type canvas_item;\nvoid fragment() {\n\tvec4 c = texture(TEXTURE, UV) * COLOR;\n\tfloat g = dot(c.rgb, vec3(0.299, 0.587, 0.114));\n\tCOLOR = vec4(mix(vec3(g), c.rgb, 0.4) * 0.62, c.a);\n}\n"
		_grey_mat = ShaderMaterial.new()
		_grey_mat.shader = sh
	c.material = _grey_mat
	for k in c.get_children():
		if k is CanvasItem:
			_grey(k)


func _on_cell(e: InputEvent, id: String) -> void:
	if UI.tapped(e):
		_show_detail(id)


func _show_detail(id: String) -> void:
	var def := DB.monster(id)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.z_index = 45
	dim.mouse_filter = MOUSE_FILTER_STOP
	add_child(dim)
	var d := Layout.load_into(dim, "B_detailPage")
	var known: bool = Save.data.owned.has(id)
	dim.gui_input.connect(_close_detail.bind(dim))
	for p in ["ID_team1", "ID_detailSkill", "ID_detailEvolution"]:
		d.node(p).mouse_filter = MOUSE_FILTER_STOP
	var field: Control = d.node("ID_IMAGE_2")
	var sh: Control = d.node("ID_leaderS")
	var tex := DB.battle_sprite(id)
	var bx := Vector2(260, 230)
	var drawn := bx
	if tex.get_width() > 0:
		drawn = tex.get_size() * minf(bx.x / tex.get_width(), bx.y / tex.get_height())
	var art: Control = UI.living(tex, drawn) if known else UI.image(tex, drawn)
	art.size = drawn
	art.position = Vector2(sh.position.x + sh.size.x / 2.0 - drawn.x / 2.0, sh.position.y + sh.size.y * 0.55 - drawn.y)
	var seen: bool = known or Save.data.seen.has(id)
	if not seen:
		art.modulate = Color(0.05, 0.05, 0.08, 0.9)
	elif not known:
		_grey(art)
	field.add_child(art)
	field.move_child(art, sh.get_index() + 1)
	var stars := int(def.stars)
	for g in 6:
		d.show("ID_detailGrade%d" % (g + 1), g < stars)
	d.set_image("ID_detailAtt", Layout.texture({"fire": "A_fire_04.png", "water": "A_water_04.png", "nature": "A_natural_04.png"}.get(def.element, "A_balance_04.png")))
	d.text("ID_detailLevel_2_1", "")
	var nm := d.text("ID_detailName", "No.%03d  %s" % [int(_number[id]), String(def.name) if seen else "???"])
	nm.position.x -= 100
	nm.size.x += 100
	d.hide_all(["ID_iconExp", "ID_exp", "ID_btnSell"])
	var st := DB.stats_at(id, 1, 0)
	var rows := [["hp", "HP", st.hp], ["ap", "ATK", st.atk], ["dp", "DEF", st.def], ["re", "REC", st.rec],
		["mana", "MP", st.mp], ["mare", "MP Regen", "%d/s" % int(BattleEngine.MP_REGEN)], ["atsp", "Speed", "1.0"], ["cr", "Critical", "5%"]]
	for r in rows:
		d.text("ID_%sLabel" % r[0], r[1]).add_theme_font_size_override("font_size", 16)
		d.text("ID_text" + String(r[0]).capitalize(), str(r[2]) if known else "???")
	d.text("ID_LABEL_5", "Skill Info")
	d.text("ID_LABEL_4", "Evolution")
	d.text("ID_LABEL_11", "Evolution")
	d.text("ID_LABEL_3", "Skill Info")
	d.text("ID_LABEL_7", "Team Effect")
	d.text("ID_LABEL_1", "Leader Skills")
	d.text("ID_LABEL_6", "Support Skill")
	d.text("ID_LABEL_10", "Materials")
	d.text("ID_LABEL_10_1", "Evolution Stages")
	d.hide_all(["ID_btnPride1", "ID_btnPrefer1", "ID_btnPride2", "ID_btnPrefer2", "ID_detailEvolution"])
	var eff := d.text("ID_ef1Text", "- ???" if not known else (("- " + String(def.passive)) if String(def.passive) != "" else "- None"))
	eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eff.add_theme_font_size_override("font_size", 16)
	var skill_ids := ["ID_leaderSkill1", "ID_leaderSkill2", "ID_leaderSkill3", "ID_leaderSkill4", "ID_leaderSkill5"]
	for k in skill_ids.size():
		var s: Dictionary = def.skills[k] if k < def.skills.size() else {}
		d.show("ID_PLock%d" % (k + 1), s.is_empty())
		if not s.is_empty() and known:
			_book_skill(d, skill_ids[k], String(s.icon), "%s (%d MP): %s" % [s.name, int(s.mp), s.description])
	var sup: Dictionary = def.support_skill
	d.show("ID_sLock1", String(sup.get("name", "")) == "")
	if String(sup.get("name", "")) != "" and known:
		_book_skill(d, "ID_surportSkill1", String(sup.icon), "%s (every %ds): %s" % [sup.name, int(sup.cooldown), sup.description])
	if not known:
		_how_to_get(d, id)
	d.on("ID_btnEvolution", _flip.bind(d, true))
	d.on("ID_btnSkill", _flip.bind(d, false))
	var chain: Array = def.get("evolution_tree", [])
	for k in 4:
		var has := k < chain.size()
		d.show("ID_lock%d" % (k + 1), not has)
		d.show("ID_step%d" % (k + 1), not has)
		if has:
			var cid := String(chain[k].monster)
			var c := UI.monster_card(cid, 0, 0, Vector2(92, 92), not Save.data.owned.has(cid))
			c.mouse_filter = MOUSE_FILTER_IGNORE
			d.put("ID_monIcon%d" % (k + 1), c)
	var mat := String(def.get("evolve_material", ""))
	if mat != "" and String(def.evolves_into) != "":
		for k in mini(3, maxi(1, int(def.get("evolve_quantity", 1)))):
			var mc := UI.monster_card(mat, 0, 0, Vector2(92, 92), not Save.data.owned.has(mat))
			mc.mouse_filter = MOUSE_FILTER_IGNORE
			d.put("ID_make%d" % (k + 1), mc)


func _how_to_get(d: Layout, id: String) -> void:
	var panel: Control = d.node("ID_detailSkill")
	var box := NinePatchRect.new()
	box.texture = Layout.texture("9_Back_02.png")
	box.patch_margin_left = 15
	box.patch_margin_right = 15
	box.patch_margin_top = 15
	box.patch_margin_bottom = 15
	box.position = Vector2(26, 425)
	box.size = Vector2(416, 112)
	box.mouse_filter = MOUSE_FILTER_PASS
	panel.add_child(box)
	var title := UI.label("How to Get", 18, Color8(130, 75, 20))
	title.add_theme_constant_override("outline_size", 0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 2)
	title.size = Vector2(box.size.x, 24)
	box.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(14, 28)
	scroll.size = Vector2(box.size.x - 20, box.size.y - 34)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var where := MonsterSources.lines(id)
	var text := UI.label("\n".join(where.map(func(l): return "- " + l)) if not where.is_empty() else "- Not available right now", 15, Color8(45, 20, 0))
	text.add_theme_constant_override("outline_size", 0)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = scroll.size.x - 12
	scroll.add_child(text)


func _book_skill(d: Layout, holder: String, icon_file: String, text: String) -> void:
	var t := DB.skill_icon(icon_file)
	if t == null:
		return
	var r := UI.image(t, Vector2(74, 74))
	r.size = Vector2(74, 74)
	r.mouse_filter = MOUSE_FILTER_STOP
	d.put(holder, r)
	UI.tip(r, text)


func _close_detail(e: InputEvent, dim: Control) -> void:
	if UI.pressed(e):
		dim.queue_free()


func _flip(d: Layout, evolution: bool) -> void:
	d.show("ID_detailSkill", not evolution)
	d.show("ID_detailEvolution", evolution)
