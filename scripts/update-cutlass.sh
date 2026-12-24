#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Re-vendor cutlass (third_party/cutlass) at the newest commit on its main.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=build/cutlass-src
mkdir -p build
[ -d "$tmp/.git" ] || git clone --quiet --depth 1 https://github.com/cobolverse/cutlass "$tmp"
git -C "$tmp" pull --quiet --ff-only
sha=$(git -C "$tmp" rev-parse HEAD)
cp "$tmp/cutlass.py" "$tmp/LICENSE" third_party/cutlass/
sed -i -E "s/^- Commit: \`[0-9a-f]+\`/- Commit: \`$sha\`/" third_party/cutlass/VENDORED.md
sed -i -E "s/^(  cutlass: )[0-9a-f]+/\1$sha/" project.yaml
echo "cutlass vendored at $sha. Run make test, then commit third_party/cutlass and project.yaml."
