# Test cases: sql-numbers

| ID | Case | Expected | Test |
|---|---|---|---|
| TC-NUM-001 | FORMAT whole numbers | no zeros in front; zero is `0` | tests/unit/SQLNUM.cut |
| TC-NUM-002 | FORMAT decimals | no zeros at the end, `0` before the point | tests/unit/SQLNUM.cut |
| TC-NUM-003 | FORMAT a negative zero | `0` | tests/unit/SQLNUM.cut |
| TC-NUM-004 | FORMAT with scale 38 | all 38 decimals | tests/unit/SQLNUM.cut |
| TC-NUM-010 | PARSE whole numbers and decimals, blanks around them, text past the length | the digits, at the item's scale | tests/unit/SQLNUM.cut |
| TC-NUM-011 | PARSE more decimals than the scale | cut; `SNUM-CUT` only if one was not zero | tests/unit/SQLNUM.cut |
| TC-NUM-012 | PARSE too many digits before the point | overflow | tests/unit/SQLNUM.cut |
| TC-NUM-013 | PARSE a negative number for an unsigned item | overflow, but not for zero | tests/unit/SQLNUM.cut |
| TC-NUM-014 | PARSE exponents, of one digit and more | the point moves | tests/unit/SQLNUM.cut |
| TC-NUM-015 | PARSE text that is not a number, an `e` with nothing after it | status 10 | tests/unit/SQLNUM.cut |
| TC-NUM-016 | PARSE a float | rounded to 15 digits | tests/unit/SQLNUM.cut |
| TC-NUM-017 | PARSE for binaries of 1, 2, 4 and 8 bytes | the largest value fits, one more is an overflow | tests/unit/SQLNUM.cut |
| TC-NUM-018 | Any other operation | status 90 | tests/unit/SQLNUM.cut |

## Properties

Checked over random numbers by `tests/property/SQLPROP.cbl` (5,000 cases per
run; `PROP_SEED` replays one):

| ID | Property |
|---|---|
| TC-NUM-P1 | A number formatted and parsed is the same number, at every scale. |
| TC-NUM-P2 | Adding an exponent and moving the point by as much changes nothing. |
