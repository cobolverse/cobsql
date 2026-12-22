      *================================================================*
      * SPDX-License-Identifier: MIT                                   *
      * SQLPIC -- what a PICTURE holds: characters or a number, and    *
      * how many. Component: lib (project.yaml). Pure.                 *
      * Contract: specs/implemented/host-variables/SPEC.md             *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. SQLPIC.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-I                        PIC S9(4).
       01  WS-SYMBOL                   PIC X.
       01  WS-CHAR                     PIC X.
       01  WS-CHAR-9 REDEFINES WS-CHAR PIC 9.
       01  WS-REPEAT                   PIC 9(7).
       01  WS-CHARS                    PIC 9(7).
       01  WS-DIGITS                   PIC 9(7).
       01  WS-DECIMALS                 PIC 9(7).
       01  WS-SEEN-V                   PIC X.
       LINKAGE SECTION.
       COPY SPICREC.
       PROCEDURE DIVISION USING SPIC-REC.
       MAIN-LOGIC.
           PERFORM READ-PICTURE
           GOBACK.

       READ-PICTURE.
           MOVE "00" TO SPIC-STATUS
           MOVE SPACE TO SPIC-CATEGORY
           MOVE "N" TO SPIC-SIGNED
           MOVE 0 TO SPIC-SIZE
           MOVE 0 TO SPIC-SCALE
           MOVE 0 TO WS-CHARS
           MOVE 0 TO WS-DIGITS
           MOVE 0 TO WS-DECIMALS
           MOVE "N" TO WS-SEEN-V
           MOVE 1 TO WS-I
           PERFORM NEXT-CHAR
           PERFORM UNTIL WS-CHAR = SPACE OR SPIC-UNSUPPORTED
               MOVE WS-CHAR TO WS-SYMBOL
               ADD 1 TO WS-I
               PERFORM READ-REPEAT
               IF SPIC-OK
                   PERFORM COUNT-SYMBOL
               END-IF
           END-PERFORM
           PERFORM CLASSIFY-PICTURE.

       NEXT-CHAR.
           IF WS-I > 50
               MOVE SPACE TO WS-CHAR
           ELSE
               MOVE SPIC-PICTURE(WS-I:1) TO WS-CHAR
           END-IF.

      * "(12)" after a symbol repeats it; without one it counts once.
       READ-REPEAT.
           MOVE 1 TO WS-REPEAT
           PERFORM NEXT-CHAR
           IF WS-CHAR = "("
               MOVE 0 TO WS-REPEAT
               ADD 1 TO WS-I
               PERFORM NEXT-CHAR
               PERFORM UNTIL WS-CHAR < "0" OR WS-CHAR > "9"
                       OR WS-REPEAT > 99999
                   COMPUTE WS-REPEAT = WS-REPEAT * 10 + WS-CHAR-9
                   ADD 1 TO WS-I
                   PERFORM NEXT-CHAR
               END-PERFORM
               IF WS-CHAR NOT = ")" OR WS-REPEAT = 0
                   SET SPIC-UNSUPPORTED TO TRUE
               END-IF
               ADD 1 TO WS-I
               PERFORM NEXT-CHAR
           END-IF.

      * S and V may appear once, S first. P, N, G, and the symbols of
      * edited pictures have no SQL type here.
       COUNT-SYMBOL.
           EVALUATE WS-SYMBOL
               WHEN "X"
                   ADD WS-REPEAT TO WS-CHARS
               WHEN "A"
                   ADD WS-REPEAT TO WS-CHARS
               WHEN "9"
                   ADD WS-REPEAT TO WS-DIGITS
                   IF WS-SEEN-V = "Y"
                       ADD WS-REPEAT TO WS-DECIMALS
                   END-IF
               WHEN "S"
                   IF WS-I NOT = 2
                       SET SPIC-UNSUPPORTED TO TRUE
                   END-IF
                   MOVE "Y" TO SPIC-SIGNED
               WHEN "V"
                   IF WS-SEEN-V = "Y"
                       SET SPIC-UNSUPPORTED TO TRUE
                   END-IF
                   MOVE "Y" TO WS-SEEN-V
               WHEN OTHER
                   SET SPIC-UNSUPPORTED TO TRUE
           END-EVALUATE
           IF WS-CHARS > 32000 OR WS-DIGITS > 38
               SET SPIC-UNSUPPORTED TO TRUE
           END-IF.

       CLASSIFY-PICTURE.
           EVALUATE TRUE
               WHEN SPIC-UNSUPPORTED
                   CONTINUE
               WHEN WS-CHARS > 0 AND WS-DIGITS = 0
                       AND WS-SEEN-V = "N" AND SPIC-SIGNED = "N"
                   SET SPIC-IS-CHAR TO TRUE
                   MOVE WS-CHARS TO SPIC-SIZE
               WHEN WS-DIGITS > 0 AND WS-CHARS = 0
                   SET SPIC-IS-NUMBER TO TRUE
                   MOVE WS-DIGITS TO SPIC-SIZE
                   MOVE WS-DECIMALS TO SPIC-SCALE
               WHEN OTHER
                   SET SPIC-UNSUPPORTED TO TRUE
           END-EVALUATE
           IF SPIC-UNSUPPORTED
               MOVE "N" TO SPIC-SIGNED
           END-IF.
