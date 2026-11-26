# Re-reads skill descriptions that build_db.gd only half understood and corrects the effects in
# data/monsters.json: chances on stun/silence/dispel/shield break/DoT, buff and debuff stat/value/duration,
# heal and damage percentages, guaranteed crits and per-tick DoT damage ("[6 times 50% ATK]").
# Safe to re-run. Prints every change; --dry shows them without writing.
# Usage: python tools/fix_skill_effects.py [--dry]
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PATH = os.path.join(ROOT, "data", "monsters.json")

STAT = {"atk": "atk", "attack": "atk", "offense": "atk", "def": "def", "defense": "def", "armor": "def", "armour": "def",
        "crit": "crit", "critical": "crit", "cri": "crit", "speed": "speed", "spd": "speed", "seed": "speed",
        "rec": "rec", "recovery": "rec"}
STAT_RE = r"(atk|attack|offense|def|defense|armou?r|crit(?:ical)?|cri|speed|spd|seed|rec(?:overy)?)"
DOT_KIND = {"bleed": "bleed", "burn": "burn", "poison": "poison", "chill": "freeze", "freeze": "freeze"}

DOT_TICK = 1.5

OVERRIDES = {
    ("morrigan", "Divine Retribution"): [{"type": "damage", "mult": 4.5, "target": "enemy"}, {"type": "silence", "duration": 5.0, "target": "enemy", "chance": 0.5}],
}


def pct(x):
    return round(int(x) / 100.0, 4)


def secs(text, default):
    m = re.search(r"(\d+)\s*(?:s\b|sec|seconds?)", text)
    return float(m.group(1)) if m else default


def of_type(effs, t):
    return [e for e in effs if e.get("type") == t]


def side_target(c, enemy):
    if enemy:
        if re.search(r"\ball\b|enemies", c):
            return "all_enemies"
        if re.search(r"\b(one|1|single|an?)\s*(enemy|target)|enemy's|\benemy\b", c):
            return "enemy"
        return None
    if "random" in c:
        return "random_ally"
    if "leader" in c:
        return "leader"
    if re.search(r"\b(self|itself|own)\b", c):
        return "self"
    if re.search(r"\b(team|all|allies|ally's)\b|teamp", c):
        return "all_allies"
    return None


def stat_of(word):
    word = word.strip()
    return STAT.get(word) or STAT.get(word[:3]) or "atk"


def effect_values(effs):
    vals = set()
    for e in effs:
        for f in ("mult", "pct", "chance", "tick"):
            if isinstance(e.get(f), (int, float)):
                vals.add(round(e[f] * 100))
    return vals


def value_after_stat(c, sw):
    tail = c[sw.end():]
    m = re.search(r"(\d+)%(?!\s*chance)", tail) or re.search(r"(\d+)%(?!\s*chance)", c)
    return pct(m.group(1)) if m else None


def pick(effs, t, stat):
    same = [e for e in of_type(effs, t) if e.get("stat") == stat and not e.get("_set")]
    free = [e for e in of_type(effs, t) if not e.get("_set")]
    if same or free:
        return (same or free)[0]
    e = {"type": t}
    effs.append(e)
    return e


SKIP = r"shield|return|reflect|reviv|steal|bomb|immun|provok|stun|silenc|dispel|remov|inflict|stage|poison|burn|bleed|chill|freez"
DMG = r"\b(attacks?|damage|dmg|hits?)\b|%\s*(?:percent\s*)?atk\b"


def fix(desc, effs):
    d = desc.lower()
    effs = [dict(e) for e in effs]
    nums = [int(x) for x in re.findall(r"(\d+)%", d)]
    settled = all(n in effect_values(effs) for n in nums)
    plain = re.sub(r"\[[^\]]*\]", "", d)
    clauses = [c.strip() for c in re.split(r";|,(?![^(\[]*[)\]])|\+(?=\s*[a-z])", plain) if c.strip()]

    for kind in ("stun", "silence"):
        m = (re.search(r"(\d+)%\s*chance\s*(?:to|of)?\s*(?:inflict\s*)?" + kind, d)
             or re.search(kind + r"[^;%]*?\(?\s*(\d+)%\s*chance", d)
             or re.search(r"randomly\s*" + kind + r"[^\[;]*\[(\d+)%\]", d))
        if m:
            es = of_type(effs, kind)
            if not es:
                es = [{"type": kind, "target": "all_enemies" if re.search(r"\ball\b", d) else "enemy", "duration": secs(d[m.start():], 2.0 if kind == "stun" else 3.0)}]
                effs.append(es[0])
            for e in es:
                e["chance"] = pct(m.group(1))
    for kind in ("stun", "silence"):
        m = re.search(kind + r"\s*(?:for\s*)?(\d+)\s*(?:s\b|sec)", d)
        if m and not of_type(effs, kind):
            effs.append({"type": kind, "target": "enemy", "duration": float(m.group(1)), "chance": 1.0})

    m = re.search(r"(?:dispel|remov\w*\s*(?:all\s*)?(?:boosts?|buffs?)[^(;]*)\s*\(\s*(\d+)%(?:\s*chance)?\s*\)", d)
    for e in of_type(effs, "dispel") if m else []:
        e["chance"] = pct(m.group(1))
    m = re.search(r"shield\s*break\s*chance\s*(\d+)%|(\d+)%\s*chance\s*(?:to|of)\s*shield\s*break", d)
    for e in of_type(effs, "shield_break") if m else []:
        e["chance"] = pct(m.group(1) or m.group(2))
        if re.search(r"\ball\b", d):
            e["target"] = "all_enemies"

    m = re.search(r"(\d+)%\s*chance\s*to\s*inflict", d)
    for e in of_type(effs, "dot") if m else []:
        e["chance"] = pct(m.group(1))
    for e in of_type(effs, "dot"):
        m = re.search(r"\[\s*(\d+)\s*times\s*(?:atk\s*)?(\d+)%", d)
        if m:
            e["tick"] = pct(m.group(2))
        f = re.search(r"stage\s*\d\s*(?:powerful\s*)?\w+\s*for\s*(\d+)\s*s", d)
        if f:
            e["duration"] = float(f.group(1))
        elif m:
            e["duration"] = 10.0 if int(m.group(1)) >= 6 else int(m.group(1)) * DOT_TICK

    if re.search(r"100%\s*crit", d):
        for e in of_type(effs, "damage"):
            e["crit"] = True
    plain = re.sub(r"\(?100%\s*crit\w*\s*\w*\)?", "", plain)
    clauses = [re.sub(r"\(?100%\s*crit\w*\s*\w*\)?", "", c) for c in clauses]

    for c in [] if settled else clauses:
        if not re.search(r"\d+%", c) or re.search(SKIP, c):
            continue
        sw = re.search(STAT_RE, c.replace("critical hit", "critical"))
        chance = re.search(r"\(?\s*(\d+)%\s*chance", c)
        if sw and re.search(r"debuff|decreas|descreas|reduc|lower|-\s*\d", c):
            val = value_after_stat(c.replace("critical hit", "critical"), sw)
            if val is None:
                continue
            e = pick(effs, "debuff", stat_of(sw.group(1)))
            e.update({"stat": stat_of(sw.group(1)), "pct": val, "duration": secs(c, secs(plain, float(e.get("duration", 10.0)))), "_set": True})
            e["target"] = side_target(c, True) or e.get("target") or "all_enemies"
            if chance:
                e["chance"] = pct(chance.group(1))
            continue
        hm = re.search(r"(?:heal|recover)\w*[^%]*?(\d+)%", c)
        if hm and of_type(effs, "heal"):
            e = of_type(effs, "heal")[0]
            e["mult"] = pct(hm.group(1))
            if re.search(r"\ball\b|team", c):
                e["target"] = "all_allies"
            elif "leader" in c:
                e["target"] = "leader"
            continue
        if sw and (re.search(r"increas|bonus|boost|\bup\b|\+", c) or not re.search(DMG, c.replace("critical hit", "critical"))):
            val = value_after_stat(c.replace("critical hit", "critical"), sw)
            if val is None:
                continue
            e = pick(effs, "buff", stat_of(sw.group(1)))
            e.update({"stat": stat_of(sw.group(1)), "pct": val, "duration": secs(c, secs(plain, float(e.get("duration", 20.0)))), "_set": True})
            e["target"] = side_target(c, False) or e.get("target") or "all_allies"
            if chance:
                e["chance"] = pct(chance.group(1))
            continue
        dm = re.search(r"(\d+)%", c) if re.search(DMG, c) else None
        if dm:
            val = pct(dm.group(1))
            es = of_type(effs, "damage")
            if es:
                if not any(abs(float(x["mult"]) - val) < 1e-6 for x in es):
                    es[0]["mult"] = val
            elif not of_type(effs, "lifesteal"):
                effs.insert(0, {"type": "damage", "mult": val, "target": "all_enemies" if re.search(r"\ball\b", c) else "enemy"})
    for e in effs:
        e.pop("_set", None)
    return effs


def main():
    dry = "--dry" in sys.argv
    mons = json.load(open(PATH, encoding="utf8"))
    changed = 0
    for mid, m in mons.items():
        slots = [("skills", i) for i in range(len(m.get("skills", [])))] + ([("support_skill", None)] if m.get("support_skill") else [])
        for key, i in slots:
            s = m[key] if i is None else m[key][i]
            desc = s.get("description", "")
            new = OVERRIDES.get((mid, s.get("name"))) or fix(desc, s.get("effects", []))
            if new != s.get("effects", []):
                changed += 1
                print("%s / %s\n  %s\n  - %s\n  + %s" % (mid, s.get("name"), desc, json.dumps(s.get("effects", [])), json.dumps(new)))
                if not dry:
                    s["effects"] = new
    print(changed, "skills changed")
    if not dry and changed:
        open(PATH, "w", encoding="utf8", newline="").write(json.dumps(mons, indent="\t", ensure_ascii=False, sort_keys=True))


if __name__ == "__main__":
    main()
