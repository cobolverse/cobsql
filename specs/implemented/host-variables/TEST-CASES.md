# Test cases: host-variables

| ID | Case | Expected | Test |
|---|---|---|---|
| TC-PIC-001 | Characters: `X`, `XXX`, `X(10)`, `A` and `X` together, a repeat of one | category C and the length | tests/unit/SQLPIC.cut |
| TC-PIC-002 | Numbers, with and without `S`, `V` and repeats | category N, digits, scale, sign | tests/unit/SQLPIC.cut |
| TC-PIC-003 | Edited, too long, malformed and empty pictures, after a good one | status 10, nothing left from the picture before | tests/unit/SQLPIC.cut |
