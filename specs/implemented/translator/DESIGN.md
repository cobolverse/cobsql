# Design: translator

## Components

`app` (COBSQLPP.cbl) reads and writes the files, and calls `lib`: SQLTOK for
tokens and SQLPIC for pictures. `bin/cobsql` is shell, because all it does is
run other programs.

## Interfaces

One statement becomes several CALLs, each with the SQLCA and a descriptor: the
statement, `IN` for each value, `GO`, `OUT` for each column, `END`. Numbers go
through `CSQL-N<scale>` items, so `MOVE` converts from and to any USAGE.

## Alternatives considered

- **One CALL with every variable as a parameter:** `CALL` has a limit on
  parameters, and the runtime would have to know every USAGE.
- **`#line` directives, for the source's line numbers in `cobc`'s messages:**
  they don't work in fixed format. The map (`-m`) does the same for tools.
- **Generating C (as `ecpg` does):** the output should be COBOL people can
  read.

## Risks

COBOL is parsed only as far as SQL needs: the divisions, the data items and
where statements are. `REPLACE` and `COPY ... REPLACING` are not followed.
