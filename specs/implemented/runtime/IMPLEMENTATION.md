# Implementation: runtime

- **Code:** `src/runtime/COBSQL.cbl`, `CSQLLITE.cbl`, `CSQLPG.cbl`;
  `src/copy/` CDRVREC, CSQLREC, CSQLWRK, SQLCA.
- **Tests:** `tests/db/` and `examples/` on SQLite and PostgreSQL
  (`make db`); `tests/site/` runs the examples on SQLite in WebAssembly.
- **Deviations from the spec:** none.
- **Follow-ups:** the limits, -911 and -913 have no test yet: the last two need
  two programs at once.
