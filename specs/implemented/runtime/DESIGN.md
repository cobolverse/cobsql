# Design: runtime

## Components

`runtime`: COBSQL.cbl knows SQLCODEs, cursors, transactions and host variables;
CSQLLITE.cbl and CSQLPG.cbl know one C library each. `lib` has the numbers
(SQLNUM) and the codes (SQLCOD).

## Interfaces

The drivers use `CALL STATIC` to call `libsqlite3` and `libpq` directly, so
there is no C in the project. COBSQL finds a driver by name when it connects;
a program linked for one database doesn't need the other's library.

- **Transactions:** `BEGIN` goes before the first statement. On PostgreSQL an
  error aborts the transaction, so each statement gets a savepoint.
- **Cursors:** a real cursor on PostgreSQL, fetched many rows at a time. On
  SQLite a statement that is stepped.
- **`WHERE CURRENT OF`:** PostgreSQL has it. On SQLite the driver adds `rowid`
  to the SELECT and uses the one of the last row.

## Alternatives considered

- **ODBC:** one driver for every database, but a driver manager and its
  configuration to install, and SQLCODEs would still differ.
- **A shim in C:** easier, and not COBOL.
- **Reading a whole result at `OPEN`:** simple, until the table is big.

## Risks

`CALL STATIC` makes this GnuCOBOL only: gcobol 16 has no such thing. SQLite's
`DECIMAL` is a double (see `sql-numbers`).
