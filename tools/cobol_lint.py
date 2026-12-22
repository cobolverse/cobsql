#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Lint COBOL sources: layout, style and compiler warnings.

Every rule has an ID. A line can opt out of one rule with a comment that
says why, which the report counts, so nothing is suppressed silently:

           MOVE x TO y   *> lint-allow CL006: lowercase is the data name

  CL001 tab character               CL007 PROGRAM-ID differs from file name
  CL002 trailing whitespace         CL008 no header comment on line 1
  CL003 text past column 72         CL009 compiler warning (cobc -Wall -Werror)
  CL004 bad indicator in column 7   CL010 CRLF line ending
  CL005 text in columns 1-6         CL011 no newline at end of file
  CL006 lowercase outside literals and comments

CL001-CL002 and CL010-CL011 are fixed by tools/cobol_fmt.py (make format).
"""

from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import cobol  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
ALLOW = re.compile(r"\*>\s*lint-allow\s+(CL\d{3})\s*:\s*\S")
DEFAULT_PATHS = ["src", "tests"]
TEXT_SUFFIXES = cobol.SOURCE_SUFFIXES + (".cut",)


def lint_file(path: Path, compile_check: bool, includes: list[str]):
    problems: list[tuple[int, str, str]] = []
    allowed = 0
    data = path.read_bytes()
    text = data.decode("utf-8", errors="replace")
    if b"\r\n" in data:
        problems.append((1, "CL010", "CRLF line endings; run make format"))
    if data and not data.endswith(b"\n"):
        problems.append((text.count("\n") + 1, "CL011",
                         "no newline at end of file; run make format"))

    is_cobol = path.suffix.lower() in cobol.SOURCE_SUFFIXES
    src = cobol.read(path) if is_cobol else None
    for n, raw in enumerate(text.splitlines(), start=1):
        found = []
        if "\t" in raw:
            found.append(("CL001", "tab character; run make format"))
        if raw != raw.rstrip():
            found.append(("CL002", "trailing whitespace; run make format"))
        if src is not None and not src.free:
            if len(raw) > 72 and raw[72:].strip():
                found.append(("CL003", f"text past column 72: "
                              f"{raw[72:].strip()[:20]!r}"))
            if len(raw) > 6 and raw[6] not in " *-/D":
                found.append(("CL004", f"column 7 is {raw[6]!r}; use space,"
                              " *, /, - or D"))
            if raw[:6].strip():
                found.append(("CL005", "columns 1-6 should be blank"))
        if src is not None:
            code = src.lines[n - 1].code
            if re.search(r"[a-z]", code):
                found.append(("CL006", "lowercase outside a literal or"
                              " comment; COBOL words are UPPERCASE here"))
        allow = ALLOW.search(raw)
        for rule, msg in found:
            if allow and allow.group(1) == rule:
                allowed += 1
            else:
                problems.append((n, rule, msg))

    if src is not None:
        first = src.lines[0] if src.lines else None
        if first is None or first.code.strip() or not first.raw.strip():
            problems.append((1, "CL008", "start with a comment block: what"
                             " the program does, its component, its spec"))
        if path.suffix.lower() != ".cpy":
            ids = src.program_ids()
            if ids and ids[0] != path.stem.upper():
                problems.append((1, "CL007", f"PROGRAM-ID {ids[0]} but file"
                                 f" is {path.name}; name the file after the"
                                 " program"))
            if compile_check:
                problems += compiler_warnings(path, src.free, includes)
    return problems, allowed


def compiler_warnings(path: Path, free: bool, includes: list[str]):
    cmd = [os.environ.get("COBC", "cobc"), "-fsyntax-only", "-Wall",
           "-Werror"] + (["-free"] if free else []) + \
        [f"-I{d}" for d in includes] + [str(path)]
    try:
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=120)
    except FileNotFoundError:
        return [(1, "CL009", "cobc not found; run make setup")]
    if res.returncode == 0:
        return []
    out = []
    for line in (res.stderr + res.stdout).splitlines():
        m = re.match(r"^(.*?):(\d+):\s*(?:error|warning):\s*(.*)$", line)
        if m:
            out.append((int(m.group(2)), "CL009", f"cobc: {m.group(3)}"))
    return out or [(1, "CL009", f"cobc failed: {res.stderr.strip()[:200]}")]


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("paths", nargs="*", default=None)
    ap.add_argument("--no-compile", action="store_true",
                    help="skip CL009 (cobc); for quick runs")
    ap.add_argument("-I", dest="includes", action="append",
                    default=["src/copy"])
    args = ap.parse_args(argv)
    paths = [Path(p) for p in (args.paths or DEFAULT_PATHS)]
    files = []
    for p in paths:
        if p.is_dir():
            files += sorted(f for f in p.rglob("*")
                            if f.suffix.lower() in TEXT_SUFFIXES)
        else:
            files.append(p)
    total, allowed = 0, 0
    for f in files:
        problems, a = lint_file(f, not args.no_compile, args.includes)
        allowed += a
        for line, rule, msg in sorted(problems):
            print(f"{f}:{line}: {rule} {msg}")
        total += len(problems)
    note = f", {allowed} allowed with lint-allow" if allowed else ""
    if total:
        print(f"lint: {total} problem(s) in {len(files)} files{note}")
        return 1
    print(f"lint: ok ({len(files)} files{note})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
