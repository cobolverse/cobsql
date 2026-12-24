# Test cases: translator

| ID | Case | Expected | Test |
|---|---|---|---|
| TC-PP-001 | CONNECT, INSERT, SELECT INTO, SET, UPDATE | a CALL sequence for each, host variables as `$1`, ... | tests/golden/statements |
| TC-PP-002 | Cursors, WITH HOLD, WHERE CURRENT OF | OPEN carries the SELECT | tests/golden/statements |
| TC-PP-003 | PREPARE, EXECUTE, cursors for a prepared statement, transactions | as above | tests/golden/statements |
| TC-PP-004 | DB2's CURRENT DATE, SYSDUMMY1, WITH UR, FETCH FIRST, OPTIMIZE FOR | rewritten or left out | tests/golden/statements |
| TC-PP-010 | Groups as host variables, `:GROUP.FIELD` | each field a value | tests/golden/variables |
| TC-PP-011 | Every USAGE, group USAGE, level-49 VARCHAR, items from COPY | size, scale, sign and bytes of each | tests/golden/variables |
| TC-PP-012 | Indicators, with and without `INDICATOR`; SQL inside an IF | the statement stays one statement | tests/golden/variables |
| TC-PP-020 | Several programs in one file, one without SQL, `EXEC CICS` | the last two unchanged | tests/golden/programs |
| TC-PP-021 | No DATA DIVISION, no WORKING-STORAGE | added | tests/golden/programs |
| TC-PP-022 | WHENEVER, before and after it changes; a member with SQL in it | the checks that are in force at each statement | tests/golden/programs |
| TC-PP-023 | `--free` | free format in and out | tests/golden/free |
| TC-PP-024 | `>>SOURCE FORMAT IS FREE` in the source | the same without `--free` | tests/golden/directive |
| TC-PP-030 | Statements that are not supported or not in the right place | an error with its line | tests/golden/errors |
| TC-PP-031 | Host variables that are unknown, ambiguous or can't be used | an error with its line | tests/golden/errors |
| TC-PP-032 | Statements that are wrong or incomplete, no END-EXEC | an error with its line | tests/golden/errors |
| TC-PP-033 | Many mistakes in one program | all of them reported, exit 1, no output | tests/golden/errors |
| TC-TOK-001 | COBOL words | hyphens are part of them; `END-EXECUTE` is one word | tests/unit/SQLTOK.cut |
| TC-TOK-002 | SQL words | a hyphen is a minus sign, but `END-EXEC` is one word in any case | tests/unit/SQLTOK.cut |
| TC-TOK-003 | Strings, with a doubled quote in them | one token | tests/unit/SQLTOK.cut |
| TC-TOK-004 | Comments | end the line | tests/unit/SQLTOK.cut |
| TC-TOK-005 | Host variables, also at the end of the line | the name with its hyphens | tests/unit/SQLTOK.cut |
| TC-TOK-006 | Casts, slices, `:9` | not host variables | tests/unit/SQLTOK.cut |
| TC-TOK-007 | Pictures; blanks at the end | up to the next blank; no token | tests/unit/SQLTOK.cut |
| TC-TOK-008 | A string that doesn't end, a wrong mode | status 10, status 90 | tests/unit/SQLTOK.cut |

`tests/golden/` also has the command line: `--help`, `--version`, a wrong
option, no program, and a file that isn't there.

## Properties

Checked over random lines by `tests/property/SQLPROP.cbl`:

| ID | Property |
|---|---|
| TC-TOK-P1 | The tokens of a line and the blanks between them are the whole line. |
