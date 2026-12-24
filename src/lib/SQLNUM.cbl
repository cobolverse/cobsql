      *================================================================*
      * SPDX-License-Identifier: MIT                                   *
      * SQLNUM -- numbers between COBOL digits and SQL text, exactly.  *
      * Component: lib (project.yaml). Pure: no files, no DISPLAY,     *
      * no CALLs, no floating point.                                   *
      * Contract: specs/implemented/sql-numbers/SPEC.md                *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. SQLNUM.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01  WS-I                        PIC S9(5).
       01  WS-J                        PIC S9(5).
       01  WS-END                      PIC S9(5).
       01  WS-POINT                    PIC S9(5).
       01  WS-CHAR                     PIC X.
       01  WS-CHAR-9 REDEFINES WS-CHAR PIC 9.
       01  WS-NEGATIVE                 PIC X.
      * The significant digits found, the first one nonzero.
       01  WS-COUNT                    PIC S9(5).
       01  WS-DIGITS.
           05  WS-DIGIT                PIC X OCCURS 200 TIMES.
      * How many of them are before the decimal point; negative when
      * the number starts with zeros after the point (0.001 is -2).
       01  WS-WHOLE                    PIC S9(5).
       01  WS-SEEN-DIGIT               PIC X.
       01  WS-SEEN-POINT               PIC X.
       01  WS-EXPONENT                 PIC S9(5).
       01  WS-EXP-SIGN                 PIC X.
       01  WS-CARRY                    PIC X.
      * The largest value of a native binary of 1, 2, 4 or 8 bytes.
       01  WS-LIMIT                    PIC X(38).
       01  WS-ZEROS                    PIC X(38) VALUE ALL "0".
       LINKAGE SECTION.
       COPY SNUMREC.
       PROCEDURE DIVISION USING SNUM-REC.
       MAIN-LOGIC.
           PERFORM DISPATCH-OP
           GOBACK.

       DISPATCH-OP.
           MOVE "00" TO SNUM-STATUS
           MOVE "N" TO SNUM-CUT
           EVALUATE TRUE
               WHEN SNUM-OP-FORMAT
                   PERFORM FORMAT-NUMBER
               WHEN SNUM-OP-PARSE
                   PERFORM PARSE-NUMBER
               WHEN OTHER
                   SET SNUM-BAD-OP TO TRUE
           END-EVALUATE.

      *----------------------------------------------------------------*
      * Digits to text: -0000123450 with scale 4 is "-12.345".         *
      *----------------------------------------------------------------*
       FORMAT-NUMBER.
           MOVE SPACES TO SNUM-TEXT
           MOVE 0 TO SNUM-LEN
           COMPUTE WS-POINT = 38 - SNUM-SCALE
           PERFORM FIND-FIRST-DIGIT
           PERFORM FIND-LAST-DIGIT
           IF SNUM-SIGN = "-"
                   AND SNUM-VALUE(2:38) NOT = WS-ZEROS
               MOVE "-" TO WS-CHAR
               PERFORM APPEND-CHAR
           END-IF
           PERFORM VARYING WS-I FROM WS-I BY 1 UNTIL WS-I > WS-END
               IF WS-I = WS-POINT + 1
                   IF WS-POINT = 0
                       MOVE "0" TO WS-CHAR
                       PERFORM APPEND-CHAR
                   END-IF
                   MOVE "." TO WS-CHAR
                   PERFORM APPEND-CHAR
               END-IF
               MOVE SNUM-DIGIT(WS-I) TO WS-CHAR
               PERFORM APPEND-CHAR
           END-PERFORM.

      * The first digit to print: the first nonzero one, or the units
      * (the first decimal, when there are only decimals).
       FIND-FIRST-DIGIT.
           PERFORM VARYING WS-I FROM 1 BY 1
                   UNTIL WS-I >= WS-POINT OR SNUM-DIGIT(WS-I) NOT = "0"
               CONTINUE
           END-PERFORM.

      * The last one: zeros at the end of the fraction are dropped.
       FIND-LAST-DIGIT.
           PERFORM VARYING WS-END FROM 38 BY -1
                   UNTIL WS-END <= WS-POINT
                       OR SNUM-DIGIT(WS-END) NOT = "0"
               CONTINUE
           END-PERFORM
      *    With no digits before the point (scale 38), zero is "0.0".
           IF WS-END = 0
               MOVE 1 TO WS-END
           END-IF.

       APPEND-CHAR.
           ADD 1 TO SNUM-LEN
           MOVE WS-CHAR TO SNUM-TEXT(SNUM-LEN:1).

      *----------------------------------------------------------------*
      * Text to digits: "-12.345", "1.5e-07", "  42 ".                 *
      *----------------------------------------------------------------*
       PARSE-NUMBER.
           MOVE "+" TO SNUM-SIGN
           MOVE WS-ZEROS TO SNUM-VALUE(2:38)
           PERFORM TRIM-TEXT
           PERFORM READ-SIGN
           PERFORM READ-DIGITS
           PERFORM READ-EXPONENT
           IF WS-SEEN-DIGIT = "N" OR WS-I <= WS-END
               SET SNUM-NOT-NUMBER TO TRUE
           ELSE
               IF SNUM-IS-APPROX AND WS-COUNT > 15
                   PERFORM ROUND-TO-15
               END-IF
               PERFORM PLACE-DIGITS
               IF SNUM-OK
                   PERFORM CHECK-SIGN
               END-IF
               IF SNUM-OK AND SNUM-BYTES > 0
                   PERFORM CHECK-BINARY-RANGE
               END-IF
           END-IF
           IF NOT SNUM-OK
               MOVE "+" TO SNUM-SIGN
               MOVE WS-ZEROS TO SNUM-VALUE(2:38)
           END-IF.

      * WS-I to the first character, WS-END to the last.
       TRIM-TEXT.
           MOVE SNUM-LEN TO WS-END
           PERFORM VARYING WS-END FROM WS-END BY -1
                   UNTIL WS-END < 1 OR SNUM-TEXT(WS-END:1) NOT = SPACE
               CONTINUE
           END-PERFORM
           PERFORM VARYING WS-I FROM 1 BY 1
                   UNTIL WS-I > WS-END OR SNUM-TEXT(WS-I:1) NOT = SPACE
               CONTINUE
           END-PERFORM.

       READ-SIGN.
           MOVE "N" TO WS-NEGATIVE
           PERFORM NEXT-CHAR
           IF WS-CHAR = "-"
               MOVE "Y" TO WS-NEGATIVE
           END-IF
           IF WS-CHAR = "-" OR WS-CHAR = "+"
               ADD 1 TO WS-I
           END-IF.

      * The character at WS-I, or a space past the end.
       NEXT-CHAR.
           IF WS-I > WS-END
               MOVE SPACE TO WS-CHAR
           ELSE
               MOVE SNUM-TEXT(WS-I:1) TO WS-CHAR
           END-IF.

       READ-DIGITS.
           MOVE 0 TO WS-COUNT
           MOVE 0 TO WS-WHOLE
           MOVE "N" TO WS-SEEN-DIGIT
           MOVE "N" TO WS-SEEN-POINT
           PERFORM NEXT-CHAR
           PERFORM UNTIL (WS-CHAR < "0" OR WS-CHAR > "9")
                   AND (WS-CHAR NOT = "." OR WS-SEEN-POINT = "Y")
               IF WS-CHAR = "."
                   MOVE "Y" TO WS-SEEN-POINT
               ELSE
                   MOVE "Y" TO WS-SEEN-DIGIT
                   PERFORM KEEP-DIGIT
               END-IF
               ADD 1 TO WS-I
               PERFORM NEXT-CHAR
           END-PERFORM.

      * Leading zeros aren't kept, but after the point they count.
       KEEP-DIGIT.
           IF WS-COUNT > 0 OR WS-CHAR NOT = "0"
               ADD 1 TO WS-COUNT
               MOVE WS-CHAR(1:1) TO WS-DIGIT(WS-COUNT)
               IF WS-SEEN-POINT = "N"
                   ADD 1 TO WS-WHOLE
               END-IF
           ELSE
               IF WS-SEEN-POINT = "Y"
                   SUBTRACT 1 FROM WS-WHOLE
               END-IF
           END-IF.

      * An "e" with no digits after it leaves WS-I before the end, which
      * PARSE-NUMBER reports as not a number.
       READ-EXPONENT.
           IF WS-CHAR = "e" OR WS-CHAR = "E"
               MOVE WS-I TO WS-J
               MOVE 0 TO WS-EXPONENT
               ADD 1 TO WS-I
               PERFORM NEXT-CHAR
               MOVE WS-CHAR TO WS-EXP-SIGN
               IF WS-CHAR = "-" OR WS-CHAR = "+"
                   ADD 1 TO WS-I
                   PERFORM NEXT-CHAR
               END-IF
               IF WS-CHAR < "0" OR WS-CHAR > "9"
                   MOVE WS-J TO WS-I
               END-IF
               PERFORM UNTIL WS-CHAR < "0" OR WS-CHAR > "9"
                   IF WS-EXPONENT < 1000
                       COMPUTE WS-EXPONENT =
                           WS-EXPONENT * 10 + WS-CHAR-9
                   END-IF
                   ADD 1 TO WS-I
                   PERFORM NEXT-CHAR
               END-PERFORM
               IF WS-EXP-SIGN = "-"
                   SUBTRACT WS-EXPONENT FROM WS-WHOLE
               ELSE
                   ADD WS-EXPONENT TO WS-WHOLE
               END-IF
           END-IF.

      * A double holds 15 decimal digits; 0.30000000000000004 is 0.3
      * and 28.499999999999996 is 28.5. Cutting the noise off instead
      * would lose a cent.
       ROUND-TO-15.
           MOVE 15 TO WS-COUNT
           IF WS-DIGIT(16) >= "5"
               MOVE "Y" TO WS-CARRY
               PERFORM VARYING WS-J FROM 15 BY -1
                       UNTIL WS-J < 1 OR WS-CARRY = "N"
                   IF WS-DIGIT(WS-J) = "9"
                       MOVE "0" TO WS-DIGIT(WS-J)
                   ELSE
                       MOVE WS-DIGIT(WS-J) TO WS-CHAR
                       ADD 1 TO WS-CHAR-9
                       MOVE WS-CHAR(1:1) TO WS-DIGIT(WS-J)
                       MOVE "N" TO WS-CARRY
                   END-IF
               END-PERFORM
               IF WS-CARRY = "Y"
                   MOVE "1" TO WS-DIGIT(1)
                   ADD 1 TO WS-WHOLE
               END-IF
           END-IF.

      * Digit WS-J goes to position WS-POINT + WS-J. Off the left end
      * of the host variable is an overflow, off the right end is cut.
       PLACE-DIGITS.
           COMPUTE WS-POINT = 38 - SNUM-SCALE - WS-WHOLE
           PERFORM VARYING WS-J FROM 1 BY 1 UNTIL WS-J > WS-COUNT
               IF WS-DIGIT(WS-J) NOT = "0"
                   COMPUTE WS-I = WS-POINT + WS-J
                   EVALUATE TRUE
                       WHEN WS-I <= 38 - SNUM-DIGITS
                           SET SNUM-OVERFLOW TO TRUE
                       WHEN WS-I > 38
                           SET SNUM-WAS-CUT TO TRUE
                       WHEN OTHER
                           MOVE WS-DIGIT(WS-J) TO SNUM-DIGIT(WS-I)
                   END-EVALUATE
               END-IF
           END-PERFORM.

      * There is no minus zero, and an unsigned item can't be negative.
       CHECK-SIGN.
           IF WS-NEGATIVE = "Y" AND SNUM-VALUE(2:38) NOT = WS-ZEROS
               IF SNUM-IS-SIGNED
                   MOVE "-" TO SNUM-SIGN
               ELSE
                   SET SNUM-OVERFLOW TO TRUE
               END-IF
           END-IF.

       CHECK-BINARY-RANGE.
           MOVE WS-ZEROS TO WS-LIMIT
           EVALUATE TRUE
               WHEN SNUM-BYTES = 1 AND SNUM-IS-SIGNED
                   MOVE "127" TO WS-LIMIT(36:3)
               WHEN SNUM-BYTES = 1
                   MOVE "255" TO WS-LIMIT(36:3)
               WHEN SNUM-BYTES = 2 AND SNUM-IS-SIGNED
                   MOVE "32767" TO WS-LIMIT(34:5)
               WHEN SNUM-BYTES = 2
                   MOVE "65535" TO WS-LIMIT(34:5)
               WHEN SNUM-BYTES = 4 AND SNUM-IS-SIGNED
                   MOVE "2147483647" TO WS-LIMIT(29:10)
               WHEN SNUM-BYTES = 4
                   MOVE "4294967295" TO WS-LIMIT(29:10)
               WHEN SNUM-IS-SIGNED
                   MOVE "9223372036854775807" TO WS-LIMIT(20:19)
               WHEN OTHER
                   MOVE "18446744073709551615" TO WS-LIMIT(19:20)
           END-EVALUATE
      *    Two's complement has one more negative value: 127 but -128.
      *    Every signed limit ends in 7, so no carry is needed.
           IF SNUM-SIGN = "-"
               MOVE "8" TO WS-LIMIT(38:1)
           END-IF
           IF SNUM-VALUE(2:38) > WS-LIMIT
               SET SNUM-OVERFLOW TO TRUE
           END-IF.
