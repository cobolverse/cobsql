# Design: sqlcodes

## Components

`copybooks` (SCODREC.cpy) and `lib` (SQLCOD.cbl), called by `COBSQL`. Drivers
only ever report a SQLSTATE, so one table serves both databases.

## Interfaces

One record: a state in, a code out.

## Alternatives considered

- **Each driver gives its own SQLCODEs:** two tables that would drift apart,
  when the point is that a program sees the same on both.
- **ecpg's numbers (-400 for most errors):** nobody has COBOL that tests them.

## Risks

DB2 has several codes for some states. The table takes the common one.
