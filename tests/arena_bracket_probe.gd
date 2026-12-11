extends Node

const RUNS := 16
const DT := 0.1
const POINTS := [50, 175, 350, 575, 850, 1100, 1300]


func _ready() -> void:
	_run.call_deferred()


func _team(stars: int, boost: int, rank: int) -> Array:
	var ids := DB.ids_where(func(m): return int(m.stars) == stars and not m.material and m.skills.size() >= 3)
	ids.sort_custom(func(a, b): return int(DB.monster(a).stats_max.hp) + 3 * int(DB.monster(a).stats_max.atk) > int(DB.monster(b).stats_max.hp) + 3 * int(DB.monster(b).stats_max.atk))
	var out := []
	for id in ids.slice(0, 4):
		var t := {"id": id, "level": DB.MAX_LEVEL, "boost": boost}
		if rank >= 0:
			t.stones = MagicStones.total_bonuses([{"type": "bravery", "rank": rank, "variant": 1}, {"type": "vitality", "rank": rank, "variant": 2}, {"type": "steel", "rank": rank, "variant": 2}])
		out.append(t)
	return out


func _run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var players := {"mid ★5 +0": _team(5, 0, -1), "strong ★6 +5": _team(6, DB.MAX_BOOST, -1), "whale ★6 +5 S stones": _team(6, DB.MAX_BOOST, MagicStones.S)}
	for name in players:
		var mine: Array = players[name]
		var power := Arena.power_of(mine)
		print("%s  power %d  rank %s" % [name, int(power), Arena.team_rank(mine)])
		for pts in POINTS:
			var wins := 0
			var ranks := {}
			for i in RUNS:
				var r := {"skill": rng.randf_range(0.3, 0.8), "seed": rng.randi()}
				var theirs := Arena.rival_team(r, power, pts)
				ranks[Arena.team_rank(theirs)] = true
				var eng := BattleEngine.new()
				eng.auto_skills = true
				eng.pvp = true
				eng.time_limit = 120.0
				eng.setup(mine.duplicate(true), [theirs], rng.randi())
				while eng.result == "" and eng.time < 200.0:
					eng.step(DT)
				if eng.result == "win":
					wins += 1
			print("  %5d pts  %-2s  win %3d%%  rival ranks %s" % [pts, Arena.bracket(pts), wins * 100 / RUNS, ranks.keys()])
	get_tree().quit()
