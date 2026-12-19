class_name MonsterSources
extends RefCounted

const DIFFS := ["normal", "hard", "hell"]
const MAX_STAGES := 3
const MONTHS := ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]

static var _index: Dictionary = {}


static func hidden() -> bool:
	return bool(Save.data.get("dev_index_hidden", false))


static func owns(id: String) -> bool:
	return not hidden() and Save.data.owned.has(id)


static func saw(id: String) -> bool:
	return not hidden() and (Save.data.seen.has(id) or Save.data.owned.has(id))


static func lines(id: String) -> Array:
	if _index.is_empty():
		_build()
	var out: Array = _index.get(id, []).map(func(e): return String(e[1]))
	var def := DB.monster(id)
	var from := String(def.get("evolves_from", ""))
	if from != "" and DB.has_monster(from):
		out.append("Evolve %s" % _name(from))
	if int(def.stars) >= 2 and not bool(def.material) and not DB.is_collab(id):
		out.append("Fuse two maxed ★%d monsters" % (int(def.stars) - 1))
	return out


static func _name(id: String) -> String:
	return String(DB.monster(id).name) if saw(id) else "a ★%d monster" % int(DB.monster(id).stars)


static func _add(id: String, key: String, text: String) -> void:
	if not DB.has_monster(id):
		return
	var list: Array = _index.get(id, [])
	for e in list:
		if e[0] == key:
			return
	list.append([key, text])
	_index[id] = list


static func _droppable(q: Dictionary) -> Array:
	if not bool(q.get("drops", true)):
		return []
	var ids := {String(q.boss): true}
	for e in q.get("enemies", []):
		ids[String(e)] = true
	for w in q.get("wave_pools", []):
		for e in w:
			ids[String(e)] = true
	for e in q.get("boss_wave", []):
		ids[String(e)] = true
	var pool: Array = q.get("drop_pool", [])
	var out := []
	for id in ids:
		if pool.is_empty() or pool.has(id):
			out.append(id)
	for r in q.get("rare", []):
		out.append(String(r.id))
	if String(q.get("boss_drop_id", "")) != "":
		out.append(String(q.boss_drop_id))
	return out


static func _build() -> void:
	_index = {"": []}
	var story := {}
	for island in DB.islands:
		for diff in DIFFS:
			if not island.difficulties.has(diff):
				continue
			var stages: Array = island.difficulties[diff].stages
			for i in stages.size():
				var q := StageBuilder.story_quest(island, diff, i)
				q.erase("boss_drop_id")
				for id in _droppable(q):
					var key := "story/%s/%s" % [island.id, diff]
					if not story.has(id):
						story[id] = {}
					if not story[id].has(key):
						story[id][key] = [island.name, diff, []]
					story[id][key][2].append(String(stages[i].name))
	for id in story:
		for key in story[id]:
			var e: Array = story[id][key]
			var names: Array = e[2]
			var shown := ", ".join(names.slice(0, MAX_STAGES)) + (" …" if names.size() > MAX_STAGES else "")
			_add(id, key, "%s (%s): %s" % [e[0], String(e[1]).capitalize(), shown])
	for s in DB.special_islands:
		var when := DB.special_days_text(s)
		for i in s.quests.size():
			var q := StageBuilder.special_quest(s, i)
			for id in _droppable(q):
				var tab := String(s.quests[i].get("tab", ""))
				_add(id, "special/%s/%s" % [s.id, tab], "%s%s (%s)" % [s.name, " " + tab.capitalize() if tab != "" else "", when])
	for e in Events.data().get("limited", []):
		for ev in e.events:
			if String(ev.get("type", "")) == "monthly" and String(ev.get("drop", "")) != "":
				_add(String(ev.drop), "monthly/" + String(ev.where), "%s (every %s)" % [String(ev.text), MONTHS[int(String(e.from).get_slice("-", 0)) - 1]])
	for r in Raids.all():
		for id in r.drops_high:
			_add(String(id), "raid/" + String(r.id), "Raid: %s boss room" % r.name)
		for id in r.drops_low:
			_add(String(id), "raid/" + String(r.id), "Raid: %s" % r.name)
	for f in range(1, SkyTower.FLOORS + 1):
		for fc in SkyTower.first_clear_rewards(f):
			var rw: Dictionary = fc.reward
			for id in ([rw.monster] if rw.has("monster") else rw.get("pick", [])):
				_add(String(id), "tower_first/%d" % f, "Sky Tower %s first clear" % SkyTower.floor_name(f))
		var boss := SkyTower.collab_boss(f)
		if boss != "":
			_add(boss, "tower_boss", "Sky Tower %s boss (rare drop)" % SkyTower.floor_name(f))
	for src in [Missions, StoryQuests]:
		var consts: Dictionary = src.get_script_constant_map()
		for k in consts:
			if not consts[k] is Array:
				continue
			for m in consts[k]:
				if m is Dictionary and m.get("reward") is Dictionary and m.reward.has("monster"):
					_add(String(m.reward.monster), "mission/" + String(m.get("id", "")), "Mission: %s" % String(m.get("text", "")).strip_edges())
	_shops()


static func _shops() -> void:
	var cubes := {"blue": [1, 4], "yellow": [3, 6], "red": [4, 6]}
	var names := {"blue": "Blue", "yellow": "Yellow", "red": "Red"}
	for s in range(1, 7):
		var pool := DB.ids_where(func(m): return int(m.stars) == s and ((not m.material and (m.evolves_from == "" or int(m.stars) >= CubesScreen.EVOLVED_FROM_STARS)) or String(m.id) in CubesScreen.CUBE_MATERIALS))
		var which := []
		for c in cubes:
			if s >= cubes[c][0] and s <= cubes[c][1]:
				which.append(names[c])
		if which.is_empty():
			continue
		for id in pool:
			_add(id, "cubes", "%s Cube%s" % [", ".join(which), "s" if which.size() > 1 else ""])
			if s >= 3:
				_add(id, "honour_cube", "Honour Shop: Yellow Cube")
				_add(id, "mystery", "Mystery Box" + (" (when featured)" if s == 6 else ""))
	for spec in [[5, false], [5, true], [4, false]]:
		var stars: int = spec[0]
		var mat: bool = spec[1]
		for id in DB.ids_where(func(m): return int(m.stars) == stars and bool(m.material) == mat and (mat or String(m.evolves_into) != "")):
			_add(id, "honour", "Honour Shop (weekly special)")
	for id in CubesScreen.AWAKEN_MATERIALS:
		_add(id, "honour", "Honour Shop (weekly Awaken Material)")
	for id in ["fire_kong", "water_kong", "grass_kong"]:
		_add(id, "honour", "Honour Shop: Evolve Material")
