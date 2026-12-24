# Testing

Five kinds of tests, plus a check that the tests are any good.

| Kind | Where | Runs with | Proves |
|---|---|---|---|
| Unit | `tests/unit/*.cut` | `make unit` (cutlass) | each paragraph does what its spec case says |
| Property | `tests/property/` | `make property` | invariants hold over thousands of random inputs |
| Golden | `tests/golden/` | `make golden` | the program's exact output and exit status |
| Database | `tests/db/`, `examples/` | `make db` | the same output on SQLite and PostgreSQL |
| Mutation | `src/lib/` | `make mutation` | the tests above fail when the code is wrong |

`make test` runs the first four; CI also runs mutation and coverage, and
`make site-check` on the built page.

## Unit tests (cutlass)

[cutlass](https://github.com/cobolverse/cutlass) merges a `.cut` suite into
the program under test, so a test can `MOVE` into its data and `PERFORM` its
paragraphs directly:

```cobol
       TESTCASE "TC-NUM-010 whole numbers and decimals"
           MOVE "PARSE" TO SNUM-OP
           MOVE 4 TO SNUM-DIGITS
           MOVE "42" TO SNUM-TEXT
           MOVE 2 TO SNUM-LEN
           PERFORM DISPATCH-OP
           EXPECT SNUM-OK TO BE TRUE
```

Test titles start with the spec case ID. Tests build with `cobc -debug`, so an
out-of-range reference modification stops the test instead of reading a
neighbour's bytes. Results: `build/test-results/unit.xml` (JUnit).

## Property tests

`tests/property/SQLPROP.cbl` makes random numbers and lines with a seeded LCG
and checks the properties of the specs (`TC-NUM-P1`, `TC-NUM-P2`,
`TC-TOK-P1`). 5,000 cases by default; a failure prints `PROP_SEED`, and
`PROP_SEED=1234 PROP_CASES=1 make property` replays it.

## Golden tests

`NAME.args` is a command line for `build/cobsqlpp`; its stdout, stderr and
exit status must equal `NAME.out`, `NAME.err` and `NAME.rc` byte for byte, and
the COBOL it writes must compile. Read the diff before you accept a new one.

## Database tests

Each program in `tests/db/` and `examples/` runs on SQLite and on PostgreSQL,
and both must print `NAME.out`. The server is `$COBSQL_TEST_PG`, or a scratch
one that `scripts/postgres.sh` starts where PostgreSQL is installed. Without
either, only SQLite is tested and the run says so; `COBSQL_NEED_PG=1`, which
CI sets, makes that a failure.

## Mutation testing

`tools/mutate.py` makes one small change at a time to `src/lib/` (swap `<`
for `<=`, `ADD` for `SUBTRACT`, `AND` for `OR`, a literal off by one, delete
a statement), runs `make test-fast` on a scratch copy, and counts which
mutants the tests kill. The score must stay at or above
`quality.mutation.min_score` in `project.yaml`.

A survivor is a behaviour no test checks. Kill it with a test, or, if no
input could tell the mutant from the original, list it in
`tests/mutation/equivalent.txt` with the reason.

## Spec traceability

`make check-specs` fails if a case in an implemented spec has no test that
names it, or a test names a case no spec defines.

## Coverage

`make coverage` (cobcov) reports line, branch and paragraph coverage and fails
under `quality.coverage.min_lines`. Coverage is a floor, not the goal:
mutation testing is the stronger check.

## Rules

- Every bug fix comes with a test that failed before the fix.
- Never delete, skip or weaken a test to get green.
- Assert exact values.
