# Gives every monster in an evolution line the full line in evolution_tree (the Evolution Tree screen reads only
# that), merging materials from whichever member had them, and fills evolve_material/evolve_quantity from it.
# Lines with no recorded materials follow their siblings' recipe (RECIPES). Safe to re-run; --dry prints only.
# Usage: python tools/fix_evolution_trees.py [--dry]
import collections
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PATH = os.path.join(ROOT, "data", "monsters.json")

RECIPES = {
    "skulme": ("skulme", 3),
    "skelme": ("skelme", 2),
}


def chain_of(M, mid):
    seen = set()
    root = mid
    while M[root].get("evolves_from") in M and root not in seen:
        seen.add(root)
        root = M[root]["evolves_from"]
    chain = [root]
    while M[chain[-1]].get("evolves_into") in M and len(chain) < 8 and M[chain[-1]]["evolves_into"] not in chain:
        chain.append(M[chain[-1]]["evolves_into"])
    return chain


def main():
    dry = "--dry" in sys.argv
    M = json.load(open(PATH, encoding="utf8"))
    changed = []
    for mid, m in M.items():
        if not (m.get("evolves_into") or m.get("evolves_from") or len(m.get("evolution_tree", [])) > 1):
            continue
        lines = [chain_of(M, mid)] + [[s["monster"] for s in o.get("evolution_tree", []) if s["monster"] in M] for o in M.values()
                                      if any(s["monster"] == mid for s in o.get("evolution_tree", []))]
        line = max(lines, key=len)
        if len(line) < 2:
            continue
        steps = []
        for i, x in enumerate(line):
            mat, qty = "", 1
            if i + 1 < len(line):
                votes = collections.Counter((s["material"], int(s.get("quantity", 1))) for o in M.values()
                                            for s in o.get("evolution_tree", [])[:-1] if s["monster"] == x and s.get("material") in M)
                if votes:
                    mat, qty = votes.most_common(1)[0][0]
                elif M.get(x, {}).get("evolve_material") in M:
                    mat, qty = M[x]["evolve_material"], int(M[x].get("evolve_quantity", 1))
                elif x in RECIPES:
                    mat, qty = RECIPES[x]
            steps.append({"material": mat, "monster": x, "quantity": qty})
        if m.get("evolution_tree") != steps:
            changed.append((mid, " > ".join("%s[%s x%d]" % (s["monster"], s["material"] or "-", s["quantity"]) for s in steps)))
            m["evolution_tree"] = steps
        for s in steps[:-1]:
            if s["monster"] == mid and s["material"] and (m.get("evolve_material") != s["material"] or int(m.get("evolve_quantity", 1)) != s["quantity"]):
                changed.append((mid, "evolve_material %s x%d" % (s["material"], s["quantity"])))
                m["evolve_material"], m["evolve_quantity"] = s["material"], s["quantity"]
    for mid, what in changed:
        print(mid, ":", what)
    print(len(changed), "changes")
    if changed and not dry:
        open(PATH, "w", encoding="utf8", newline="").write(json.dumps(M, indent="\t", ensure_ascii=False, sort_keys=True))


if __name__ == "__main__":
    main()
