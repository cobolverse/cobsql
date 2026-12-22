# Test cases: runtime

Each program in `tests/db/` runs on SQLite and on PostgreSQL, and must print
the same `.out` on both.

| ID | Case | Expected | Test |
|---|---|---|---|
| TC-RUN-001 | Every kind of host variable, stored and read back | the same values, spaces at the end of a VARCHAR too | tests/db/types.sqb |
| TC-RUN-002 | NULL, with and without an indicator, in both directions | -1 in the indicator; -305 without one | tests/db/types.sqb |
| TC-RUN-003 | Numbers that don't fit, decimals that don't, text for a number | -304 and the item unchanged; cut; -303 | tests/db/types.sqb |
| TC-RUN-004 | Characters that don't fit | cut, `SQLWARN0` and `SQLWARN1` are W, the length in the indicator | tests/db/types.sqb |
| TC-RUN-010 | FETCH and CLOSE before OPEN, OPEN twice | -501, -501, -502 | tests/db/cursors.sqb |
| TC-RUN-011 | A cursor over 250 rows, opened again after CLOSE | every row, then 100 | tests/db/cursors.sqb |
| TC-RUN-012 | A host variable changed after OPEN | its value at OPEN counts | tests/db/cursors.sqb |
| TC-RUN-013 | COMMIT with a cursor and a WITH HOLD cursor open | the first is closed, the second goes on | tests/db/cursors.sqb |
| TC-RUN-014 | ROLLBACK with a WITH HOLD cursor open | closed | tests/db/cursors.sqb |
| TC-RUN-015 | UPDATE and DELETE WHERE CURRENT OF | that row only | tests/db/cursors.sqb |
| TC-RUN-016 | ROLLBACK after those | the rows are as they were | tests/db/cursors.sqb |
| TC-RUN-020 | SELECT and DELETE that find no row | 100 | tests/db/errors.sqb |
| TC-RUN-021 | Duplicate key, NULL in NOT NULL, CHECK, no table, no column, wrong SQL, two rows for SELECT INTO | -803, -407, -545, -204, -206, -104, -811 | tests/db/errors.sqb |
| TC-RUN-022 | A good statement after an error | it works, and what came before is still there | tests/db/errors.sqb |
| TC-RUN-023 | SAVEPOINT and ROLLBACK TO it | only what came after it is undone | tests/db/errors.sqb |
| TC-RUN-024 | PREPARE, then EXECUTE USING three times; EXECUTE of an unknown name | three rows; -518 | tests/db/errors.sqb |
| TC-RUN-025 | A cursor for a prepared statement, EXECUTE IMMEDIATE | the rows; the number of rows in `SQLERRD(3)` | tests/db/errors.sqb |
| TC-RUN-026 | SET, CURRENT DATE, SYSDUMMY1, FETCH FIRST, WITH UR | work on both databases | tests/db/errors.sqb |
| TC-RUN-027 | CONNECT TO a name nobody configured | -1013 | tests/db/errors.sqb |
