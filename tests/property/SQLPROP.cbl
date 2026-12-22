      *================================================================*
      * SPDX-License-Identifier: MIT                                   *
      * SQLPROP -- property-based tests for SQLNUM and SQLTOK.         *
      *   P1  a number formatted and parsed is the same number, at     *
      *       every scale                                  TC-NUM-P1   *
      *   P2  adding an exponent and moving the point by as much       *
      *       changes nothing                              TC-NUM-P2   *
      *   P3  the tokens of a line, and the blanks between them, are   *
      *       the whole line                               TC-TOK-P1   *
      * And SQLCOD answers when it is CALLed               TC-COD-001   *
      * PROP_SEED (env) picks the run; PROP_CASES the count. Every     *
      * failure prints the seed and the input, so it can be replayed.  *
      * The generator is a plain LCG, not FUNCTION RANDOM: the same    *
      * seed gives the same cases on every compiler.                   *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. SQLPROP.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY SNUMREC.
       COPY STOKREC.
       COPY SCODREC.
       01  WS-SEED-TXT                 PIC X(9).
       01  WS-SEED                     PIC 9(9) VALUE 0.
       01  WS-CASES-TXT                PIC X(6).
       01  WS-CASES                    PIC 9(6) VALUE 0.
       01  WS-CASE                     PIC 9(6) VALUE 0.
       01  WS-FAILS                    PIC 9(6) VALUE 0.
       01  WS-STATE                    PIC 9(20).
       01  WS-QUOT                     PIC 9(20).
       01  WS-BELOW                    PIC 9(7).
       01  WS-PICK                     PIC 9(7).
       01  WS-PROPERTY                 PIC XX.
       01  WS-I                        PIC 9(4).
       01  WS-N                        PIC 9(4).
       01  WS-WANT                     PIC X(39).
       01  WS-WHOLE                    PIC X(20).
       01  WS-SHIFT                    PIC 9(2).
       01  WS-EDITED                   PIC Z9.
       01  WS-POS                      PIC 9(4).
       01  WS-AFTER                    PIC 9(4).
       01  WS-CHARS                    PIC X(32) VALUE
           "ab-CD_12 .:'()"",;*>/ =$[]EXend-x".
       PROCEDURE DIVISION.
       MAIN-LOGIC.
           ACCEPT WS-SEED-TXT FROM ENVIRONMENT "PROP_SEED"
           IF WS-SEED-TXT NOT = SPACES
               MOVE FUNCTION NUMVAL(WS-SEED-TXT) TO WS-SEED
           ELSE
               MOVE 20261222 TO WS-SEED
           END-IF
           ACCEPT WS-CASES-TXT FROM ENVIRONMENT "PROP_CASES"
           IF WS-CASES-TXT NOT = SPACES
               MOVE FUNCTION NUMVAL(WS-CASES-TXT) TO WS-CASES
           ELSE
               MOVE 5000 TO WS-CASES
           END-IF
           MOVE "23505" TO SCOD-STATE
           MOVE 0 TO SCOD-CODE
           CALL "SQLCOD" USING SCOD-REC
           IF SCOD-CODE NOT = -803
               DISPLAY "SQLCOD FAILED: 23505 is not -803"
               ADD 1 TO WS-FAILS
           END-IF
           MOVE WS-SEED TO WS-STATE
           PERFORM RUN-CASE
               VARYING WS-CASE FROM 1 BY 1
               UNTIL WS-CASE > WS-CASES OR WS-FAILS > 20
           IF WS-FAILS > 0
               DISPLAY "PROPERTIES FAILED: " WS-FAILS " of " WS-CASES
                   " cases, PROP_SEED=" WS-SEED
               MOVE 1 TO RETURN-CODE
           ELSE
               DISPLAY "PROPERTIES OK: " WS-CASES
                   " cases, PROP_SEED=" WS-SEED
               MOVE 0 TO RETURN-CODE
           END-IF
           STOP RUN.

       RUN-CASE.
           PERFORM CHECK-P1
           PERFORM CHECK-P2
           PERFORM CHECK-P3.

      * A random number of digits, so that short ones happen too.
       CHECK-P1.
           MOVE "P1" TO WS-PROPERTY
           MOVE ALL "0" TO SNUM-VALUE
           MOVE "+" TO SNUM-SIGN
           MOVE 39 TO WS-BELOW
           PERFORM PICK-BELOW
           COMPUTE WS-N = 39 - WS-PICK
           PERFORM VARYING WS-I FROM WS-N BY 1 UNTIL WS-I > 38
               MOVE 10 TO WS-BELOW
               PERFORM PICK-BELOW
               MOVE WS-PICK(7:1) TO SNUM-DIGIT(WS-I)
           END-PERFORM
           MOVE 39 TO WS-BELOW
           PERFORM PICK-BELOW
           MOVE WS-PICK TO SNUM-SCALE
           MOVE 2 TO WS-BELOW
           PERFORM PICK-BELOW
           IF WS-PICK = 1 AND SNUM-VALUE(2:38) NOT = ALL "0"
               MOVE "-" TO SNUM-SIGN
           END-IF
           MOVE SNUM-VALUE TO WS-WANT
           MOVE "FORMAT" TO SNUM-OP
           CALL "SQLNUM" USING SNUM-REC
           PERFORM PARSE-BACK.

       PARSE-BACK.
           MOVE "PARSE" TO SNUM-OP
           MOVE 38 TO SNUM-DIGITS
           MOVE "Y" TO SNUM-SIGNED
           MOVE 0 TO SNUM-BYTES
           MOVE "N" TO SNUM-APPROX
           CALL "SQLNUM" USING SNUM-REC
           IF NOT SNUM-OK OR SNUM-VALUE NOT = WS-WANT
                   OR SNUM-WAS-CUT
               ADD 1 TO WS-FAILS
               DISPLAY WS-PROPERTY " case " WS-CASE " seed " WS-SEED
                   " [" SNUM-TEXT(1:60) "] scale " SNUM-SCALE
                   " got " SNUM-VALUE " want " WS-WANT
           END-IF.

      * 123.456e2 is 12345.6: the digits stay, the point moves.
       CHECK-P2.
           MOVE "P2" TO WS-PROPERTY
           MOVE SPACES TO SNUM-TEXT
           MOVE ALL "0" TO WS-WANT
           MOVE "+" TO WS-WANT(1:1)
           MOVE 10 TO SNUM-SCALE
           PERFORM VARYING WS-I FROM 1 BY 1 UNTIL WS-I > 10
               MOVE 10 TO WS-BELOW
               PERFORM PICK-BELOW
               MOVE WS-PICK(7:1) TO WS-WHOLE(WS-I:1)
           END-PERFORM
           MOVE 6 TO WS-BELOW
           PERFORM PICK-BELOW
           MOVE WS-PICK TO WS-SHIFT
           MOVE WS-SHIFT TO WS-EDITED
           MOVE 2 TO WS-BELOW
           PERFORM PICK-BELOW
           IF WS-PICK = 0
               STRING WS-WHOLE(1:5) "." WS-WHOLE(6:5) "e"
                   FUNCTION TRIM(WS-EDITED)
                   DELIMITED BY SIZE INTO SNUM-TEXT
               COMPUTE WS-POS = 1 + 38 - 10 - 5 - WS-SHIFT + 1
           ELSE
               STRING WS-WHOLE(1:5) "." WS-WHOLE(6:5) "E-"
                   FUNCTION TRIM(WS-EDITED)
                   DELIMITED BY SIZE INTO SNUM-TEXT
               COMPUTE WS-POS = 1 + 38 - 10 - 5 + WS-SHIFT + 1
           END-IF
           MOVE WS-WHOLE(1:10) TO WS-WANT(WS-POS:10)
           MOVE 30 TO SNUM-LEN
           PERFORM PARSE-BACK.

       CHECK-P3.
           MOVE "P3" TO WS-PROPERTY
           MOVE SPACES TO STOK-REC
           MOVE 60 TO WS-BELOW
           PERFORM PICK-BELOW
           MOVE WS-PICK TO STOK-LEN
           PERFORM VARYING WS-I FROM 1 BY 1 UNTIL WS-I > STOK-LEN
               MOVE 32 TO WS-BELOW
               PERFORM PICK-BELOW
               MOVE WS-CHARS(WS-PICK + 1:1) TO STOK-LINE(WS-I:1)
           END-PERFORM
           MOVE "S" TO STOK-MODE
           IF WS-PICK < 16
               MOVE "C" TO STOK-MODE
           END-IF
           MOVE 1 TO STOK-POS
           MOVE 1 TO WS-AFTER
           CALL "SQLTOK" USING STOK-REC
           PERFORM UNTIL STOK-END OR WS-FAILS > 20
               IF STOK-START < WS-AFTER OR STOK-SIZE = 0
                       OR STOK-POS NOT = STOK-START + STOK-SIZE
                       OR STOK-POS > STOK-LEN + 1
                   PERFORM REPORT-LINE
               END-IF
               IF STOK-START > WS-AFTER
                   IF STOK-LINE(WS-AFTER:STOK-START - WS-AFTER)
                           NOT = SPACES
                       PERFORM REPORT-LINE
                   END-IF
               END-IF
               MOVE STOK-POS TO WS-AFTER
               CALL "SQLTOK" USING STOK-REC
           END-PERFORM.

       REPORT-LINE.
           ADD 1 TO WS-FAILS
           DISPLAY "P3 case " WS-CASE " seed " WS-SEED " mode "
               STOK-MODE " [" STOK-LINE(1:60) "] token "
               STOK-START "+" STOK-SIZE.

       PICK-BELOW.
           COMPUTE WS-STATE =
               FUNCTION MOD(WS-STATE * 1103515245 + 12345, 2147483648)
           COMPUTE WS-QUOT = WS-STATE / 65536
           COMPUTE WS-PICK = FUNCTION MOD(WS-QUOT, WS-BELOW).
