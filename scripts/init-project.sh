#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# First step in a repository made from cob_template: rename the project.
#
#   scripts/init-project.sh <name> "<one-line summary>"
#
# Then replace the Luhn sample (.agents/skills/new-repo-from-template).
set -euo pipefail
name=${1:?usage: scripts/init-project.sh <name> "<summary>"}
summary=${2:?usage: scripts/init-project.sh <name> "<summary>"}
cd "$(dirname "$0")/.."
case $name in *[!a-z0-9_-]*) echo "name: lowercase letters, digits, - and _ only"; exit 2 ;; esac

python3 - "$name" "$summary" <<'PY'
import re, sys
from pathlib import Path
name, summary = sys.argv[1], sys.argv[2]
p = Path("project.yaml"); t = p.read_text()
t = re.sub(r"(?m)^  name: cob_template$", f"  name: {name}", t)
t = re.sub(r"(?ms)^  summary: >-\n.*?(?=^  language:)", f"  summary: >-\n    {summary}\n", t)
t = t.replace("https://github.com/cobolverse/cob_template", f"https://github.com/cobolverse/{name}")
p.write_text(t)
for f in ("README.md", ".devcontainer/devcontainer.json", ".github/workflows/release.yml"):
    q = Path(f); q.write_text(q.read_text().replace("cob_template", name))
Path("CHANGELOG.md").write_text(
    "# Changelog\n\nAll notable changes to this project are documented here. The format is\n"
    "[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow\n"
    "[Semantic Versioning](https://semver.org/spec/v2.0.0.html).\n\n## [Unreleased]\n\n"
    f"### Added\n\n- Created from cobolverse/cob_template.\n")
PY
echo "Renamed to $name. Next: replace the sample (see .agents/skills/new-repo-from-template/SKILL.md),"
echo "then make validate, and scripts/apply-ruleset.sh cobolverse/$name."
