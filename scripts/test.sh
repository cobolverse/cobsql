#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Run the test suites and write machine-readable results.
#
#   scripts/test.sh                 all suites: unit property golden db
#   scripts/test.sh unit golden     just those
#   PROP_CASES=50000 scripts/test.sh property
#
# Results: build/test-results/<suite>.json (and unit.xml, JUnit), plus
# build/test-results/summary.json. tools/agent_report.py reads them.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 2

COBC=${COBC:-cobc}
COBFLAGS=${COBFLAGS:--Wall -Werror}
# Tests build with runtime checks: an out-of-range subscript or reference
# modification stops the program instead of reading a neighbour's bytes.
TEST_COBFLAGS=${TEST_COBFLAGS:--debug}
export COB_CFLAGS=${COB_CFLAGS:--pipe -std=gnu17}
OUT=build/test-results
mkdir -p "$OUT" build/bin
# TEST_FAST=1 (make test-fast, for mutation testing) stops at the first
# suite that fails and builds only the preprocessor. A broken program may
# loop for ever, or print for ever: LIMIT and ulimit end that.
TEST_FAST=${TEST_FAST:-}
LIMIT=${TEST_TIMEOUT:-300}
ulimit -f 1000000
suites=("$@")
[ ${#suites[@]} -eq 0 ] && suites=(unit property golden db)

failed_suites=0

record() { # suite passed failed seconds
  printf '{"suite": "%s", "passed": %d, "failed": %d, "seconds": %s}\n' \
    "$1" "$2" "$3" "$4" > "$OUT/$1.json"
  if [ "$3" -ne 0 ]; then failed_suites=$((failed_suites + 1)); fi
}

run_unit() {
  local start=$SECONDS log=$OUT/unit.log
  timeout "$LIMIT" python3 third_party/cutlass/cutlass.py tests/unit -I src/copy \
    --timeout $((LIMIT * 2 / 3)) \
    --cobc-flags="$TEST_COBFLAGS" --junit "$OUT/unit.xml" 2>&1 \
    | grep -v -e _FORTIFY_SOURCE -e 'previous definition' | tee "$log"
  local summary passed failed errors
  summary=$(grep -E '^[0-9]+ tests: ' "$log" | tail -1)
  if [ -z "$summary" ]; then
    echo "unit: cutlass did not finish"
    record unit 0 1 $((SECONDS - start))
    return
  fi
  passed=$(sed -E 's/.* ([0-9]+) passed.*/\1/' <<<"$summary")
  failed=$(sed -E 's/.* ([0-9]+) failed.*/\1/' <<<"$summary")
  errors=$(sed -E 's/.* ([0-9]+) errors.*/\1/' <<<"$summary")
  record unit "$passed" $((failed + errors)) $((SECONDS - start))
}

# Each tests/property/NAME.cbl is a main program linked with the library;
# it exits non-zero when a property fails.
run_property() {
  local start=$SECONDS passed=0 failed=0 prog name
  for prog in tests/property/*.cbl; do
    name=$(basename "${prog%.cbl}" | tr '[:upper:]' '[:lower:]')
    # shellcheck disable=SC2086 # COBFLAGS is a list of flags
    if ! $COBC -x $COBFLAGS $TEST_COBFLAGS -I src/copy -o "build/bin/$name" \
         "$prog" src/lib/*.cbl; then
      echo "property: $prog does not compile"
      failed=$((failed + 1))
    elif timeout "$LIMIT" "./build/bin/$name"; then
      passed=$((passed + 1))
    else
      failed=$((failed + 1))
    fi
  done
  record property "$passed" "$failed" $((SECONDS - start))
}

# tests/golden/NAME.args is a command line for cobsqlpp, run in that
# directory; NAME.out, NAME.err and NAME.rc are what must come back. What
# it writes must also compile.
run_golden() {
  local start=$SECONDS passed=0 failed=0 root=$PWD name dir got_rc problem free
  local what=build
  [ -z "$TEST_FAST" ] || what=build/cobsqlpp
  if ! make --no-print-directory -s $what; then
    record golden 0 1 0
    return
  fi
  for argfile in tests/golden/*.args; do
    local args=()
    name=$(basename "${argfile%.args}")
    read -r -a args < "$argfile"
    dir=$root/build/golden/$name
    mkdir -p "$dir"
    (cd tests/golden && timeout "$LIMIT" "$root/build/cobsqlpp" "${args[@]}" \
      > "$dir/out.txt" 2> "$dir/err.txt")
    got_rc=$?
    problem=''
    diff -u "tests/golden/$name.out" "$dir/out.txt" > "$dir/diff.txt" || problem="output"
    diff -u "tests/golden/$name.err" "$dir/err.txt" >> "$dir/diff.txt" || problem="$problem messages"
    [ "$got_rc" = "$(cat "tests/golden/$name.rc")" ] || problem="$problem exit $got_rc"
    if [ -z "$problem" ] && [ -f "tests/golden/$name.sqb" ] && [ "$got_rc" = 0 ]; then
      grep -v 'EXEC CICS' "$dir/out.txt" > "$dir/$name.cob"
      free=()
      case " ${args[*]} " in *" --free "*) free=(-free) ;; esac
      $COBC -fsyntax-only -Wall -Werror "${free[@]}" -I src/copy -I tests/golden/copy \
        "$dir/$name.cob" > "$dir/diff.txt" 2>&1 || problem="does not compile"
    fi
    if [ -z "$problem" ]; then
      passed=$((passed + 1))
      echo "  PASS  golden $name"
    else
      failed=$((failed + 1))
      echo "  FAIL  golden $name ($problem)"
      sed 's/^/        /' "$dir/diff.txt"
    fi
  done
  record golden "$passed" "$failed" $((SECONDS - start))
}

# tests/db/NAME.sqb runs on each database and must print NAME.out on every
# one. Postgres is $COBSQL_TEST_PG, or a scratch server if this machine can
# start one (scripts/postgres.sh); COBSQL_NEED_PG=1 (CI) makes it an error
# not to have it.
run_db() {
  local start=$SECONDS passed=0 failed=0 dir=build/db name db target pg
  if ! make --no-print-directory -s build; then
    record db 0 1 0
    return
  fi
  mkdir -p "$dir"
  pg=${COBSQL_TEST_PG:-$(scripts/postgres.sh)}
  if [ -z "$pg" ]; then
    echo "db: no Postgres here, so only SQLite is tested (see docs/TESTING.md)"
    if [ -n "${COBSQL_NEED_PG:-}" ]; then failed=$((failed + 1)); fi
  fi
  for source in tests/db/*.sqb examples/*.sqb; do
    name=$(basename "${source%.sqb}")
    if ! bin/cobsql -o "$dir/$name" "$source"; then
      echo "  FAIL  db $name does not build"
      failed=$((failed + 1))
      continue
    fi
    for db in sqlite postgres; do
      target=$pg
      [ "$db" = sqlite ] && target=sqlite:$dir/$name-$start-$$.db
      [ -n "$target" ] || continue
      COBSQL_DB=$target timeout 60 "$dir/$name" > "$dir/$name.$db" 2>&1
      if diff -u "${source%.sqb}.out" "$dir/$name.$db" > "$dir/$name.diff"; then
        passed=$((passed + 1))
        echo "  PASS  db $name ($db)"
      else
        failed=$((failed + 1))
        echo "  FAIL  db $name ($db)"
        sed 's/^/        /' "$dir/$name.diff"
      fi
    done
  done
  record db "$passed" "$failed" $((SECONDS - start))
}

for s in "${suites[@]}"; do
  case $s in
    unit) run_unit ;;
    property) run_property ;;
    golden) run_golden ;;
    db) run_db ;;
    *) echo "scripts/test.sh: no suite '$s' (unit, property, golden, db)"; exit 2 ;;
  esac
  if [ -n "$TEST_FAST" ] && [ "$failed_suites" -ne 0 ]; then exit 1; fi
done

python3 - "$OUT" "${suites[@]}" <<'PY'
import json, pathlib, sys
out = pathlib.Path(sys.argv[1])
suites = [json.loads((out / f"{name}.json").read_text()) for name in sys.argv[2:]]
(out / "summary.json").write_text(json.dumps({"suites": suites}, indent=2) + "\n")
for s in suites:
    print(f"{s['suite']:>9}: {s['passed']} passed, {s['failed']} failed")
PY

if [ "$failed_suites" -ne 0 ]; then
  echo "test: FAILED ($failed_suites suite(s)). Fix the code or the test;"
  echo "never skip, weaken or delete a test to get past this."
  exit 1
fi
echo "test: ok"
