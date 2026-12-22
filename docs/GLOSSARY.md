# Glossary

**88-level (condition name).** A named value of a data item:
`88 SNUM-OK VALUE "00"` lets code say `IF SNUM-OK` and
`SET SNUM-OK TO TRUE`.

**Agent run report.** A JSON record of what an agent did in one task
(`agent-runs/`, `docs/OBSERVABILITY.md`).

**cobc.** The GnuCOBOL compiler. It translates COBOL to C and calls a C compiler.

**cobcov.** cobolverse's COBOL coverage tool.

**Component.** A directory of code with declared dependencies, in
`project.yaml: architecture.components`.

**Copybook.** A file of COBOL source pulled in with `COPY NAME.`; here, the
record layouts that programs share (`src/copy/*.cpy`).

**CARS.** The cobolverse AI Repository Standard (`STANDARD.md`).

**cutlass.** cobolverse's COBOL unit test framework (`third_party/cutlass`).

**Equivalent mutant.** A code change no input can detect (`x > 9` vs `x >= 9`
when `x` is always even); not counted in the mutation score.

**Eval.** A task with an objective grade, for measuring agents on this repo
(`evals/`, `docs/AGENT-EVALS.md`).

**Fixed format.** Classic COBOL layout: columns 1-6 sequence numbers, 7 an
indicator (`*` comment, `-` continuation), 8-72 code, 73+ ignored.

**Golden test.** Compares a program's whole output with a saved file.

**EXEC SQL.** How SQL is embedded in COBOL; `END-EXEC` ends it.

**LINKAGE SECTION.** The data a subprogram receives from its caller
(`PROCEDURE DIVISION USING ...`).

**Host variable.** A COBOL item in an SQL statement, with a colon: `:EMP-ID`.

**Indicator.** A second item after a host variable, -1 when the value is NULL.

**Mutation score.** Killed mutants / (killed + survived).

**Paragraph.** A named block of COBOL statements, run with `PERFORM`.

**PIC (PICTURE).** A field's type and size: `PIC 9(4)` is four decimal digits,
`PIC X(32)` 32 characters. Values that don't fit are truncated silently.

**Property test.** Checks an invariant over many random inputs.

**Protected path.** A path agents may not change without a person's approval
(`project.yaml: protected_paths`).

**Reference modification.** A substring: `SNUM-TEXT(5:1)` is the 5th
character (1-based).

**Spec / test case ID.** A spec in `specs/` lists cases like `TC-NUM-010`;
the test proving a case names it.

**Subprogram.** A COBOL program run with `CALL`, ending in `GOBACK`.

**SQLCA.** The record every SQL statement reports in: SQLCODE, SQLSTATE,
SQLERRMC, SQLERRD(3).

**`.sqb`.** The usual suffix of a COBOL program with EXEC SQL in it.
