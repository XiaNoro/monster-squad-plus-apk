extends Node

const FOES := 16
const RUNS := 2
const PEERS := 10


func _ready() -> void:
	_run.call_deferred()


func _team(id: String) -> Array:
	return [0, 1, 2, 3].map(func(_i): return {"id": id, "level": DB.MAX_LEVEL, "boost": 0})


func _rate(id: String, foes: Array, rng: RandomNumberGenerator, casts: Dictionary = {}) -> float:
	var wins := 0
	for f in foes:
		for i in RUNS:
			var eng := BattleEngine.new()
			eng.auto_skills = true
			eng.pvp = true
			eng.time_limit = 120.0
			eng.battle_event.connect(func(e: Dictionary):
				if String(e.kind) == "skill" and String(e.unit.monster_id) == id:
					casts[String(e.skill.name)] = int(casts.get(String(e.skill.name), 0)) + 1)
			eng.setup(_team(id), [_team(f)], rng.randi())
			while eng.result == "" and eng.time < 200.0:
				eng.step(0.1)
			if eng.result == "win":
				wins += 1
	return 100.0 * wins / (foes.size() * RUNS)


func _pool(id: String, stars: int) -> Array:
	var pool := DB.ids_where(func(m): return int(m.stars) == stars and not m.material and m.skills.size() >= 4 and m.id != id)
	pool.sort()
	return pool


func _pick(pool: Array, n: int, seed: int, skip: Array = []) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var out := []
	while out.size() < n:
		var f: String = pool[r.randi() % pool.size()]
		if not out.has(f) and not skip.has(f):
			out.append(f)
	return out


func _kit(sk: Array, bite: float, hole: float) -> Array:
	var bite_s: Dictionary = sk[0].duplicate(true)
	var guard: Dictionary = sk[1].duplicate(true)
	var gaze: Dictionary = sk[2].duplicate(true)
	var hole_s: Dictionary = sk[3].duplicate(true)
	gaze.mp = 60
	bite_s.effects[0].mult = bite
	hole_s.effects[0].mult = hole
	return [bite_s, gaze, guard, hole_s]


func _run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for mid in DB.monsters:
		DB.monsters[mid].passive_effect = {}
	for id in ["voidina", "darkrake"]:
		var m: Dictionary = DB.monster(id)
		var stars := int(m.stars)
		var pool := _pool(id, stars)
		var foes := _pick(pool, FOES, 5)
		var rates := []
		for p in _pick(pool, PEERS, 9, foes):
			rates.append(_rate(p, foes, rng))
		rates.sort()
		print("PROBE %s peers ★%d %s median %.0f%%" % [id, stars, rates, (rates[PEERS / 2 - 1] + rates[PEERS / 2]) / 2.0])
		var ref := "darkera" if id == "darkrake" else "darkteim"
		print("PROBE %s ref %s %.0f%%" % [id, ref, _rate(ref, foes, rng)])
		var orig_sk: Array = m.skills.duplicate(true)
		var orig_sup: Dictionary = m.support_skill.duplicate(true)
		var b: float = orig_sk[0].effects[0].mult
		var h: float = orig_sk[3].effects[0].mult
		var atk_up := {"name": "Abyss Roar", "icon": "ATK Up All.png", "cooldown": 12.0, "effects": [{"type": "buff", "stat": "atk", "target": "all_allies", "pct": 0.5 if stars == 5 else 0.6, "duration": 20.0}], "description": ""}
		var variants := {
			"current": [orig_sk, orig_sup],
			"40/60/100/150": [_kit(orig_sk, b, h), orig_sup],
			"costs +dmg": [_kit(orig_sk, b + 0.4, h + 0.6), orig_sup],
			"costs +dmg ++": [_kit(orig_sk, b + 0.8, h + 1.0), orig_sup],
			"costs +dmg atkup sup": [_kit(orig_sk, b + 0.4, h + 0.6), atk_up],
		}
		for v in variants:
			m.skills = variants[v][0]
			m.support_skill = variants[v][1]
			var casts := {}
			print("PROBE %s %-22s %.0f%% %s" % [id, v, _rate(id, foes, rng, casts), casts])
		m.skills = orig_sk
		m.support_skill = orig_sup
	get_tree().quit()
