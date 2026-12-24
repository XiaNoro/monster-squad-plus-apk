extends Node

var failures := 0


func check(cond: bool, what: String) -> void:
	if cond:
		print("  ok    ", what)
	else:
		failures += 1
		print("  FAIL  ", what)


func _ready() -> void:
	Save.save_path = "user://systems_test.json"
	Save.reset()
	Save.data.gold = 10_000_000
	Save.data.gems = 1000

	print("exp table")
	check(DB.exp_to_next(1, 1) == 2 and DB.exp_to_next(29, 6) == 373, "wiki values (1★ L1→2 = 2, 6★ L29→30 = 373)")
	var total := 0
	for l in range(1, 30):
		total += DB.exp_to_next(l, 6)
	check(total == 4754, "6★ total to Lv30 = 4754 (got %d)" % total)

	print("passives")
	var flat_pct := []
	for id in DB.monsters:
		var pe: Dictionary = DB.monsters[id].get("passive_effect", {})
		if pe.has("flat") and String(pe.get("stat", "")) in ["crit", "crit_dmg", "mp_regen", "speed"]:
			flat_pct.append(id)
	check(flat_pct.is_empty(), "no flat crit/speed/mp-regen passives %s" % [flat_pct])
	check(is_equal_approx(float(DB.monster("glintfang").passive_effect.get("pct", 0.0)), 0.3), "Glintfang Normal crit +30%")

	print("skill numbers")
	var pct_re := RegEx.create_from_string("(\\d+)%")
	var crit_re := RegEx.create_from_string("\\(?100%\\s*crit\\w*\\s*\\w*\\)?")
	var off := []
	var checked := 0
	for id in DB.monsters:
		var m: Dictionary = DB.monsters[id]
		var skills: Array = m.get("skills", []).duplicate()
		if m.has("support_skill"):
			skills.append(m.support_skill)
		for s in skills:
			var desc := String(s.get("description", "")).to_lower()
			if "[" in desc or "shield" in desc:
				continue
			checked += 1
			var vals := {}
			for e in s.get("effects", []):
				for f in ["mult", "pct", "chance", "tick"]:
					if e.has(f):
						vals[roundi(float(e[f]) * 100.0)] = true
			for r in pct_re.search_all(crit_re.sub(desc, "", true)):
				if not vals.has(int(r.get_string(1))):
					off.append("%s/%s" % [id, s.get("name", "")])
					break
	check(off.is_empty() and checked > 1000, "every percentage in %d skill descriptions is in its effects %s" % [checked, off.slice(0, 8)])

	print("evolution trees")
	var treeless := []
	for id in DB.monsters:
		var m: Dictionary = DB.monsters[id]
		if String(m.get("evolves_into", "")) == "" and String(m.get("evolves_from", "")) == "":
			continue
		var tree: Array = m.get("evolution_tree", [])
		if tree.size() < 2 or not tree.any(func(s): return s.monster == id):
			treeless.append(id)
	check(treeless.is_empty(), "every monster in an evolution line has its tree %s" % [treeless])
	var skel: Array = DB.monster("skeleme").evolution_tree.map(func(s): return s.monster)
	check(skel == ["skulme", "skelme", "skeleme"] and DB.monster("skelme").evolve_material == "skelme", "Skulme > Skelme > Skeleme line")

	print("sky tower bought drops")
	var bad_floors := []
	for f in range(1, SkyTower.FLOORS + 1):
		var normal := SkyTower.possible_drops(f)
		var bought := SkyTower.possible_drops(f, true)
		var types := normal.map(func(s): return s.type)
		var best: int = normal.map(func(s): return int(s.rank)).max()
		if bought[1] != normal[normal.size() - 1] or int(bought[0].rank) >= best or not types.has(bought[0].type):
			bad_floors.append(f)
	check(bad_floors.is_empty(), "bought ticket list is the floor's own list, one rank lower %s" % [bad_floors])

	print("boost")
	var t := Save.add_monster("balrog", 30)
	check(DB.boost_chance("balrog", "balrog") == 1.0, "same rank 100%")
	var two_lower := 0.6 if Events.has("boost_chance") else 0.4
	check(is_equal_approx(DB.boost_chance("balrog", "flarepaw"), two_lower), "2 stars lower %d%%" % roundi(two_lower * 100))
	check(DB.boost_cost("balrog", 0) == 1431 and DB.boost_cost("pink_bean", 4) == 11487, "cost table (5★ +1 = 1,431; 6★ +5 = 11,487)")
	var mat := Save.add_monster("firbal", 1)
	var r := Save.boost(int(t.uid), int(mat.uid))
	var low_pt := 8 if Events.has("boost_chance") else 2
	check(r.ok and (r.success or int(r.boost_pt) == low_pt), "low material: success or +%d Boost PT" % low_pt)

	print("feed")
	var target := Save.add_monster("firepaw", 1)
	var foods := []
	for i in 3:
		foods.append(int(Save.add_monster("flarepaw", 10).uid))
	var f := Save.feed(int(target.uid), foods)
	check(f.ok and int(Save.get_owned(int(target.uid)).level) > 1, "feeding raises level (+%d exp)" % int(f.get("exp", 0)))

	print("awaken")
	var six := Save.add_monster("pink_bean", 30)
	var same := Save.add_monster("pink_bean", 30)
	var other_el := Save.add_monster("aquabella", 30)
	check(not Save.awaken_preview(int(six.uid), int(other_el.uid)).ok, "different element rejected")
	var ap := Save.awaken_preview(int(six.uid), int(same.uid))
	var gain := 4 if Events.has("awaken") else 3
	check(ap.ok and int(ap.gain) == gain and int(ap.cost) == 150000, "identical monster: +%d cap for 150,000 gold" % gain)
	Save.awaken(int(six.uid), int(same.uid))
	check(Save.max_level(Save.get_owned(int(six.uid))) == 30 + gain, "cap is now %d" % (30 + gain))
	Save.grant_exp(Save.get_owned(int(six.uid)), 100000)
	check(int(Save.get_owned(int(six.uid)).level) == 30 + gain, "levels past 30 up to the new cap")
	var s30 := DB.stats_at("pink_bean", 30)
	var s33 := DB.stats_at("pink_bean", 33)
	check(int(s33.hp) > int(s30.hp), "stats keep growing past 30 (%d -> %d HP)" % [int(s30.hp), int(s33.hp)])

	print("pets")
	var pet := Save.add_pet("lucerna")
	var low := Save.add_monster("rubyhide", 10)
	check(not Save.equip_pet(int(low.uid), int(pet.uid), false).ok, "level requirement enforced")
	check(Save.equip_pet(int(six.uid), int(pet.uid), false).ok, "equip on a Lv33 monster")
	var spec := Save.pet_spec(Save.get_owned(int(six.uid)))
	check(int(spec.stats.hp) == 430, "pet stats applied (HP +430)")

	print("evolution is free")
	var evo := Save.add_monster("firepaw", 30)
	evo.boost = 5
	var ev_mat := Save.add_monster("rubi", 30)
	ev_mat.boost = 5
	var gold_before := int(Save.data.gold)
	var er := Save.evolve(int(evo.uid))
	check(er.ok and int(Save.data.gold) == gold_before, "evolved without gold (%s)" % er.get("into", er.get("reason", "")))

	print("no duplicate by evolving in a team")
	var low_evo := Save.add_monster("firepaw", 30)
	low_evo.boost = 5
	var mat2 := Save.add_monster("rubi", 30)
	mat2.boost = 5
	var saved_team: Array = Save.data.team.duplicate()
	Save.data.team = [int(low_evo.uid), int(evo.uid)]
	check(not Save.can_evolve(int(low_evo.uid)).ok and Save.get_owned(int(low_evo.uid)).id == "firepaw", "blocked while %s is in the team" % evo.id)
	Save.data.team = [int(low_evo.uid)]
	check(Save.can_evolve(int(low_evo.uid)).ok, "allowed once the other is out")
	Save.data.team = saved_team
	Save.remove_monster(int(low_evo.uid))
	Save.remove_monster(int(mat2.uid))

	print("missions & attendance")
	var m: Dictionary = Missions.DAILY[0]
	Save.track(m.event, int(m.goal))
	var g0 := int(Save.data.gold)
	check(Save.claim_mission("daily", m) and int(Save.data.gold) == g0 + int(m.reward.gold), "daily '%s' pays %d gold" % [m.text, int(m.reward.gold)])
	check(not Save.claim_mission("daily", m), "can't claim twice")
	check(Save.attendance_ready(), "attendance ready")
	var ar := Save.claim_attendance()
	check(ar.get("cube", "") == "yellow" and int(Save.data.cube_items.get("yellow", 0)) == 1, "day 1 = Yellow Cube into cube items")
	check(not Save.attendance_ready(), "one stamp per day")

	print("save and reload")
	var a := Save.add_monster("firepaw", 5)
	var b := Save.add_monster("dripbal", 5)
	var c := Save.add_monster("leavbal", 5)
	Save.data.teams = [[], [], [], [], []]
	Save.data.team_index = 0
	Save.data.team = [int(a.uid), int(b.uid), int(c.uid)]
	Save.data.league = {"team": [int(c.uid), int(a.uid)]}
	Save.save_game()
	Save.load_game()
	check(Save.data.team.all(func(u): return typeof(u) == TYPE_INT), "team ids load as whole numbers")
	check(Save.data.team.find(int(c.uid)) == 2, "team lookup finds a monster after reload")
	check(Array(Save.data.league.team).find(int(a.uid)) == 1, "league team lookup works after reload")
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Save.save_path))
	raw.team = [int(a.uid), int(b.uid), int(a.uid)]
	var file := FileAccess.open(Save.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	Save.load_game()
	check(Save.data.team == [int(a.uid), int(b.uid)], "a duplicated team member is dropped on load")
	check(not Save.equip_pet(int(a.uid), int(pet.uid), false).ok or Save.pet_spec(Save.get_owned(int(a.uid))) != {}, "pets still resolve after reload")
	check(not Save.sell(int(b.uid)) > 0, "team members can't be sold after reload")
	raw = JSON.parse_string(FileAccess.get_file_as_string(Save.save_path))
	raw.teams = [raw.team, [], []]
	file = FileAccess.open(Save.save_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(raw))
	file.close()
	Save.load_game()
	check(Save.data.teams.size() == Save.TEAM_PRESETS and Save.TEAM_PRESETS == 5, "old 3-team saves grow to 5 team tabs")
	var team_before: Array = Save.data.team.duplicate()
	Save.switch_team(4)
	Save.set_team([int(c.uid)])
	Save.switch_team(0)
	check(Save.data.team == team_before and Save.data.teams[4] == [int(c.uid)], "team 5 keeps its own members")
	Save.switch_team(4)
	check(Save.data.team == [int(c.uid)] and int(Save.data.team_index) == 4, "switching to team 5 loads it")
	Save.switch_team(0)

	var duel := {}
	var dino := {}
	for i in LeagueSeasons.SEASONS.size():
		var s := LeagueSeasons.season(i)
		if LeagueSeasons.team_size(s) == 1:
			duel = s
		if String(s.name) == "Dino Gorge League":
			dino = s
	check(not duel.is_empty() and LeagueSeasons.rule_lines(duel) == ["No Rule!!"], "1 vs 1 league has no rules")
	check(LeagueSeasons.team_size(dino) == Save.LEAGUE_TEAM and LeagueSeasons.rule_lines(dino).size() == 5, "team leagues list boosts and rules")
	var rv: Dictionary = Arena.rivals(1)[0]
	check(LeagueScreen.rival_league_team(rv, 5000.0, 1).size() == 1, "1 vs 1 rival brings one monster")
	var popular := 0
	var unique := true
	for i in 30:
		var team := Arena.rival_team(Arena.rivals(i)[0], 60000.0)
		var ids := {}
		for mm in team:
			ids[mm.id] = true
			if Arena.pick_weights().has(mm.id):
				popular += 1
		unique = unique and ids.size() == team.size()
	check(unique and popular >= 100, "strong rivals field unique, popular footage picks (%d / 120)" % popular)
	check(Arena.bracket(0) == "D" and Arena.bracket(249) == "C" and Arena.bracket(450) == "A" and Arena.bracket(1000) == "SS", "arena brackets by points")
	var low_rv := {"skill": 1.0, "seed": 5}
	check(Arena.power_of(Arena.rival_team(low_rv, 20000.0, 50)) < 20000.0 * 0.95, "D bracket rivals scale below the player's power")
	var b_team := Arena.rival_team({"skill": 0.0, "seed": 5}, 1000.0, 300)
	check(Arena.power_of(b_team) >= Arena._max_squad_power(5) * 0.85, "B bracket rivals have a ★5 power floor")
	var ss_team := Arena.rival_team({"skill": 0.0, "seed": 5}, 1000.0, 1300)
	var ss_maxed := ss_team.all(func(m): return int(m.level) == DB.MAX_LEVEL and int(m.boost) == DB.MAX_BOOST and int(DB.monster(m.id).stars) == 6 and m.has("stones"))
	check(ss_maxed and is_equal_approx(float(ss_team[0].hp_mult), 1.525) and is_equal_approx(float(ss_team[0].atk_mult), 1.35), "SS rivals: maxed ★6 with stones, stats raised by points")
	check(LeagueScreen.rival_league_team(rv, 5000.0).size() == Save.LEAGUE_TEAM, "team rival brings a full team")

	print("tower floors")
	var drops_known := 0
	for fl in range(1, SkyTower.TIER_FLOORS + 1):
		if SkyTower.known(fl).has("drops"):
			drops_known += 1
	var f31 := SkyTower.floor_quest(31)
	check(drops_known == SkyTower.TIER_FLOORS and f31.boss == "yakkelder" and f31.enemies.has("yakkadin"), "every floor has a footage Drop List; floor 31 rooms use its footage enemies")

	print("friends")
	Save.data.friends = Friends.starting_friends()
	var fangz: Dictionary = Save.data.friends[1].duplicate()
	Friends.remove_friend(String(fangz.name))
	Friends.ensure_defaults()
	check(not Friends.is_friend(String(fangz.name)) and Save.data.friends.size() == Friends.DEFAULT_FRIENDS.size() - 1, "removed starting friend stays removed after reload")
	Friends.add_friend(fangz)
	Friends.remove_friend(String(fangz.name))
	Friends.add_friend(fangz)
	check(Friends.is_friend(String(fangz.name)) and not String(fangz.name) in Save.data.friends_removed, "re-added friend is a friend again")
	var mew := BattleUnit.create(BattleUnit.PLAYER, 0, "mewer", 30, 0)
	var atk := float(mew.base.atk)
	LeagueSeasons.apply(mew, duel)
	check(is_equal_approx(float(mew.base.atk), atk), "1 vs 1 featured monster gets no stat change")
	var sprout := {}
	for i in LeagueSeasons.SEASONS.size():
		if String(LeagueSeasons.SEASONS[i].name) == "Sprout Island League":
			sprout = LeagueSeasons.season(i)
	var pat := BattleUnit.create(BattleUnit.PLAYER, 0, "patchuus", 30, 0)
	var ulm := BattleUnit.create(BattleUnit.PLAYER, 1, "ulmigrand", 30, 0)
	var rec := float(pat.base.rec)
	var hp := ulm.max_hp
	var ulm_atk := float(ulm.base.atk)
	LeagueSeasons.apply(pat, sprout)
	LeagueSeasons.apply(ulm, sprout)
	check(is_equal_approx(float(pat.base.rec), rec * 5.0), "Sprout league multiplies Patchuus REC by 5")
	check(is_equal_approx(ulm.max_hp, hp * 5.0) and is_equal_approx(ulm.hp, ulm.max_hp), "Sprout league gives 3-star monsters 5x HP at full health")
	check(is_equal_approx(float(ulm.base.atk), ulm_atk + 1000.0), "Sprout league gives Ulmigrand +1000 ATK")
	check(LeagueSeasons.rule_lines(sprout).size() == 7, "Sprout league lists its seven rules")
	check(LeagueSeasons.team_size(sprout) == 8 and LeagueScreen.rival_league_team(rv, 5000.0, 8).size() == 8, "8 vs 8 leagues bring eight monsters")
	check(LeagueSeasons.reward_for(1)[2] == "gold" and LeagueSeasons.reward_for(3)[2] == "silver" and LeagueSeasons.reward_for(10)[2] == "bronze" and LeagueSeasons.reward_for(11)[2] == "", "league badges go to the top three reward rows only")
	Save.data.badges = {}
	var won := Save._settle_league({"season": 7, "points": 999999, "rounds": 10, "wins": 10})
	check(String(won.badge) == "gold" and int(Save.data.badges.get(LeagueSeasons.badge_key(7, "gold"), 0)) == 1, "a league season win adds that league's gold badge")
	check(LeagueSeasons.badges_owned("gold") == 1 and LeagueSeasons.badge_points() == 3, "badge list counts and points follow owned badges")

	var four: Dictionary = DB.special("elemental_island").quests[4]
	var cao: Array = Array(four.rare).filter(func(r): return String(r.id) == "caocao")
	check(Array(four.drops).has("caocao") and cao.size() == 1 and float(cao[0].chance) < 0.01, "Temple of Four Elements can rarely drop CaoCao")
	var mat_q := StageBuilder.special_quest(DB.special("material_island"), 11)
	mat_q.drop_mult = 1.0
	var mat_rng := RandomNumberGenerator.new()
	mat_rng.seed = 7
	var mat_boss := 0
	var mat_boxes := 0
	for i in 4000:
		var got := StageBuilder.roll_drops(mat_q, ["o_drank", "o_drank", "o_fruit", "o_fruit", "o_drank", "o_fruit", "o_drank", String(mat_q.boss)], false, mat_rng)
		mat_boxes += got.size()
		mat_boss += got.filter(func(d): return String(d.id) == String(mat_q.boss)).size()
	check(abs(mat_boss / 4000.0 - 0.04) < 0.01 and abs(mat_boxes / 4000.0 - 0.39) < 0.05, "special island drops: 5%% per enemy, 4%% boss (%d boss, %.2f boxes/run)" % [mat_boss, mat_boxes / 4000.0])
	var keep_mail: Array = Save.data.get("mail", []).duplicate(true)
	Save.data.mail = []
	Save.data.erase("mail_holiday_2026")
	Mail.refresh()
	Mail.refresh()
	var hol: Array = Mail.inbox().filter(func(m): return String(m.from) == Mail.HOLIDAY_FROM and int(m.reward.get("gems", 0)) == 1000)
	var hol_want := 1 if Mail.holiday_open(Time.get_date_string_from_system()) else 0
	check(hol.size() == hol_want and (hol_want == 0 or String(hol[0].text) == "Happy holidays!"), "the 1000-gem holiday gift from XiaNoro is mailed once")
	check(Mail.holiday_open("2026-12-11") and Mail.holiday_open("2027-01-15") and not Mail.holiday_open("2027-01-16"), "holiday gift stops after January 15")
	Save.data.mail = keep_mail
	var spawns := 0
	var trng := RandomNumberGenerator.new()
	trng.seed = 4
	for i in 20000:
		for wave in StageBuilder.waves_for(four, trng):
			for e in wave:
				if String(e.id) == "caocao":
					spawns += 1
	check(spawns > 40 and spawns < 160, "CaoCao shows up in about 0.5%% of temple runs (%d / 20000)" % spawns)
	var panda := 0
	var panda_kills := 0
	var prng := RandomNumberGenerator.new()
	prng.seed = 9
	var four_q := StageBuilder.special_quest(DB.special("elemental_island"), 4)
	four_q.drop_mult = 0.15
	for i in 4000:
		var waves := StageBuilder.waves_for(four_q, prng)
		var kills := []
		for w in waves:
			for e in w:
				kills.append(String(e.id))
		panda_kills += kills.count("pandabond")
		panda += StageBuilder.roll_drops(four_q, kills, false, prng, waves).filter(func(d): return String(d.id) == "pandabond").size()
	check(panda < 4000 * 0.06, "temple rare list only guarantees a monster that spawned as the rare (%d Pandabond in 4000 Hell runs, %d kills)" % [panda, panda_kills])

	Save.data.stones = []
	Save.data.stone_cap = MagicStones.START_STONE_CAP
	Save.data.gems = 130
	for i in 3:
		Save.add_stone({"type": "bravery", "rank": 0})
	Save.add_stone({"type": "steel", "rank": 3, "variant": 2})
	var stacks := Save.stone_stacks(Save.free_stones())
	check(stacks.size() == 2 and Array(stacks[0].uids).size() == 3, "stones stack by type, rank and variant")
	var stone_gold := int(Save.data.gold)
	var sold := Save.sell_stones(Array(stacks[0].uids).slice(0, 2))
	check(sold == 2 * MagicStones.SELL_PRICE[0] and int(Save.data.gold) == stone_gold + sold and Save.free_stones().size() == 2, "selling two stones from a stack pays for two")
	check(MagicStones.START_STONE_CAP == 24, "the stone box starts at 24 slots")
	check(Save.expand_stone_box() and int(Save.data.stone_cap) == 36 and int(Save.data.gems) == 70, "Expand Stone Slots costs 60 gems for 12 slots")
	check(Save.expand_stone_box() and int(Save.data.stone_cap) == 48 and not Save.expand_stone_box() and int(Save.data.stone_cap) == 48, "expanding needs 60 gems")

	Save.data.progress = {}
	Save.data.energy_cap = Save.START_ENERGY_CAP
	var cap_island: Dictionary = DB.islands[0]
	var hard_n: int = cap_island.difficulties.hard.stages.size()
	for i in hard_n - 1:
		Save.mark_stage_cleared(cap_island.id, "hard", i)
	check(int(Save.data.energy_cap) == 40, "a half-cleared Hard island gives no energy cap")
	Save.mark_stage_cleared(cap_island.id, "hard", hard_n - 1)
	check(int(Save.data.energy_cap) == 42 and Save.earned_energy_cap() == 42, "clearing a Hard island adds 2 energy cap")
	Save.mark_stage_cleared(cap_island.id, "hard", hard_n - 1)
	check(int(Save.data.energy_cap) == 42, "re-clearing the last stage adds nothing")
	var norm_n: int = cap_island.difficulties.normal.stages.size()
	for i in norm_n:
		Save.mark_stage_cleared(cap_island.id, "normal", i)
	check(int(Save.data.energy_cap) == 44 and Save.earned_energy_cap() == 44, "clearing a Normal island adds 2 energy cap")
	var all_clears := 0
	for isl in DB.islands:
		all_clears += isl.difficulties.size()
	check(Save.START_ENERGY_CAP + 2 * all_clears == 88, "every island cleared on every difficulty gives 88 energy cap")

	Save.data.progress = {}
	Save.data.tower_floor = 0
	Save.data.energy_cap = Save.START_ENERGY_CAP
	for fl in range(1, 5):
		Save.mark_floor_cleared(fl)
	check(int(Save.data.energy_cap) == 40, "Sky Tower floors 1-4 give no energy cap")
	Save.mark_floor_cleared(5)
	check(int(Save.data.energy_cap) == 41, "Sky Tower floor 5 adds 1 energy cap")
	Save.mark_floor_cleared(5)
	check(int(Save.data.energy_cap) == 41, "re-clearing floor 5 adds nothing")
	for fl in range(6, SkyTower.TIER_FLOORS + 1):
		Save.mark_floor_cleared(fl)
	check(int(Save.data.energy_cap) == 50 and Save.earned_energy_cap() == 50, "all 50 Sky Tower floors give +10 energy cap")
	for fl in range(SkyTower.TIER_FLOORS + 1, SkyTower.FLOORS + 1):
		Save.mark_floor_cleared(fl)
	check(int(Save.data.energy_cap) == 64 and Save.earned_energy_cap() == 64, "Tiers II-VIII add +2 energy cap each, not +1 per 5 floors")

	print("sky tower tiers")
	check(SkyTower.FLOORS == 400 and SkyTower.tier_of(50) == 1 and SkyTower.tier_of(51) == 2 and SkyTower.local_floor(233) == 33 and SkyTower.floor_name(233) == "Tier V · Floor 33", "8 tiers of 50, floor 233 = Tier V floor 33")
	var t1 := SkyTower.floor_quest(1)
	var t2 := SkyTower.floor_quest(51)
	var t8 := SkyTower.floor_quest(400)
	check(t2.boss == t1.boss and int(t2.level) == DB.MAX_LEVEL and is_equal_approx(float(t2.hp_mult), 3.25) and is_equal_approx(float(t2.atk_mult), 1.4), "Tier II floor 1: floor 1 boss at Lv30, x3.25 HP, x1.4 ATK")
	check(is_equal_approx(float(t8.hp_mult), 22.0) and is_equal_approx(float(t8.atk_mult), 5.55), "Tier VIII floor 50: x22 HP, x5.55 ATK")
	check(SkyTower.floor_quest(51).boss_traits.size() == 1 and SkyTower.floor_quest(101).boss_traits.size() == 2 and SkyTower.floor_quest(251).boss_traits.size() == 3, "boss traits: 1 in Tier II, 2 from III, 3 from VI")
	var bumped := true
	for fl in range(1, SkyTower.TIER_FLOORS + 1):
		var base := SkyTower.possible_drops(fl)
		var up := SkyTower.possible_drops(fl + 50 * 5)
		for k in base.size():
			if int(up[k].rank) != mini(MagicStones.S, int(base[k].rank) + 3) and int(base[k].rank) < MagicStones.S:
				bumped = false
			if int(up[k].rank) >= MagicStones.B and int(up[k].variant) == 0:
				bumped = false
	check(bumped, "Tier VI drop lists are the footage lists three ranks up (cap S), with a variant from B")
	var srng := RandomNumberGenerator.new()
	srng.seed = 5
	var splus := 0
	var zero_boxes := 0
	for i in 2000:
		var got := SkyTower.roll_stones(391, srng)
		zero_boxes += 1 if got.is_empty() else 0
		for st in got:
			splus += 1 if int(st.rank) == MagicStones.SP else 0
	check(splus > 0 and zero_boxes == 0, "Tier VIII floors 41-50 can drop S+ and always give a box (%d S+)" % splus)
	check(SkyTower.cube_reward(50) == "" and SkyTower.cube_reward(55) == "blue" and SkyTower.cube_reward(70) == "yellow" and SkyTower.cube_reward(205) == "yellow" and SkyTower.cube_reward(210) == "red" and SkyTower.cube_reward(215) == "yellow" and SkyTower.cube_reward(57) == "", "cube schedule: blue 55-65, yellow from 70, red every 10 from 210")
	var r160 := SkyTower.first_clear_rewards(160)
	check(r160.size() == 1 and String(r160[0].reward.get("monster", "")) == "park_ilpyo" and SkyTower.floor_quest(160).boss == "park_ilpyo", "Tier IV floor 10: Park Ilpyo boss and first-clear reward instead of a cube")
	var r300 := SkyTower.first_clear_rewards(300)
	check(r300.size() == 2 and r300[0].reward.get("cube", "") == "red" and int(r300[1].reward.stone.rank) == MagicStones.S, "floor 300: red cube + Rank S stone")
	var box_types: Array = [300, 320, 350].map(func(fl): return String(SkyTower.first_clear_rewards(fl).filter(func(x): return x.reward.has("stone"))[0].reward.stone.type))
	check(box_types == ["bravery", "vitality", "steel"], "floors 300/320/350 give different stone types %s" % [box_types])
	var tower_mission: Dictionary = Missions.ENDLESS.filter(func(e): return e.id == "e_tower")[0]
	check(int(tower_mission.goals[-1]) == 400 and int(tower_mission.rewards[-1].gems) == 1280, "reaching floor 400 pays 1280 gems")
	var r400 := SkyTower.first_clear_rewards(400)
	check(r400.size() == 2 and String(r400[0].reward.get("monster", "")) == "raizel" and int(r400[1].reward.stone_pick) == MagicStones.SP, "floor 400: Raizel + S+ stone of your choice")
	var missing_ok := true
	for fl in [200, 360, 370, 380]:
		var q := SkyTower.floor_quest(fl)
		if not DB.has_monster(String(q.boss)):
			missing_ok = false
	check(missing_ok, "collab floors whose monster is not added yet keep their footage boss")
	var leaked := DB.ids_where(func(_m): return true).filter(func(id): return DB.is_collab(id))
	check(leaked.is_empty() and DB.ids_where(func(_m): return true, true).has("raizel"), "collab monsters stay out of cube, fusion and enemy pools")
	var tops: Array = SkyTower.rank_list().map(func(r): return int(r.floor))
	check(tops.max() <= SkyTower.FLOORS and tops.max() > SkyTower.TIER_FLOORS, "rivals climb past Tier I")
	Save.data.mail = []
	Save.data.stones = []
	Mail.send("Sky Tower", {"stone_pick": MagicStones.SP}, "pick", true)
	var pick_id := int(Mail.inbox()[0].id)
	check(Mail.claim_all().is_empty() and Mail.inbox().size() == 1, "Receive All leaves choice rewards in the box")
	Mail.claim_choice(pick_id, {"stone": {"type": "bravery", "rank": MagicStones.SP, "variant": 1}})
	check(Mail.inbox().is_empty() and Save.data.stones.size() == 1 and int(Save.data.stones[0].rank) == MagicStones.SP, "choosing a stone adds it to the stone box")
	Save.data.stones = []
	Save.data.mail = []
	Save.data.tower_floor = 170
	Save.data.erase("tower_collab_sent")
	SkyTower.send_first_clear(160)
	check(SkyTower.catch_up_collab() == 1 and Mail.inbox()[0].reward.get("monster", "") == "yu_mira" and SkyTower.catch_up_collab() == 0, "collab floors cleared before their monster arrived are sent once later")
	Save.data.mail = []
	Save.data.tower_floor = 0

	Save.data.tower_floor = 0
	Save.data.raid_cleared = {}
	Save.data.energy_cap = Save.START_ENERGY_CAP
	var raid_id: String = Raids.all()[0].id
	for run in 2:
		Save.data.raid = {"date": Save._today(), "id": raid_id, "picked": [], "hp": {}, "room": Raids.ROOMS - 1, "done": false, "gold": 0, "party": []}
		Save.record_raid_room({}, true, 0)
		check(int(Save.data.energy_cap) == 50 and int(Save.data.raid_cleared[raid_id]) == run + 1, "raid clear %d leaves energy cap at 50" % (run + 1))
	check(Save.earned_energy_cap() == 50, "a raid's first clear counts once")
	Save.data.raid = {}

	print("\n%s (%d failures)" % ["ALL PASSED" if failures == 0 else "FAILED", failures])
	get_tree().quit(1 if failures > 0 else 0)
