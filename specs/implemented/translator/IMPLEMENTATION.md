# Implementation: translator

- **Code:** `src/app/COBSQLPP.cbl`, `src/lib/SQLTOK.cbl`,
  `src/copy/STOKREC.cpy`, `bin/cobsql`.
- **Tests:** `tests/golden/`, `tests/unit/SQLTOK.cut`,
  `tests/property/SQLPROP.cbl`. `tests/db/` and `examples/` go through
  `bin/cobsql`, so what is generated is also compiled and run.
- **Deviations from the spec:** none.
- **Follow-ups:** writing to `/dev/stdout` fails when it is a socket (as it is
  under node); use `-o`.
