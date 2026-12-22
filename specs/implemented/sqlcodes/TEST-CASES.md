# Test cases: sqlcodes

| ID | Case | Expected | Test |
|---|---|---|---|
| TC-COD-001 | Every state with a SQLCODE of its own | the code in docs/SQL.md | tests/unit/SQLCOD.cut, tests/property/SQLPROP.cbl |
| TC-COD-002 | States that go by their class, and unknown ones | the class's code, else -901 | tests/unit/SQLCOD.cut |
