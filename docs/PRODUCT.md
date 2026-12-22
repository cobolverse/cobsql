# Product

## What cobsql is for

COBOL programs reach databases with EXEC SQL, which needs a preprocessor, and
the usual ones come with a database that costs money. cobsql gives GnuCOBOL
one for the two databases everybody can have: SQLite, which is a file, and
PostgreSQL. A program is written once and picks its database when it runs.

Who it's for: people learning embedded SQL without a mainframe; people moving
DB2 programs, whose SQLCODE tests go on working; and anyone writing COBOL who
needs a table.

## How the repository is run

cobsql was made from `cobolverse/cob_template`, and keeps its three goals:

1. **Easy for an agent to understand.** Facts live in `project.yaml` and are
   checked against the code, so they can't drift. `AGENTS.md` is the
   onboarding; skills are the procedures.
2. **Hard for an agent to break.** Architecture rules, protected paths,
   warnings-as-errors, pinned actions and the ruleset on `main` are enforced
   by tools, not by asking nicely.
3. **Straightforward to prove a change correct.** One command (`make validate`)
   runs what CI runs. Tests trace to spec cases, mutation testing shows the
   tests would catch wrong code, and every agent writes a run report.

## Out of scope

Being DB2: no SQLDA, packages, plans or stored procedure calls with result
sets. Other databases, until somebody needs one (a driver is one program,
`src/copy/CDRVREC.cpy` is all it has to answer). ODBC.
