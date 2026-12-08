# Adds the Korea-only webtoon collab monsters (God of High School, Noblesse) to data/monsters.json and installs
# their art from research/webtoon_rips (clean cuts only, upscaled with realesrgan-x4plus-anime, RGB and alpha apart).
# Kits are translated from the HungryApp Korean DB (research/hungryapp/kr.json); global stats are the median of the
# regular monsters that share each one's Korean stat template (or the five closest same-star profiles).
# Safe to re-run. Usage: python tools/add_webtoon.py
import json
import math
import os
import statistics
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
from idle_sprite import upscale

PATH = os.path.join(ROOT, "data", "monsters.json")
SIZES = os.path.join(ROOT, "data", "monster_sizes.json")
HA = os.path.join(ROOT, "research", "hungryapp")
RIPS = os.path.join(ROOT, "research", "webtoon_rips")
CUT = os.path.join(ROOT, "assets", "monsters_cut")


def dmg(m, target="enemy"):
    return {"type": "damage", "mult": m, "target": target}


def sk(name, desc, mp, icon, effects):
    return {"name": name, "description": desc, "mp": mp, "icon": icon, "effects": effects}


def sup(name, desc, icon, effects, cd=12.0):
    return {"name": name, "description": desc, "cooldown": cd, "icon": icon, "effects": effects}


HUB_ART = {"park_ilpyo": "park_ilpyo_hub", "yu_mira": "yu_mira_hub", "jin_mori": "jin_mori_hub"}

REC_DOWN = sk("Recovery Down", "Decreases 1 enemy's REC by 33% for 20s", 40, "REC Down.png",
              [{"type": "debuff", "stat": "rec", "pct": 0.33, "duration": 20.0, "target": "enemy"}])
LEADER_HP = ("Increases leader's HP by 50%", {"element": "leader", "stat": "hp", "pct": 0.5})


def gohs(kid, name, element, art, signature, charyeok):
    return {
        "kr": kid, "id": art, "name": name, "element": element, "stars": 3, "class": "A", "rarity": "rare", "size": 1.9,
        "skills": [REC_DOWN, sk(signature, "Attacks 1 enemy with 200% ATK", 60, "Attack.png", [dmg(2.0)]), charyeok],
        "support": sup(signature, "Attacks 1 enemy with 200% ATK", "Attack.png", [dmg(2.0)]),
        "passive": LEADER_HP,
    }


BLOOD_FIELD = "Attacks all with 75% ATK; inflicts Stage 1 Bleed"
KNEEL = sk("Kneel", "Attacks 1 enemy with 100% ATK; stuns for 2s", 60, "Stun.png",
           [dmg(1.0), {"type": "stun", "duration": 2.0, "target": "enemy", "chance": 1.0}])


def blood_field(mult, mp=None):
    effects = [dmg(mult, "all_enemies"), {"type": "dot", "kind": "bleed", "stage": 1, "duration": 10.0, "target": "all_enemies"}]
    desc = "Attacks all with %d%% ATK; inflicts Stage 1 Bleed" % round(mult * 100)
    return sk("Blood Field", desc, mp, "Bleed All.png", effects) if mp else sup("Blood Field", desc, "Bleed All.png", effects)


NEW = [
    gohs(376, "Park Ilpyo", "fire", "park_ilpyo", "Three Flame Slash",
         sk("Charyeok: Gumiho", "Increases leader's attack speed by 50% for 20s", 100, "Speed Up.png",
            [{"type": "buff", "stat": "speed", "pct": 0.5, "duration": 20.0, "target": "leader"}])),
    gohs(378, "Yu Mira", "nature", "yu_mira", "Moonlight Sword: Ultimate",
         sk("Charyeok: Lu Bu", "Increases leader's Critical Hit by 50% for 20s", 100, "Critical Up.png",
            [{"type": "buff", "stat": "crit", "pct": 0.5, "duration": 20.0, "target": "leader"}])),
    gohs(380, "Jin Mori", "normal", "jin_mori", "Ruyi",
         sk("Je-a Bongchim", "Increases leader's ATK by 80% for 20s", 100, "ATK Up.png",
            [{"type": "buff", "stat": "atk", "pct": 0.8, "duration": 20.0, "target": "leader"}])),
    gohs(382, "Han Daewi", "water", "han_daewi", "Vermilion Bird Kick",
         sk("Water Shield", "Stage 3 shield that absorbs damage for all allies", 100, "Shield All.png",
            [{"type": "shield", "stage": 3, "duration": 15.0, "target": "all_allies"}])),
    {
        "kr": 453, "id": "rai", "art": "rai_theme", "name": "Rai", "element": "normal", "stars": 4, "class": "A",
        "rarity": "super_rare", "size": 2.0, "into": "raizel", "material": ("rai", 1),
        "skills": [KNEEL, sk("Noblesse's Protection", "Stage 2 shield that absorbs damage for all allies", 60, "Shield All.png",
                             [{"type": "shield", "stage": 2, "duration": 15.0, "target": "all_allies"}]), blood_field(0.75, 100)],
        "support": blood_field(0.75),
        "passive": ("Increases Normal Monsters' DEF by 15%", {"element": "normal", "stat": "def", "pct": 0.15}),
    },
    {
        "kr": 457, "id": "raizel", "art": "raizel_lineup_hand", "name": "Raizel", "element": "normal", "stars": 5, "class": "S",
        "rarity": "epic", "size": 2.0, "from": "rai",
        "quote": "I did not permit you to move.",
        "skills": [sk("Noblesse's Blessing", "Increases leader's ATK by 25% for 20s", 40, "ATK Up.png",
                      [{"type": "buff", "stat": "atk", "pct": 0.25, "duration": 20.0, "target": "leader"}]),
                   KNEEL, blood_field(0.75, 100),
                   sk("Wings of Blood", "Attacks 1 enemy with 450% ATK", 150, "Attack.png", [dmg(4.5)])],
        "support": blood_field(1.0),
        "passive": ("Increases Normal Monsters' ATK by 30%", {"element": "normal", "stat": "atk", "pct": 0.3}),
    },
]


def stats_for(kr_num, M):
    kr = {e["num"]: e for e in json.load(open(os.path.join(HA, "kr.json"), encoding="utf8"))}
    match = {x["num"]: x["best"] for x in json.load(open(os.path.join(HA, "match3.json"), encoding="utf8"))
             if x.get("conf") in ("high", "medium") and x.get("best") in M}
    match = {n: g for n, g in match.items() if n in kr and not M[g].get("stats_estimated") and not M[g].get("material")}
    me = kr[kr_num]

    def vec(e):
        return [e["hp"][-1], e["atk"][-1], e["rec"][-1], e["def"][0], e["hp"][0], e["atk"][0], e["rec"][0]]

    same = [g for n, g in match.items() if kr[n]["stars"] == me["stars"] and vec(kr[n]) == vec(me)]
    if len(same) < 3:
        ranked = sorted((sum((math.log(a + 1) - math.log(b + 1)) ** 2 for a, b in zip(vec(kr[n]), vec(me))), g)
                        for n, g in match.items() if kr[n]["stars"] == me["stars"])
        same = [g for _, g in ranked[:5]]
    out = {}
    for key in ("stats", "stats_max"):
        out[key] = {k: int(statistics.median(M[g][key][k] for g in same)) for k in M[same[0]][key]}
    out["stats"]["mp"] = {3: 120, 4: 160, 5: 200, 6: 240}[me["stars"]]
    return out, same


def install_art(mid, rip):
    src = os.path.join(RIPS, rip + ".png")
    im = Image.open(src).convert("RGBA")
    im = im.crop(im.getbbox())
    rgb = np.array(im)[..., :3]
    a = np.array(im)[..., 3]
    tmp = os.path.join(RIPS, "_up")
    os.makedirs(tmp, exist_ok=True)
    Image.fromarray(rgb).save(os.path.join(tmp, "rgb.png"))
    Image.fromarray(np.dstack([a, a, a])).save(os.path.join(tmp, "a.png"))
    up_rgb, up_a = upscale([os.path.join(tmp, "rgb.png"), os.path.join(tmp, "a.png")], 4, "realesrgan-x4plus-anime")
    out = Image.fromarray(np.dstack([up_rgb, up_a[..., 0]]))
    h = 420
    out = out.resize((round(out.width * h / out.height), h), Image.LANCZOS)
    out.save(os.path.join(CUT, mid + ".png"))


def main():
    M = json.load(open(PATH, encoding="utf8"))
    sizes = json.load(open(SIZES, encoding="utf8"))
    for n in NEW:
        st, twins = stats_for(n["kr"], M)
        text, effect = n["passive"]
        mat, qty = n.get("material", ("", 1))
        entry = {
            "id": n["id"], "name": n["name"], "element": n["element"], "stars": n["stars"], "class": n["class"],
            "rarity": n["rarity"], "image": "", "location": "Korean collab (" + ("Noblesse" if n["kr"] >= 448 else "God of High School") + ")",
            "material": False, "quote": n.get("quote", ""), "passive": text, "passive_effect": effect,
            "skills": n["skills"], "support_skill": n["support"],
            "stats": st["stats"], "stats_max": st["stats_max"], "stats_estimated": True, "stats_estimated_parts": ["stats", "stats_max"],
            "evolves_from": n.get("from", ""), "evolves_into": n.get("into", ""), "evolve_material": mat, "evolve_quantity": qty,
            "evolution_tree": [],
        }
        M[n["id"]] = entry
        sizes.setdefault("guess", {})[n["id"]] = n["size"]
        install_art(n["id"], n.get("art", HUB_ART.get(n["id"], n["id"])))
        print(n["id"], st["stats_max"], "from", twins[:5])
    for n in NEW:
        line = [n["id"]]
        while M[line[0]].get("evolves_from"):
            line.insert(0, M[line[0]]["evolves_from"])
        while M[line[-1]].get("evolves_into"):
            line.append(M[line[-1]]["evolves_into"])
        M[n["id"]]["evolution_tree"] = [{"monster": x, "material": M[x]["evolve_material"] if i + 1 < len(line) else "",
                                          "quantity": M[x]["evolve_quantity"] if i + 1 < len(line) else 1} for i, x in enumerate(line)]
    open(PATH, "w", encoding="utf8", newline="").write(json.dumps(M, indent="\t", ensure_ascii=False, sort_keys=True))
    raw = open(SIZES, encoding="utf8", newline="").read()
    open(SIZES, "w", encoding="utf8", newline="").write(json.dumps(sizes, indent="\t", ensure_ascii=False) + ("\n" if raw.endswith("\n") else ""))


if __name__ == "__main__":
    main()
