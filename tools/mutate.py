#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Mutation testing for COBOL: do the tests notice when the code is wrong?

Coverage says a line ran. A mutant says whether any test would have caught
that line being wrong. For each target file (project.yaml:
quality.mutation.targets), this makes one small change at a time in the
PROCEDURE DIVISION, runs quality.mutation.test_command on a scratch copy of
the repo, and counts the mutant as

  killed     the tests failed (good)
  survived   the tests still passed: no test checks this behaviour
  stillborn  it doesn't compile (not counted)
  equivalent listed in tests/mutation/equivalent.txt: the change can't alter
             behaviour (not counted; each entry needs a reason)

Score = killed / (killed + survived). Below quality.mutation.min_score the
run fails and lists every survivor, which is the list of tests to write.

  tools/mutate.py                    all targets
  tools/mutate.py --list             show the mutants, run nothing
  tools/mutate.py --only SQLNUM:118 mutants on one line
  JOBS=8 tools/mutate.py
"""

from __future__ import annotations

import argparse
import concurrent.futures as cf
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from dataclasses import asdict, dataclass
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cobol  # noqa: E402
import project  # noqa: E402

ROOT = project.ROOT
EQUIVALENT = ROOT / "tests/mutation/equivalent.txt"
COPY_IGNORE = shutil.ignore_patterns(".git", "build", "__pycache__")

VERBS = r"(MOVE|ADD|SUBTRACT|SET|COMPUTE|PERFORM|DIVIDE|MULTIPLY)"
NEXT_STATEMENT = re.compile(r"^\s*(" + VERBS[1:-1] + r"|IF|ELSE|END-\w+|WHEN"
                            r"|EVALUATE|GOBACK|STOP|EXIT|CALL|DISPLAY|$)\b"
                            r"|^\s*[A-Z0-9-]+\.\s*$", re.I)


@dataclass
class Mutant:
    file: str
    line: int
    operator: str
    before: str
    after: str
    paragraph: str = ""
    status: str = "pending"

    @property
    def key(self) -> str:
        # Paragraph, not line number: keys in equivalent.txt survive edits
        # elsewhere in the file.
        return (f"{self.file}:{self.paragraph}:{self.operator}:"
                f"{self.after.strip()}")


def _sub_in_code(raw: str, code: str, pattern: str, repl: str):
    """Yield raw lines with one match of pattern (found in code, so never
    inside a literal or comment) replaced."""
    for m in re.finditer(pattern, code, re.I):
        new = raw[:m.start()] + m.expand(repl) + raw[m.end():]
        if new != raw:
            yield new


def mutants_for(path: Path) -> list[Mutant]:
    src = cobol.read(path)
    rel = path.relative_to(ROOT).as_posix()
    out: list[Mutant] = []
    proc = src.procedure_lines()
    paragraph = ""
    for i, ln in enumerate(proc):
        if not ln.code.strip():
            continue
        header = re.match(r"^\s{0,3}([A-Z0-9][A-Z0-9-]*)\.\s*$", ln.code, re.I)
        if header:
            paragraph = header.group(1).upper()
            continue
        # cobol.read() drops columns 1-7 in fixed format; put them back so
        # offsets in code line up with the raw line.
        pad = 0 if src.free else 7
        code = " " * pad + ln.code
        raw = ln.raw
        cond = re.search(r"\b(IF|UNTIL|WHEN)\b", code, re.I)

        def add(op: str, pattern: str, repl: str, where: str = code):
            for new in _sub_in_code(raw, where, pattern, repl):
                if len(new.rstrip()) <= 72 or src.free:
                    out.append(Mutant(rel, ln.number, op, raw, new, paragraph))

        # relational operators
        add("ROR", r"(?<![<>=])>(?!=)", ">=")
        add("ROR", r"(?<![<>=])<(?!=)", "<=")
        add("ROR", r">=", ">")
        add("ROR", r"<=", "<")
        if cond:
            add("ROR", r"(?<![<>])\bNOT\s+=", "=")
            add("ROR", r"(?<![<>!])(?<!NOT )=(?!=)", "NOT =")
            add("LCR", r"\bAND\b", "OR")
            add("LCR", r"\bOR\b", "AND")
            add("NEG", r"\bIS\s+NOT\s+NUMERIC\b", "IS NUMERIC")
        # arithmetic
        add("AOR", r"^(\s*)ADD\b(.*)\bTO\b", r"\1SUBTRACT\2FROM")
        add("AOR", r"^(\s*)SUBTRACT\b(.*)\bFROM\b", r"\1ADD\2TO")
        add("AOR", r"(?<=\s)\+(?=\s)", "-")
        add("AOR", r"(?<=\s)-(?=\s)", "+")
        add("AOR", r"(?<=\s)\*(?=\s)", "/")
        # numeric literals (not in PERFORM VARYING ... BY -1 sign handling)
        for m in re.finditer(r"(?<![\w-])(\d+)(?![\w.:-])", code):
            n = int(m.group(1))
            for v in {n + 1, n - 1 if n > 0 else 1}:
                new = raw[:m.start()] + str(v) + raw[m.end():]
                if len(new.rstrip()) <= 72 or src.free:
                    out.append(Mutant(rel, ln.number, "LIT", raw, new,
                                      paragraph))
        # SET a condition to the other value of a two-valued flag
        # statement deletion: one-line statements only
        nxt = proc[i + 1].code if i + 1 < len(proc) else ""
        if re.match(r"^\s*" + VERBS + r"\b", ln.code, re.I) \
                and NEXT_STATEMENT.match(nxt) and not ln.code.rstrip() \
                .endswith("."):
            indent = re.match(r"^(\s*)", raw[pad:]).group(1)
            out.append(Mutant(rel, ln.number, "DEL", raw,
                              raw[:pad] + indent + "CONTINUE", paragraph))
    return out


def run_mutant(m: Mutant, test_command: str, timeout: int) -> Mutant:
    with tempfile.TemporaryDirectory(prefix="mutant-") as tmp:
        work = Path(tmp) / "repo"
        shutil.copytree(ROOT, work, ignore=COPY_IGNORE, symlinks=True)
        target = work / m.file
        lines = target.read_text().split("\n")
        assert lines[m.line - 1] == m.before, f"{m.key}: source moved"
        lines[m.line - 1] = m.after
        target.write_text("\n".join(lines))
        # Does it compile at all? (Not counted if not: that's no test's job.)
        comp = subprocess.run(
            [os.environ.get("COBC", "cobc"), "-fsyntax-only", "-I",
             str(work / "src/copy"), str(target)],
            capture_output=True, text=True)
        if comp.returncode != 0:
            m.status = "stillborn"
            return m
        try:
            res = subprocess.run(test_command, shell=True, cwd=work,
                                 capture_output=True, text=True,
                                 timeout=timeout,
                                 env={**os.environ, "MAKEFLAGS": ""})
            m.status = "survived" if res.returncode == 0 else "killed"
        except subprocess.TimeoutExpired:
            m.status = "killed"  # a hang is a detected change
    return m


def load_equivalent() -> dict[str, str]:
    eq = {}
    if EQUIVALENT.exists():
        for line in EQUIVALENT.read_text().splitlines():
            if line.strip() and not line.startswith("#"):
                key, _, reason = line.partition(" # ")
                if not reason.strip():
                    sys.exit(f"{EQUIVALENT}: '{line}' needs ' # reason'")
                eq[key.strip()] = reason.strip()
    return eq


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--only", help="PROGRAM:LINE, e.g. SQLNUM:118")
    ap.add_argument("--json", type=Path,
                    default=ROOT / "build/mutation.json")
    ap.add_argument("--timeout", type=int, default=120)
    args = ap.parse_args(argv)

    cfg = project.load()["quality"]["mutation"]
    files = []
    for t in cfg["targets"]:
        files += [p for p in cobol.sources(ROOT / t)
                  if p.suffix.lower() != ".cpy"]
    mutants = [m for f in files for m in mutants_for(f)]
    if args.only:
        prog, _, line = args.only.partition(":")
        mutants = [m for m in mutants if Path(m.file).stem.upper()
                   == prog.upper() and (not line or m.line == int(line))]
    equivalent = load_equivalent()
    for m in mutants:
        if m.key in equivalent:
            m.status = "equivalent"
    stale = set(equivalent) - {m.key for m in mutants}
    if stale and not args.only:
        for key in sorted(stale):
            print(f"mutation: {EQUIVALENT.relative_to(ROOT)}: '{key}' matches"
                  " no mutant any more; delete the line")
        return 2

    if args.list:
        for m in mutants:
            print(f"{m.key}  [{m.status}]")
        print(f"{len(mutants)} mutants")
        return 0

    # A mutant only counts as killed if the unmutated code passes: otherwise
    # every mutant "dies" and the score is a perfect, meaningless 100%.
    base = subprocess.run(cfg["test_command"], shell=True, cwd=ROOT,
                          capture_output=True, text=True,
                          env={**os.environ, "MAKEFLAGS": ""})
    if base.returncode != 0:
        print(base.stdout[-3000:] + base.stderr[-2000:])
        print(f"mutation: '{cfg['test_command']}' fails without any mutant;"
              " fix the tests first (make test).")
        return 2

    todo = [m for m in mutants if m.status == "pending"]
    jobs = int(os.environ.get("JOBS", os.cpu_count() or 2))
    print(f"mutation: {len(todo)} mutants of {len(files)} file(s), "
          f"{jobs} at a time, test command: {cfg['test_command']}")
    done = 0
    with cf.ThreadPoolExecutor(max_workers=jobs) as pool:
        futures = [pool.submit(run_mutant, m, cfg["test_command"],
                               args.timeout) for m in todo]
        for fut in cf.as_completed(futures):
            done += 1
            m = fut.result()
            if m.status == "survived":
                print(f"  SURVIVED {m.file}:{m.line} {m.operator}: "
                      f"{m.after.strip()}")
            if done % 20 == 0:
                print(f"  ... {done}/{len(todo)}")

    counts = {s: sum(m.status == s for m in mutants)
              for s in ("killed", "survived", "stillborn", "equivalent")}
    scored = counts["killed"] + counts["survived"]
    score = counts["killed"] / scored if scored else 1.0
    args.json.parent.mkdir(parents=True, exist_ok=True)
    args.json.write_text(json.dumps({
        "score": round(score, 4), "min_score": cfg["min_score"],
        "counts": counts, "mutants": [asdict(m) for m in mutants]},
        indent=2) + "\n")
    print(f"mutation: score {score:.1%} ({counts['killed']} killed,"
          f" {counts['survived']} survived, {counts['stillborn']} stillborn,"
          f" {counts['equivalent']} equivalent); minimum"
          f" {cfg['min_score']:.0%}")
    survivors = [m for m in mutants if m.status == "survived"]
    if survivors:
        print("Survivors (each is a behaviour no test checks):")
        for m in sorted(survivors, key=lambda m: (m.file, m.line)):
            print(f"  {m.file}:{m.line} {m.operator}\n"
                  f"      - {m.before.strip()}\n      + {m.after.strip()}")
        print("Kill them with a test (see .agents/skills/testing), or, if"
              " the change truly can't alter behaviour, add the key to"
              f" {EQUIVALENT.relative_to(ROOT)} with a reason.")
    if score < cfg["min_score"]:
        print("mutation: FAILED")
        return 1
    print("mutation: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
