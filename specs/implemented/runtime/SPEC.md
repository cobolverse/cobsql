---
id: runtime
title: COBSQL, the runtime and its database drivers
status: implemented
owner: "@iladin"
approved_by: "@iladin"
interfaces: [COBSQL]
---

# runtime

## Problem

A translated program has to talk to SQLite or PostgreSQL, and see the same
thing from both: DB2's SQLCODEs, DB2's rules about transactions and cursors,
and COBOL's rules about what fits in an item.

## Behaviour

`CALL "COBSQL" USING SQLCA descriptor [data CSQL-WORK]`. The descriptors are in
`src/copy/CSQLREC.cpy`, and only `cobsqlpp` writes these CALLs. What the
program sees is in docs/SQL.md ("Host variables", "Connections",
"Transactions", "SQLCODEs", "Where the databases differ"), which is part of
this spec. In short:

- The connection is made by `CONNECT`, or by the first statement, to
  `$COBSQL_DB`. One at a time.
- Every statement sets `SQLCODE`, `SQLSTATE` and, after an error, `SQLERRMC`.
  `SQLERRD(3)` is the number of rows changed. Nothing is left from the
  statement before.
- An error undoes its own statement only. A program that ends without `COMMIT`
  has changed nothing.
- `COMMIT` closes cursors that are not `WITH HOLD`; `ROLLBACK` closes all.
- NULL without an indicator is -305 and a number that doesn't fit is -304;
  the item keeps its value. Characters that don't fit are cut, with a warning.
- The runtime never ends the program and never DISPLAYs, except for the trace
  (`COBSQL_TRACE=1`, on stderr, without the values of host variables).

**Limits:** 500 values and 1,000,000 characters of them in one statement, 100
open cursors, 50 prepared statements of 16,000 characters. Going over one
is an SQLCODE, not an abend.

**Drivers** (`CSQLLITE`, `CSQLPG`) are called with `CDRV-REC`
(`src/copy/CDRVREC.cpy`) and report SQLSTATEs only. A program linked without
the driver it needs gets SQLCODE -901.

## Compatibility

New interface, `experimental`. The SQLCA has DB2's layout and won't change.

## Non-goals

Two connections at once, two-phase commit, and other databases for now: a new
one is a new driver.
