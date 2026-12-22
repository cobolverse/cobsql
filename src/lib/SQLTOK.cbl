      *================================================================*
      * SPDX-License-Identifier: MIT                                   *
      * SQLTOK -- the next token of a line of COBOL or SQL.            *
      * Component: lib (project.yaml). Pure.                           *
      * Contract: specs/implemented/translator/SPEC.md ("Tokens")      *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. SQLTOK.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-I                        PIC S9(4).
       01  WS-CHAR                     PIC X.
       01  WS-CHAR-2                   PIC X.
       01  WS-QUOTE                    PIC X.
       01  WS-CLOSED                   PIC X.
       01  WS-WORD                     PIC X(8).
       01  WS-IS-WORD                  PIC X.
           88  IS-WORD-CHAR                VALUE "Y".
       01  WS-HAS-LETTER               PIC X.
       LINKAGE SECTION.
       COPY STOKREC.
       PROCEDURE DIVISION USING STOK-REC.
       MAIN-LOGIC.
           PERFORM NEXT-TOKEN
           GOBACK.

       NEXT-TOKEN.
           MOVE "00" TO STOK-STATUS
           MOVE 0 TO STOK-SIZE
           PERFORM SKIP-BLANKS
           MOVE WS-I TO STOK-START
           EVALUATE TRUE
               WHEN NOT STOK-COBOL AND NOT STOK-SQL AND NOT STOK-PICTURE
                   SET STOK-BAD-MODE TO TRUE
                   SET STOK-END TO TRUE
               WHEN WS-I > STOK-LEN
                   SET STOK-END TO TRUE
               WHEN STOK-PICTURE
                   PERFORM TAKE-PICTURE
               WHEN OTHER
                   PERFORM CLASSIFY-TOKEN
           END-EVALUATE
           IF STOK-END
               MOVE STOK-LEN TO STOK-POS
               ADD 1 TO STOK-POS
           ELSE
               COMPUTE STOK-SIZE = WS-I - STOK-START
               MOVE WS-I TO STOK-POS
           END-IF.

       SKIP-BLANKS.
           MOVE STOK-POS TO WS-I
           MOVE "N" TO STOK-SPACED
           IF WS-I = 1
               MOVE "Y" TO STOK-SPACED
           END-IF
           PERFORM LOOK-AHEAD
           PERFORM UNTIL WS-I > STOK-LEN OR WS-CHAR NOT = SPACE
               MOVE "Y" TO STOK-SPACED
               ADD 1 TO WS-I
               PERFORM LOOK-AHEAD
           END-PERFORM.

      * WS-CHAR is the character at WS-I, WS-CHAR-2 the one after it;
      * past the end both are spaces.
       LOOK-AHEAD.
           MOVE SPACE TO WS-CHAR
           MOVE SPACE TO WS-CHAR-2
           IF WS-I <= STOK-LEN
               MOVE STOK-LINE(WS-I:1) TO WS-CHAR
           END-IF
           IF WS-I < STOK-LEN
               MOVE STOK-LINE(WS-I + 1:1) TO WS-CHAR-2
           END-IF.

       CLASSIFY-TOKEN.
           PERFORM TEST-WORD-CHAR
           EVALUATE TRUE
               WHEN WS-CHAR = QUOTE OR WS-CHAR = "'"
                   PERFORM TAKE-STRING
               WHEN IS-WORD-CHAR
                   PERFORM TAKE-WORD
               WHEN STOK-COBOL AND WS-CHAR = "*" AND WS-CHAR-2 = ">"
                   SET STOK-END TO TRUE
               WHEN STOK-SQL AND WS-CHAR = "-" AND WS-CHAR-2 = "-"
                   SET STOK-END TO TRUE
               WHEN STOK-SQL AND WS-CHAR = ":"
                   PERFORM TAKE-COLON
               WHEN OTHER
                   SET STOK-PUNCT TO TRUE
                   ADD 1 TO WS-I
           END-EVALUATE.

      * A doubled quote inside a string is one quote, not its end.
       TAKE-STRING.
           SET STOK-STRING TO TRUE
           MOVE WS-CHAR TO WS-QUOTE
           MOVE "N" TO WS-CLOSED
           ADD 1 TO WS-I
           PERFORM LOOK-AHEAD
           PERFORM UNTIL WS-CLOSED = "Y" OR WS-I > STOK-LEN
               IF WS-CHAR = WS-QUOTE
                   IF WS-CHAR-2 = WS-QUOTE
                       ADD 1 TO WS-I
                   ELSE
                       MOVE "Y" TO WS-CLOSED
                   END-IF
               END-IF
               ADD 1 TO WS-I
               PERFORM LOOK-AHEAD
           END-PERFORM
           IF WS-CLOSED = "N"
               SET STOK-OPEN-STRING TO TRUE
           END-IF.

      * COBOL words have hyphens, SQL words don't (A-B subtracts), but
      * END-EXEC is one word in both.
       TAKE-WORD.
           SET STOK-WORD TO TRUE
           MOVE SPACES TO WS-WORD
           IF STOK-SQL AND WS-I + 7 <= STOK-LEN
               MOVE STOK-LINE(WS-I:8) TO WS-WORD
               INSPECT WS-WORD CONVERTING "abcdefghijklmnopqrstuvwxyz"
                   TO "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
           END-IF
           IF WS-WORD = "END-EXEC"
               ADD 8 TO WS-I
           ELSE
               PERFORM UNTIL NOT IS-WORD-CHAR
                   ADD 1 TO WS-I
                   PERFORM LOOK-AHEAD
                   PERFORM TEST-WORD-CHAR
               END-PERFORM
           END-IF.

       TEST-WORD-CHAR.
           MOVE "N" TO WS-IS-WORD
           EVALUATE TRUE
               WHEN WS-CHAR >= "A" AND WS-CHAR <= "Z"
                   SET IS-WORD-CHAR TO TRUE
               WHEN WS-CHAR >= "a" AND WS-CHAR <= "z"
                   SET IS-WORD-CHAR TO TRUE
               WHEN WS-CHAR >= "0" AND WS-CHAR <= "9"
                   SET IS-WORD-CHAR TO TRUE
               WHEN WS-CHAR = "_"
                   SET IS-WORD-CHAR TO TRUE
               WHEN WS-CHAR = "-" AND STOK-COBOL
                   SET IS-WORD-CHAR TO TRUE
           END-EVALUATE.

      * ":NAME", ":GROUP.NAME" and ":WS-A" are host variables. "::" is
      * Postgres's cast, and ":2" (no letter) is an array slice.
       TAKE-COLON.
           ADD 1 TO WS-I
           PERFORM LOOK-AHEAD
           IF WS-CHAR = ":"
               SET STOK-PUNCT TO TRUE
               ADD 1 TO WS-I
           ELSE
               PERFORM TAKE-HOST-NAME
           END-IF.

       TAKE-HOST-NAME.
           SET STOK-HOST TO TRUE
           MOVE "N" TO WS-HAS-LETTER
           PERFORM TEST-WORD-CHAR
           PERFORM UNTIL NOT IS-WORD-CHAR
               IF WS-CHAR > "9" AND WS-CHAR NOT = "_"
                   MOVE "Y" TO WS-HAS-LETTER
               END-IF
               ADD 1 TO WS-I
               PERFORM LOOK-AHEAD
               PERFORM TEST-WORD-CHAR
      *        A hyphen or a dot joins two parts of a name.
               IF WS-CHAR = "-" OR WS-CHAR = "."
                   MOVE WS-CHAR-2 TO WS-CHAR
                   PERFORM TEST-WORD-CHAR
                   IF IS-WORD-CHAR
                       ADD 1 TO WS-I
                   END-IF
               END-IF
           END-PERFORM
           IF WS-HAS-LETTER = "N"
               SET STOK-PUNCT TO TRUE
               COMPUTE WS-I = STOK-START + 1
           END-IF.

      * A PICTURE runs to the next blank; a period, comma or semicolon
      * at its end is punctuation.
       TAKE-PICTURE.
           SET STOK-WORD TO TRUE
           PERFORM UNTIL WS-CHAR = SPACE
               ADD 1 TO WS-I
               PERFORM LOOK-AHEAD
           END-PERFORM
           MOVE STOK-LINE(WS-I - 1:1) TO WS-CHAR
           IF WS-CHAR = "." OR WS-CHAR = "," OR WS-CHAR = ";"
               IF WS-I - 1 > STOK-START
                   SUBTRACT 1 FROM WS-I
               END-IF
           END-IF.
