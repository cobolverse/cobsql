# SPDX-License-Identifier: MIT
"""Small, dependency-free COBOL source reader shared by the repo's checks.

It is deliberately not a parser: the checks only need comments stripped,
literals blanked, and the names in COPY, CALL and PROGRAM-ID. Keeping it
this small keeps the checks easy to audit (and easy for an agent to fix).
"""

from __future__ import annotations

import re
from dataclasses import dataclass, field
from pathlib import Path

SOURCE_SUFFIXES = (".cbl", ".cob", ".cpy")

_FREE_DIRECTIVE = re.compile(r">>\s*SOURCE\s+FORMAT\s+(IS\s+)?FREE", re.I)
# COBOL words have hyphens, so \b would find READ in READ-SIGN.
_COPY = re.compile(r"(?<![\w-])COPY\s+\"?([A-Z0-9][A-Z0-9-]*)\"?", re.I)
_CALL = re.compile(r"(?<![\w-])CALL\s+([\"'])([^\"']+)\1", re.I)
_PROGRAM_ID = re.compile(r"\bPROGRAM-ID\.\s*\"?([A-Z0-9][A-Z0-9-]*)", re.I)
_STRING = re.compile(r"\"(?:[^\"]|\"\")*\"|'(?:[^']|'')*'")


@dataclass
class Line:
    number: int  # 1-based
    raw: str  # the line as written, without the newline
    code: str  # program text only: no sequence area, comments or literals
    text: str  # program text with literals kept (for CALL "X")


@dataclass
class Source:
    path: Path
    free: bool
    lines: list[Line] = field(default_factory=list)

    @property
    def code(self) -> str:
        return "\n".join(line.code for line in self.lines)

    @property
    def text(self) -> str:
        return "\n".join(line.text for line in self.lines)

    def copies(self) -> list[tuple[int, str]]:
        return [(ln.number, m.group(1).upper())
                for ln in self.lines for m in _COPY.finditer(ln.text)
                # in the text, for COPY "name", but not inside a literal
                if ln.code[m.start():m.end()].upper().startswith("COPY")]

    def calls(self) -> list[tuple[int, str]]:
        return [(ln.number, m.group(2).upper())
                for ln in self.lines for m in _CALL.finditer(ln.text)]

    def program_ids(self) -> list[str]:
        return [m.group(1).upper() for m in _PROGRAM_ID.finditer(self.text)]

    def procedure_lines(self) -> list[Line]:
        """Lines after PROCEDURE DIVISION (empty for copybooks)."""
        for i, ln in enumerate(self.lines):
            if re.search(r"\bPROCEDURE\s+DIVISION\b", ln.code, re.I):
                return self.lines[i + 1:]
        return []


def blank_strings(text: str) -> str:
    """Replace the contents of literals with spaces, keeping columns."""
    return _STRING.sub(lambda m: m.group(0)[0] + " " * (len(m.group(0)) - 2)
                       + m.group(0)[-1], text)


def _strip_inline_comment(text: str) -> str:
    out, quote = [], None
    i = 0
    while i < len(text):
        c = text[i]
        if quote:
            if c == quote:
                quote = None
        elif c in "\"'":
            quote = c
        elif text.startswith("*>", i):
            break
        out.append(c)
        i += 1
    return "".join(out)


def read(path: Path | str) -> Source:
    path = Path(path)
    raw_lines = path.read_text(encoding="utf-8", errors="replace").splitlines()
    free = any(_FREE_DIRECTIVE.search(line) for line in raw_lines[:5])
    src = Source(path=path, free=free)
    for n, raw in enumerate(raw_lines, start=1):
        if free:
            body = raw
            if body.lstrip().startswith("*>"):
                body = ""
        else:
            indicator = raw[6:7]
            body = raw[7:72] if len(raw) > 7 else ""
            if indicator in ("*", "/") or body.lstrip().startswith("*>"):
                body = ""
            if raw.lstrip().startswith(">>"):
                body = ""
        text = _strip_inline_comment(body)
        src.lines.append(Line(number=n, raw=raw, code=blank_strings(text),
                              text=text))
    return src


def sources(root: Path | str) -> list[Path]:
    root = Path(root)
    return sorted(p for p in root.rglob("*")
                  if p.suffix.lower() in SOURCE_SUFFIXES and p.is_file())
