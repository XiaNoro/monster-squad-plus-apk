extends Node

const RUNS := 12
const DT := 0.1
const FLOORS := [50, 100, 151, 175, 200, 251, 275, 300, 351, 375, 400]


func _ready() -> void:
	_run.call_deferred()


func _team(kind: String, rank: int) -> Array:
	var ids := DB.ids_where(func(m): return int(m.stars) == 6 and not m.material and m.skills.size() >= 3)
	if kind == "atk":
		ids.sort_custom(func(a, b): return int(DB.monster(a).stats_max.atk) > int(DB.monster(b).stats_max.atk))
	else:
		ids.sort_custom(func(a, b): return int(DB.monster(a).stats_max.hp) + 3 * int(DB.monster(a).stats_max.atk) > int(DB.monster(b).stats_max.hp) + 3 * int(DB.monster(b).stats_max.atk))
	var out := []
	for id in ids.slice(0, 4):
		var stones := [{"type": "bravery", "rank": rank, "variant": 1}, {"type": "vitality", "rank": rank, "variant": 2}, {"type": "steel", "rank": rank, "variant": 2}]
		out.append({"id": id, "level": DB.MAX_LEVEL, "boost": DB.MAX_BOOST, "stones": MagicStones.total_bonuses(stones) if rank >= 0 else {}})
	return out


func _run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for rank in [MagicStones.S, MagicStones.SP]:
		var kind := "mix"
		var team := _team(kind, rank)
		print("team %s stones %s: %s" % [kind, MagicStones.RANKS[rank], team.map(func(t): return t.id)])
		for fl in FLOORS:
			var q := SkyTower.floor_quest(fl)
			var wins := 0
			var total := 0.0
			for r in RUNS:
				var eng := BattleEngine.new()
				eng.auto_skills = true
				eng.room_limit = float(q.room_limit)
				eng.final_room_limit = float(q.final_room_limit)
				eng.setup(team, StageBuilder.waves_for(q, rng), rng.randi())
				while eng.result == "" and eng.time < 600.0:
					eng.step(DT)
				if eng.result == "win":
					wins += 1
				total += eng.time
			print("  %-22s HPx%5.2f ATKx%4.2f  win %3d%%  avg %4.0fs" % [SkyTower.floor_name(fl), float(q.hp_mult), float(q.atk_mult), wins * 100 / RUNS, total / RUNS])
	get_tree().quit()
