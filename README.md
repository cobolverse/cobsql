# cobsql

**`EXEC SQL` for GnuCOBOL**, on SQLite and PostgreSQL. The preprocessor, the
runtime and both database drivers are written in COBOL.

**[cobolverse.github.io/cobsql](https://cobolverse.github.io/cobsql/)**:
edit a program and see what becomes of it, in the browser.

[![CI](https://github.com/cobolverse/cobsql/actions/workflows/ci.yml/badge.svg)](https://github.com/cobolverse/cobsql/actions/workflows/ci.yml)
[![Pages](https://github.com/cobolverse/cobsql/actions/workflows/pages.yml/badge.svg)](https://github.com/cobolverse/cobsql/actions/workflows/pages.yml)

```cobol
           EXEC SQL
               SELECT name, salary INTO :EMP-NAME, :EMP-SALARY
                 FROM employee WHERE id = :EMP-ID
           END-EXEC.
           IF SQLCODE = 100
               DISPLAY "nobody has number " EMP-ID
           END-IF.
```

```sh
COBSQL_DB=sqlite:payroll.db              cobsql --run payroll.sqb
COBSQL_DB=postgres://me@localhost/office ./payroll    # the same executable
```

- **One program, either database.** It is chosen when the program runs, with
  `CONNECT` or `$COBSQL_DB`.
- **DB2's SQLCODEs on both**, so `IF SQLCODE = -803` means a duplicate key
  wherever it runs. An error undoes its statement and not the transaction.
- **Money stays decimal.** Values go in and out as decimal text, up to 38
  digits. (SQLite itself keeps 15; see [the guide](docs/SQL.md#where-the-databases-differ).)
- Cursors, `WITH HOLD`, `WHERE CURRENT OF`, `WHENEVER`, NULL indicators,
  VARCHARs, whole records as host variables, `PREPARE` and `EXECUTE`.
- `cobc`'s errors point at your source, not at the generated COBOL.

[docs/SQL.md](docs/SQL.md) says exactly what is supported and what isn't.

## Install

GnuCOBOL 3.2 and the client library of each database you want (Ubuntu 26.04
has all of it):

```sh
sudo apt install gnucobol3 libsqlite3-dev libpq-dev make git
git clone https://github.com/cobolverse/cobsql && cd cobsql
make build && sudo make install     # PREFIX=/usr/local
```

`cobsql` also runs from the clone, as `bin/cobsql`, without installing.

```sh
cobsql payroll.sqb                       # translate and compile
cobsql --db sqlite -o pay payroll.sqb rates.sqb tax.cbl -- -O2
cobsql -S payroll.sqb                    # only translate: payroll.cobsql/payroll.cob
```

## How it works

`cobsqlpp` turns each statement into plain COBOL:

```cobol
      *    EXEC SQL DELETE FROM employee WHERE id = :EMP-ID END-EXEC
           CALL "COBSQL" USING SQLCA CSQL-S7
           MOVE EMP-ID TO CSQL-N0
           CALL "COBSQL" USING SQLCA CSQL-V1 CSQL-N0 CSQL-WORK
           CALL "COBSQL" USING SQLCA CSQL-GO
```

`COBSQL` keeps the transactions, cursors and SQLCODEs, and calls `CSQLLITE` or
`CSQLPG`, which call `libsqlite3` and `libpq` with `CALL STATIC`. There is no
C in between. The page runs the same COBOL, compiled to WebAssembly.

## Tests

Every program in `tests/db/` and `examples/` runs on SQLite and on a real
PostgreSQL server, and must print the same on both. The library is unit
tested, property tested and mutation tested. See [docs/TESTING.md](docs/TESTING.md).

```text
make setup       check the toolchain, install what's missing
make build       build/cobsqlpp and the runtime
make test        every suite; PostgreSQL is started by itself if installed
make validate    everything CI requires
make site        the web page, into build/site
make help        all of them
```

## Limits

Early days: every interface is `experimental`. GnuCOBOL only, because the
drivers need `CALL STATIC`. One connection at a time. No SQLDA, no SCROLL
cursors, no tables as host variables.

Part of [cobolverse](https://cobolverse.github.io), made from
[cob_template](https://github.com/cobolverse/cob_template), so
[AGENTS.md](AGENTS.md) and `project.yaml` say how the repository works.

## License

[MIT](LICENSE).
