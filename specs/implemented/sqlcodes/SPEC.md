---
id: sqlcodes
title: SQLCOD, SQLSTATE to SQLCODE
status: implemented
owner: "@iladin"
approved_by: "@iladin"
interfaces: [SQLCOD]
---

# sqlcodes

## Problem

COBOL programs test `SQLCODE`, with the numbers DB2 gives. PostgreSQL has only
SQLSTATEs, and SQLite only its own result codes.

## Behaviour

`CALL "SQLCOD" USING SCOD-REC` (`src/copy/SCODREC.cpy`): the five characters
of `SCOD-STATE` give `SCOD-CODE`.

The table in docs/SQL.md ("SQLCODEs") lists the states with a code of their
own; `00000` is 0 and `02000` is 100. States that are not in it go by their
class, the first two characters: `01` (a warning) is 0, `08` is -30081 and
`28` is -30082. All others are -901.

## Compatibility

New interface, `experimental`. Programs test the numbers, so changing one that
is given today is a breaking change.

## Non-goals

The way back, from SQLCODE to SQLSTATE; SQLite's result codes, which the
SQLite driver turns into SQLSTATEs.
