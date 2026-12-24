---
id: translator
title: cobsqlpp and cobsql, from EXEC SQL to an executable
status: implemented
owner: "@iladin"
approved_by: "@iladin"
interfaces: [cobsql, cobsqlpp, SQLTOK]
---

# translator

## Problem

GnuCOBOL has no embedded SQL. Programs written for DB2 or Oracle have
`EXEC SQL ... END-EXEC` in them, and `cobc` refuses those.

## Behaviour

### cobsqlpp

```sh
cobsqlpp [-o FILE] [-I DIR]... [-m FILE] [--free] program.sqb
```

It reads a COBOL program and writes the same program with every
`EXEC SQL ... END-EXEC` turned into a comment and CALLs of `COBSQL`
(`specs/implemented/runtime`). docs/SQL.md lists the statements, the DB2
spellings that are rewritten, and what a host variable can be; that list is
part of this spec.

- All other lines stay as they are. Other EXECs (`EXEC CICS`) are left alone.
- The items the CALLs need are added to WORKING-STORAGE. A missing DATA
  DIVISION or WORKING-STORAGE SECTION is added too, and so is the SQLCA.
- The source may hold several programs. Those with no SQL don't change.
- `INCLUDE` and `COPY` members are looked for next to the program, then in each
  `-I` directory. `INCLUDE` puts the member in the output, SQL in it
  translated. `COPY` stays in the output; its items can be host variables.
- `WHENEVER` applies to the statements below it in the source, until the next
  one for the same condition.
- The source is fixed format, unless `--free` or a `>>SOURCE FORMAT` line in it
  says free. The output has the source's format.
- `-m FILE` writes one line for each line of the output: the source file and
  line it came from.

**Errors** go to stderr as `FILE:LINE: error: TEXT`. All of them are reported,
in one run, up to 100, and there is no output then.

**Exit status:** 0 translated; 1 errors in the program, or no such file; 2 a
wrong option or no program.

**Limits:** 40,000 lines and 8,000 data items, 100 files with INCLUDEs 16
deep, 200 cursors, 32,000 characters for a statement and 30 for a name. Going
over one is an error.

### cobsql

```sh
cobsql [options] prog.sqb [sub.sqb ...] [other.cbl ...] [-- cobc options]
```

It runs `cobsqlpp` on every `.sqb` and `.pco`, and `cobc` on the results with
the runtime. `--db` says which databases to link in; without it, every one this
machine has the client library for. `cobsql --help` lists the options.

### Tokens

`CALL "SQLTOK" USING STOK-REC` (`src/copy/STOKREC.cpy`) gives the next token
of a line. Call it until `STOK-END`.

- Words, strings, punctuation (one character each) and host variables, which
  are `:` and a name with a letter in it.
- In COBOL a hyphen is part of a word. In SQL it is not (`A-B` subtracts),
  except in `END-EXEC` and in the names of host variables.
- A string ends at its quote; a doubled quote is part of it. One that doesn't
  end on the line has status `10`.
- `*>` ends a line of COBOL and `--` one of SQL.
- `::` (a cast) and `[1:2]` (a slice) are not host variables.
- In mode `P`, a picture, the token goes on to the next blank.
- Any other mode is status `90` and the end.

## Compatibility

New interfaces, `experimental`. Translated programs and the runtime have to
come from the same version of cobsql.

## Non-goals

SQLDA and DESCRIBE, SCROLL cursors, tables as host variables, checking the SQL
itself (the database does), and compilers other than GnuCOBOL.
