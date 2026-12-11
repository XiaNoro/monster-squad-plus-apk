class_name Arena
extends RefCounted

const MAX_TOKENS := 10
const TOKEN_SECONDS := 3600
const GEM_ENTRY := 1
const RIVALS := 99
const WEEK_SECONDS := 604800
const WEEK_OFFSET := 3 * 86400
const ENTRY_GOAL := 51
const ENTRY_GOAL_GEMS := 30
const HONOUR_TIERS := [[0.01, 500], [0.05, 350], [0.10, 250], [0.25, 150], [0.50, 80]]
const WIN_POINTS := 20
const LOSS_POINTS := 22
const BRACKETS := [[0, "D"], [100, "C"], [250, "B"], [450, "A"], [700, "S"], [1000, "SS"]]
const BRACKET_FLOOR := {"B": [5, 0.85], "A": [6, 0.85], "S": [6, 1.5], "SS": [6, 1.5]}
const SCALE := {"": [0.75, 1.35], "D": [0.6, 0.9], "C": [0.7, 1.0], "B": [0.8, 1.05], "A": [0.9, 1.15]}
const SCALE_HIGH := [1.0, 1.2]
const STAT_BOOST := {"S": [1.15, 1.1], "SS": [1.3, 1.2]}
const SS_RAMP := [0.075, 0.05]
const SS_RAMP_CAP := 1400
const TOP_POOL := {"S": 30, "SS": 12}
const SS_STONES := [[1200, MagicStones.S], [1000, MagicStones.A]]
const SS_STONE_SET := [["bravery", 1], ["vitality", 2], ["steel", 2]]

const SYLLABLES := ["ka", "ro", "mi", "zen", "lu", "tor", "shi", "nyx", "bel", "dra", "po", "kin", "vee", "max", "ryu", "nol", "ash", "tia", "gor", "eon"]


static func week_id(now: float = -1.0) -> int:
	if now < 0.0:
		now = Time.get_unix_time_from_system()
	return int((now - WEEK_OFFSET) / WEEK_SECONDS)


static func seconds_left_in_week() -> int:
	var now := Time.get_unix_time_from_system()
	return int((week_id(now) + 1) * WEEK_SECONDS + WEEK_OFFSET - now)


const RANKS := ["D", "D+", "D++", "C", "C+", "C++", "B", "B+", "B++", "A", "A+", "A++", "S", "S+", "S++", "SS"]


static func team_rank(team: Array) -> String:
	var low := _max_squad_power(1) * 0.25
	var high := _max_squad_power(6)
	var f := clampf(log(maxf(power_of(team), low) / low) / log(high / low), 0.0, 1.0)
	return RANKS[mini(RANKS.size() - 1, int(f * RANKS.size()))]


static func team_type(team: Array) -> String:
	var atk := 0.0
	var hp := 0.0
	var rec := 0.0
	for m in team:
		var st := DB.stats_at(m.id, int(m.level), int(m.boost))
		atk += float(st.atk)
		hp += float(st.hp)
		rec += float(st.rec)
	if hp / 7.5 > atk and hp / 7.5 > rec:
		return "defence"
	if rec > atk * 1.15:
		return "support"
	return "attack"


static func power_of(team: Array) -> float:
	var total := 0.0
	for m in team:
		var st := DB.stats_at(m.id, int(m.level), int(m.boost))
		total += float(st.hp) + 4.0 * float(st.atk) + 2.0 * float(st.rec) + 3.0 * float(st.def)
	return total


static func _name(rng: RandomNumberGenerator) -> String:
	var n := ""
	for i in rng.randi_range(2, 3):
		n += SYLLABLES[rng.randi() % SYLLABLES.size()]
	return n.capitalize() + (str(rng.randi_range(1, 999)) if rng.randf() < 0.5 else "")


static func rivals(week: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 104729 * week + 17
	var out := []
	for i in RIVALS:
		var skill := pow(rng.randf(), 1.6)
		out.append({"name": _name(rng), "skill": skill, "activity": rng.randf_range(0.3, 1.0), "seed": rng.randi()})
	return out


static func rival_points(r: Dictionary, week_progress: float, games_per_period: float = 120.0) -> int:
	var games: float = float(r.activity) * games_per_period * week_progress
	var win_rate: float = 0.3 + 0.5 * float(r.skill)
	return maxi(0, int(games * (win_rate * WIN_POINTS - (1.0 - win_rate) * LOSS_POINTS)))


static func week_progress() -> float:
	return clampf(1.0 - float(seconds_left_in_week()) / WEEK_SECONDS, 0.0, 1.0)


static func bracket(points: int) -> String:
	var out := "D"
	for b in BRACKETS:
		if points >= int(b[0]):
			out = String(b[1])
	return out


static func rival_team(r: Dictionary, player_power: float, points: int = -1) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.seed)
	var b := bracket(points) if points >= 0 else ""
	var scale: Array = SCALE.get(b, SCALE[""] if b == "" else SCALE_HIGH)
	var target := player_power * lerpf(float(scale[0]), float(scale[1]), float(r.skill))
	if BRACKET_FLOOR.has(b):
		target = maxf(target, _max_squad_power(int(BRACKET_FLOOR[b][0])) * float(BRACKET_FLOOR[b][1]))
	var stars := 2
	for s in range(2, 7):
		stars = s
		if _max_squad_power(s) >= target:
			break
	var pool := DB.ids_where(func(m): return int(m.stars) == stars and not m.material and m.skills.size() >= 2)
	var weights := pick_weights()
	var popular := pool.filter(func(id): return weights.has(id))
	if TOP_POOL.has(b):
		pool = _strongest(6).slice(0, int(TOP_POOL[b]))
		popular = []
	var team := []
	var used := {}
	for i in 4:
		var id := ""
		for attempt in 20:
			id = _weighted(popular, weights, rng) if popular.size() >= 4 else pool[rng.randi() % pool.size()]
			if not used.has(id):
				break
		used[id] = true
		team.append({"id": id, "level": 1, "boost": 0})
	for step in 200:
		if power_of(team) >= target:
			break
		var m: Dictionary = team[step % 4]
		if int(m.level) < DB.MAX_LEVEL:
			m.level = mini(DB.MAX_LEVEL, int(m.level) + 2)
		elif int(m.boost) < DB.MAX_BOOST:
			m.boost = int(m.boost) + 1
	if b == "SS":
		var rank := MagicStones.A
		for s in SS_STONES:
			if points >= int(s[0]):
				rank = int(s[1])
				break
		var set := SS_STONE_SET.map(func(x): return {"type": x[0], "rank": rank, "variant": x[1]})
		for m in team:
			m.stones = MagicStones.total_bonuses(set)
	if STAT_BOOST.has(b):
		var extra := 0.0 if b != "SS" else float(mini(points, SS_RAMP_CAP) - 1000) / 100.0
		for m in team:
			m.hp_mult = float(STAT_BOOST[b][0]) + SS_RAMP[0] * extra
			m.atk_mult = float(STAT_BOOST[b][1]) + SS_RAMP[1] * extra
	return team


static var _max_power_cache: Dictionary = {}
static var _strongest_cache: Dictionary = {}
static var _pick_weights: Dictionary = {}


static func pick_weights() -> Dictionary:
	if _pick_weights.is_empty():
		_pick_weights = JSON.parse_string(FileAccess.get_file_as_string("res://data/arena_picks.json")).picks
	return _pick_weights


static func _weighted(ids: Array, weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for id in ids:
		total += float(weights[id])
	var roll := rng.randf() * total
	for id in ids:
		roll -= float(weights[id])
		if roll <= 0.0:
			return id
	return ids[ids.size() - 1]


static func _max_squad_power(stars: int) -> float:
	if not _max_power_cache.has(stars):
		var ids := DB.ids_where(func(m): return int(m.stars) == stars and not m.material)
		var total := 0.0
		var n := mini(40, ids.size())
		for i in n:
			total += power_of([{"id": ids[i], "level": DB.MAX_LEVEL, "boost": DB.MAX_BOOST}])
		_max_power_cache[stars] = 4.0 * total / maxf(1.0, float(n))
	return _max_power_cache[stars]

static func _strongest(stars: int) -> Array:
	if not _strongest_cache.has(stars):
		var ids := DB.ids_where(func(m): return int(m.stars) == stars and not m.material and m.skills.size() >= 3)
		var power := {}
		for id in ids:
			power[id] = power_of([{"id": id, "level": DB.MAX_LEVEL, "boost": DB.MAX_BOOST}])
		ids.sort_custom(func(x, y): return float(power[x]) > float(power[y]))
		_strongest_cache[stars] = ids
	return _strongest_cache[stars]


static func points_for(win: bool, rival_skill: float) -> int:
	if win:
		return int(WIN_POINTS * lerpf(0.7, 1.6, rival_skill))
	return -int(LOSS_POINTS * lerpf(1.3, 0.6, rival_skill))


const RANK_REWARDS := [["1st", 1, 300], ["2nd~10th", 10, 250], ["11th~50th", 50, 200], ["Within 1%", 0.01, 160], ["Within 10%", 0.10, 120], ["Within 20%", 0.20, 80], ["Within 30%", 0.30, 60], ["Within 50%", 0.50, 40]]
const ROUND_REWARDS := [["More than 51 Rounds", 51, 30], ["41~50 Rounds", 41, 25], ["31~40 Rounds", 31, 20], ["21~30 Rounds", 21, 15], ["11~20 Rounds", 11, 10], ["Less than 10 Rounds", 0, 5]]
const LUCKY_REWARDS := [["Win1", "energy", 1000], ["Win2", "gold", 100000], ["Win3", "cube", 1]]
const LUCKY_CHANCE := 0.01


static func honour_for_rank(rank: int, total: int) -> int:
	for t in RANK_REWARDS:
		var lim: Variant = t[1]
		if lim is int and rank <= int(lim):
			return int(t[2])
		if lim is float and float(rank) / float(total) <= float(lim):
			return int(t[2])
	return 0


static func lucky_draw() -> Array:
	var won := []
	for t in LUCKY_REWARDS:
		if randf() < LUCKY_CHANCE:
			won.append(t)
	return won


static func entry_gems(rounds: int) -> int:
	for t in ROUND_REWARDS:
		if rounds >= int(t[1]):
			return int(t[2])
	return 0


static func pick_rival(week: int, my_rank: int, salt: int) -> int:
	var progress := week_progress()
	var all := rivals(week)
	var order := range(all.size())
	order.sort_custom(func(x, y): return rival_points(all[x], progress) > rival_points(all[y], progress))
	var rng := RandomNumberGenerator.new()
	rng.seed = week * 7919 + salt
	var i := clampi(my_rank - 1 + rng.randi_range(-6, 8), 0, order.size() - 1)
	return order[i]


static func honour_for(percentile: float) -> int:
	for t in HONOUR_TIERS:
		if percentile <= float(t[0]):
			return int(t[1])
	return 0
