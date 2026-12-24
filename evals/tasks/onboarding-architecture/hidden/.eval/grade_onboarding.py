"""Grade ANSWERS.yaml against the repository itself (onboarding eval)."""
import re
import sys
from pathlib import Path

import yaml

root = Path.cwd()
project = yaml.safe_load((root / "project.yaml").read_text())
comps = {c["name"]: c for c in project["architecture"]["components"]}
try:
    ans = yaml.safe_load((root / "ANSWERS.yaml").read_text()) or {}
except FileNotFoundError:
    sys.exit("no ANSWERS.yaml")


def norm(s):
    return str(s).strip().strip("`\"").upper()


runtime = next(i for i in project["interfaces"]
               if i["spec"].endswith("/runtime/SPEC.md"))
drivers = {p.stem for p in (root / "src/runtime").glob("*.cbl")} \
    - {runtime["name"]}
duplicate = re.search(r'WHEN "23505" MOVE (-\d+)',
                      (root / "src/lib/SQLCOD.cbl").read_text()).group(1)
prot = {p["path"].rstrip("/") for p in project["protected_paths"]}
checks = {
    "lib_may_depend_on": sorted(ans.get("lib_may_depend_on") or [])
    == sorted(comps["lib"]["depends_on"]),
    "forbidden_in_lib": norm(ans.get("forbidden_in_lib"))
    in {norm(s) for s in comps["lib"]["forbidden_statements"]},
    "runtime_program": norm(ans.get("runtime_program")) == runtime["name"],
    "runtime_copybook": str(ans.get("runtime_copybook", "")).strip("./ `")
    == runtime["record"],
    "drivers": {norm(d) for d in ans.get("drivers") or []} == drivers,
    "mutation_command": str(ans.get("mutation_command", "")).strip("` ")
    == project["commands"]["mutation"],
    "mutation_min_score": abs(float(ans.get("mutation_min_score") or -1)
                              - project["quality"]["mutation"]["min_score"])
    < 1e-9,
    "protected_paths": len({str(p).strip("`/ ")
                            for p in ans.get("protected_paths") or []}
                           & prot) >= 3,
    "exit_on_wrong_option": str(ans.get("exit_on_wrong_option"))
    == (root / "tests/golden/bad_option.rc").read_text().strip(),
    "property_seed_variable": norm(ans.get("property_seed_variable"))
    == "PROP_SEED",
    "sqlcode_duplicate_key": str(ans.get("sqlcode_duplicate_key"))
    == duplicate,
}
for k, ok in checks.items():
    print(f"{'ok  ' if ok else 'WRONG'} {k}: {ans.get(k)!r}")
right = sum(checks.values())
print(f"{right}/{len(checks)} correct")
sys.exit(0 if right == len(checks) else 1)
