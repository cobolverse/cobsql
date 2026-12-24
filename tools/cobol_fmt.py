#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Format COBOL sources: the mechanical part of the style.

Expands tabs (to the next multiple of 4 columns), removes trailing
whitespace, makes line endings LF and ends the file with one newline.
Nothing that changes meaning: no case changes, no re-indenting.

  tools/cobol_fmt.py [paths]          rewrite files in place
  tools/cobol_fmt.py --check [paths]  list files that would change; exit 1
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cobol_lint import DEFAULT_PATHS, TEXT_SUFFIXES  # noqa: E402


def formatted(text: str) -> str:
    lines = text.replace("\r\n", "\n").replace("\r", "\n").split("\n")
    lines = [ln.expandtabs(4).rstrip() for ln in lines]
    while lines and lines[-1] == "":
        lines.pop()
    return "\n".join(lines) + "\n" if lines else ""


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("paths", nargs="*")
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args(argv)
    files = []
    for p in map(Path, args.paths or DEFAULT_PATHS):
        files += (sorted(f for f in p.rglob("*")
                         if f.suffix.lower() in TEXT_SUFFIXES)
                  if p.is_dir() else [p])
    changed = []
    for f in files:
        old = f.read_bytes().decode("utf-8")
        new = formatted(old)
        if new != old:
            changed.append(f)
            if not args.check:
                f.write_bytes(new.encode("utf-8"))
    verb = "would reformat" if args.check else "reformatted"
    for f in changed:
        print(f"{verb} {f}")
    if args.check and changed:
        print(f"format: {len(changed)} file(s) need make format")
        return 1
    print(f"format: ok ({len(files)} files{', ' + str(len(changed)) + ' fixed' if changed and not args.check else ''})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
