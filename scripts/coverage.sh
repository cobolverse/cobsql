#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Line, branch and paragraph coverage of the unit tests, with cobcov
# (https://github.com/cobolverse/cobcov). cobcov builds the program with
# cobol2rust's --trace, so it needs rustc and checkouts of cobcov and
# cobol2rust. CI's coverage job sets them up with the cobcov action; locally:
#
#   git clone https://github.com/cobolverse/cobcov ../cobcov
#   git clone https://github.com/cobolverse/cobol2rust ../cobol2rust
#   make coverage
#
# Fails under quality.coverage.min_lines in project.yaml.
set -euo pipefail
cd "$(dirname "$0")/.."

if command -v cobcov >/dev/null; then
  cobcov=(cobcov)
elif [ -n "${COBCOV:-}" ]; then
  cobcov=(python3 "$COBCOV")
elif [ -f ../cobcov/cobcov.py ]; then
  cobcov=(python3 ../cobcov/cobcov.py)
else
  echo "coverage: cobcov not found. Clone https://github.com/cobolverse/cobcov"
  echo "next to this repo, or set COBCOV=path/to/cobcov.py. CI always runs it."
  exit 2
fi

min=$(python3 -c "import yaml; print(yaml.safe_load(open('project.yaml'))['quality']['coverage']['min_lines'])")
mkdir -p build/coverage
export COBCOV_CUTLASS=${COBCOV_CUTLASS:-$PWD/third_party/cutlass/cutlass.py}
"${cobcov[@]}" reset
"${cobcov[@]}" cutlass tests/unit -I src/copy --junit build/coverage/junit.xml
args=(-f text -f lcov -o build/coverage/lcov.info
      -f html -o build/coverage/index.html --fail-under "$min")
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then args+=(--github-summary); fi
"${cobcov[@]}" report "${args[@]}"
