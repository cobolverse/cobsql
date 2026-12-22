      *================================================================*
      * SPDX-License-Identifier: MIT                                   *
      * CSQLPG -- the PostgreSQL driver: CDRV-REC to libpq's C API.    *
      * Component: runtime (project.yaml).                             *
      * Contract: specs/implemented/runtime/SPEC.md ("Drivers")        *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. CSQLPG.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-STATUS                   BINARY-LONG.
           88  PG-COMMAND-OK               VALUE 1.
           88  PG-TUPLES-OK                VALUE 2.
       01  WS-RESULT                   USAGE POINTER.
       01  WS-TEXT-PTR                 USAGE POINTER.
       01  WS-N                        BINARY-LONG.
       01  WS-I                        BINARY-LONG.
       01  WS-ROW                      BINARY-LONG.
       01  WS-COL                      BINARY-LONG.
       01  WS-TYPE                     BINARY-LONG.
       01  WS-CHAR                     PIC X.
       01  WS-TEXT                     PIC X(80).
       01  WS-WORD                     PIC X(10).
       01  WS-ED                       PIC Z(8)9.
       01  WS-SQL                      PIC X(35000).
      * PQconnectdbParams takes arrays of names and of values.
       01  WS-KEYWORDS.
           05  WS-KEYWORD              USAGE POINTER OCCURS 5 TIMES.
       01  WS-SETTINGS.
           05  WS-SETTING              USAGE POINTER OCCURS 5 TIMES.
       01  WS-KW-DBNAME                PIC X(7)  VALUE Z"dbname".
       01  WS-KW-USER                  PIC X(5)  VALUE Z"user".
       01  WS-KW-PASSWORD              PIC X(9)  VALUE Z"password".
       01  WS-KW-APP                   PIC X(26) VALUE
           Z"fallback_application_name".
       01  WS-APP                      PIC X(7)  VALUE Z"cobsql".
       01  WS-VALUES.
           05  WS-VALUE                USAGE POINTER OCCURS 500 TIMES.
      * Postgres guesses the type of a value from what is around it: in
      * "1 + $1", an integer. A number with decimals says it's numeric.
       78  NUMERIC-OID                 VALUE 1700.
       01  WS-OIDS.
           05  WS-OID                  PIC S9(9) COMP-5 OCCURS 500.
      * A failed statement aborts a whole Postgres transaction. DB2 and
      * SQLite undo only the statement, and programs count on it (an
      * INSERT, and UPDATE if that was -803), so each one gets a savepoint.
       01  WS-SAVEPOINT                PIC X     VALUE "N".
           88  SAVEPOINT-SET               VALUE "Y".
           88  NO-SAVEPOINT                VALUE "N".
       LINKAGE SECTION.
       COPY CDRVREC.
       01  LK-TEXT                     PIC X(200).
       PROCEDURE DIVISION USING CDRV-REC.
       MAIN-LOGIC.
           EVALUATE TRUE
               WHEN CDRV-FETCH      PERFORM FETCH-CURSOR
               WHEN CDRV-NEXT       PERFORM NEXT-ROW
               WHEN CDRV-GET        PERFORM GET-VALUE
               WHEN CDRV-RUN        PERFORM RUN-STATEMENT
               WHEN CDRV-OPEN       PERFORM OPEN-CURSOR
               WHEN CDRV-FREE       PERFORM FREE-STATEMENT
               WHEN CDRV-SIMPLE     PERFORM RUN-SIMPLE
               WHEN CDRV-CONNECT    PERFORM CONNECT-SERVER
               WHEN CDRV-DISCONNECT PERFORM DISCONNECT-SERVER
           END-EVALUATE
           GOBACK.

      *----------------------------------------------------------------*
      * The connection                                                 *
      *----------------------------------------------------------------*
       CONNECT-SERVER.
           SET WS-KEYWORD(1) TO ADDRESS OF WS-KW-DBNAME
           SET WS-SETTING(1) TO ADDRESS OF CDRV-TARGET
           SET WS-KEYWORD(2) TO ADDRESS OF WS-KW-APP
           SET WS-SETTING(2) TO ADDRESS OF WS-APP
           MOVE 2 TO WS-I
           IF CDRV-USER(1:1) NOT = LOW-VALUE
               ADD 1 TO WS-I
               SET WS-KEYWORD(WS-I) TO ADDRESS OF WS-KW-USER
               SET WS-SETTING(WS-I) TO ADDRESS OF CDRV-USER
           END-IF
           IF CDRV-PASSWORD(1:1) NOT = LOW-VALUE
               ADD 1 TO WS-I
               SET WS-KEYWORD(WS-I) TO ADDRESS OF WS-KW-PASSWORD
               SET WS-SETTING(WS-I) TO ADDRESS OF CDRV-PASSWORD
           END-IF
           ADD 1 TO WS-I
           SET WS-KEYWORD(WS-I) TO NULL
           SET WS-SETTING(WS-I) TO NULL
           CALL STATIC "PQconnectdbParams" USING
               BY REFERENCE WS-KEYWORDS WS-SETTINGS BY VALUE 1
               RETURNING CDRV-DB
           SET NO-SAVEPOINT TO TRUE
           CALL STATIC "PQstatus" USING BY VALUE CDRV-DB
               RETURNING WS-STATUS
           IF WS-STATUS NOT = 0
               PERFORM REPORT-CONNECTION
               CALL STATIC "PQfinish" USING BY VALUE CDRV-DB
                   RETURNING OMITTED
           ELSE
      *        Notices would go to stderr, over the program's output.
               MOVE "SET client_min_messages = warning" TO WS-TEXT
               PERFORM RUN-TEXT
           END-IF.

       DISCONNECT-SERVER.
           CALL STATIC "PQfinish" USING BY VALUE CDRV-DB
               RETURNING OMITTED.

      * BEGIN, COMMIT, ROLLBACK. COMMIT of a transaction that failed
      * "works" and rolls back, so the savepoints matter here too.
       RUN-SIMPLE.
           MOVE CDRV-MESSAGE TO WS-TEXT
           SET NO-SAVEPOINT TO TRUE
           PERFORM RUN-TEXT.

       RUN-TEXT.
           STRING FUNCTION TRIM(WS-TEXT) LOW-VALUE
               DELIMITED BY SIZE INTO WS-SQL
           CALL STATIC "PQexec" USING BY VALUE CDRV-DB
               BY REFERENCE WS-SQL RETURNING WS-RESULT
           PERFORM CHECK-RESULT
           PERFORM CLEAR-RESULT.

      *----------------------------------------------------------------*
      * Statements                                                     *
      *----------------------------------------------------------------*
       RUN-STATEMENT.
           MOVE FUNCTION UPPER-CASE(CDRV-SQL(1:10)) TO WS-WORD
           IF WS-WORD(1:9) = "SAVEPOINT" OR WS-WORD(1:8) = "ROLLBACK"
                   OR WS-WORD(1:7) = "RELEASE"
      *        The program's own savepoints must not be inside ours.
               PERFORM RELEASE-SAVEPOINT
           ELSE
               PERFORM SET-SAVEPOINT
           END-IF
           IF NOT CDRV-ERROR
               STRING CDRV-SQL(1:CDRV-SQL-LEN) LOW-VALUE
                   DELIMITED BY SIZE INTO WS-SQL
               PERFORM EXECUTE-SQL
           END-IF
           IF NOT CDRV-ERROR
               PERFORM READ-COUNTS
               MOVE -1 TO CDRV-AT
               PERFORM NEXT-ROW
           END-IF.

      * CDRV-HANDLE is the result; CDRV-AT the row in it, from 0.
       NEXT-ROW.
           ADD 1 TO CDRV-AT
           IF CDRV-AT < CDRV-HAVE
               SET CDRV-ROW TO TRUE
           ELSE
               SET CDRV-DONE TO TRUE
           END-IF.

       SET-SAVEPOINT.
           IF SAVEPOINT-SET
               MOVE "RELEASE SAVEPOINT csql; SAVEPOINT csql" TO WS-TEXT
           ELSE
               MOVE "SAVEPOINT csql" TO WS-TEXT
           END-IF
           PERFORM RUN-TEXT
           IF NOT CDRV-ERROR
               SET SAVEPOINT-SET TO TRUE
           END-IF.

       RELEASE-SAVEPOINT.
           IF SAVEPOINT-SET
               MOVE "RELEASE SAVEPOINT csql" TO WS-TEXT
               PERFORM RUN-TEXT
               SET NO-SAVEPOINT TO TRUE
           END-IF.

       EXECUTE-SQL.
           PERFORM VARYING WS-I FROM 1 BY 1 UNTIL WS-I > CDRV-PARMS
               SET WS-VALUE(WS-I) TO CDRV-PARM-PTR(WS-I)
               MOVE 0 TO WS-OID(WS-I)
               IF CDRV-PARM-DECIMAL(WS-I)
                   MOVE NUMERIC-OID TO WS-OID(WS-I)
               END-IF
           END-PERFORM
           MOVE CDRV-PARMS TO WS-N
           CALL STATIC "PQexecParams" USING BY VALUE CDRV-DB
               BY REFERENCE WS-SQL BY VALUE WS-N
               BY REFERENCE WS-OIDS WS-VALUES OMITTED OMITTED
               BY VALUE 0 RETURNING WS-RESULT
           PERFORM CHECK-RESULT
           IF CDRV-ERROR
               PERFORM CLEAR-RESULT
               PERFORM UNDO-STATEMENT
           ELSE
               SET CDRV-HANDLE TO WS-RESULT
           END-IF.

      * Keeps the error of the statement, not of the undoing.
       UNDO-STATEMENT.
           IF SAVEPOINT-SET
               STRING "ROLLBACK TO SAVEPOINT csql" LOW-VALUE
                   DELIMITED BY SIZE INTO WS-SQL
               CALL STATIC "PQexec" USING BY VALUE CDRV-DB
                   BY REFERENCE WS-SQL RETURNING WS-RESULT
               PERFORM CLEAR-RESULT
           END-IF.

       READ-COUNTS.
           CALL STATIC "PQntuples" USING BY VALUE CDRV-HANDLE
               RETURNING CDRV-HAVE
           CALL STATIC "PQnfields" USING BY VALUE CDRV-HANDLE
               RETURNING CDRV-COLUMNS
           CALL STATIC "PQcmdTuples" USING BY VALUE CDRV-HANDLE
               RETURNING WS-TEXT-PTR
           SET ADDRESS OF LK-TEXT TO WS-TEXT-PTR
           MOVE 0 TO CDRV-ROWS
           PERFORM VARYING WS-I FROM 1 BY 1
                   UNTIL WS-I > 18 OR LK-TEXT(WS-I:1) IS NOT NUMERIC
               COMPUTE CDRV-ROWS = CDRV-ROWS * 10
                   + FUNCTION NUMVAL(LK-TEXT(WS-I:1))
           END-PERFORM.

      *----------------------------------------------------------------*
      * Cursors are the server's; FETCH takes 100 rows at a time,      *
      * except when WHERE CURRENT OF needs the server on our row.      *
      *----------------------------------------------------------------*
       OPEN-CURSOR.
           PERFORM SET-SAVEPOINT
           IF NOT CDRV-ERROR
               MOVE CDRV-CURSOR TO WS-ED
               MOVE 1 TO WS-I
               STRING "DECLARE csql_" FUNCTION TRIM(WS-ED)
                   " NO SCROLL CURSOR "
                   DELIMITED BY SIZE INTO WS-SQL WITH POINTER WS-I
               IF CDRV-HOLD = "Y"
                   STRING "WITH HOLD " DELIMITED BY SIZE
                       INTO WS-SQL WITH POINTER WS-I
               END-IF
               STRING "FOR " CDRV-SQL(1:CDRV-SQL-LEN)
                   DELIMITED BY SIZE INTO WS-SQL WITH POINTER WS-I
               IF CDRV-LOCK = "Y"
                   STRING " FOR UPDATE" DELIMITED BY SIZE
                       INTO WS-SQL WITH POINTER WS-I
               END-IF
               MOVE LOW-VALUE TO WS-SQL(WS-I:1)
               PERFORM EXECUTE-SQL
               IF NOT CDRV-ERROR
                   PERFORM CLEAR-RESULT
                   SET CDRV-HANDLE TO NULL
                   MOVE 0 TO CDRV-AT
                   MOVE 0 TO CDRV-HAVE
                   SET CDRV-DONE TO TRUE
               END-IF
           END-IF.

       FETCH-CURSOR.
           PERFORM NEXT-ROW
           IF CDRV-DONE
               IF CDRV-HANDLE NOT = NULL
                   SET WS-RESULT TO CDRV-HANDLE
                   PERFORM CLEAR-RESULT
                   SET CDRV-HANDLE TO NULL
                   MOVE 0 TO CDRV-HAVE
               END-IF
               PERFORM FETCH-BATCH
           END-IF
           IF CDRV-ROW
               CALL STATIC "PQnfields" USING BY VALUE CDRV-HANDLE
                   RETURNING CDRV-COLUMNS
           END-IF.

       FETCH-BATCH.
      *    A WITH HOLD cursor may be read outside a transaction, where
      *    there are no savepoints.
           CALL STATIC "PQtransactionStatus" USING BY VALUE CDRV-DB
               RETURNING WS-STATUS
           IF WS-STATUS = 2
               PERFORM SET-SAVEPOINT
           END-IF
           IF NOT CDRV-ERROR
               MOVE CDRV-CURSOR TO WS-ED
               IF CDRV-UPDATABLE = "Y"
                   STRING "FETCH 1 FROM csql_" FUNCTION TRIM(WS-ED)
                       LOW-VALUE DELIMITED BY SIZE INTO WS-SQL
               ELSE
                   STRING "FETCH 100 FROM csql_" FUNCTION TRIM(WS-ED)
                       LOW-VALUE DELIMITED BY SIZE INTO WS-SQL
               END-IF
               MOVE 0 TO CDRV-PARMS
               PERFORM EXECUTE-SQL
           END-IF
           IF NOT CDRV-ERROR
               PERFORM READ-COUNTS
               MOVE -1 TO CDRV-AT
               PERFORM NEXT-ROW
           END-IF.

       GET-VALUE.
           COMPUTE WS-COL = CDRV-COLUMN - 1
           MOVE CDRV-AT TO WS-ROW
           CALL STATIC "PQgetisnull" USING BY VALUE CDRV-HANDLE
               BY VALUE WS-ROW BY VALUE WS-COL RETURNING WS-N
           IF WS-N = 1
               MOVE "Y" TO CDRV-VALUE-NULL
           ELSE
               MOVE "N" TO CDRV-VALUE-NULL
           END-IF
           CALL STATIC "PQftype" USING BY VALUE CDRV-HANDLE
               BY VALUE WS-COL RETURNING WS-TYPE
      *    700 and 701 are real and double precision.
           IF WS-TYPE = 700 OR WS-TYPE = 701
               MOVE "Y" TO CDRV-VALUE-FLOAT
           ELSE
               MOVE "N" TO CDRV-VALUE-FLOAT
           END-IF
           CALL STATIC "PQgetvalue" USING BY VALUE CDRV-HANDLE
               BY VALUE WS-ROW BY VALUE WS-COL RETURNING CDRV-VALUE
           CALL STATIC "PQgetlength" USING BY VALUE CDRV-HANDLE
               BY VALUE WS-ROW BY VALUE WS-COL
               RETURNING CDRV-VALUE-LEN.

      * A cursor also has to be closed on the server; when COMMIT or
      * ROLLBACK follows this is one message too many, and harmless.
       FREE-STATEMENT.
           IF CDRV-HANDLE NOT = NULL
               SET WS-RESULT TO CDRV-HANDLE
               PERFORM CLEAR-RESULT
               SET CDRV-HANDLE TO NULL
           END-IF
           IF CDRV-CURSOR > 0
               MOVE CDRV-CURSOR TO WS-ED
               STRING "CLOSE csql_" FUNCTION TRIM(WS-ED) LOW-VALUE
                   DELIMITED BY SIZE INTO WS-SQL
               CALL STATIC "PQexec" USING BY VALUE CDRV-DB
                   BY REFERENCE WS-SQL RETURNING WS-RESULT
               PERFORM CLEAR-RESULT
           END-IF
           SET CDRV-DONE TO TRUE.

      *----------------------------------------------------------------*
      * Results and errors                                             *
      *----------------------------------------------------------------*
       CLEAR-RESULT.
           CALL STATIC "PQclear" USING BY VALUE WS-RESULT
               RETURNING OMITTED.

      * Status 7 (or no result at all) is an error; 0 is "" sent as a
      * statement.
       CHECK-RESULT.
           SET CDRV-DONE TO TRUE
           CALL STATIC "PQresultStatus" USING BY VALUE WS-RESULT
               RETURNING WS-STATUS
           IF NOT PG-COMMAND-OK AND NOT PG-TUPLES-OK
               SET CDRV-ERROR TO TRUE
               PERFORM READ-ERROR
           END-IF.

       READ-ERROR.
      *    67 is "C", the SQLSTATE; 77 is "M", the message.
           CALL STATIC "PQresultErrorField" USING BY VALUE WS-RESULT
               BY VALUE 67 RETURNING WS-TEXT-PTR
           IF WS-TEXT-PTR = NULL
               EVALUATE WS-STATUS
                   WHEN 0
                       MOVE "42601" TO CDRV-STATE
                       MOVE "empty statement" TO CDRV-MESSAGE
                   WHEN 3 THRU 4
                       MOVE "0A000" TO CDRV-STATE
                       MOVE "COPY needs a client; use psql"
                           TO CDRV-MESSAGE
                   WHEN OTHER
                       PERFORM REPORT-CONNECTION
               END-EVALUATE
           ELSE
               SET ADDRESS OF LK-TEXT TO WS-TEXT-PTR
               MOVE LK-TEXT(1:5) TO CDRV-STATE
               CALL STATIC "PQresultErrorField" USING
                   BY VALUE WS-RESULT BY VALUE 77 RETURNING WS-TEXT-PTR
               PERFORM COPY-MESSAGE
           END-IF.

      * No SQLSTATE: the server never answered. A wrong password looks
      * the same but for the message.
       REPORT-CONNECTION.
           SET CDRV-ERROR TO TRUE
           MOVE "08001" TO CDRV-STATE
           CALL STATIC "PQerrorMessage" USING BY VALUE CDRV-DB
               RETURNING WS-TEXT-PTR
           PERFORM COPY-MESSAGE
           MOVE 0 TO WS-N
           INSPECT CDRV-MESSAGE TALLYING WS-N FOR
               ALL "authentication failed" ALL "no password supplied"
           IF WS-N > 0
               MOVE "28P01" TO CDRV-STATE
           END-IF.

      * The first line of a message.
       COPY-MESSAGE.
           SET ADDRESS OF LK-TEXT TO WS-TEXT-PTR
           MOVE SPACES TO CDRV-MESSAGE
           PERFORM VARYING WS-N FROM 1 BY 1
                   UNTIL WS-N > 200 OR LK-TEXT(WS-N:1) < SPACE
               MOVE LK-TEXT(WS-N:1) TO CDRV-MESSAGE(WS-N:1)
           END-PERFORM.
