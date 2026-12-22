---
id: sql-numbers
title: SQLNUM, COBOL digits to SQL text and back
status: implemented
owner: "@iladin"
approved_by: "@iladin"
interfaces: [SQLNUM]
---

# sql-numbers

## Problem

A database's C interface takes and gives numbers as text (`-12.5`, `1e+20`).
A COBOL item holds digits, with the decimal point only in its PICTURE.
`NUMVAL` gives a value GnuCOBOL may pass through floating point, has no
exponents, and doesn't say when the receiving item is too small.

## Behaviour

`CALL "SQLNUM" USING SNUM-REC` (`src/copy/SNUMREC.cpy`). `SNUM-VALUE` is a
sign, `+` or `-`, and 38 digits, the last `SNUM-SCALE` of them after the point.

**FORMAT** turns `SNUM-VALUE` into `SNUM-TEXT`, `SNUM-LEN` characters long: no
zeros in front of whole numbers, none at the end of decimals, `0` before the
point when there is nothing else, and no `-0`.

**PARSE** reads the first `SNUM-LEN` characters of `SNUM-TEXT`: blanks around
the number, a sign, digits, a point, and an exponent (`e` or `E`, with or
without a sign). The number goes to `SNUM-VALUE`, at `SNUM-SCALE`.

- Decimals there is no room for are cut, not rounded, as `MOVE` does;
  `SNUM-CUT` is `Y` when any of them was not zero.
- `SNUM-IS-APPROX` says the text came from a binary float: the number is
  first rounded to 15 significant digits.
- Status `20`, overflow: more digits before the point than `SNUM-DIGITS -
  SNUM-SCALE`; a negative number other than zero for an unsigned item; or, when
  `SNUM-BYTES` is 1, 2, 4 or 8, more than a native binary of that size holds.
- Status `10`: the text is not a number.

Any other operation is status `90`.

## Compatibility

New interface, `experimental`. Only `COBSQL` calls it.

## Non-goals

NaN and infinity (status `10`), thousands separators, currency signs.
