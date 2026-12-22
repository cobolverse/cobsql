# Design: sql-numbers

## Components

`copybooks` (SNUMREC.cpy) and `lib` (SQLNUM.cbl). It works on characters only,
so nothing is ever a binary float and all 38 digits are exact.

## Interfaces

The value has the bytes of a `SIGN LEADING SEPARATE` item. Generated programs
have one such item for each scale they use and `MOVE` between it and the host
variable, so COBOL itself converts from and to COMP-3, COMP and the rest.

## Alternatives considered

- **`FUNCTION NUMVAL` and `NUMVAL-F`:** see the problem in SPEC.md.
- **A C helper with GMP:** exact, but the project is COBOL, and it would be
  one more thing to build and link.
- **Rounding instead of cutting:** COBOL's `MOVE` cuts, and DB2 does too.

## Risks

SQLite gives a `DECIMAL` back as a double. 15 digits is what a double always
keeps, so longer amounts are not exact there; docs/SQL.md says so.
