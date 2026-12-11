class_name SkyTower
extends RefCounted

const TIER_FLOORS := 50
const TIERS := 8
const FLOORS := TIER_FLOORS * TIERS
const TIER_NAMES := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII"]
const BASE_COLOR := "4a9ad9"
const HEAT := [[51, "36b0a8"], [120, "d8b420"], [200, "ec7a18"], [280, "e02a20"], [350, "c40e1e"], [400, "8c0412"]]
const HEAT_MIN := 0.35
const HEAT_MAX := 0.8
const HEAT_WASH := 0.45
const TIER_HP := 2.25
const TIER_ATK := 0.4
const RANK_BUMP := [0, 1, 1, 2, 2, 3, 3, 3]
const SPLUS_CHANCE := [0.0, 0.0, 0.0, 0.0, 0.0, 0.03, 0.06, 0.10]
const COLLAB_DROP := 0.04
const THEMES := {
	4: {"name": "God of High School", "bosses": {10: "park_ilpyo", 20: "yu_mira", 30: "han_daewi", 40: "jin_mori", 50: "awakened_jin_mori"},
		"guards": {50: ["awakened_park_ilpyo", "awakened_yu_mira", "awakened_han_daewi"]},
		"pick": {50: ["awakened_park_ilpyo", "awakened_yu_mira", "awakened_han_daewi", "awakened_jin_mori"]}},
	8: {"name": "Noblesse", "bosses": {10: "frank", 20: "seira", 30: "muzaka", 40: "rai", 50: "raizel"},
		"guards": {50: ["frankenstein", "dark_frankenstein"]}},
}
const STONE_BOXES := {300: [MagicStones.S, false], 320: [MagicStones.S, false], 350: [MagicStones.SP, false], 400: [MagicStones.SP, true]}
const MAX_TICKETS := 5
const TICKET_SECONDS := 7200
const ROOMS := 3
const ROOM_SECONDS := 90.0
const SHORT_ROOM_SECONDS := 60.0
const TICKET_GEMS := 30
const RIVALS := 99
const PAIRS := [["blessed", "clarity"], ["thunder", "spirit"], ["windfury", "destruction"], ["vitality", "steel"], ["bravery", "time"]]
const TRAITS := [
	{"id": "anti_heal", "tip": "Counter enemy healers by using skills that reduce the target's Recovery."},
	{"id": "curse", "tip": "Don't let the enemy curses keep you down. Lift negative status effects early and often."},
	{"id": "weakness", "tip": "Enemies have moments of weakness in battle. Time your attacks for when they become weak."},
	{"id": "armored", "tip": "Certain skills like bleed, burn, freeze and poison ignore defense. Use them to take down durable opponents."},
	{"id": "pierce", "tip": "Boss enemies periodically lash out with powerful attacks. These attacks ignore shields, so build a team of monsters with high HP."},
	{"id": "healer", "tip": "The boss heals itself. Bring stuns and burst damage to stop the heal."},
	{"id": "enrage", "tip": "The boss grows stronger every 20 seconds. Defeat it quickly!"},
	{"id": "swift", "tip": "The boss attacks with blinding speed. Slow it down or keep your shields up."},
	{"id": "reflect", "tip": "The boss reflects damage back at attackers. Keep an eye on your HP."},
	{"id": "time_limit", "tip": "The boss room is short on time. Save your Fever for the boss!"},
]


static var _known: Dictionary = {}


static func known(floor: int) -> Dictionary:
	if _known.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/tower_floors.json"))
		_known = parsed if parsed is Dictionary else {"_": true}
	return _known.get(str(floor), {})


static func tier_of(floor: int) -> int:
	return clampi((floor - 1) / TIER_FLOORS + 1, 1, TIERS)


static func local_floor(floor: int) -> int:
	return (floor - 1) % TIER_FLOORS + 1


static func total_floor(tier: int, local: int) -> int:
	return (tier - 1) * TIER_FLOORS + local


static func floor_color(floor: int) -> Color:
	if floor <= TIER_FLOORS:
		return Color(BASE_COLOR)
	for i in range(1, HEAT.size()):
		if floor <= int(HEAT[i][0]):
			var a: Array = HEAT[i - 1]
			var b: Array = HEAT[i]
			return Color(a[1]).lerp(Color(b[1]), float(floor - int(a[0])) / float(int(b[0]) - int(a[0])))
	return Color(HEAT[HEAT.size() - 1][1])


static func heat(floor: int) -> float:
	if floor <= TIER_FLOORS:
		return 0.0
	return lerpf(HEAT_MIN, HEAT_MAX, float(floor - TIER_FLOORS - 1) / float(FLOORS - TIER_FLOORS - 1))


static func sky_tint(floor: int, scale: float = 1.0) -> Color:
	return Color.WHITE.lerp(floor_color(floor), heat(floor) * scale)


static func tier_color(tier: int) -> Color:
	return floor_color(total_floor(tier, TIER_FLOORS / 2)) if tier > 1 else Color(BASE_COLOR)


static func floor_name(floor: int) -> String:
	if floor <= TIER_FLOORS:
		return "Floor %d" % floor
	return "Tier %s · Floor %d" % [TIER_NAMES[tier_of(floor) - 1], local_floor(floor)]


static func cleared_tiers() -> int:
	return int(Save.data.tower_floor) / TIER_FLOORS


static func tiers_shown() -> bool:
	return cleared_tiers() >= 1


static func collab_boss(floor: int) -> String:
	var theme: Dictionary = THEMES.get(tier_of(floor), {})
	var id := String(theme.get("bosses", {}).get(local_floor(floor), ""))
	return id if id != "" and DB.has_monster(id) else ""


static func collab_guards(floor: int) -> Array:
	var theme: Dictionary = THEMES.get(tier_of(floor), {})
	return theme.get("guards", {}).get(local_floor(floor), []).filter(func(id): return DB.has_monster(id))


static func collab_ids() -> Array:
	var out := []
	for t in THEMES:
		for f in THEMES[t].bosses:
			if not out.has(THEMES[t].bosses[f]):
				out.append(THEMES[t].bosses[f])
		for f in THEMES[t].get("guards", {}):
			for id in THEMES[t].guards[f]:
				if not out.has(id):
					out.append(id)
	return out


static func traits_for(floor: int) -> Array:
	var tier := tier_of(floor)
	var f := local_floor(floor)
	var out := [TRAITS[(f - 1) % TRAITS.size()]]
	var want := 1
	if f > 30:
		want = 2
	if tier >= 3:
		want = 2
	if tier >= 6:
		want = 3
	var step := 0
	while out.size() < want and step < TRAITS.size() * 2:
		var extra: Dictionary = TRAITS[(f * 3 + 1 + step * 7) % TRAITS.size()]
		step += 1
		if out.has(extra) or (extra.id == "time_limit" and tier > 1):
			continue
		out.append(extra)
	return out


static func pair_for(floor: int) -> Array:
	return PAIRS[(local_floor(floor) - 1) % PAIRS.size()]


static func drop_ranks(floor: int) -> Vector2i:
	var band := (local_floor(floor) - 1) / 5
	var common := clampi(band, 0, MagicStones.A)
	var rare := clampi(MagicStones.B + band / 3, MagicStones.B, MagicStones.S)
	return Vector2i(common, rare)


static func floor_quest(floor: int) -> Dictionary:
	var tier := tier_of(floor)
	var f := local_floor(floor)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * floor
	var band := clampi(2 + f / 10, 2, 6)
	var pool := DB.ids_where(func(m): return int(m.stars) == band and not m.material)
	var boss_pool := DB.ids_where(func(m): return int(m.stars) == mini(6, band + 1) and not m.material)
	var enemies := []
	for i in 4:
		enemies.append(pool[rng.randi() % pool.size()])
	var traits := traits_for(floor)
	var trait_ids := []
	for t in traits:
		trait_ids.append(t.id)
	var past15 := maxi(0, f - 15)
	var info := known(f)
	if info.has("enemies"):
		enemies = info.enemies.duplicate()
	var boss: String = String(info.get("boss", boss_pool[rng.randi() % boss_pool.size()]))
	var collab := collab_boss(floor)
	if collab != "":
		boss = collab
	var q := {
		"kind": "tower",
		"key": "tower/%d" % floor,
		"title": "Sky Tower  ·  " + floor_name(floor),
		"floor": floor,
		"tier": tier,
		"energy": 0,
		"level": mini(DB.MAX_LEVEL, 10 + f / 2) if tier == 1 else DB.MAX_LEVEL,
		"boss": boss,
		"enemies": enemies,
		"stages": ROOMS,
		"gold": 300.0 * floor,
		"exp": 0.0,
		"drops": false,
		"boss_drop_chance": 0.0,
		"drop_level": [1, 1],
		"first_clear_drop": false,
		"hp_mult": 1.0 + 0.15 * past15 + TIER_HP * (tier - 1),
		"atk_mult": 1.0 + 0.05 * past15 + TIER_ATK * (tier - 1),
		"boss_traits": trait_ids,
		"tips": traits.map(func(t): return t.tip),
		"room_limit": ROOM_SECONDS,
		"final_room_limit": SHORT_ROOM_SECONDS if trait_ids.has("time_limit") else 0.0,
		"fever": true,
	}
	var rooms: Array = info.get("rooms", [])
	if collab != "":
		if rooms.is_empty():
			rooms = [enemies.slice(0, 3), enemies.slice(1, 4), [collab]]
		rooms = rooms.duplicate(true)
		var last: Array = rooms[rooms.size() - 1]
		last[0] = collab
		var guards := collab_guards(floor)
		for i in guards.size():
			if i + 1 < last.size():
				last[i + 1] = guards[i]
			else:
				last.append(guards[i])
	if not rooms.is_empty():
		var waves := []
		for r in rooms.size():
			var wave := []
			for i in rooms[r].size():
				var last: bool = r == rooms.size() - 1 and i == 0
				wave.append({"id": rooms[r][i], "level": mini(DB.MAX_LEVEL, int(q.level) + (1 if last else 0)), "boss": last,
					"traits": trait_ids if last else [], "hp_mult": q.hp_mult, "atk_mult": q.atk_mult})
			waves.append(wave)
		q["fixed_waves"] = waves
		q["enemies"] = rooms[0]
	return q


static func _bump(stone: Dictionary, by: int, variant: int) -> Dictionary:
	var rank := mini(MagicStones.S, int(stone.rank) + by) if int(stone.rank) < MagicStones.S else int(stone.rank)
	var v := int(stone.variant)
	if rank >= MagicStones.B and v == 0:
		v = variant
	return {"type": stone.type, "rank": rank, "variant": v if rank >= MagicStones.B else 0}


static func possible_drops(floor: int, bought: bool = false) -> Array:
	var f := local_floor(floor)
	var info := known(f)
	var out := []
	if info.has("drops"):
		for d in info.drops:
			out.append({"type": String(d[0]), "rank": MagicStones.RANKS.find(String(d[1])), "variant": int(d[2])})
	else:
		var pair := pair_for(floor)
		var ranks := drop_ranks(floor)
		var variant := 3 - ((f - 1) / 5) % 3
		out = [{"type": pair[0], "rank": ranks.y, "variant": variant}, {"type": pair[1], "rank": ranks.y, "variant": variant}, {"type": pair[0], "rank": ranks.x, "variant": 0 if ranks.x < MagicStones.B else variant}]
	var by: int = RANK_BUMP[tier_of(floor) - 1]
	if by > 0:
		var v := maxi(1, int(out[0].variant))
		out = out.map(func(st): return _bump(st, by, v))
	if not bought:
		return out
	var rare: Dictionary = out[out.size() - 2]
	var lower := maxi(0, int(rare.rank) - 1)
	return [{"type": rare.type, "rank": lower, "variant": int(rare.variant) if lower >= MagicStones.B else 0}, out[out.size() - 1]]


static func roll_stones(floor: int, rng: RandomNumberGenerator, bought: bool = false) -> Array:
	var tier := tier_of(floor)
	var roll := rng.randf()
	var boxes := 0 if roll < 0.15 else (1 if roll < 0.75 else 2)
	if tier >= 5:
		boxes = 1 if roll < 0.45 else (2 if roll < 0.85 else 3)
	elif tier >= 3:
		boxes = 1 if roll < 0.6 else 2
	var drops := possible_drops(floor, bought)
	var rare_chance := 0.12 + 0.04 * (tier - 1)
	var splus: float = 0.0 if bought or local_floor(floor) < 41 else SPLUS_CHANCE[tier - 1]
	var out := []
	for i in boxes:
		var pick: Dictionary = drops[drops.size() - 1].duplicate()
		if rng.randf() < rare_chance:
			pick = drops[rng.randi() % (drops.size() - 1)].duplicate()
			if splus > 0.0 and int(pick.rank) == MagicStones.S and rng.randf() < splus:
				pick.rank = MagicStones.SP
		out.append(pick)
	return out


static func cube_reward(floor: int) -> String:
	if floor <= TIER_FLOORS or floor % 5 != 0:
		return ""
	if floor < 70:
		return "blue"
	if floor < 210:
		return "yellow"
	return "red" if floor % 10 == 0 else "yellow"


static func first_clear_rewards(floor: int) -> Array:
	var out := []
	var name := floor_name(floor)
	var theme: Dictionary = THEMES.get(tier_of(floor), {})
	var pick: Array = theme.get("pick", {}).get(local_floor(floor), []).filter(func(id): return DB.has_monster(id))
	var collab := collab_boss(floor)
	if pick.size() > 1:
		out.append({"reward": {"pick": pick}, "text": "%s cleared! Choose one monster." % name, "collab": true})
	elif pick.size() == 1 or collab != "":
		var id: String = pick[0] if pick.size() == 1 else collab
		out.append({"reward": {"monster": id}, "text": "%s cleared! %s joins your squad." % [name, DB.monster(id).name], "collab": true})
	elif cube_reward(floor) != "":
		out.append({"reward": {"cube": cube_reward(floor)}, "text": "%s first clear reward." % name})
	if STONE_BOXES.has(floor):
		var box: Array = STONE_BOXES[floor]
		if bool(box[1]):
			out.append({"reward": {"stone_pick": int(box[0])}, "text": "%s cleared! Choose a Rank %s Magic Stone." % [name, MagicStones.RANKS[int(box[0])]]})
		else:
			var types := MagicStones.TYPES.keys()
			var st := {"type": types[(floor / 10 * 7) % types.size()], "rank": int(box[0]), "variant": 1 + floor % 3}
			out.append({"reward": {"stone": st}, "text": "%s cleared! A Rank %s Magic Stone." % [name, MagicStones.RANKS[int(box[0])]]})
	return out


static func send_first_clear(floor: int) -> Array:
	var sent := first_clear_rewards(floor)
	for r in sent:
		Mail.send("Sky Tower", r.reward, r.text, true)
		if bool(r.get("collab", false)):
			_collab_sent()[str(floor)] = true
	return sent


static func _collab_sent() -> Dictionary:
	if not Save.data.has("tower_collab_sent"):
		Save.data["tower_collab_sent"] = {}
	return Save.data.tower_collab_sent


static func catch_up_collab() -> int:
	var sent := 0
	var best := int(Save.data.tower_floor)
	for t in THEMES:
		for f in THEMES[t].bosses:
			var floor := total_floor(t, int(f))
			if floor > best or _collab_sent().has(str(floor)):
				continue
			for r in first_clear_rewards(floor):
				if bool(r.get("collab", false)):
					Mail.send("Sky Tower", r.reward, r.text, true)
					_collab_sent()[str(floor)] = true
					sent += 1
	if sent > 0:
		Save.save_game()
	return sent


static func collab_drop(floor: int, rng: RandomNumberGenerator) -> String:
	var id := collab_boss(floor)
	if id == "" or rng.randf() >= COLLAB_DROP:
		return ""
	return id


const TINT_MASKED := """
shader_type canvas_item;
render_mode blend_%s;
uniform sampler2D mask;
void fragment() {
	float a = texture(mask, UV).a;
	%s
}
"""


static func tint_layers(parent: Control, mask: Texture2D = null) -> Array:
	var out := []
	for mode in [CanvasItemMaterial.BLEND_MODE_MUL, CanvasItemMaterial.BLEND_MODE_MIX]:
		var r := ColorRect.new()
		if mask:
			var sh := Shader.new()
			var mul: bool = mode == CanvasItemMaterial.BLEND_MODE_MUL
			sh.code = TINT_MASKED % ["mul" if mul else "mix", "COLOR.rgb = mix(vec3(1.0), COLOR.rgb, a);" if mul else "COLOR.a *= a;"]
			var sm := ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("mask", mask)
			r.material = sm
		else:
			var mat := CanvasItemMaterial.new()
			mat.blend_mode = mode
			r.material = mat
		r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent.add_child(r)
		out.append(r)
	return out


static func apply_tint(layers: Array, floor: int) -> void:
	for r in layers:
		r.visible = floor > TIER_FLOORS
	layers[0].color = sky_tint(floor)
	var wash := floor_color(floor)
	wash.a = heat(floor) * HEAT_WASH
	layers[1].color = wash


static func tint_sky(parent: Control, floor: int) -> Array:
	var layers := tint_layers(parent)
	apply_tint(layers, floor)
	return layers


static func box_texture(stone: Dictionary) -> Texture2D:
	return UI.tex("betaHud00/H_cube_0%d.png" % (3 if int(stone.rank) < MagicStones.B else (4 if int(stone.rank) < MagicStones.S else 5)))


static func fever() -> int:
	return int(Save.data.get("tower_fever", 0))


static func set_fever(v: float) -> void:
	Save.data["tower_fever"] = clampi(int(v), 0, int(BattleEngine.FEVER_MAX))


static func buy_ticket() -> bool:
	if int(Save.data.gems) < TICKET_GEMS or Save.tower_tickets() >= MAX_TICKETS:
		return false
	Save.data.gems = int(Save.data.gems) - TICKET_GEMS
	Save.data.tower_tickets = int(Save.data.tower_tickets) + 1
	Save.data["tower_bought"] = int(Save.data.get("tower_bought", 0)) + 1
	Save.save_game()
	return true


static func enter(floor: int) -> Dictionary:
	if not Save.spend_ticket():
		return {}
	var q := floor_quest(floor)
	q["bought"] = use_bought_ticket()
	Save.save_game()
	return q


static func use_bought_ticket() -> bool:
	var n := int(Save.data.get("tower_bought", 0))
	if n <= 0:
		return false
	Save.data["tower_bought"] = n - 1
	return true


static func _rival(i: int, week: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = week * 6151 + i * 97
	var name := ""
	for k in rng.randi_range(2, 3):
		name += Arena.SYLLABLES[rng.randi() % Arena.SYLLABLES.size()]
	name = name.capitalize() + (str(rng.randi_range(1, 999)) if rng.randf() < 0.5 else "")
	var top := clampi(TIER_FLOORS - int(pow(rng.randf(), 0.55) * TIER_FLOORS), 1, TIER_FLOORS)
	if rng.randf() < 0.55:
		top += TIER_FLOORS * mini(TIERS - 1, int(pow(rng.randf(), 1.6) * TIERS))
	var pool := DB.ids_where(func(m): return int(m.stars) >= 5 and not m.material)
	return {"name": name, "floor": top, "secs": snappedf(rng.randf_range(4.0, 80.0) + top * 0.6, 0.1), "monster": pool[rng.randi() % pool.size()]}


static func friend_floor(name: String) -> int:
	var h := absi(hash(name))
	return clampi(h % (int(Save.data.tower_floor) + 6) + 1, 1, FLOORS)


static func rank_list() -> Array:
	var week := Arena.week_id()
	var out := []
	for i in RIVALS:
		out.append(_rival(i, week))
	var mine := int(Save.data.tower_floor)
	var lead: Array = Save.team_members()
	out.append({"name": String(Save.data.get("name", "Tamer")), "floor": mine,
		"secs": snappedf(float(Save.data.best_times.get("tower/%d" % mine, 0.0)), 0.1),
		"monster": lead[0].id if not lead.is_empty() else "firepaw", "me": true})
	out.sort_custom(func(a, b): return int(a.floor) > int(b.floor) or (int(a.floor) == int(b.floor) and float(a.secs) < float(b.secs)))
	for i in out.size():
		out[i]["rank"] = i + 1
	return out
