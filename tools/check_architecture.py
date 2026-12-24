#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Check the code against the architecture declared in project.yaml.

Finds every COPY and CALL in the sources, works out which component each
side belongs to, and fails on:
  - a source file under src/ that belongs to no component
  - a COPY or CALL to something that doesn't exist
  - a dependency the component doesn't declare in depends_on
  - a constraint broken (no_dependency, no_cycles, no_go_to)
  - a forbidden statement in a component (lib: no DISPLAY, no files...)
  - docs/architecture.mmd out of date (make docs regenerates it)

  tools/check_architecture.py                 check
  tools/check_architecture.py --json FILE     also write the actual graph
  tools/check_architecture.py --write-docs    regenerate docs/architecture.mmd
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cobol  # noqa: E402
import project  # noqa: E402

# Routines the runtime provides: never a dependency on another component.
SYSTEM_CALLS = re.compile(r"^(CBL_|C\$|SYSTEM$)", re.I)
MERMAID = "docs/architecture.mmd"


def component_of(path: Path, components: list[dict], root: Path) -> str | None:
    rel = path.resolve().relative_to(root).as_posix()
    best = None
    for c in components:
        prefix = c["path"].rstrip("/") + "/"
        if rel.startswith(prefix) and (best is None
                                       or len(prefix) > len(best[0])):
            best = (prefix, c["name"])
    return best[1] if best else None


def analyse(root: Path, data: dict):
    comps = data["architecture"]["components"]
    errors: list[str] = []
    files = []
    for c in comps:
        files += cobol.sources(root / c["path"])
    files += [p for p in cobol.sources(root / "src") if p not in files]
    files = sorted(set(files))

    parsed = {}
    owner = {}
    programs: dict[str, str] = {}
    copybooks: dict[str, str] = {}
    for f in files:
        rel = f.relative_to(root).as_posix()
        comp = component_of(f, comps, root)
        if comp is None:
            errors.append(f"{rel}: belongs to no component. Add its"
                          " directory to architecture.components in"
                          " project.yaml, or move it into one.")
            continue
        owner[rel] = comp
        src = cobol.read(f)
        parsed[rel] = src
        if f.suffix.lower() == ".cpy":
            copybooks[f.stem.upper()] = comp
        for pid in src.program_ids():
            programs[pid] = comp

    edges: dict[tuple[str, str], list[str]] = {}
    for rel, src in parsed.items():
        comp = owner[rel]
        for line, name in src.copies():
            target = copybooks.get(name)
            if target is None:
                errors.append(f"{rel}:{line}: COPY {name}: no copybook"
                              f" {name}.cpy in any component.")
                continue
            edges.setdefault((comp, target), []).append(f"{rel}:{line}"
                                                        f" COPY {name}")
        for line, name in src.calls():
            if SYSTEM_CALLS.match(name):
                continue
            target = programs.get(name)
            if target is None:
                errors.append(f"{rel}:{line}: CALL \"{name}\": no program"
                              f" with that PROGRAM-ID in any component.")
                continue
            edges.setdefault((comp, target), []).append(f"{rel}:{line}"
                                                        f" CALL \"{name}\"")
    return comps, parsed, owner, edges, errors


def check(root: Path, data: dict) -> tuple[list[str], dict]:
    comps, parsed, owner, edges, errors = analyse(root, data)
    declared = {c["name"]: set(c["depends_on"]) for c in comps}

    for (a, b), where in sorted(edges.items()):
        if a != b and b not in declared[a]:
            errors.append(f"{where[0]}: {a} depends on {b}, which project.yaml"
                          f" does not allow (architecture.components[{a}]"
                          f".depends_on). Remove the dependency, or propose"
                          f" the change in specs/proposed/ first.")

    for rule in data["architecture"]["constraints"]:
        kind = rule["rule"]
        if kind == "no_dependency":
            for (a, b), where in sorted(edges.items()):
                if a == rule["from"] and a != b and rule["to"] in ("*", b):
                    errors.append(f"{where[0]}: {a} -> {b} breaks the"
                                  f" constraint '{a} cannot depend on"
                                  f" {rule['to']}': {rule.get('reason', '')}")
            for b in declared.get(rule["from"], ()):
                if rule["to"] in ("*", b):
                    errors.append(f"project.yaml: {rule['from']}.depends_on"
                                  f" lists {b}, which a no_dependency"
                                  f" constraint forbids.")
        elif kind == "no_cycles":
            for graph, label in ((declared, "declared"),
                                 ({a: {b for (x, b) in edges if x == a
                                       and b != a} for a in declared},
                                  "actual")):
                cycle = find_cycle(graph)
                if cycle:
                    errors.append(f"{label} dependencies have a cycle: "
                                  + " -> ".join(cycle))
        elif kind == "no_go_to":
            for rel, src in parsed.items():
                if owner[rel] in rule["in"]:
                    for ln in src.procedure_lines():
                        if re.search(r"\bGO\s+TO\b", ln.code, re.I):
                            errors.append(f"{rel}:{ln.number}: GO TO in"
                                          f" {owner[rel]}:"
                                          f" {rule.get('reason', '')}")

    for c in comps:
        for stmt in c.get("forbidden_statements", []):
            pat = re.compile(r"(?<![\w-])"
                             + r"\s+".join(map(re.escape, stmt.split()))
                             + r"(?![\w-])", re.I)
            for rel, src in parsed.items():
                if owner[rel] != c["name"]:
                    continue
                for ln in src.procedure_lines():
                    if pat.search(ln.code):
                        errors.append(f"{rel}:{ln.number}: {stmt} is not"
                                      f" allowed in {c['name']}"
                                      f" ({c.get('description', '')}).")

    graph = {
        "components": {c["name"]: {"path": c["path"], "kind": c["kind"],
                                   "declared": sorted(c["depends_on"]),
                                   "actual": sorted({b for (a, b) in edges
                                                     if a == c["name"]
                                                     and b != a})}
                       for c in comps},
        "edges": [{"from": a, "to": b, "evidence": w}
                  for (a, b), w in sorted(edges.items()) if a != b],
        "files": owner,
    }
    return errors, graph


def find_cycle(graph: dict[str, set[str]]) -> list[str] | None:
    state: dict[str, int] = {}
    stack: list[str] = []

    def visit(n: str) -> list[str] | None:
        state[n] = 1
        stack.append(n)
        for m in sorted(graph.get(n, ())):
            if state.get(m) == 1:
                return stack[stack.index(m):] + [m]
            if m not in state:
                found = visit(m)
                if found:
                    return found
        stack.pop()
        state[n] = 2
        return None

    for n in sorted(graph):
        if n not in state:
            found = visit(n)
            if found:
                return found
    return None


def mermaid(data: dict) -> str:
    lines = ["%% Generated by tools/check_architecture.py --write-docs from",
             "%% project.yaml. Do not edit: run make docs.",
             "graph TD"]
    for c in data["architecture"]["components"]:
        lines.append(f'    {c["name"]}["{c["name"]}<br/><small>{c["path"]}'
                     f'</small>"]')
    for c in data["architecture"]["components"]:
        for d in c["depends_on"]:
            lines.append(f"    {c['name']} --> {d}")
    for r in data["architecture"]["constraints"]:
        if r["rule"] == "no_dependency" and r["to"] != "*":
            lines.append(f"    {r['from']} -. forbidden .-x {r['to']}")
    return "\n".join(lines) + "\n"


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--root", type=Path, default=project.ROOT)
    ap.add_argument("--json", type=Path, help="write the actual graph here")
    ap.add_argument("--write-docs", action="store_true")
    args = ap.parse_args(argv)
    root = args.root.resolve()
    data = project.load(root)

    if args.write_docs:
        (root / MERMAID).write_text(mermaid(data))
        print(f"wrote {MERMAID}")
        return 0

    errors, graph = check(root, data)
    doc = root / MERMAID
    if not doc.exists() or doc.read_text() != mermaid(data):
        errors.append(f"{MERMAID} is out of date with project.yaml: run"
                      " make docs (never edit it by hand).")
    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(json.dumps(graph, indent=2) + "\n")
    for e in errors:
        print(f"architecture: {e}")
    if errors:
        print(f"architecture: {len(errors)} problem(s)")
        return 1
    n = len(graph["edges"])
    print(f"architecture: ok ({len(graph['files'])} files,"
          f" {len(graph['components'])} components, {n} cross-component"
          f" dependencies, all declared)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
