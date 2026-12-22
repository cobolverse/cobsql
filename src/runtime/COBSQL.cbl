      *================================================================*
      * SPDX-License-Identifier: MIT                                   *
      * COBSQL -- runs the SQL of programs translated by cobsqlpp.     *
      * Component: runtime (project.yaml).                             *
      * Contract: specs/implemented/runtime/SPEC.md                    *
      *                                                                *
      * One statement is several CALLs, all with the same arguments:   *
      *   CALL "COBSQL" USING SQLCA descriptor data CSQL-WORK          *
      *   1. the statement   2. IN, for each value going in            *
      *   3. GO runs it      4. OUT, for each value coming out         *
      *   5. END, when there were OUTs                                 *
      * It knows no database: CSQLLITE and CSQLPG do.                  *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. COBSQL.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY CDRVREC.
       COPY SNUMREC.
       COPY SCODREC.
       01  WS-DRIVER                   PIC X(8)  VALUE SPACES.
           88  NOT-CONNECTED               VALUE SPACES.
           88  ON-SQLITE                   VALUE "CSQLLITE".
           88  ON-POSTGRES                 VALUE "CSQLPG".
       01  WS-IN-TRANSACTION           PIC X     VALUE "N".
           88  IN-TRANSACTION              VALUE "Y".
           88  NO-TRANSACTION              VALUE "N".
       01  WS-TRACE                    PIC X     VALUE "?".
           88  TRACE-UNKNOWN               VALUE "?".
           88  TRACE-ON                    VALUE "1".
      * The statement between its first CALL and its last.
       01  WS-OP                       PIC X(8).
       01  WS-NAME                     PIC X(62).
       01  WS-DYNAMIC                  PIC X.
       01  WS-HAS-ROW                  PIC X     VALUE "N".
           88  HAS-ROW                     VALUE "Y".
           88  NO-ROW                      VALUE "N".
      * Values going in, each followed by a NUL for the C libraries.
       01  WS-POOL                     PIC X(1000000).
       01  WS-POOL-USED                PIC S9(9) COMP-5.
       01  WS-VALUE-AT                 PIC S9(9) COMP-5.
       01  WS-LEN                      PIC S9(9) COMP-5.
       01  WS-I                        PIC S9(9) COMP-5.
       01  WS-J                        PIC S9(9) COMP-5.
       01  WS-N                        PIC S9(9) COMP-5.
       01  WS-QUOTE                    PIC X.
       01  WS-ED                       PIC Z(8)9.
       01  WS-CODE-ED                  PIC -(9)9.
       01  WS-ENV                      PIC X(1024).
       01  WS-ENV-NAME                 PIC X(80).
       01  WS-WORD                     PIC X(12).
       01  WS-SIMPLE                   PIC X(12).
      * Cursors that are open; CR-STATEMENT is CDRV-STATEMENT.
       01  WS-CURSOR-SERIAL            PIC S9(9) COMP-5 VALUE 0.
       01  WS-CURSORS.
           05  CR                      OCCURS 100 TIMES.
               10  CR-NAME             PIC X(62) VALUE SPACES.
               10  CR-HOLD             PIC X.
               10  CR-AT-END           PIC X.
               10  CR-ON-ROW           PIC X.
               10  CR-STATEMENT        PIC X(64).
       01  WS-C                        PIC S9(9) COMP-5.
       01  WS-FREE-SLOT                PIC S9(9) COMP-5.
      * PREPAREd statements: only the text is kept.
       01  WS-PREPARED.
           05  PR                      OCCURS 50 TIMES.
               10  PR-NAME             PIC X(62) VALUE SPACES.
               10  PR-LEN              PIC S9(9) COMP-5.
               10  PR-TEXT             PIC X(16000).
       01  WS-P                        PIC S9(9) COMP-5.
       LINKAGE SECTION.
       COPY SQLCA.
       COPY CSQLREC.
       01  LK-DATA                     PIC X(32000).
       COPY CSQLWRK.
       01  LK-VALUE                    PIC X(1000000).
       PROCEDURE DIVISION USING SQLCA CSQL-STMT LK-DATA CSQL-WORK.
       MAIN-LOGIC.
           EVALUATE CSQL-OP
               WHEN "IN"
                   IF SQLCODE = 0
                       PERFORM ADD-PARAMETER
                   END-IF
               WHEN "GO"
                   IF SQLCODE = 0
                       PERFORM RUN-STATEMENT
                   END-IF
                   PERFORM TRACE-STATEMENT
               WHEN "OUT"
                   PERFORM GET-COLUMN
               WHEN "END"
                   PERFORM END-ROW
               WHEN OTHER
                   PERFORM START-STATEMENT
           END-EVALUATE
           GOBACK.

      *----------------------------------------------------------------*
      * 1. The statement, and 2. its values                            *
      *----------------------------------------------------------------*
       START-STATEMENT.
           PERFORM RESET-SQLCA
           MOVE CSQL-OP TO WS-OP
           MOVE CSQL-NAME TO WS-NAME
           MOVE CSQL-DYNAMIC TO WS-DYNAMIC
           MOVE CSQL-HOLD TO CDRV-HOLD
           MOVE CSQL-UPDATABLE TO CDRV-UPDATABLE
           MOVE CSQL-LOCK TO CDRV-LOCK
           MOVE CSQL-LEN TO CDRV-SQL-LEN
           IF CSQL-LEN > 0
               MOVE CSQL-TEXT(1:CSQL-LEN) TO CDRV-SQL
           ELSE
               MOVE SPACES TO CDRV-SQL
           END-IF
           MOVE 0 TO CDRV-PARMS
           MOVE 0 TO WS-POOL-USED
           MOVE 0 TO CDRV-COLUMN
           SET NO-ROW TO TRUE.

       RESET-SQLCA.
           MOVE 0 TO SQLCODE
           MOVE 0 TO SQLERRML
           MOVE SPACES TO SQLERRMC
           MOVE SPACES TO SQLWARN
           MOVE "00000" TO SQLSTATE
           PERFORM VARYING WS-I FROM 1 BY 1 UNTIL WS-I > 6
               MOVE 0 TO SQLERRD(WS-I)
           END-PERFORM.

       ADD-PARAMETER.
           IF CDRV-PARMS >= 500
               MOVE "54000" TO CDRV-STATE
               MOVE "more than 500 values in one statement"
                   TO CDRV-MESSAGE
               PERFORM REPORT-ERROR
           ELSE
               ADD 1 TO CDRV-PARMS
               IF CSQL-VAR-INDICATOR = "Y" AND CSQL-IND < 0
                   SET CDRV-PARM-NULL(CDRV-PARMS) TO TRUE
                   SET CDRV-PARM-PTR(CDRV-PARMS) TO NULL
                   MOVE 0 TO CDRV-PARM-LEN(CDRV-PARMS)
               ELSE
                   PERFORM ADD-VALUE
               END-IF
           END-IF.

       ADD-VALUE.
           MOVE CSQL-VAR-TYPE TO CDRV-PARM-TYPE(CDRV-PARMS)
           IF CSQL-VAR-NUMBER AND CSQL-VAR-SCALE > 0
               SET CDRV-PARM-DECIMAL(CDRV-PARMS) TO TRUE
           END-IF
           EVALUATE TRUE
               WHEN CSQL-VAR-NUMBER
                   PERFORM FORMAT-PARAMETER
               WHEN CSQL-VAR-VARCHAR
                   MOVE CSQL-VLEN TO WS-LEN
                   IF WS-LEN < 0 OR WS-LEN > CSQL-VAR-SIZE
                       MOVE "22001" TO CDRV-STATE
                       STRING "bad length in :" CSQL-VAR-NAME
                           DELIMITED BY SIZE INTO CDRV-MESSAGE
                       PERFORM REPORT-ERROR
                       MOVE 0 TO WS-LEN
                   END-IF
      *        PIC X is padded with spaces that aren't part of the value.
               WHEN OTHER
                   PERFORM VARYING WS-LEN FROM CSQL-VAR-SIZE BY -1
                           UNTIL WS-LEN = 0
                               OR LK-DATA(WS-LEN:1) NOT = SPACE
                       CONTINUE
                   END-PERFORM
           END-EVALUATE
           IF WS-POOL-USED + WS-LEN + 1 > LENGTH OF WS-POOL
               MOVE "54000" TO CDRV-STATE
               MOVE "more than 1 MB of values in one statement"
                   TO CDRV-MESSAGE
               PERFORM REPORT-ERROR
           ELSE
               PERFORM STORE-VALUE
           END-IF.

       FORMAT-PARAMETER.
           MOVE "FORMAT" TO SNUM-OP
           MOVE CSQL-VAR-SCALE TO SNUM-SCALE
           MOVE LK-DATA(1:39) TO SNUM-VALUE
           CALL "SQLNUM" USING SNUM-REC
           MOVE SNUM-LEN TO WS-LEN.

       STORE-VALUE.
           COMPUTE WS-VALUE-AT = WS-POOL-USED + 1
           SET CDRV-PARM-PTR(CDRV-PARMS)
               TO ADDRESS OF WS-POOL(WS-VALUE-AT:1)
           MOVE WS-LEN TO CDRV-PARM-LEN(CDRV-PARMS)
           IF WS-LEN > 0
               IF CSQL-VAR-NUMBER
                   MOVE SNUM-TEXT(1:WS-LEN)
                       TO WS-POOL(WS-VALUE-AT:WS-LEN)
               ELSE
                   MOVE LK-DATA(1:WS-LEN)
                       TO WS-POOL(WS-VALUE-AT:WS-LEN)
               END-IF
           END-IF
           MOVE LOW-VALUE TO WS-POOL(WS-VALUE-AT + WS-LEN:1)
           COMPUTE WS-POOL-USED = WS-VALUE-AT + WS-LEN.

      *----------------------------------------------------------------*
      * 3. GO                                                          *
      *----------------------------------------------------------------*
       RUN-STATEMENT.
           EVALUATE WS-OP
               WHEN "CONNECT"
                   PERFORM CONNECT-DATABASE
               WHEN "DISCONN"
                   PERFORM DISCONNECT-DATABASE
               WHEN "PREPARE"
                   PERFORM PREPARE-STATEMENT
               WHEN "COMMIT"
                   MOVE "COMMIT" TO WS-SIMPLE
                   PERFORM END-TRANSACTION
               WHEN "ROLLBACK"
                   MOVE "ROLLBACK" TO WS-SIMPLE
                   PERFORM END-TRANSACTION
               WHEN "CLOSE"
                   PERFORM CLOSE-CURSOR
               WHEN "FETCH"
                   PERFORM FETCH-ROW
               WHEN OTHER
                   PERFORM NEED-TRANSACTION
                   IF SQLCODE = 0
                       PERFORM RUN-SQL
                   END-IF
           END-EVALUATE.

       RUN-SQL.
           EVALUATE WS-OP
               WHEN "SELECT"
                   PERFORM EXECUTE-SQL
                   PERFORM TAKE-FIRST-ROW
               WHEN "EXEC"
                   PERFORM EXECUTE-SQL
                   PERFORM COUNT-ROWS
               WHEN "EXECCUR"
                   PERFORM EXECUTE-AT-CURSOR
               WHEN "EXECIMM"
                   PERFORM TAKE-DYNAMIC-TEXT
                   PERFORM EXECUTE-SQL
                   PERFORM COUNT-ROWS
               WHEN "EXECUTE"
                   PERFORM FIND-PREPARED
                   IF SQLCODE = 0
                       PERFORM EXECUTE-SQL
                       PERFORM COUNT-ROWS
                   END-IF
               WHEN "OPEN"
                   PERFORM OPEN-CURSOR
               WHEN OTHER
                   MOVE "58000" TO CDRV-STATE
                   STRING "unknown operation " WS-OP
                       "; translate the program again"
                       DELIMITED BY SIZE INTO CDRV-MESSAGE
                   PERFORM REPORT-ERROR
           END-EVALUATE.

       EXECUTE-SQL.
           SET CDRV-HANDLE TO NULL
           MOVE 0 TO CDRV-CURSOR
           SET CDRV-RUN TO TRUE
           PERFORM CALL-DRIVER.

      * SELECT INTO: the row stays until END. No row is SQLCODE 100.
       TAKE-FIRST-ROW.
           EVALUATE TRUE
               WHEN CDRV-ROW
                   SET HAS-ROW TO TRUE
               WHEN CDRV-DONE
                   PERFORM REPORT-NOT-FOUND
                   PERFORM FREE-STATEMENT
           END-EVALUATE.

      * INSERT, UPDATE and DELETE say how many rows they changed, and
      * changing none is SQLCODE 100, as in DB2.
       COUNT-ROWS.
           IF NOT CDRV-ERROR
               MOVE SPACES TO WS-WORD
               UNSTRING CDRV-SQL(1:40) DELIMITED BY ALL SPACE OR "("
                   INTO WS-WORD
               INSPECT WS-WORD CONVERTING "abcdefghijklmnopqrstuvwxyz"
                   TO "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
               IF WS-WORD = "INSERT" OR "UPDATE" OR "DELETE" OR "MERGE"
                   IF CDRV-ROWS > 999999999
                       MOVE 999999999 TO SQLERRD(3)
                   ELSE
                       MOVE CDRV-ROWS TO SQLERRD(3)
                   END-IF
                   IF CDRV-ROWS = 0
                       PERFORM REPORT-NOT-FOUND
                   END-IF
               END-IF
               PERFORM FREE-STATEMENT
           END-IF.

       FREE-STATEMENT.
           SET CDRV-FREE TO TRUE
           PERFORM CALL-DRIVER.

      *----------------------------------------------------------------*
      * Cursors                                                        *
      *----------------------------------------------------------------*
       FIND-CURSOR.
           MOVE 0 TO WS-FREE-SLOT
           PERFORM VARYING WS-C FROM 1 BY 1
                   UNTIL WS-C > 100 OR CR-NAME(WS-C) = WS-NAME
               IF CR-NAME(WS-C) = SPACES AND WS-FREE-SLOT = 0
                   MOVE WS-C TO WS-FREE-SLOT
               END-IF
           END-PERFORM.

      * Leaves WS-C on the cursor, or reports SQLCODE -501.
       NEED-CURSOR.
           PERFORM FIND-CURSOR
           IF WS-C > 100
               MOVE "24501" TO CDRV-STATE
               STRING "cursor " FUNCTION TRIM(WS-NAME(33:))
                   " is not open"
                   DELIMITED BY SIZE INTO CDRV-MESSAGE
               PERFORM REPORT-ERROR
           END-IF.

       OPEN-CURSOR.
           PERFORM FIND-CURSOR
           IF WS-C <= 100
               MOVE "24502" TO CDRV-STATE
               STRING "cursor " FUNCTION TRIM(WS-NAME(33:))
                   " is already open"
                   DELIMITED BY SIZE INTO CDRV-MESSAGE
               PERFORM REPORT-ERROR
           ELSE
               IF WS-FREE-SLOT = 0
                   MOVE "54000" TO CDRV-STATE
                   MOVE "more than 100 open cursors" TO CDRV-MESSAGE
                   PERFORM REPORT-ERROR
               END-IF
           END-IF
           IF SQLCODE = 0 AND WS-DYNAMIC = "Y"
      *        The text is the name of the prepared statement.
               MOVE WS-NAME TO WS-ENV
               MOVE CDRV-SQL TO WS-NAME
               PERFORM FIND-PREPARED
               MOVE WS-ENV TO WS-NAME
           END-IF
           IF SQLCODE = 0
               ADD 1 TO WS-CURSOR-SERIAL
               MOVE WS-CURSOR-SERIAL TO CDRV-CURSOR
               SET CDRV-HANDLE TO NULL
               SET CDRV-OPEN TO TRUE
               PERFORM CALL-DRIVER
               IF NOT CDRV-ERROR
                   MOVE WS-FREE-SLOT TO WS-C
                   MOVE WS-NAME TO CR-NAME(WS-C)
                   MOVE CDRV-HOLD TO CR-HOLD(WS-C)
                   MOVE "N" TO CR-AT-END(WS-C)
                   MOVE "N" TO CR-ON-ROW(WS-C)
                   MOVE CDRV-STATEMENT TO CR-STATEMENT(WS-C)
               END-IF
           END-IF.

      * Once a cursor is at its end it stays there.
       FETCH-ROW.
           PERFORM NEED-CURSOR
           IF SQLCODE = 0
               IF CR-AT-END(WS-C) = "Y"
                   PERFORM REPORT-NOT-FOUND
               ELSE
                   MOVE CR-STATEMENT(WS-C) TO CDRV-STATEMENT
                   SET CDRV-FETCH TO TRUE
                   PERFORM CALL-DRIVER
                   MOVE CDRV-STATEMENT TO CR-STATEMENT(WS-C)
                   MOVE "N" TO CR-ON-ROW(WS-C)
                   EVALUATE TRUE
                       WHEN CDRV-ROW
                           SET HAS-ROW TO TRUE
                           MOVE "Y" TO CR-ON-ROW(WS-C)
                       WHEN CDRV-DONE
                           MOVE "Y" TO CR-AT-END(WS-C)
                           PERFORM REPORT-NOT-FOUND
                   END-EVALUATE
               END-IF
           END-IF.

       CLOSE-CURSOR.
           PERFORM NEED-CURSOR
           IF SQLCODE = 0
               PERFORM FORGET-CURSOR
           END-IF.

       FORGET-CURSOR.
           MOVE CR-STATEMENT(WS-C) TO CDRV-STATEMENT
           MOVE SPACES TO CR-NAME(WS-C)
           PERFORM FREE-STATEMENT.

      * UPDATE or DELETE ... WHERE CURRENT OF: the driver wrote how to
      * find the row into CDRV-MESSAGE when it fetched it.
       EXECUTE-AT-CURSOR.
           PERFORM NEED-CURSOR
           IF SQLCODE = 0 AND CR-ON-ROW(WS-C) NOT = "Y"
               MOVE "24504" TO CDRV-STATE
               STRING "cursor " FUNCTION TRIM(WS-NAME(33:))
                   " is not on a row"
                   DELIMITED BY SIZE INTO CDRV-MESSAGE
               PERFORM REPORT-ERROR
           END-IF
           IF SQLCODE = 0
               MOVE CR-STATEMENT(WS-C) TO CDRV-STATEMENT
               MOVE CDRV-CURSOR TO WS-ED
               IF ON-POSTGRES
                   STRING CDRV-SQL(1:CDRV-SQL-LEN)
                       " WHERE CURRENT OF csql_"
                       FUNCTION TRIM(WS-ED) DELIMITED BY SIZE
                       INTO CDRV-SQL
               ELSE
                   MOVE CDRV-AT TO WS-ED
                   PERFORM ADD-ROWID
               END-IF
               PERFORM MEASURE-SQL
               PERFORM EXECUTE-SQL
               PERFORM COUNT-ROWS
           END-IF.

      * On SQLite the row's rowid, column 0 of an updatable cursor, is
      * one more value.
       ADD-ROWID.
           MOVE 0 TO CDRV-COLUMN
           SET CDRV-GET TO TRUE
           PERFORM CALL-DRIVER
           ADD 1 TO CDRV-PARMS
           MOVE CDRV-PARMS TO WS-ED
           MOVE "N" TO CDRV-PARM-TYPE(CDRV-PARMS)
           COMPUTE WS-VALUE-AT = WS-POOL-USED + 1
           SET ADDRESS OF LK-VALUE TO CDRV-VALUE
           MOVE LK-VALUE(1:CDRV-VALUE-LEN)
               TO WS-POOL(WS-VALUE-AT:CDRV-VALUE-LEN)
           SET CDRV-PARM-PTR(CDRV-PARMS)
               TO ADDRESS OF WS-POOL(WS-VALUE-AT:1)
           MOVE CDRV-VALUE-LEN TO CDRV-PARM-LEN(CDRV-PARMS)
           STRING CDRV-SQL(1:CDRV-SQL-LEN) " WHERE rowid = $"
               FUNCTION TRIM(WS-ED) DELIMITED BY SIZE INTO CDRV-SQL.

       MEASURE-SQL.
           PERFORM VARYING CDRV-SQL-LEN FROM LENGTH OF CDRV-SQL BY -1
                   UNTIL CDRV-SQL-LEN = 0
                       OR CDRV-SQL(CDRV-SQL-LEN:1) NOT = SPACE
               CONTINUE
           END-PERFORM.

      *----------------------------------------------------------------*
      * Dynamic SQL                                                    *
      *----------------------------------------------------------------*
      * PREPARE and EXECUTE IMMEDIATE take a literal (already in
      * CDRV-SQL) or a host variable, which arrived as the only value.
       TAKE-DYNAMIC-TEXT.
           IF CDRV-PARMS = 1
               IF CDRV-PARM-LEN(1) > 32000
                   MOVE 32000 TO CDRV-PARM-LEN(1)
               END-IF
               MOVE SPACES TO CDRV-SQL
               IF CDRV-PARM-LEN(1) > 0
                   MOVE FUNCTION TRIM(WS-POOL(1:CDRV-PARM-LEN(1)))
                       TO CDRV-SQL
               END-IF
               PERFORM MEASURE-SQL
               MOVE 0 TO CDRV-PARMS
           END-IF.

       PREPARE-STATEMENT.
           PERFORM TAKE-DYNAMIC-TEXT
           PERFORM NUMBER-MARKERS
           PERFORM LOOK-UP-PREPARED
           IF WS-P > 50
               MOVE WS-NAME TO WS-ENV
               MOVE SPACES TO WS-NAME
               PERFORM LOOK-UP-PREPARED
               MOVE WS-ENV TO WS-NAME
           END-IF
           IF WS-P > 50 OR CDRV-SQL-LEN > 16000
               MOVE "54000" TO CDRV-STATE
               MOVE "more than 50 prepared statements, or one over 16 KB
      -            "" TO CDRV-MESSAGE
               PERFORM REPORT-ERROR
           ELSE
               MOVE WS-NAME TO PR-NAME(WS-P)
               MOVE CDRV-SQL-LEN TO PR-LEN(WS-P)
               MOVE CDRV-SQL TO PR-TEXT(WS-P)
           END-IF.

       LOOK-UP-PREPARED.
           PERFORM VARYING WS-P FROM 1 BY 1
                   UNTIL WS-P > 50 OR PR-NAME(WS-P) = WS-NAME
               CONTINUE
           END-PERFORM.

       FIND-PREPARED.
           PERFORM LOOK-UP-PREPARED
           IF WS-P > 50
               IF WS-OP = "OPEN"
                   MOVE "26501" TO CDRV-STATE
               ELSE
                   MOVE "07003" TO CDRV-STATE
               END-IF
               STRING "statement " FUNCTION TRIM(WS-NAME(33:))
                   " is not prepared"
                   DELIMITED BY SIZE INTO CDRV-MESSAGE
               PERFORM REPORT-ERROR
           ELSE
               MOVE PR-TEXT(WS-P) TO CDRV-SQL
               MOVE PR-LEN(WS-P) TO CDRV-SQL-LEN
           END-IF.

      * "?" markers become $1, $2... which both databases understand,
      * except inside quotes.
       NUMBER-MARKERS.
           MOVE CDRV-SQL TO WS-POOL(1:LENGTH OF CDRV-SQL)
           MOVE SPACES TO CDRV-SQL
           MOVE SPACE TO WS-QUOTE
           MOVE 0 TO WS-N
           MOVE 1 TO WS-J
           PERFORM VARYING WS-I FROM 1 BY 1
                   UNTIL WS-I > CDRV-SQL-LEN
                       OR WS-J > LENGTH OF CDRV-SQL - 5
               EVALUATE TRUE
                   WHEN WS-QUOTE NOT = SPACE
                       IF WS-POOL(WS-I:1) = WS-QUOTE
                           MOVE SPACE TO WS-QUOTE
                       END-IF
                   WHEN WS-POOL(WS-I:1) = "'" OR WS-POOL(WS-I:1) = QUOTE
                       MOVE WS-POOL(WS-I:1) TO WS-QUOTE
               END-EVALUATE
               IF WS-POOL(WS-I:1) = "?" AND WS-QUOTE = SPACE
                   ADD 1 TO WS-N
                   MOVE WS-N TO WS-ED
                   STRING "$" FUNCTION TRIM(WS-ED) DELIMITED BY SIZE
                       INTO CDRV-SQL WITH POINTER WS-J
               ELSE
                   MOVE WS-POOL(WS-I:1) TO CDRV-SQL(WS-J:1)
                   ADD 1 TO WS-J
               END-IF
           END-PERFORM
           COMPUTE CDRV-SQL-LEN = WS-J - 1.

      *----------------------------------------------------------------*
      * Connections and transactions                                   *
      *----------------------------------------------------------------*
       CONNECT-DATABASE.
           IF NOT NOT-CONNECTED
               PERFORM DISCONNECT-DATABASE
           END-IF
           IF SQLCODE = 0
               PERFORM TAKE-TARGET
               PERFORM OPEN-CONNECTION
           END-IF.

      * CONNECT TO target USER name USING password: the target is the
      * text or the first value; the values after it are the others.
       TAKE-TARGET.
           MOVE SPACES TO CDRV-TARGET
           MOVE LOW-VALUES TO CDRV-USER
           MOVE LOW-VALUES TO CDRV-PASSWORD
           MOVE 0 TO WS-N
           IF CDRV-SQL-LEN > 0
               MOVE CDRV-SQL(1:CDRV-SQL-LEN) TO CDRV-TARGET
           ELSE
               IF CDRV-PARMS > 0
                   ADD 1 TO WS-N
                   PERFORM TAKE-CONNECT-VALUE
                   MOVE WS-ENV TO CDRV-TARGET
               END-IF
           END-IF
           IF CDRV-PARMS > WS-N
               ADD 1 TO WS-N
               PERFORM TAKE-CONNECT-VALUE
               STRING FUNCTION TRIM(WS-ENV) LOW-VALUE
                   DELIMITED BY SIZE INTO CDRV-USER
           END-IF
           IF CDRV-PARMS > WS-N
               ADD 1 TO WS-N
               PERFORM TAKE-CONNECT-VALUE
               STRING FUNCTION TRIM(WS-ENV) LOW-VALUE
                   DELIMITED BY SIZE INTO CDRV-PASSWORD
           END-IF.

       TAKE-CONNECT-VALUE.
           MOVE SPACES TO WS-ENV
           IF CDRV-PARM-LEN(WS-N) > 0
               SET ADDRESS OF LK-VALUE TO CDRV-PARM-PTR(WS-N)
               MOVE LK-VALUE(1:CDRV-PARM-LEN(WS-N)) TO WS-ENV
           END-IF.

      * CDRV-TARGET is one of
      *   sqlite:file            the file (":memory:" for none)
      *   postgres://...         or postgresql://, or "host=... dbname="
      *   a path                 with a "/" or a ".", a SQLite file
      *   NAME                   whatever $COBSQL_DB_NAME says
      *   nothing                whatever $COBSQL_DB says
       OPEN-CONNECTION.
           PERFORM RESOLVE-NAME
           IF SQLCODE = 0
               PERFORM CHOOSE-DRIVER
               STRING FUNCTION TRIM(CDRV-TARGET) LOW-VALUE
                   DELIMITED BY SIZE INTO WS-ENV
               MOVE WS-ENV TO CDRV-TARGET
               SET NO-TRANSACTION TO TRUE
               SET CDRV-CONNECT TO TRUE
               PERFORM CALL-DRIVER
               IF CDRV-ERROR
                   SET NOT-CONNECTED TO TRUE
               END-IF
           END-IF.

       RESOLVE-NAME.
           MOVE 0 TO WS-I
           INSPECT CDRV-TARGET TALLYING WS-I FOR
               ALL ":" ALL "/" ALL "." ALL "="
           IF WS-I = 0
               MOVE SPACES TO WS-ENV-NAME
               IF CDRV-TARGET = SPACES OR "DEFAULT"
                   MOVE "COBSQL_DB" TO WS-ENV-NAME
               ELSE
                   STRING "COBSQL_DB_"
                       FUNCTION UPPER-CASE(CDRV-TARGET(1:60))
                       DELIMITED BY SIZE INTO WS-ENV-NAME
               END-IF
               MOVE SPACES TO CDRV-TARGET
               ACCEPT CDRV-TARGET FROM ENVIRONMENT WS-ENV-NAME
                   ON EXCEPTION
                       MOVE SPACES TO CDRV-TARGET
               END-ACCEPT
               IF CDRV-TARGET = SPACES
                   IF WS-ENV-NAME = "COBSQL_DB"
                       MOVE "08003" TO CDRV-STATE
                   ELSE
                       MOVE "42705" TO CDRV-STATE
                   END-IF
                   STRING "no database: set " DELIMITED BY SIZE
                       WS-ENV-NAME DELIMITED BY SPACE
                       INTO CDRV-MESSAGE
                   PERFORM REPORT-ERROR
               END-IF
           END-IF.

       CHOOSE-DRIVER.
           MOVE 0 TO WS-I
           INSPECT CDRV-TARGET TALLYING WS-I FOR
               ALL "host=" ALL "dbname=" ALL "service="
           EVALUATE TRUE
               WHEN CDRV-TARGET(1:7) = "sqlite:"
                   SET ON-SQLITE TO TRUE
                   MOVE CDRV-TARGET(8:) TO WS-ENV
                   MOVE WS-ENV TO CDRV-TARGET
               WHEN CDRV-TARGET(1:11) = "postgres://"
                   SET ON-POSTGRES TO TRUE
               WHEN CDRV-TARGET(1:13) = "postgresql://"
                   SET ON-POSTGRES TO TRUE
               WHEN WS-I > 0
                   SET ON-POSTGRES TO TRUE
               WHEN OTHER
                   SET ON-SQLITE TO TRUE
           END-EVALUATE.

      * Work that wasn't committed is rolled back.
       DISCONNECT-DATABASE.
           IF NOT-CONNECTED
               MOVE "08003" TO CDRV-STATE
               MOVE "not connected" TO CDRV-MESSAGE
               PERFORM REPORT-ERROR
           ELSE
               MOVE "ROLLBACK" TO WS-SIMPLE
               PERFORM END-TRANSACTION
               SET CDRV-DISCONNECT TO TRUE
               PERFORM CALL-DRIVER
               SET NOT-CONNECTED TO TRUE
           END-IF.

      * Every statement runs in a transaction, which starts by itself,
      * and a program that never CONNECTs uses $COBSQL_DB: on the
      * mainframe, both are the JCL's business and not the program's.
       NEED-TRANSACTION.
           IF NOT-CONNECTED
               MOVE CDRV-SQL TO WS-POOL(900001:LENGTH OF CDRV-SQL)
               MOVE SPACES TO CDRV-TARGET
               MOVE LOW-VALUES TO CDRV-USER
               MOVE LOW-VALUES TO CDRV-PASSWORD
               PERFORM OPEN-CONNECTION
               MOVE WS-POOL(900001:LENGTH OF CDRV-SQL) TO CDRV-SQL
           END-IF
           IF SQLCODE = 0 AND NO-TRANSACTION
               MOVE "BEGIN" TO WS-SIMPLE
               PERFORM RUN-SIMPLE
               IF NOT CDRV-ERROR
                   SET IN-TRANSACTION TO TRUE
               END-IF
           END-IF.

      * RUN-SIMPLE leaves CDRV-SQL alone: the text is CDRV-MESSAGE.
       RUN-SIMPLE.
           MOVE WS-SIMPLE TO CDRV-MESSAGE
           SET CDRV-SIMPLE TO TRUE
           PERFORM CALL-DRIVER
           MOVE SPACES TO CDRV-MESSAGE.

      * COMMIT closes every cursor not declared WITH HOLD, ROLLBACK
      * closes them all.
       END-TRANSACTION.
           PERFORM VARYING WS-C FROM 1 BY 1 UNTIL WS-C > 100
               IF CR-NAME(WS-C) NOT = SPACES
                       AND (CR-HOLD(WS-C) NOT = "Y"
                           OR WS-SIMPLE = "ROLLBACK")
                   PERFORM FORGET-CURSOR
               END-IF
           END-PERFORM
           IF IN-TRANSACTION
               PERFORM RUN-SIMPLE
      *        SQLite keeps the transaction when COMMIT fails, so the
      *        program can try again; Postgres has rolled it back.
               IF NOT CDRV-ERROR OR ON-POSTGRES
                   SET NO-TRANSACTION TO TRUE
               END-IF
           END-IF.

      *----------------------------------------------------------------*
      * 4. OUT, and 5. END                                             *
      *----------------------------------------------------------------*
       GET-COLUMN.
           MOVE "N" TO CSQL-SET
           MOVE 0 TO CSQL-IND
           IF HAS-ROW
               ADD 1 TO CDRV-COLUMN
               IF CDRV-COLUMN > CDRV-COLUMNS
                   MOVE "07001" TO CDRV-STATE
                   STRING "no column for :" CSQL-VAR-NAME
                       DELIMITED BY SIZE INTO CDRV-MESSAGE
                   PERFORM REPORT-ERROR
               ELSE
                   SET CDRV-GET TO TRUE
                   PERFORM CALL-DRIVER
                   IF NOT CDRV-ERROR
                       PERFORM RETURN-COLUMN
                   END-IF
               END-IF
           END-IF.

       RETURN-COLUMN.
           EVALUATE TRUE
               WHEN CDRV-VALUE-NULL = "Y"
                   MOVE "0" TO CSQL-SET
                   MOVE -1 TO CSQL-IND
                   IF CSQL-VAR-INDICATOR NOT = "Y"
                       MOVE "22002" TO CDRV-STATE
                       STRING "NULL for :" DELIMITED BY SIZE
                           CSQL-VAR-NAME DELIMITED BY SPACE
                           ", which has no indicator"
                           DELIMITED BY SIZE INTO CDRV-MESSAGE
                       PERFORM REPORT-ERROR
                   END-IF
               WHEN CSQL-VAR-NUMBER
                   PERFORM RETURN-NUMBER
               WHEN OTHER
                   PERFORM RETURN-CHARACTERS
           END-EVALUATE.

       RETURN-CHARACTERS.
           SET ADDRESS OF LK-VALUE TO CDRV-VALUE
           MOVE CDRV-VALUE-LEN TO WS-LEN
           IF WS-LEN > CSQL-VAR-SIZE
               MOVE CSQL-VAR-SIZE TO WS-LEN
               MOVE "W" TO SQLWARN0
               MOVE "W" TO SQLWARN1
               IF SQLCODE = 0
                   MOVE "01004" TO SQLSTATE
               END-IF
      *        The indicator gets the length before it was cut; an
      *        S9(4) COMP item holds no more than 9999.
               IF CDRV-VALUE-LEN > 9999
                   MOVE 9999 TO CSQL-IND
               ELSE
                   MOVE CDRV-VALUE-LEN TO CSQL-IND
               END-IF
           END-IF
           IF CSQL-VAR-CHAR
               MOVE SPACES TO LK-DATA(1:CSQL-VAR-SIZE)
           END-IF
           IF WS-LEN > 0
               MOVE LK-VALUE(1:WS-LEN) TO LK-DATA(1:WS-LEN)
           END-IF
           MOVE WS-LEN TO CSQL-VLEN
           MOVE "Y" TO CSQL-SET.

       RETURN-NUMBER.
           SET ADDRESS OF LK-VALUE TO CDRV-VALUE
           MOVE "PARSE" TO SNUM-OP
           MOVE CSQL-VAR-SIZE TO SNUM-DIGITS
           MOVE CSQL-VAR-SCALE TO SNUM-SCALE
           MOVE CSQL-VAR-SIGNED TO SNUM-SIGNED
           MOVE CSQL-VAR-BYTES TO SNUM-BYTES
           MOVE CDRV-VALUE-FLOAT TO SNUM-APPROX
           MOVE CDRV-VALUE-LEN TO WS-LEN
           IF WS-LEN > 200
               MOVE 200 TO WS-LEN
           END-IF
           MOVE WS-LEN TO SNUM-LEN
           MOVE SPACES TO SNUM-TEXT
           IF WS-LEN > 0
               MOVE LK-VALUE(1:WS-LEN) TO SNUM-TEXT
           END-IF
           CALL "SQLNUM" USING SNUM-REC
           EVALUATE TRUE
               WHEN SNUM-OK
                   MOVE SNUM-VALUE TO LK-DATA(1:39)
                   MOVE "Y" TO CSQL-SET
               WHEN SNUM-OVERFLOW
                   MOVE "22003" TO CDRV-STATE
                   STRING SNUM-TEXT(1:30) DELIMITED BY SPACE
                       " does not fit in :" DELIMITED BY SIZE
                       CSQL-VAR-NAME DELIMITED BY SPACE
                       INTO CDRV-MESSAGE
                   PERFORM REPORT-ERROR
                   IF SQLCODE = -406
                       MOVE -304 TO SQLCODE
                   END-IF
               WHEN OTHER
                   MOVE "42806" TO CDRV-STATE
                   STRING "not a number for :" DELIMITED BY SIZE
                       CSQL-VAR-NAME DELIMITED BY SPACE
                       ": " SNUM-TEXT(1:20)
                       DELIMITED BY SIZE INTO CDRV-MESSAGE
                   PERFORM REPORT-ERROR
           END-EVALUATE.

      * SELECT INTO must find one row; a second one is SQLCODE -811.
       END-ROW.
           IF HAS-ROW
               IF WS-OP = "SELECT"
                   SET CDRV-NEXT TO TRUE
                   PERFORM CALL-DRIVER
                   IF CDRV-ROW AND SQLCODE = 0
                       MOVE "21000" TO CDRV-STATE
                       MOVE "SELECT INTO found more than one row"
                           TO CDRV-MESSAGE
                       PERFORM REPORT-ERROR
                   END-IF
                   PERFORM FREE-STATEMENT
               END-IF
               IF SQLCODE = 0
                   MOVE 1 TO SQLERRD(3)
               END-IF
               SET NO-ROW TO TRUE
               IF SQLCODE NOT = 0
                   PERFORM TRACE-RESULT
               END-IF
           END-IF.

      *----------------------------------------------------------------*
      * The driver, and reporting                                      *
      *----------------------------------------------------------------*
       CALL-DRIVER.
           SET CDRV-DONE TO TRUE
           CALL WS-DRIVER USING CDRV-REC
               ON EXCEPTION
                   SET CDRV-ERROR TO TRUE
                   MOVE "58000" TO CDRV-STATE
                   STRING "this program was linked without " WS-DRIVER
                       DELIMITED BY SIZE INTO CDRV-MESSAGE
           END-CALL
           IF CDRV-ERROR
               PERFORM REPORT-ERROR
           END-IF.

       REPORT-NOT-FOUND.
           MOVE 100 TO SQLCODE
           MOVE "02000" TO SQLSTATE.

      * The first error of a statement is the one that is reported.
       REPORT-ERROR.
           IF SQLCODE = 0
               MOVE CDRV-STATE TO SCOD-STATE
               CALL "SQLCOD" USING SCOD-REC
               MOVE SCOD-CODE TO SQLCODE
               MOVE CDRV-STATE TO SQLSTATE
               MOVE CDRV-MESSAGE TO SQLERRMC
               PERFORM VARYING SQLERRML FROM 70 BY -1
                       UNTIL SQLERRML = 0
                           OR SQLERRMC(SQLERRML:1) NOT = SPACE
                   CONTINUE
               END-PERFORM
               IF SQLCODE = -911
                   PERFORM ABANDON-TRANSACTION
               END-IF
           END-IF
           MOVE SPACES TO CDRV-MESSAGE.

      * -911 means a deadlock, and that the work is already undone.
       ABANDON-TRANSACTION.
           MOVE "ROLLBACK" TO CDRV-MESSAGE
           SET CDRV-SIMPLE TO TRUE
           CALL WS-DRIVER USING CDRV-REC
           SET NO-TRANSACTION TO TRUE
           MOVE SPACES TO WS-CURSORS
           SET CDRV-ERROR TO TRUE.

      * COBSQL_TRACE=1 writes every statement and its SQLCODE to
      * stderr; never the values, which may be private.
       TRACE-STATEMENT.
           IF TRACE-UNKNOWN
               ACCEPT WS-TRACE FROM ENVIRONMENT "COBSQL_TRACE"
                   ON EXCEPTION
                       MOVE "0" TO WS-TRACE
               END-ACCEPT
           END-IF
           IF TRACE-ON
               IF CDRV-SQL-LEN > 0 AND WS-OP NOT = "CONNECT"
                   DISPLAY "cobsql: " WS-OP CDRV-SQL(1:CDRV-SQL-LEN)
                       UPON SYSERR
               ELSE
                   DISPLAY "cobsql: " WS-OP " "
                       FUNCTION TRIM(WS-NAME(33:))
                       UPON SYSERR
               END-IF
           END-IF
           PERFORM TRACE-RESULT.

       TRACE-RESULT.
           IF TRACE-ON
               MOVE SQLCODE TO WS-CODE-ED
               DISPLAY "cobsql:   SQLCODE " FUNCTION TRIM(WS-CODE-ED)
                   " " FUNCTION TRIM(SQLERRMC) UPON SYSERR
           END-IF.
