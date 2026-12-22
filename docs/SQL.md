# What SQL cobsql takes

Everything between `EXEC SQL` and `END-EXEC` that this page doesn't name goes
to the database as you wrote it, so `CREATE INDEX`, `VACUUM` or a window
function work where the database has them.

## Statements

| Write | What happens |
|---|---|
| `INCLUDE SQLCA` | the SQLCA; added by itself if you leave it out |
| `INCLUDE member` | the file `member` (or `.cpy`, `.cbl`), next to the program or in a `-I` directory; it may have EXEC SQL in it |
| `BEGIN`/`END DECLARE SECTION` | accepted; not needed, every item can be a host variable |
| `DECLARE name TABLE (...)` | accepted, as documentation |
| `SELECT ... INTO :a, :b ...` | one row |
| `SET :a = expression` | the database works it out |
| `INSERT`, `UPDATE`, `DELETE`, `MERGE`, DDL... | run as written; `SQLERRD(3)` is the number of rows |
| `DECLARE c [WITH HOLD] CURSOR FOR select`, `OPEN`, `FETCH [NEXT] [FROM] c INTO`, `CLOSE` | a cursor; the host variables of the SELECT count at `OPEN` |
| `UPDATE`/`DELETE ... WHERE CURRENT OF c` | the row last fetched |
| `CONNECT [TO target] [USER :u USING :p]`, `DISCONNECT` | see [Connections](#connections) |
| `COMMIT`, `ROLLBACK [WORK]`, `SAVEPOINT a`, `ROLLBACK TO SAVEPOINT a` | see [Transactions](#transactions) |
| `PREPARE s FROM :text`, `EXECUTE s [USING :a, ...]`, `EXECUTE IMMEDIATE :text` | dynamic SQL; its values are `?` |
| `DECLARE c CURSOR FOR s`, `OPEN c USING :a, ...` | a cursor for a prepared statement |
| `WHENEVER NOT FOUND`/`SQLERROR`/`SQLWARNING` | then `CONTINUE`, `GO TO p`, `PERFORM p` or `STOP`, for the statements below it |

These DB2 spellings are rewritten, because neither database has them:
`FETCH FIRST n ROWS ONLY` becomes `LIMIT n`, `CURRENT DATE` (`TIME`,
`TIMESTAMP`) `CURRENT_DATE`, and `FROM SYSIBM.SYSDUMMY1`, `WITH UR` (`CS`,
`RS`, `RR`), `FOR FETCH ONLY`, `FOR READ ONLY` and `OPTIMIZE FOR n ROWS` are
left out.

**Not supported**, and an error when translated: SQLDA, DESCRIBE, ALLOCATE,
ASSOCIATE, SCROLL cursors and every FETCH but NEXT, `BEGIN` of a transaction,
and a string that goes on to the next line (use `||`).

## Host variables

| COBOL | SQL |
|---|---|
| `PIC X(n)`, `PIC A(n)`, up to 32000 | characters; the spaces at the end are not sent |
| a group of two level-49 items, a binary length and a `PIC X(n)` | characters of exactly that length |
| `PIC S9(n)V9(m)`, up to 38 digits: DISPLAY, COMP, COMP-3, COMP-5, BINARY | a decimal number |
| any other group | its fields, in order, each a value |

- Two items with one name: write `:GROUP.FIELD`.
- Not usable: edited pictures, `COMP-1` and `COMP-2`, national items, and
  items in a table (`OCCURS`). `MOVE` them to a plain item.
- **NULL** needs an indicator, `:NAME:IND` or `:NAME INDICATOR :IND`, a
  `PIC S9(4) COMP` item: -1 is NULL, in both directions. NULL without one is
  SQLCODE -305.
- A number that does not fit is SQLCODE -304, and the item keeps its value.
  Decimals that do not fit are cut, as `MOVE` does.
- Characters that do not fit are cut: `SQLWARN0` and `SQLWARN1` are `W`, and
  the indicator has the full length (at most 9999).

## Connections

A program that never connects uses `$COBSQL_DB`, so the same executable can
run on either database. `CONNECT TO` takes a name, a `'literal'` or a
`:variable`:

| Target | Database |
|---|---|
| `sqlite:payroll.db`, or any path with a `/` or `.` in it | that SQLite file, created if missing |
| `sqlite::memory:` | a SQLite database that is gone afterwards |
| `postgres://user@host/db`, or `host=... dbname=...` | PostgreSQL |
| `PAYROLL` | whatever `$COBSQL_DB_PAYROLL` says |
| nothing, or `DEFAULT` | whatever `$COBSQL_DB` says |

One connection at a time; a second `CONNECT` ends the first. `USER` and
`USING` take host variables only: passwords don't belong in source code. For
PostgreSQL, `PGPASSWORD` and `~/.pgpass` work too.

## Transactions

One starts with the first statement and ends at `COMMIT` or `ROLLBACK`. If the
program ends, or disconnects, without `COMMIT`, its changes are undone. An
error undoes its own statement and nothing else, on PostgreSQL too. The
exception is -911, a deadlock: everything since the last `COMMIT` is gone.

`COMMIT` closes the cursors that are not `WITH HOLD`; `ROLLBACK` closes all.

## SQLCODEs

0 is good, 100 is "no row" (also for an `UPDATE` or `DELETE` that found none),
and below 0 is an error. The numbers are DB2's; `SQLSTATE` has the standard's
five characters and `SQLERRMC` the database's message.

| SQLCODE | SQLSTATE | |
|---|---|---|
| -104 | 42601 | the SQL is wrong |
| -181 | 22007, 22008 | not a date or time |
| -204 | 42P01 | no such table |
| -206 | 42703 | no such column |
| -303 | 42806 | not a number, for a numeric item |
| -304 | 22003 | the number does not fit the item |
| -305 | 22002 | NULL, and no indicator |
| -313 | 07001 | another number of values or columns |
| -404 | 22001 | too long for the column |
| -406 | 22003 | too large for the column |
| -407 | 23502 | NULL in a NOT NULL column |
| -420 | 22P02 | text that should be a number |
| -440 | 42883 | no such function |
| -501, -502 | 24501, 24502 | the cursor is not open, is open already |
| -508 | 24504 | the cursor is not on a row |
| -514, -518 | 26501, 07003 | not prepared |
| -530 | 23503 | foreign key |
| -545 | 23514 | CHECK |
| -551 | 42501 | not allowed |
| -601 | 42P07 | exists already |
| -802 | 22012 | division by zero |
| -803 | 23505 | duplicate key |
| -811 | 21000 | `SELECT INTO` found more than one row |
| -900 | 08003 | not connected, and `$COBSQL_DB` is not set |
| -911, -913 | 40001, 40P01, 55P03 | deadlock; lock not available |
| -952 | 57014 | cancelled |
| -1013 | 42705 | no such target |
| -30081, -30082 | 08..., 28... | connection failed, login failed |
| -901 | any other | see `SQLSTATE` and `SQLERRMC` |

`COBSQL_TRACE=1` writes every statement and its SQLCODE to stderr. The values
of host variables are never in it.

## Where the databases differ

cobsql hides what it can. These it can't:

- **SQLite keeps `DECIMAL` as a binary float.** cobsql rounds what comes back
  to 15 significant digits, so amounts up to 9,999,999,999,999.99 are exact.
  PostgreSQL's are exact at any size.
- **SQLite does not check lengths or types.** `'abcdef'` goes into a
  `VARCHAR(3)`, and text into an `INTEGER`; -404 and -420 come from
  PostgreSQL only. Use `CHECK`.
- **PostgreSQL works out the type of a value from what is around it.** In
  `1 + :N`, with `N` a whole number, the sum is an integer; write
  `CAST(:N AS NUMERIC)` if you want another.
- **`WHERE CURRENT OF` on SQLite** goes by `rowid`: the cursor must read one
  table, and not one made `WITHOUT ROWID`.
- **Rows without `ORDER BY`** come in any order. It is not always the same one.
