      *================================================================*
      * SPDX-License-Identifier: MIT                                   *
      * CSQLLITE -- the SQLite driver: CDRV-REC to libsqlite3's C API. *
      * Component: runtime (project.yaml).                             *
      * Contract: specs/implemented/runtime/SPEC.md ("Drivers")        *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. CSQLLITE.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-RC                       BINARY-LONG.
           88  LITE-OK                     VALUE 0.
           88  LITE-ROW                    VALUE 100.
           88  LITE-DONE                   VALUE 101.
       01  WS-CODE                     BINARY-LONG.
       01  WS-PRIMARY                  BINARY-LONG.
       01  WS-TAIL                     USAGE POINTER.
       01  WS-TEXT-PTR                 USAGE POINTER.
       01  WS-I                        BINARY-LONG.
       01  WS-J                        BINARY-LONG.
       01  WS-N                        BINARY-LONG.
       01  WS-COL                      BINARY-LONG.
       01  WS-TYPE                     BINARY-LONG.
      * SQLITE_TRANSIENT: SQLite copies the value before returning.
       01  WS-TRANSIENT                BINARY-DOUBLE VALUE -1.
       01  WS-FLAGS                    BINARY-LONG.
       01  WS-CHAR                     PIC X.
       01  WS-QUOTE                    PIC X.
       01  WS-SQL                      PIC X(70000).
       01  WS-ED                       PIC Z(8)9.
       01  WS-WORD                     PIC X(6).
       01  WS-HITS                     PIC S9(4) COMP-5.
       LINKAGE SECTION.
       COPY CDRVREC.
       01  LK-TEXT                     PIC X(200).
       01  LK-VALUE                    PIC X.
       PROCEDURE DIVISION USING CDRV-REC.
       MAIN-LOGIC.
           EVALUATE TRUE
               WHEN CDRV-FETCH      PERFORM STEP-STATEMENT
               WHEN CDRV-NEXT       PERFORM STEP-STATEMENT
               WHEN CDRV-GET        PERFORM GET-VALUE
               WHEN CDRV-RUN        PERFORM RUN-STATEMENT
               WHEN CDRV-OPEN       PERFORM OPEN-CURSOR
               WHEN CDRV-FREE       PERFORM FREE-STATEMENT
               WHEN CDRV-SIMPLE     PERFORM RUN-SIMPLE
               WHEN CDRV-CONNECT    PERFORM CONNECT-FILE
               WHEN CDRV-DISCONNECT PERFORM DISCONNECT-FILE
           END-EVALUATE
           GOBACK.

      * Foreign keys are off by default in SQLite; a program written
      * for DB2 or Postgres expects them. A locked file is retried for
      * five seconds before SQLCODE -913.
       CONNECT-FILE.
           CALL STATIC "sqlite3_open" USING
               BY REFERENCE CDRV-TARGET CDRV-DB RETURNING WS-RC
           IF NOT LITE-OK
               PERFORM REPORT-ERROR
               MOVE "08001" TO CDRV-STATE
               CALL STATIC "sqlite3_close" USING BY VALUE CDRV-DB
                   RETURNING WS-RC
           ELSE
               CALL STATIC "sqlite3_busy_timeout" USING
                   BY VALUE CDRV-DB BY VALUE 5000 RETURNING WS-RC
               CALL STATIC "sqlite3_exec" USING BY VALUE CDRV-DB
                   BY CONTENT Z"PRAGMA foreign_keys = ON"
                   BY VALUE 0 BY VALUE 0 BY VALUE 0 RETURNING WS-RC
      *        Opening is lazy: this read is what finds out that the
      *        file isn't a database.
               IF LITE-OK
                   CALL STATIC "sqlite3_exec" USING BY VALUE CDRV-DB
                       BY CONTENT Z"SELECT count(*) FROM sqlite_schema"
                       BY VALUE 0 BY VALUE 0 BY VALUE 0
                       RETURNING WS-RC
               END-IF
               IF NOT LITE-OK
                   PERFORM REPORT-ERROR
                   PERFORM DISCONNECT-FILE
                   SET CDRV-ERROR TO TRUE
               END-IF
           END-IF.

       DISCONNECT-FILE.
           CALL STATIC "sqlite3_close" USING BY VALUE CDRV-DB
               RETURNING WS-RC
           SET CDRV-DONE TO TRUE.

       RUN-SIMPLE.
           STRING FUNCTION TRIM(CDRV-MESSAGE) LOW-VALUE
               DELIMITED BY SIZE INTO WS-SQL
           CALL STATIC "sqlite3_exec" USING BY VALUE CDRV-DB
               BY REFERENCE WS-SQL BY VALUE 0 BY VALUE 0 BY VALUE 0
               RETURNING WS-RC
           IF NOT LITE-OK
               PERFORM REPORT-ERROR
           END-IF.

      *----------------------------------------------------------------*
      * Statements                                                     *
      *----------------------------------------------------------------*
       RUN-STATEMENT.
           MOVE "N" TO CDRV-UPDATABLE
           PERFORM PREPARE-STATEMENT
           IF NOT CDRV-ERROR
               PERFORM STEP-STATEMENT
               CALL STATIC "sqlite3_changes" USING BY VALUE CDRV-DB
                   RETURNING WS-N
               MOVE WS-N TO CDRV-ROWS
           END-IF.

       OPEN-CURSOR.
           IF CDRV-UPDATABLE = "Y"
               PERFORM SELECT-ROWID
           END-IF
           IF NOT CDRV-ERROR
               PERFORM PREPARE-STATEMENT
           END-IF.

      * WHERE CURRENT OF needs to know the row: SELECT the rowid too,
      * as column 0. GET-VALUE's columns start after it.
       SELECT-ROWID.
           MOVE FUNCTION UPPER-CASE(CDRV-SQL(1:6)) TO WS-WORD
           IF WS-WORD NOT = "SELECT"
               SET CDRV-ERROR TO TRUE
               MOVE "42601" TO CDRV-STATE
               MOVE "an updatable cursor must be a plain SELECT"
                   TO CDRV-MESSAGE
           ELSE
               MOVE SPACES TO WS-SQL
               STRING "SELECT rowid," CDRV-SQL(7:CDRV-SQL-LEN - 6)
                   DELIMITED BY SIZE INTO WS-SQL
               MOVE WS-SQL TO CDRV-SQL
               ADD 7 TO CDRV-SQL-LEN
           END-IF.

       PREPARE-STATEMENT.
           PERFORM CAST-NUMBERS
           SET CDRV-HANDLE TO NULL
           CALL STATIC "sqlite3_prepare_v2" USING BY VALUE CDRV-DB
               BY REFERENCE WS-SQL BY VALUE WS-J
               BY REFERENCE CDRV-HANDLE WS-TAIL RETURNING WS-RC
           EVALUATE TRUE
               WHEN NOT LITE-OK
                   PERFORM REPORT-ERROR
               WHEN CDRV-HANDLE = NULL
                   SET CDRV-ERROR TO TRUE
                   MOVE "42601" TO CDRV-STATE
                   MOVE "empty statement" TO CDRV-MESSAGE
               WHEN OTHER
                   CALL STATIC "sqlite3_column_count" USING
                       BY VALUE CDRV-HANDLE RETURNING CDRV-COLUMNS
                   IF CDRV-UPDATABLE = "Y"
                       SUBTRACT 1 FROM CDRV-COLUMNS
                   END-IF
                   PERFORM BIND-VALUES
           END-EVALUATE.

      * Values are bound as text, so no digit goes through a float. A
      * number's $n becomes CAST($n AS NUMERIC), and SQLite reads it
      * exactly as it would read the same digits in the statement.
       CAST-NUMBERS.
           MOVE 0 TO WS-J
           MOVE SPACE TO WS-QUOTE
           MOVE 1 TO WS-I
           PERFORM UNTIL WS-I > CDRV-SQL-LEN
               MOVE CDRV-SQL(WS-I:1) TO WS-CHAR
               EVALUATE TRUE
                   WHEN WS-QUOTE NOT = SPACE
                       IF WS-CHAR = WS-QUOTE
                           MOVE SPACE TO WS-QUOTE
                       END-IF
                   WHEN WS-CHAR = "'" OR WS-CHAR = QUOTE
                       MOVE WS-CHAR TO WS-QUOTE
               END-EVALUATE
               IF WS-CHAR = "$" AND WS-QUOTE = SPACE
                   PERFORM COPY-MARKER
               ELSE
                   ADD 1 TO WS-J
                   MOVE WS-CHAR TO WS-SQL(WS-J:1)
                   ADD 1 TO WS-I
               END-IF
           END-PERFORM
           MOVE LOW-VALUE TO WS-SQL(WS-J + 1:1).

      * SQLite numbers ?1, ?2...; its $1 is a name, numbered in the
      * order names appear.
       COPY-MARKER.
           MOVE 0 TO WS-N
           ADD 1 TO WS-I
           PERFORM UNTIL WS-I > CDRV-SQL-LEN
                   OR CDRV-SQL(WS-I:1) IS NOT NUMERIC
               COMPUTE WS-N = WS-N * 10
                   + FUNCTION NUMVAL(CDRV-SQL(WS-I:1))
               ADD 1 TO WS-I
           END-PERFORM
           MOVE WS-N TO WS-ED
           ADD 1 TO WS-J
           IF WS-N > 0 AND WS-N <= CDRV-PARMS
                   AND CDRV-PARM-NUMBER(WS-N)
               STRING "CAST(?" FUNCTION TRIM(WS-ED) " AS NUMERIC)"
                   DELIMITED BY SIZE INTO WS-SQL WITH POINTER WS-J
           ELSE
               STRING "?" FUNCTION TRIM(WS-ED)
                   DELIMITED BY SIZE INTO WS-SQL WITH POINTER WS-J
           END-IF
           SUBTRACT 1 FROM WS-J.

       BIND-VALUES.
           CALL STATIC "sqlite3_bind_parameter_count" USING
               BY VALUE CDRV-HANDLE RETURNING WS-N
           IF WS-N NOT = CDRV-PARMS
               PERFORM FREE-STATEMENT
               SET CDRV-ERROR TO TRUE
               MOVE "07001" TO CDRV-STATE
               MOVE "the statement has another number of values"
                   TO CDRV-MESSAGE
           ELSE
               PERFORM VARYING WS-I FROM 1 BY 1
                       UNTIL WS-I > CDRV-PARMS OR CDRV-ERROR
                   PERFORM BIND-VALUE
               END-PERFORM
           END-IF.

       BIND-VALUE.
           IF CDRV-PARM-NULL(WS-I)
               CALL STATIC "sqlite3_bind_null" USING
                   BY VALUE CDRV-HANDLE BY VALUE WS-I RETURNING WS-RC
           ELSE
               MOVE CDRV-PARM-LEN(WS-I) TO WS-N
               SET WS-TEXT-PTR TO CDRV-PARM-PTR(WS-I)
               CALL STATIC "sqlite3_bind_text" USING
                   BY VALUE CDRV-HANDLE BY VALUE WS-I
                   BY VALUE WS-TEXT-PTR BY VALUE WS-N
                   BY VALUE WS-TRANSIENT RETURNING WS-RC
           END-IF
           IF NOT LITE-OK
               PERFORM REPORT-ERROR
               PERFORM DROP-STATEMENT
           END-IF.

       STEP-STATEMENT.
           CALL STATIC "sqlite3_step" USING BY VALUE CDRV-HANDLE
               RETURNING WS-RC
           EVALUATE TRUE
               WHEN LITE-ROW
                   SET CDRV-ROW TO TRUE
               WHEN LITE-DONE
                   SET CDRV-DONE TO TRUE
               WHEN OTHER
                   PERFORM REPORT-ERROR
                   IF CDRV-RUN
                       PERFORM DROP-STATEMENT
                   END-IF
           END-EVALUATE.

       GET-VALUE.
           MOVE CDRV-COLUMN TO WS-COL
           IF CDRV-UPDATABLE NOT = "Y"
               SUBTRACT 1 FROM WS-COL
           END-IF
           CALL STATIC "sqlite3_column_type" USING
               BY VALUE CDRV-HANDLE BY VALUE WS-COL RETURNING WS-TYPE
           MOVE "N" TO CDRV-VALUE-NULL
           MOVE "N" TO CDRV-VALUE-FLOAT
           EVALUATE WS-TYPE
               WHEN 2 MOVE "Y" TO CDRV-VALUE-FLOAT
               WHEN 5 MOVE "Y" TO CDRV-VALUE-NULL
           END-EVALUATE
           CALL STATIC "sqlite3_column_text" USING
               BY VALUE CDRV-HANDLE BY VALUE WS-COL
               RETURNING CDRV-VALUE
           CALL STATIC "sqlite3_column_bytes" USING
               BY VALUE CDRV-HANDLE BY VALUE WS-COL
               RETURNING CDRV-VALUE-LEN.

       FREE-STATEMENT.
           PERFORM DROP-STATEMENT
           SET CDRV-DONE TO TRUE.

       DROP-STATEMENT.
           IF CDRV-HANDLE NOT = NULL
               CALL STATIC "sqlite3_finalize" USING
                   BY VALUE CDRV-HANDLE RETURNING WS-N
               SET CDRV-HANDLE TO NULL
           END-IF.

      *----------------------------------------------------------------*
      * Errors: SQLite's codes to SQLSTATEs                            *
      *----------------------------------------------------------------*
       REPORT-ERROR.
           SET CDRV-ERROR TO TRUE
           CALL STATIC "sqlite3_extended_errcode" USING
               BY VALUE CDRV-DB RETURNING WS-CODE
           CALL STATIC "sqlite3_errmsg" USING BY VALUE CDRV-DB
               RETURNING WS-TEXT-PTR
           SET ADDRESS OF LK-TEXT TO WS-TEXT-PTR
           MOVE SPACES TO CDRV-MESSAGE
           PERFORM VARYING WS-N FROM 1 BY 1
                   UNTIL WS-N > 200 OR LK-TEXT(WS-N:1) = LOW-VALUE
               MOVE LK-TEXT(WS-N:1) TO CDRV-MESSAGE(WS-N:1)
           END-PERFORM
           MOVE FUNCTION MOD(WS-CODE, 256) TO WS-PRIMARY
           EVALUATE WS-CODE
               WHEN 2067 MOVE "23505" TO CDRV-STATE
               WHEN 1555 MOVE "23505" TO CDRV-STATE
               WHEN 2579 MOVE "23505" TO CDRV-STATE
               WHEN 787  MOVE "23503" TO CDRV-STATE
               WHEN 1299 MOVE "23502" TO CDRV-STATE
               WHEN 275  MOVE "23514" TO CDRV-STATE
               WHEN OTHER
                   EVALUATE WS-PRIMARY
                       WHEN 1  PERFORM READ-MESSAGE
                       WHEN 5  MOVE "55P03" TO CDRV-STATE
                       WHEN 6  MOVE "55P03" TO CDRV-STATE
                       WHEN 8  MOVE "42501" TO CDRV-STATE
                       WHEN 14 MOVE "08001" TO CDRV-STATE
                       WHEN 18 MOVE "22001" TO CDRV-STATE
                       WHEN 19 MOVE "23000" TO CDRV-STATE
                       WHEN 20 MOVE "22P02" TO CDRV-STATE
                       WHEN 26 MOVE "08001" TO CDRV-STATE
                       WHEN OTHER MOVE "58000" TO CDRV-STATE
                   END-EVALUATE
           END-EVALUATE.

      * Code 1 is every mistake in the SQL; only the message differs.
       READ-MESSAGE.
           MOVE 0 TO WS-HITS
           INSPECT CDRV-MESSAGE TALLYING WS-HITS FOR
               ALL "no such column" ALL "has no column named"
           IF WS-HITS > 0
               MOVE "42703" TO CDRV-STATE
           ELSE
               INSPECT CDRV-MESSAGE TALLYING WS-HITS FOR
                   ALL "already exists"
               EVALUATE TRUE
                   WHEN WS-HITS > 0
                       MOVE "42P07" TO CDRV-STATE
                   WHEN CDRV-MESSAGE(1:13) = "no such table"
                       MOVE "42P01" TO CDRV-STATE
                   WHEN CDRV-MESSAGE(1:16) = "no such function"
                       MOVE "42883" TO CDRV-STATE
                   WHEN OTHER
                       MOVE "42601" TO CDRV-STATE
               END-EVALUATE
           END-IF.
