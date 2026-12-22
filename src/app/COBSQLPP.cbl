      *================================================================*
      * SPDX-License-Identifier: MIT                                   *
      * COBSQLPP -- translates EXEC SQL in a COBOL program to CALLs.   *
      * Component: app (project.yaml). Usage:                          *
      *   cobsqlpp [-I dir] [-o out.cob] [-m map] [--free] prog.sqb    *
      * Contract: specs/implemented/translator/SPEC.md                 *
      *                                                                *
      * Every line is read into IL-TEXT, split into tokens by SQLTOK   *
      * and written to OL-TEXT, unchanged unless it is in an EXEC SQL. *
      * Those become comments, followed by the CALLs. The descriptors  *
      * the CALLs need go into WORKING-STORAGE at the end, when every  *
      * statement of the program is known.                             *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. COBSQLPP.
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT IN-FILE ASSIGN TO WS-IN-PATH
               ORGANIZATION IS LINE SEQUENTIAL
               FILE STATUS IS WS-IN-STATUS.
           SELECT OUT-FILE ASSIGN TO WS-OUT-PATH
               ORGANIZATION IS LINE SEQUENTIAL
               FILE STATUS IS WS-OUT-STATUS.
           SELECT MAP-FILE ASSIGN TO WS-MAP-PATH
               ORGANIZATION IS LINE SEQUENTIAL
               FILE STATUS IS WS-OUT-STATUS.
       DATA DIVISION.
       FILE SECTION.
       FD  IN-FILE.
       01  IN-REC                      PIC X(256).
       FD  OUT-FILE.
       01  OUT-REC                     PIC X(256).
       FD  MAP-FILE.
       01  MAP-REC                     PIC X(300).
       WORKING-STORAGE SECTION.
       COPY STOKREC.
       COPY SPICREC.
       78  MAX-LINES                   VALUE 40000.
       78  MAX-ITEMS                   VALUE 8000.
       78  MAX-TOKENS                  VALUE 4000.
       78  MAX-FILES                   VALUE 100.
       01  WS-VERSION                  PIC X(20) VALUE "cobsqlpp 0.1.0".
       01  WS-IN-PATH                  PIC X(512).
       01  WS-OUT-PATH                 PIC X(512) VALUE SPACES.
       01  WS-MAP-PATH                 PIC X(512) VALUE SPACES.
       01  WS-MAIN-PATH                PIC X(512) VALUE SPACES.
       01  WS-IN-STATUS                PIC XX.
       01  WS-OUT-STATUS               PIC XX.
       01  WS-ARGUMENTS.
           05  WS-ARG-COUNT            PIC S9(4) COMP-5.
           05  WS-ARG-AT               PIC S9(4) COMP-5.
           05  WS-ARG                  PIC X(512).
       01  WS-INCLUDE-DIRS.
           05  WS-DIR-COUNT            PIC S9(4) COMP-5 VALUE 0.
           05  WS-DIR                  PIC X(256) OCCURS 20 TIMES.
       01  WS-ERRORS                   PIC S9(9) COMP-5 VALUE 0.
       01  WS-MSG                      PIC X(200) VALUE SPACES.
       01  WS-I                        PIC S9(9) COMP-5.
       01  WS-J                        PIC S9(9) COMP-5.
       01  WS-K                        PIC S9(9) COMP-5.
       01  WS-N                        PIC S9(9) COMP-5.
       01  WS-LEN                      PIC S9(9) COMP-5.
       01  WS-ED                       PIC Z(8)9.
       01  WS-ED-2                     PIC Z(8)9.
      *----------------------------------------------------------------*
      * Input: the source and the members it INCLUDEs, a stack.        *
      *----------------------------------------------------------------*
       01  WS-FILES.
           05  FI-COUNT                PIC S9(4) COMP-5 VALUE 0.
           05  FI-PATH                 PIC X(256) OCCURS MAX-FILES.
       01  WS-IN-LINES.
           05  IL-COUNT                PIC S9(9) COMP-5 VALUE 0.
           05  IL-TEXT                 PIC X(256) OCCURS MAX-LINES.
       01  WS-FRAMES.
           05  FR-DEPTH                PIC S9(4) COMP-5 VALUE 0.
           05  FR                      OCCURS 16 TIMES.
               10  FR-FIRST            PIC S9(9) COMP-5.
               10  FR-NEXT             PIC S9(9) COMP-5.
               10  FR-LAST             PIC S9(9) COMP-5.
               10  FR-FILE             PIC S9(4) COMP-5.
               10  FR-FREE             PIC X.
      *            "Y": a COPY, read for its declarations, not written.
               10  FR-SCAN             PIC X.
       01  WS-PUSH-PATH                PIC X(512).
       01  WS-PUSH-SCAN                PIC X.
       01  WS-PUSH-PENDING             PIC X VALUE "N".
       01  WS-MEMBER                   PIC X(256).
       01  WS-DIRECTORY                PIC X(256).
       01  WS-SUFFIX                   PIC X(4).
       01  WS-FOUND                    PIC X.
      * The line being read.
       01  WS-LINE                     PIC X(256).
       01  WS-LINE-NO                  PIC S9(9) COMP-5 VALUE 0.
       01  WS-LINE-FILE                PIC S9(4) COMP-5 VALUE 1.
       01  WS-FREE                     PIC X VALUE "N".
           88  FREE-FORMAT                 VALUE "Y".
       01  WS-SCAN                     PIC X VALUE "N".
           88  SCAN-ONLY                   VALUE "Y".
       01  WS-MORE                     PIC X VALUE "Y".
           88  NO-MORE-LINES               VALUE "N".
      * First column of the line not yet written.
       01  WS-SEGMENT                  PIC S9(4) COMP-5.
      *----------------------------------------------------------------*
      * Where in the program we are                                    *
      *----------------------------------------------------------------*
       01  WS-WORD                     PIC X(256).
       01  WS-PREV-WORD                PIC X(256) VALUE SPACES.
       01  WS-DIVISION                 PIC X VALUE SPACE.
           88  IN-DATA                     VALUE "D".
           88  IN-PROCEDURE                VALUE "P".
       01  WS-PROGRAM.
           05  WS-PROGRAM-NAME         PIC X(32) VALUE SPACES.
           05  WS-NAME-NEXT            PIC X VALUE "N".
           05  WS-ENDING               PIC X VALUE "N".
           05  WS-HAS-SQLCA            PIC X VALUE "N".
           05  WS-HAS-DATA             PIC X VALUE "N".
           05  WS-HAS-WS               PIC X VALUE "N".
       01  WS-INSERT-AT                PIC S9(9) COMP-5 VALUE 0.
       01  WS-WHENEVER.
           05  WH-NOT-FOUND            PIC X(80) VALUE SPACES.
           05  WH-SQLERROR             PIC X(80) VALUE SPACES.
           05  WH-SQLWARNING           PIC X(80) VALUE SPACES.
       01  WS-ACTION                   PIC X(80).
       01  WS-SAVED-NAME               PIC X(80).
      *----------------------------------------------------------------*
      * Data items, for the host variables                             *
      *----------------------------------------------------------------*
       01  WS-ENTRY.
           05  DE-PART                 PIC X VALUE "3".
               88  DE-WANTS-LEVEL          VALUE "0".
               88  DE-WANTS-NAME           VALUE "1".
               88  DE-IN-CLAUSES           VALUE "2".
               88  DE-SKIPS                VALUE "3".
               88  DE-IN-COPY              VALUE "4".
           05  DE-LEVEL                PIC 9(2).
           05  DE-NAME                 PIC X(31).
           05  DE-USAGE                PIC X(20).
           05  DE-UNSIGNED             PIC X.
           05  DE-PICTURE              PIC X(50).
           05  DE-PIC-NEXT             PIC X VALUE "N".
           05  DE-OCCURS               PIC X.
           05  DE-REDEFINES            PIC X.
           05  DE-ODD                  PIC X.
           05  DE-COPY                 PIC X(256).
           05  DE-REPLACING            PIC X.
       01  WS-ITEMS.
           05  DI-COUNT                PIC S9(9) COMP-5 VALUE 0.
           05  DI                      OCCURS MAX-ITEMS TIMES.
               10  DI-LEVEL            PIC 9(2).
               10  DI-NAME             PIC X(31).
               10  DI-PARENT           PIC S9(9) COMP-5.
      *            Group, Character, Number, Varchar, or Unusable
               10  DI-KIND             PIC X.
               10  DI-SIZE             PIC 9(5).
               10  DI-SCALE            PIC 9(2).
               10  DI-SIGNED           PIC X.
               10  DI-BYTES            PIC 9.
               10  DI-OCCURS           PIC X.
               10  DI-REDEFINES        PIC X.
               10  DI-USAGE            PIC X(20).
       01  WS-PARENT                   PIC S9(9) COMP-5.
      *----------------------------------------------------------------*
      * The EXEC SQL statement: its tokens                             *
      *----------------------------------------------------------------*
       01  WS-EXEC                     PIC X VALUE "N".
           88  IN-EXEC                     VALUE "Y".
       01  WS-EXEC-LINE                PIC S9(9) COMP-5.
       01  WS-LAST-LINE                PIC S9(9) COMP-5.
       01  WS-TOKENS.
           05  TK-COUNT                PIC S9(9) COMP-5.
           05  TK                      OCCURS MAX-TOKENS TIMES.
               10  TK-TYPE             PIC X.
               10  TK-SPACED           PIC X.
               10  TK-AT               PIC S9(9) COMP-5.
               10  TK-SIZE             PIC S9(9) COMP-5.
      *            In capitals, to compare; TX-TEXT has the original.
               10  TK-WORD             PIC X(32).
       01  WS-TOKEN-TEXT.
           05  TX-USED                 PIC S9(9) COMP-5.
           05  TX-TEXT                 PIC X(64000).
      * The token being looked at, and one past the last to copy.
       01  WS-T                        PIC S9(9) COMP-5.
       01  WS-T-END                    PIC S9(9) COMP-5.
       01  WS-INTO-AT                  PIC S9(9) COMP-5.
       01  WS-AFTER-INTO               PIC S9(9) COMP-5.
       01  WS-SKIP                     PIC S9(9) COMP-5.
       01  WS-DEPTH                    PIC S9(9) COMP-5.
       01  WS-LIST                     PIC X.
           88  LIST-DONE                   VALUE "N".
       01  WS-NAME                     PIC X(80).
       01  WS-NAME-LEN                 PIC S9(4) COMP-5.
      * The SQL being built.
       01  WS-SQL                      PIC X(32000).
       01  WS-SQL-LEN                  PIC S9(9) COMP-5.
       01  WS-PIECE                    PIC X(32000).
       01  WS-PIECE-LEN                PIC S9(9) COMP-5.
       01  WS-SPACED                   PIC X.
      * Its host variables, in order: Input or Output.
       01  WS-HOSTS.
           05  HV-COUNT                PIC S9(9) COMP-5.
           05  HV                      OCCURS 500 TIMES.
               10  HV-WAY              PIC X.
               10  HV-ITEM             PIC S9(9) COMP-5.
               10  HV-INDICATOR        PIC S9(9) COMP-5.
       01  WS-WAY                      PIC X.
       01  WS-ITEM                     PIC S9(9) COMP-5.
       01  WS-GROUP                    PIC S9(9) COMP-5.
       01  WS-INDICATOR                PIC S9(9) COMP-5.
       01  WS-MARKERS                  PIC S9(9) COMP-5.
       01  WS-LAST-ITEM                PIC S9(9) COMP-5.
       01  WS-MATCHES                  PIC S9(9) COMP-5.
       01  WS-LOOK-FOR                 PIC X(80).
       01  WS-PARTS.
           05  WS-PART-COUNT           PIC S9(4) COMP-5.
           05  WS-PART                 PIC X(31) OCCURS 10 TIMES.
       01  WS-Q                        PIC S9(4) COMP-5.
       01  WS-REF                      PIC X(400).
       01  WS-REF-AT                   PIC S9(9) COMP-5.
      *----------------------------------------------------------------*
      * What the program needs in WORKING-STORAGE                      *
      *----------------------------------------------------------------*
       01  WS-STATEMENTS.
           05  ST-POOL-USED            PIC S9(9) COMP-5 VALUE 0.
           05  ST-POOL                 PIC X(1000000).
           05  ST-COUNT                PIC S9(9) COMP-5 VALUE 0.
           05  ST                      OCCURS 3000 TIMES.
               10  ST-OP               PIC X(8).
               10  ST-NAME             PIC X(30).
               10  ST-CURSOR           PIC S9(9) COMP-5.
               10  ST-AT               PIC S9(9) COMP-5.
               10  ST-LEN              PIC S9(9) COMP-5.
       01  WS-CURSORS.
           05  CU-COUNT                PIC S9(9) COMP-5 VALUE 0.
           05  CU-HOST-COUNT           PIC S9(9) COMP-5 VALUE 0.
           05  CU                      OCCURS 200 TIMES.
               10  CU-NAME             PIC X(30).
               10  CU-HOLD             PIC X.
               10  CU-UPDATABLE        PIC X.
               10  CU-LOCK             PIC X.
               10  CU-DYNAMIC          PIC X.
               10  CU-AT               PIC S9(9) COMP-5.
               10  CU-LEN              PIC S9(9) COMP-5.
               10  CU-FIRST-HOST       PIC S9(9) COMP-5.
               10  CU-HOSTS            PIC S9(9) COMP-5.
           05  CV                      OCCURS 2000 TIMES.
               10  CV-ITEM             PIC S9(9) COMP-5.
               10  CV-INDICATOR        PIC S9(9) COMP-5.
       01  WS-C                        PIC S9(9) COMP-5.
       01  WS-OP                       PIC X(8).
       01  WS-VARIABLES.
           05  VD-COUNT                PIC S9(9) COMP-5 VALUE 0.
           05  VD                      PIC X(59) OCCURS 3000 TIMES.
      * The fields of CSQL-VAR (CSQLREC.cpy).
       01  WS-DESCRIPTOR.
           05  DS-OP                   PIC X(8).
           05  DS-TYPE                 PIC X.
           05  DS-SIZE                 PIC 9(5).
           05  DS-SCALE                PIC 9(2).
           05  DS-SIGNED               PIC X.
           05  DS-BYTES                PIC 9.
           05  DS-INDICATOR            PIC X.
           05  DS-NAME                 PIC X(40).
      * WS-BUFFER(n + 1) is "Y" when CSQL-Nn, for scale n, is used.
       01  WS-BUFFERS.
           05  WS-BUFFER               PIC X OCCURS 39 TIMES.
      *----------------------------------------------------------------*
      * Output: the lines, and what to insert after which of them      *
      *----------------------------------------------------------------*
       01  WS-OUT-LINES.
           05  OL-COUNT                PIC S9(9) COMP-5 VALUE 0.
           05  OL                      OCCURS MAX-LINES TIMES.
               10  OL-FILE             PIC S9(4) COMP-5.
               10  OL-LINE             PIC S9(9) COMP-5.
               10  OL-TEXT             PIC X(256).
       01  WS-GENERATED.
           05  GL-COUNT                PIC S9(9) COMP-5 VALUE 0.
           05  GL-TEXT                 PIC X(80) OCCURS MAX-LINES TIMES.
       01  WS-INSERTS.
           05  NS-COUNT                PIC S9(4) COMP-5 VALUE 0.
           05  NS                      OCCURS 200 TIMES.
               10  NS-AFTER            PIC S9(9) COMP-5.
               10  NS-FIRST            PIC S9(9) COMP-5.
               10  NS-LAST             PIC S9(9) COMP-5.
       01  WS-TO-STORAGE               PIC X VALUE "N".
       01  WS-CODE                     PIC X(1000).
       01  WS-CODE-LEN                 PIC S9(9) COMP-5.
       01  WS-COL                      PIC S9(4) COMP-5.
       01  WS-QUOTED                   PIC X.
       01  WS-FROM                     PIC S9(9) COMP-5.
       01  WS-UNTIL                    PIC S9(9) COMP-5.
       01  WS-OUT                      PIC X(256).
       PROCEDURE DIVISION.
       MAIN-LOGIC.
           MOVE ALL "N" TO WS-BUFFERS
           PERFORM READ-ARGUMENTS
           MOVE WS-MAIN-PATH TO WS-PUSH-PATH
           MOVE "N" TO WS-PUSH-SCAN
           PERFORM PUSH-FILE
           PERFORM READ-LINE
           PERFORM UNTIL NO-MORE-LINES
               PERFORM TRANSLATE-LINE
               PERFORM READ-LINE
           END-PERFORM
           IF IN-EXEC
               MOVE WS-EXEC-LINE TO WS-LINE-NO
               MOVE "EXEC SQL without END-EXEC" TO WS-MSG
               PERFORM REPORT-ERROR
           END-IF
           PERFORM FINISH-PROGRAM
           IF WS-ERRORS = 0
               PERFORM WRITE-OUTPUT
               MOVE 0 TO RETURN-CODE
           ELSE
               MOVE 1 TO RETURN-CODE
           END-IF
           STOP RUN.

      *----------------------------------------------------------------*
      * Arguments                                                      *
      *----------------------------------------------------------------*
       READ-ARGUMENTS.
           ACCEPT WS-ARG-COUNT FROM ARGUMENT-NUMBER
           MOVE 0 TO WS-ARG-AT
           PERFORM UNTIL WS-ARG-AT >= WS-ARG-COUNT
               PERFORM NEXT-ARGUMENT
               EVALUATE WS-ARG
                   WHEN "-I"
                       PERFORM NEXT-ARGUMENT
                       IF WS-DIR-COUNT < 20
                           ADD 1 TO WS-DIR-COUNT
                           MOVE WS-ARG TO WS-DIR(WS-DIR-COUNT)
                       END-IF
                   WHEN "-o"
                       PERFORM NEXT-ARGUMENT
                       MOVE WS-ARG TO WS-OUT-PATH
                   WHEN "-m"
                       PERFORM NEXT-ARGUMENT
                       MOVE WS-ARG TO WS-MAP-PATH
                   WHEN "--free"
                       SET FREE-FORMAT TO TRUE
                   WHEN "--fixed"
                       MOVE "N" TO WS-FREE
                   WHEN "--version"
                       DISPLAY FUNCTION TRIM(WS-VERSION)
                       STOP RUN
                   WHEN "--help"
                       PERFORM SHOW-USAGE
                       STOP RUN
                   WHEN OTHER
                       IF WS-ARG(1:1) = "-" OR WS-MAIN-PATH NOT = SPACES
                           PERFORM REFUSE-ARGUMENT
                       END-IF
                       MOVE WS-ARG TO WS-MAIN-PATH
               END-EVALUATE
           END-PERFORM
           IF WS-MAIN-PATH = SPACES
               PERFORM SHOW-USAGE
               MOVE 2 TO RETURN-CODE
               STOP RUN
           END-IF.

       NEXT-ARGUMENT.
           ADD 1 TO WS-ARG-AT
           MOVE SPACES TO WS-ARG
           IF WS-ARG-AT <= WS-ARG-COUNT
               ACCEPT WS-ARG FROM ARGUMENT-VALUE
           END-IF.

       REFUSE-ARGUMENT.
           DISPLAY "cobsqlpp: unexpected argument "
               FUNCTION TRIM(WS-ARG) UPON SYSERR
           MOVE 2 TO RETURN-CODE
           STOP RUN.

       SHOW-USAGE.
           DISPLAY "usage: cobsqlpp [options] program.sqb"
           DISPLAY "  Translates EXEC SQL to CALL ""COBSQL""."
           DISPLAY "  -o FILE   write the COBOL here (default stdout)"
           DISPLAY "  -I DIR    look for INCLUDE and COPY members here"
           DISPLAY "  -m FILE   write, for each output line, its source"
           DISPLAY "  --free    the source is in free format".

      *----------------------------------------------------------------*
      * Reading                                                        *
      *----------------------------------------------------------------*
      * Loads WS-PUSH-PATH on top of the stack; its lines come next.
       PUSH-FILE.
           MOVE WS-PUSH-PATH TO WS-IN-PATH
           OPEN INPUT IN-FILE
           IF WS-IN-STATUS(1:1) NOT = "0"
               STRING "cannot read " FUNCTION TRIM(WS-PUSH-PATH)
                   DELIMITED BY SIZE INTO WS-MSG
               PERFORM REPORT-ERROR
           ELSE
               IF FR-DEPTH >= 16 OR FI-COUNT >= MAX-FILES
                   MOVE "too many INCLUDEs, or one that includes itself"
                       TO WS-MSG
                   PERFORM REPORT-ERROR
               ELSE
                   PERFORM LOAD-FILE
               END-IF
               CLOSE IN-FILE
           END-IF.

       LOAD-FILE.
           ADD 1 TO FI-COUNT
           MOVE WS-PUSH-PATH TO FI-PATH(FI-COUNT)
           ADD 1 TO FR-DEPTH
           COMPUTE FR-FIRST(FR-DEPTH) = IL-COUNT + 1
           MOVE FR-FIRST(FR-DEPTH) TO FR-NEXT(FR-DEPTH)
           MOVE FI-COUNT TO FR-FILE(FR-DEPTH)
           MOVE WS-FREE TO FR-FREE(FR-DEPTH)
           MOVE WS-PUSH-SCAN TO FR-SCAN(FR-DEPTH)
           READ IN-FILE AT END MOVE "10" TO WS-IN-STATUS END-READ
           PERFORM UNTIL WS-IN-STATUS = "10" OR IL-COUNT >= MAX-LINES
               ADD 1 TO IL-COUNT
               MOVE IN-REC TO IL-TEXT(IL-COUNT)
               READ IN-FILE AT END MOVE "10" TO WS-IN-STATUS END-READ
           END-PERFORM
           MOVE IL-COUNT TO FR-LAST(FR-DEPTH)
           IF IL-COUNT >= MAX-LINES
               MOVE "more than 40000 lines" TO WS-MSG
               PERFORM REPORT-ERROR
           END-IF.

       READ-LINE.
           IF WS-PUSH-PENDING = "Y"
               MOVE "N" TO WS-PUSH-PENDING
               PERFORM PUSH-FILE
           END-IF
           PERFORM UNTIL FR-DEPTH = 0
                   OR FR-NEXT(FR-DEPTH) <= FR-LAST(FR-DEPTH)
               COMPUTE IL-COUNT = FR-FIRST(FR-DEPTH) - 1
               SUBTRACT 1 FROM FR-DEPTH
           END-PERFORM
           IF FR-DEPTH = 0
               SET NO-MORE-LINES TO TRUE
           ELSE
               MOVE IL-TEXT(FR-NEXT(FR-DEPTH)) TO WS-LINE
               COMPUTE WS-LINE-NO =
                   FR-NEXT(FR-DEPTH) - FR-FIRST(FR-DEPTH) + 1
               MOVE FR-FILE(FR-DEPTH) TO WS-LINE-FILE
               MOVE FR-SCAN(FR-DEPTH) TO WS-SCAN
               MOVE FR-FREE(FR-DEPTH) TO WS-FREE
               ADD 1 TO FR-NEXT(FR-DEPTH)
           END-IF.

      * Looks for WS-MEMBER in the directory of the source, then in
      * each -I directory, as it is and with the usual suffixes.
       FIND-MEMBER.
           MOVE "N" TO WS-FOUND
           MOVE WS-MAIN-PATH TO WS-DIRECTORY
           PERFORM VARYING WS-I FROM 256 BY -1
                   UNTIL WS-I = 0 OR WS-DIRECTORY(WS-I:1) = "/"
               MOVE SPACE TO WS-DIRECTORY(WS-I:1)
           END-PERFORM
           PERFORM TRY-DIRECTORY
           PERFORM VARYING WS-K FROM 1 BY 1
                   UNTIL WS-K > WS-DIR-COUNT OR WS-FOUND = "Y"
               MOVE SPACES TO WS-DIRECTORY
               STRING FUNCTION TRIM(WS-DIR(WS-K)) "/"
                   DELIMITED BY SIZE INTO WS-DIRECTORY
               PERFORM TRY-DIRECTORY
           END-PERFORM.

       TRY-DIRECTORY.
           PERFORM VARYING WS-J FROM 1 BY 1
                   UNTIL WS-J > 6 OR WS-FOUND = "Y"
               EVALUATE WS-J
                   WHEN 1 MOVE SPACES TO WS-SUFFIX
                   WHEN 2 MOVE ".cpy" TO WS-SUFFIX
                   WHEN 3 MOVE ".CPY" TO WS-SUFFIX
                   WHEN 4 MOVE ".cbl" TO WS-SUFFIX
                   WHEN 5 MOVE ".dcl" TO WS-SUFFIX
                   WHEN 6 MOVE ".cob" TO WS-SUFFIX
               END-EVALUATE
               MOVE SPACES TO WS-PUSH-PATH
               STRING WS-DIRECTORY DELIMITED BY SPACE
                   WS-MEMBER DELIMITED BY SPACE
                   WS-SUFFIX DELIMITED BY SPACE INTO WS-PUSH-PATH
               MOVE WS-PUSH-PATH TO WS-IN-PATH
               OPEN INPUT IN-FILE
               IF WS-IN-STATUS(1:1) = "0"
                   MOVE "Y" TO WS-FOUND
                   CLOSE IN-FILE
               END-IF
           END-PERFORM.

      *----------------------------------------------------------------*
      * One line                                                       *
      *----------------------------------------------------------------*
       TRANSLATE-LINE.
           MOVE FUNCTION UPPER-CASE(WS-LINE) TO WS-OUT
           MOVE 0 TO WS-I
           INSPECT WS-OUT TALLYING WS-I FOR ALL ">>SOURCE"
           EVALUATE TRUE
               WHEN WS-I > 0
                   PERFORM CHANGE-FORMAT
                   PERFORM COPY-LINE
               WHEN NOT FREE-FORMAT
                       AND (WS-LINE(7:1) = "*" OR "/" OR "$")
                   PERFORM COPY-LINE
               WHEN OTHER
                   PERFORM SCAN-LINE
           END-EVALUATE
           IF WS-ENDING = "Y"
               PERFORM FINISH-PROGRAM
           END-IF.

       CHANGE-FORMAT.
           MOVE 0 TO WS-I
           INSPECT WS-OUT TALLYING WS-I FOR ALL "FREE"
           IF WS-I > 0
               MOVE "Y" TO FR-FREE(FR-DEPTH)
           ELSE
               MOVE "N" TO FR-FREE(FR-DEPTH)
           END-IF.

       COPY-LINE.
           MOVE WS-LINE TO WS-OUT
           PERFORM ADD-LINE.

       SCAN-LINE.
           MOVE WS-LINE TO STOK-LINE
           IF FREE-FORMAT
               MOVE 256 TO WS-LEN
           ELSE
               MOVE SPACES TO STOK-LINE(1:7)
               MOVE SPACES TO STOK-LINE(73:)
               MOVE 72 TO WS-LEN
           END-IF
           PERFORM VARYING WS-LEN FROM WS-LEN BY -1
                   UNTIL WS-LEN = 0 OR STOK-LINE(WS-LEN:1) NOT = SPACE
               CONTINUE
           END-PERFORM
           MOVE WS-LEN TO STOK-LEN
           MOVE 1 TO STOK-POS
           MOVE 1 TO WS-SEGMENT
           PERFORM NEXT-TOKEN
           PERFORM UNTIL STOK-END
               IF IN-EXEC
                   PERFORM TAKE-SQL-TOKEN
               ELSE
                   PERFORM TAKE-COBOL-TOKEN
               END-IF
               PERFORM NEXT-TOKEN
           END-PERFORM
           PERFORM FINISH-LINE.

       NEXT-TOKEN.
           EVALUATE TRUE
               WHEN IN-EXEC
                   SET STOK-SQL TO TRUE
               WHEN DE-PIC-NEXT = "Y"
                   SET STOK-PICTURE TO TRUE
               WHEN OTHER
                   SET STOK-COBOL TO TRUE
           END-EVALUATE
           CALL "SQLTOK" USING STOK-REC
           IF NOT STOK-OK AND IN-EXEC
               MOVE "a string must end on the line it starts on"
                   TO WS-MSG
               PERFORM REPORT-ERROR
           END-IF
           MOVE SPACES TO WS-WORD
           IF NOT STOK-END
               MOVE FUNCTION UPPER-CASE(
                   STOK-LINE(STOK-START:STOK-SIZE)) TO WS-WORD
           END-IF.

      * What is left of the line goes out as it was; after an END-EXEC
      * that is mostly a period, which joins the last CALL.
       FINISH-LINE.
           EVALUATE TRUE
               WHEN IN-EXEC
                   PERFORM COMMENT-SEGMENT
               WHEN WS-SEGMENT = 1
                   PERFORM COPY-LINE
               WHEN WS-SEGMENT > STOK-LEN
                   CONTINUE
               WHEN FUNCTION TRIM(STOK-LINE(WS-SEGMENT:)) = "."
                   IF IN-PROCEDURE
                       PERFORM ADD-PERIOD
                   END-IF
               WHEN OTHER
                   MOVE SPACES TO WS-OUT
                   MOVE STOK-LINE(WS-SEGMENT:) TO WS-OUT(WS-SEGMENT:)
                   PERFORM ADD-LINE
           END-EVALUATE.

       ADD-PERIOD.
           IF NOT SCAN-ONLY AND OL-COUNT > 0
                   AND OL-TEXT(OL-COUNT)(7:1) NOT = "*"
                   AND OL-TEXT(OL-COUNT)(1:2) NOT = "*>"
               PERFORM VARYING WS-I FROM 256 BY -1
                       UNTIL WS-I = 1
                           OR OL-TEXT(OL-COUNT)(WS-I:1) NOT = SPACE
                   CONTINUE
               END-PERFORM
               MOVE "." TO OL-TEXT(OL-COUNT)(WS-I + 1:1)
           END-IF.

      *----------------------------------------------------------------*
      * COBOL tokens                                                   *
      *----------------------------------------------------------------*
       TAKE-COBOL-TOKEN.
           EVALUATE TRUE
               WHEN DE-PIC-NEXT = "Y"
                   PERFORM TAKE-PICTURE
               WHEN STOK-WORD AND WS-WORD = "EXEC"
                   PERFORM START-EXEC
               WHEN WS-NAME-NEXT = "Y" AND NOT STOK-PUNCT
                   PERFORM TAKE-PROGRAM-NAME
               WHEN STOK-WORD
                       AND (WS-WORD = "DIVISION" OR "SECTION")
                   PERFORM ENTER-DIVISION
               WHEN STOK-WORD AND WS-WORD = "PROGRAM-ID"
                   MOVE "Y" TO WS-NAME-NEXT
               WHEN WS-WORD = "PROGRAM" AND WS-PREV-WORD = "END"
                   MOVE "Y" TO WS-ENDING
               WHEN IN-DATA
                   PERFORM TAKE-DATA-TOKEN
           END-EVALUATE
           MOVE WS-WORD TO WS-PREV-WORD.

       TAKE-PROGRAM-NAME.
           MOVE WS-WORD TO WS-PROGRAM-NAME
           INSPECT WS-PROGRAM-NAME REPLACING ALL QUOTE BY SPACE
               ALL "'" BY SPACE
           MOVE FUNCTION TRIM(WS-PROGRAM-NAME) TO WS-PROGRAM-NAME
           MOVE "N" TO WS-NAME-NEXT.

      * Lines are written after they're scanned, so OL-COUNT is still
      * the line before a header here, and + 1 is the header itself.
       ENTER-DIVISION.
           EVALUATE WS-PREV-WORD
               WHEN "IDENTIFICATION"
                   PERFORM START-PROGRAM
               WHEN "ID"
                   PERFORM START-PROGRAM
               WHEN "DATA"
                   SET IN-DATA TO TRUE
                   MOVE "Y" TO WS-HAS-DATA
               WHEN "PROCEDURE"
                   PERFORM MARK-INSERT
                   SET IN-PROCEDURE TO TRUE
               WHEN "WORKING-STORAGE"
                   COMPUTE WS-INSERT-AT = OL-COUNT + 1
                   MOVE "Y" TO WS-HAS-WS
               WHEN "LOCAL-STORAGE"
                   PERFORM MARK-INSERT
               WHEN "LINKAGE"
                   PERFORM MARK-INSERT
               WHEN "REPORT"
                   PERFORM MARK-INSERT
               WHEN "SCREEN"
                   PERFORM MARK-INSERT
           END-EVALUATE
           SET DE-SKIPS TO TRUE.

      * No WORKING-STORAGE SECTION: one goes before this header.
       MARK-INSERT.
           IF WS-HAS-WS = "N" AND WS-INSERT-AT = 0
               MOVE OL-COUNT TO WS-INSERT-AT
           END-IF.

       START-PROGRAM.
           IF WS-PROGRAM-NAME NOT = SPACES
               PERFORM FINISH-PROGRAM
           END-IF
           MOVE SPACE TO WS-DIVISION.

      *----------------------------------------------------------------*
      * Data descriptions                                              *
      *----------------------------------------------------------------*
       TAKE-DATA-TOKEN.
           IF STOK-PUNCT AND WS-WORD = "."
      *        A period with something right after it is in a number.
               IF STOK-POS > STOK-LEN OR STOK-LINE(STOK-POS:1) = SPACE
                   PERFORM END-ENTRY
               END-IF
           ELSE
               EVALUATE TRUE
                   WHEN DE-WANTS-LEVEL
                       PERFORM START-ENTRY
                   WHEN DE-WANTS-NAME
                       PERFORM NAME-ENTRY
                   WHEN DE-IN-CLAUSES
                       PERFORM TAKE-CLAUSE-WORD
                   WHEN DE-IN-COPY
                       IF DE-COPY = SPACES
                           MOVE STOK-LINE(STOK-START:STOK-SIZE)
                               TO DE-COPY
                       ELSE
                           MOVE "Y" TO DE-REPLACING
                       END-IF
               END-EVALUATE
           END-IF.

       START-ENTRY.
           MOVE SPACES TO DE-NAME DE-USAGE DE-PICTURE DE-COPY
           MOVE "N" TO DE-OCCURS DE-ODD DE-UNSIGNED DE-REPLACING
           MOVE "N" TO DE-REDEFINES
           EVALUATE TRUE
               WHEN WS-WORD = "COPY"
                   SET DE-IN-COPY TO TRUE
               WHEN STOK-SIZE <= 2 AND WS-WORD(1:STOK-SIZE) IS NUMERIC
                   COMPUTE DE-LEVEL = FUNCTION NUMVAL(WS-WORD(1:2))
                   SET DE-WANTS-NAME TO TRUE
               WHEN OTHER
                   SET DE-SKIPS TO TRUE
           END-EVALUATE.

      * The name is optional: "05 PIC X(4)." is a FILLER.
       NAME-ENTRY.
           SET DE-IN-CLAUSES TO TRUE
           IF WS-WORD = "PIC" OR "PICTURE" OR "REDEFINES" OR "VALUE"
                   OR "USAGE" OR "OCCURS"
               PERFORM TAKE-CLAUSE-WORD
           ELSE
               MOVE WS-WORD TO DE-NAME
           END-IF.

       TAKE-CLAUSE-WORD.
           EVALUATE TRUE
               WHEN NOT STOK-WORD
                   CONTINUE
               WHEN WS-WORD = "PIC" OR "PICTURE"
                   MOVE "Y" TO DE-PIC-NEXT
               WHEN WS-WORD = "OCCURS"
                   MOVE "Y" TO DE-OCCURS
               WHEN WS-WORD = "REDEFINES"
                   MOVE "Y" TO DE-REDEFINES
               WHEN WS-WORD = "UNSIGNED"
                   MOVE "Y" TO DE-UNSIGNED
               WHEN WS-WORD(1:13) = "COMPUTATIONAL"
                   MOVE "COMP" TO DE-USAGE
                   MOVE WS-WORD(14:3) TO DE-USAGE(5:3)
               WHEN WS-WORD(1:4) = "COMP" AND STOK-SIZE <= 6
                   MOVE WS-WORD TO DE-USAGE
               WHEN WS-WORD = "PACKED-DECIMAL"
                   MOVE "COMP-3" TO DE-USAGE
               WHEN WS-WORD(1:6) = "BINARY"
                   MOVE WS-WORD TO DE-USAGE
               WHEN WS-WORD = "POINTER" OR "INDEX" OR "NATIONAL"
                       OR "FLOAT-SHORT" OR "FLOAT-LONG" OR "SQL"
                   MOVE "Y" TO DE-ODD
           END-EVALUATE.

       TAKE-PICTURE.
           IF WS-WORD NOT = "IS"
               MOVE WS-WORD TO DE-PICTURE
               IF STOK-SIZE > 50
                   MOVE "Y" TO DE-ODD
               END-IF
               MOVE "N" TO DE-PIC-NEXT
           END-IF.

       END-ENTRY.
           IF DE-IN-COPY
               PERFORM SCAN-COPY
           END-IF
           IF (DE-IN-CLAUSES OR DE-WANTS-NAME)
                   AND DE-LEVEL NOT = 66 AND NOT = 78 AND NOT = 88
               PERFORM ADD-ITEM
           END-IF
           SET DE-WANTS-LEVEL TO TRUE.

      * COPY stays for the compiler to expand, but host variables may
      * be declared in it, so its lines are read here too.
       SCAN-COPY.
           INSPECT DE-COPY REPLACING ALL QUOTE BY SPACE ALL "'" BY SPACE
           MOVE FUNCTION TRIM(DE-COPY) TO WS-MEMBER
           IF FUNCTION UPPER-CASE(WS-MEMBER) = "SQLCA"
               MOVE "Y" TO WS-HAS-SQLCA
           ELSE
               IF DE-REPLACING = "N"
                   PERFORM FIND-MEMBER
                   IF WS-FOUND = "Y"
                       MOVE "Y" TO WS-PUSH-SCAN
                       MOVE "Y" TO WS-PUSH-PENDING
                   END-IF
               END-IF
           END-IF.

       ADD-ITEM.
           IF DI-COUNT >= MAX-ITEMS
               MOVE "more than 8000 data items" TO WS-MSG
               PERFORM REPORT-ERROR
           ELSE
               ADD 1 TO DI-COUNT
               MOVE DE-LEVEL TO DI-LEVEL(DI-COUNT)
               IF DE-LEVEL = 77
                   MOVE 1 TO DI-LEVEL(DI-COUNT)
               END-IF
               MOVE DE-NAME TO DI-NAME(DI-COUNT)
               IF DE-NAME = "FILLER"
                   MOVE SPACES TO DI-NAME(DI-COUNT)
               END-IF
               IF DE-NAME = "SQLCA"
                   MOVE "Y" TO WS-HAS-SQLCA
               END-IF
               MOVE DE-OCCURS TO DI-OCCURS(DI-COUNT)
               MOVE DE-REDEFINES TO DI-REDEFINES(DI-COUNT)
               MOVE DE-USAGE TO DI-USAGE(DI-COUNT)
               PERFORM FIND-PARENT
               PERFORM CLASSIFY-ITEM
           END-IF.

      * The parent is the closest item before this one with a lower
      * level. Usage and OCCURS of a group are its members' too.
       FIND-PARENT.
           MOVE 0 TO DI-PARENT(DI-COUNT)
           IF DI-LEVEL(DI-COUNT) > 1
               COMPUTE WS-PARENT = DI-COUNT - 1
               PERFORM UNTIL WS-PARENT = 0
                       OR DI-LEVEL(WS-PARENT) < DI-LEVEL(DI-COUNT)
                   MOVE DI-PARENT(WS-PARENT) TO WS-PARENT
               END-PERFORM
               MOVE WS-PARENT TO DI-PARENT(DI-COUNT)
               IF WS-PARENT > 0
                   IF DI-OCCURS(WS-PARENT) = "Y"
                       MOVE "Y" TO DI-OCCURS(DI-COUNT)
                   END-IF
                   IF DE-USAGE = SPACES
                       MOVE DI-USAGE(WS-PARENT) TO DE-USAGE
                       MOVE DE-USAGE TO DI-USAGE(DI-COUNT)
                   END-IF
               END-IF
           END-IF.

       CLASSIFY-ITEM.
           MOVE 0 TO DI-SIZE(DI-COUNT) DI-SCALE(DI-COUNT)
           MOVE 0 TO DI-BYTES(DI-COUNT)
           MOVE "Y" TO DI-SIGNED(DI-COUNT)
           EVALUATE TRUE
               WHEN DE-ODD = "Y"
                   MOVE "U" TO DI-KIND(DI-COUNT)
               WHEN DE-PICTURE NOT = SPACES
                   PERFORM CLASSIFY-PICTURE
               WHEN DE-USAGE = "BINARY-CHAR"
                   MOVE 1 TO DI-BYTES(DI-COUNT)
                   PERFORM CLASSIFY-NATIVE
               WHEN DE-USAGE = "BINARY-SHORT"
                   MOVE 2 TO DI-BYTES(DI-COUNT)
                   PERFORM CLASSIFY-NATIVE
               WHEN DE-USAGE = "BINARY-LONG"
                   MOVE 4 TO DI-BYTES(DI-COUNT)
                   PERFORM CLASSIFY-NATIVE
               WHEN DE-USAGE = "BINARY-DOUBLE" OR "BINARY-LONG-LONG"
                   MOVE 8 TO DI-BYTES(DI-COUNT)
                   PERFORM CLASSIFY-NATIVE
               WHEN DE-USAGE = "COMP-1" OR "COMP-2"
                   MOVE "U" TO DI-KIND(DI-COUNT)
               WHEN OTHER
                   MOVE "G" TO DI-KIND(DI-COUNT)
           END-EVALUATE.

       CLASSIFY-NATIVE.
           MOVE "N" TO DI-KIND(DI-COUNT)
           MOVE 20 TO DI-SIZE(DI-COUNT)
           IF DE-UNSIGNED = "Y"
               MOVE "N" TO DI-SIGNED(DI-COUNT)
           END-IF.

       CLASSIFY-PICTURE.
           MOVE DE-PICTURE TO SPIC-PICTURE
           CALL "SQLPIC" USING SPIC-REC
           MOVE SPIC-SIZE TO DI-SIZE(DI-COUNT)
           MOVE SPIC-SCALE TO DI-SCALE(DI-COUNT)
           MOVE SPIC-SIGNED TO DI-SIGNED(DI-COUNT)
           EVALUATE TRUE
               WHEN SPIC-UNSUPPORTED
                   MOVE "U" TO DI-KIND(DI-COUNT)
               WHEN SPIC-IS-CHAR AND DE-USAGE = SPACES
                   MOVE "C" TO DI-KIND(DI-COUNT)
               WHEN SPIC-IS-CHAR
                   MOVE "U" TO DI-KIND(DI-COUNT)
               WHEN DE-USAGE = SPACES OR "COMP" OR "COMP-3" OR "COMP-4"
                       OR "COMP-6" OR "BINARY"
                   MOVE "N" TO DI-KIND(DI-COUNT)
      *        COMP-5 holds whatever fits its bytes, not its PICTURE.
               WHEN DE-USAGE = "COMP-5" AND SPIC-SIZE <= 18
                   MOVE "N" TO DI-KIND(DI-COUNT)
                   EVALUATE TRUE
                       WHEN SPIC-SIZE <= 2
                           MOVE 1 TO DI-BYTES(DI-COUNT)
                       WHEN SPIC-SIZE <= 4
                           MOVE 2 TO DI-BYTES(DI-COUNT)
                       WHEN SPIC-SIZE <= 9
                           MOVE 4 TO DI-BYTES(DI-COUNT)
                       WHEN OTHER
                           MOVE 8 TO DI-BYTES(DI-COUNT)
                   END-EVALUATE
                   MOVE 20 TO DI-SIZE(DI-COUNT)
               WHEN OTHER
                   MOVE "U" TO DI-KIND(DI-COUNT)
           END-EVALUATE.

      *----------------------------------------------------------------*
      * EXEC SQL ... END-EXEC                                          *
      *----------------------------------------------------------------*
      * EXEC CICS and the others are somebody else's.
       START-EXEC.
           MOVE STOK-START TO WS-FROM
           PERFORM NEXT-TOKEN
           IF WS-WORD = "SQL"
               IF WS-FROM > WS-SEGMENT
                   PERFORM COPY-BEFORE-EXEC
                   MOVE WS-FROM TO WS-SEGMENT
               END-IF
               SET IN-EXEC TO TRUE
               MOVE WS-LINE-NO TO WS-EXEC-LINE
               MOVE 0 TO TK-COUNT
               MOVE 0 TO TX-USED
           END-IF.

       COPY-BEFORE-EXEC.
           IF STOK-LINE(WS-SEGMENT:WS-FROM - WS-SEGMENT) NOT = SPACES
               MOVE SPACES TO WS-OUT
               MOVE STOK-LINE(WS-SEGMENT:WS-FROM - WS-SEGMENT)
                   TO WS-OUT(WS-SEGMENT:)
               PERFORM ADD-LINE
           END-IF.

       TAKE-SQL-TOKEN.
           IF WS-WORD = "END-EXEC"
               PERFORM COMMENT-SEGMENT
               MOVE STOK-POS TO WS-SEGMENT
               MOVE "N" TO WS-EXEC
      *        Errors, and the lines generated, are the first line's.
               MOVE WS-LINE-NO TO WS-LAST-LINE
               MOVE WS-EXEC-LINE TO WS-LINE-NO
               PERFORM TRANSLATE-SQL
               MOVE WS-LAST-LINE TO WS-LINE-NO
           ELSE
               IF TK-COUNT >= MAX-TOKENS - 1
                       OR TX-USED + STOK-SIZE > LENGTH OF TX-TEXT
                   IF TK-COUNT < MAX-TOKENS
                       MOVE "this statement is too long" TO WS-MSG
                       PERFORM REPORT-ERROR
                       MOVE MAX-TOKENS TO TK-COUNT
                   END-IF
               ELSE
                   PERFORM KEEP-TOKEN
               END-IF
           END-IF.

       KEEP-TOKEN.
           ADD 1 TO TK-COUNT
           MOVE STOK-TYPE TO TK-TYPE(TK-COUNT)
           MOVE STOK-SPACED TO TK-SPACED(TK-COUNT)
           COMPUTE TK-AT(TK-COUNT) = TX-USED + 1
           MOVE STOK-SIZE TO TK-SIZE(TK-COUNT)
           MOVE STOK-LINE(STOK-START:STOK-SIZE)
               TO TX-TEXT(TX-USED + 1:STOK-SIZE)
           ADD STOK-SIZE TO TX-USED
           MOVE SPACES TO TK-WORD(TK-COUNT)
           IF STOK-SIZE <= 32
               MOVE WS-WORD TO TK-WORD(TK-COUNT)
           END-IF.

      * The SQL stays in the program as a comment, up to END-EXEC or
      * the end of the line.
       COMMENT-SEGMENT.
           MOVE SPACES TO WS-OUT
           MOVE STOK-LINE TO WS-LINE
           IF STOK-POS <= STOK-LEN
               MOVE SPACES TO WS-LINE(STOK-POS:)
           END-IF
           EVALUATE TRUE
               WHEN FREE-FORMAT
                   MOVE "*> " TO WS-OUT
                   IF STOK-LEN >= WS-SEGMENT
                       MOVE WS-LINE(WS-SEGMENT:) TO WS-OUT(4:)
                   END-IF
               WHEN WS-SEGMENT < 8
                   MOVE WS-LINE TO WS-OUT
                   MOVE "*" TO WS-OUT(7:1)
               WHEN OTHER
                   MOVE WS-LINE(WS-SEGMENT:) TO WS-OUT(WS-SEGMENT:)
                   MOVE "*" TO WS-OUT(7:1)
           END-EVALUATE
           PERFORM ADD-LINE.

      *----------------------------------------------------------------*
      * One statement                                                  *
      *----------------------------------------------------------------*
       TRANSLATE-SQL.
           MOVE 0 TO HV-COUNT
           MOVE 0 TO WS-SQL-LEN
           MOVE 0 TO WS-MARKERS
           MOVE SPACES TO WS-SQL
           MOVE SPACES TO WS-NAME
           MOVE 0 TO WS-C
           MOVE 1 TO WS-T
      *    After the last token there is always an empty one.
           IF TK-COUNT < MAX-TOKENS
               ADD 1 TO TK-COUNT
           END-IF
           MOVE "E" TO TK-TYPE(TK-COUNT)
           MOVE SPACES TO TK-WORD(TK-COUNT)
           MOVE "Y" TO TK-SPACED(TK-COUNT)
           MOVE 1 TO TK-AT(TK-COUNT)
           MOVE 1 TO TK-SIZE(TK-COUNT)
           EVALUATE TK-WORD(1)
               WHEN "INCLUDE"      PERFORM DO-INCLUDE
               WHEN "BEGIN"        PERFORM DO-SECTION
               WHEN "END"          PERFORM DO-SECTION
               WHEN "WHENEVER"     PERFORM DO-WHENEVER
               WHEN "DECLARE"      PERFORM DO-DECLARE
               WHEN "SELECT"       PERFORM DO-SELECT
               WHEN "WITH"         PERFORM DO-SELECT
               WHEN "SET"          PERFORM DO-SET
               WHEN "OPEN"         PERFORM DO-OPEN
               WHEN "FETCH"        PERFORM DO-FETCH
               WHEN "CLOSE"        PERFORM DO-CLOSE
               WHEN "CONNECT"      PERFORM DO-CONNECT
               WHEN "DISCONNECT"   MOVE "DISCONN" TO WS-OP
                                   PERFORM EMIT-SQL
               WHEN "COMMIT"       MOVE "COMMIT" TO WS-OP
                                   PERFORM EMIT-SQL
               WHEN "ROLLBACK"     PERFORM DO-ROLLBACK
               WHEN "PREPARE"      PERFORM DO-PREPARE
               WHEN "EXECUTE"      PERFORM DO-EXECUTE
               WHEN "UPDATE"       PERFORM DO-UPDATE
               WHEN "DELETE"       PERFORM DO-UPDATE
               WHEN "DESCRIBE"     PERFORM REFUSE-STATEMENT
               WHEN "ALLOCATE"     PERFORM REFUSE-STATEMENT
               WHEN "ASSOCIATE"    PERFORM REFUSE-STATEMENT
               WHEN SPACES
                   MOVE "there is no statement here" TO WS-MSG
                   PERFORM REPORT-ERROR
               WHEN OTHER          PERFORM DO-ANYTHING
           END-EVALUATE.

       REFUSE-STATEMENT.
           STRING FUNCTION TRIM(TK-WORD(1))
               " is not supported (see docs/SQL.md)"
               DELIMITED BY SIZE INTO WS-MSG
           PERFORM REPORT-ERROR.

      * BEGIN and END DECLARE SECTION: every item can be used anyway.
       DO-SECTION.
           IF TK-WORD(2) NOT = "DECLARE"
               MOVE "transactions start by themselves; drop this"
                   TO WS-MSG
               PERFORM REPORT-ERROR
           END-IF
           PERFORM DO-NOTHING.

      * A declaration in the PROCEDURE DIVISION leaves something that
      * a period, or an IF, can go around.
       DO-NOTHING.
           IF IN-PROCEDURE
               MOVE "CONTINUE" TO WS-CODE
               PERFORM EMIT-CODE
           END-IF.

      * INSERT, CREATE TABLE and all the others the database runs and
      * that return no rows.
       DO-ANYTHING.
           MOVE 1 TO WS-T
           MOVE TK-COUNT TO WS-T-END
           PERFORM BUILD-SQL
           MOVE "EXEC" TO WS-OP
           PERFORM EMIT-SQL.

       DO-INCLUDE.
           MOVE SPACES TO WS-MEMBER
           MOVE 1 TO WS-I
           PERFORM VARYING WS-T FROM 2 BY 1 UNTIL WS-T >= TK-COUNT
               STRING TX-TEXT(TK-AT(WS-T):TK-SIZE(WS-T))
                   DELIMITED BY SIZE INTO WS-MEMBER WITH POINTER WS-I
           END-PERFORM
           INSPECT WS-MEMBER REPLACING ALL QUOTE BY SPACE
               ALL "'" BY SPACE
           MOVE FUNCTION TRIM(WS-MEMBER) TO WS-MEMBER
           EVALUATE FUNCTION UPPER-CASE(WS-MEMBER)
               WHEN "SQLCA"
                   MOVE "Y" TO WS-HAS-SQLCA
                   MOVE "       COPY SQLCA." TO WS-OUT
                   PERFORM ADD-LINE
               WHEN "SQLDA"
                   MOVE "SQLDA is not supported (see docs/SQL.md)"
                       TO WS-MSG
                   PERFORM REPORT-ERROR
               WHEN OTHER
                   PERFORM FIND-MEMBER
                   IF WS-FOUND = "Y"
                       MOVE "N" TO WS-PUSH-SCAN
                       MOVE "Y" TO WS-PUSH-PENDING
                   ELSE
                       STRING "no member " FUNCTION TRIM(WS-MEMBER)
                           " next to the program or in a -I directory"
                           DELIMITED BY SIZE INTO WS-MSG
                       PERFORM REPORT-ERROR
                   END-IF
           END-EVALUATE.

       DO-WHENEVER.
           MOVE 3 TO WS-T
           IF TK-WORD(2) = "NOT"
               MOVE 4 TO WS-T
           END-IF
           MOVE SPACES TO WS-ACTION
           EVALUATE TK-WORD(WS-T)
               WHEN "CONTINUE"
                   CONTINUE
               WHEN "GOTO"
                   ADD 1 TO WS-T
                   PERFORM READ-NAME
                   STRING "GO TO " WS-NAME DELIMITED BY SIZE
                       INTO WS-ACTION
               WHEN "GO"
                   ADD 2 TO WS-T
                   PERFORM READ-NAME
                   STRING "GO TO " WS-NAME DELIMITED BY SIZE
                       INTO WS-ACTION
               WHEN "PERFORM"
                   ADD 1 TO WS-T
                   PERFORM READ-NAME
                   STRING "PERFORM " WS-NAME DELIMITED BY SIZE
                       INTO WS-ACTION
               WHEN "DO"
                   ADD 2 TO WS-T
                   PERFORM READ-NAME
                   STRING "PERFORM " WS-NAME DELIMITED BY SIZE
                       INTO WS-ACTION
               WHEN "STOP"
                   MOVE "STOP RUN" TO WS-ACTION
               WHEN OTHER
                   MOVE "WHENEVER what? CONTINUE, GO TO or PERFORM"
                       TO WS-MSG
                   PERFORM REPORT-ERROR
           END-EVALUATE
           EVALUATE TK-WORD(2)
               WHEN "NOT"        MOVE WS-ACTION TO WH-NOT-FOUND
               WHEN "SQLERROR"   MOVE WS-ACTION TO WH-SQLERROR
               WHEN "SQLWARNING" MOVE WS-ACTION TO WH-SQLWARNING
               WHEN OTHER
                   MOVE "WHENEVER NOT FOUND, SQLERROR or SQLWARNING"
                       TO WS-MSG
                   PERFORM REPORT-ERROR
           END-EVALUATE
           PERFORM DO-NOTHING.

      *----------------------------------------------------------------*
      * SELECT INTO, SET                                               *
      *----------------------------------------------------------------*
       DO-SELECT.
           PERFORM FIND-INTO
           EVALUATE TRUE
               WHEN WS-T < TK-COUNT
                   MOVE WS-T TO WS-INTO-AT
                   ADD 1 TO WS-T
                   PERFORM READ-OUTPUTS
                   MOVE WS-T TO WS-AFTER-INTO
                   MOVE 1 TO WS-T
                   MOVE WS-INTO-AT TO WS-T-END
                   PERFORM BUILD-SQL
                   MOVE WS-AFTER-INTO TO WS-T
                   MOVE TK-COUNT TO WS-T-END
                   PERFORM BUILD-SQL
                   MOVE "SELECT" TO WS-OP
                   PERFORM EMIT-SQL
               WHEN TK-WORD(1) = "WITH"
                   PERFORM DO-ANYTHING
               WHEN OTHER
                   MOVE "SELECT needs INTO :variable, or a cursor"
                       TO WS-MSG
                   PERFORM REPORT-ERROR
           END-EVALUATE.

      * WS-T to the INTO that has host variables after it, outside any
      * parentheses, or to the end.
       FIND-INTO.
           MOVE 0 TO WS-DEPTH
           PERFORM VARYING WS-T FROM 1 BY 1 UNTIL WS-T >= TK-COUNT
                   OR (TK-WORD(WS-T) = "INTO" AND WS-DEPTH = 0
                       AND TK-TYPE(WS-T + 1) = "H")
               IF TK-TYPE(WS-T) = "P"
                   EVALUATE TK-WORD(WS-T)
                       WHEN "(" ADD 1 TO WS-DEPTH
                       WHEN ")" SUBTRACT 1 FROM WS-DEPTH
                   END-EVALUATE
               END-IF
           END-PERFORM.

      * SET :A = expression is SELECT expression INTO :A.
       DO-SET.
           IF TK-TYPE(2) = "H"
               MOVE 2 TO WS-T
               PERFORM READ-OUTPUTS
               IF TK-WORD(WS-T) NOT = "="
                   MOVE "SET :variable = expression" TO WS-MSG
                   PERFORM REPORT-ERROR
               ELSE
                   ADD 1 TO WS-T
                   MOVE "SELECT" TO WS-PIECE
                   MOVE 6 TO WS-PIECE-LEN
                   MOVE "Y" TO WS-SPACED
                   PERFORM ADD-PIECE
                   MOVE "Y" TO TK-SPACED(WS-T)
                   MOVE TK-COUNT TO WS-T-END
                   PERFORM BUILD-SQL
                   MOVE "SELECT" TO WS-OP
                   PERFORM EMIT-SQL
               END-IF
           ELSE
               PERFORM DO-ANYTHING
           END-IF.

       READ-OUTPUTS.
           MOVE "O" TO WS-WAY
           PERFORM READ-HOST-LIST.

      * A list of host variables, up to whatever isn't one.
       READ-HOST-LIST.
           MOVE "Y" TO WS-LIST
           IF TK-TYPE(WS-T) NOT = "H"
               MOVE "a host variable (:NAME) is needed here" TO WS-MSG
               PERFORM REPORT-ERROR
           ELSE
               PERFORM UNTIL LIST-DONE
                   PERFORM READ-HOST
                   IF TK-WORD(WS-T) = "," AND TK-TYPE(WS-T + 1) = "H"
                       ADD 1 TO WS-T
                   ELSE
                       SET LIST-DONE TO TRUE
                   END-IF
               END-PERFORM
           END-IF.

      *----------------------------------------------------------------*
      * Cursors                                                        *
      *----------------------------------------------------------------*
       DO-DECLARE.
           MOVE 2 TO WS-T
           IF TK-WORD(2) = "GLOBAL"
               PERFORM DO-ANYTHING
           ELSE
               PERFORM READ-NAME
               PERFORM UNTIL WS-T >= TK-COUNT
                       OR TK-WORD(WS-T) = "CURSOR" OR "TABLE"
                           OR "STATEMENT"
                   IF TK-WORD(WS-T) = "SCROLL"
                       MOVE "SCROLL cursors are not supported" TO WS-MSG
                       PERFORM REPORT-ERROR
                   END-IF
                   ADD 1 TO WS-T
               END-PERFORM
               EVALUATE TRUE
                   WHEN WS-T >= TK-COUNT
                       MOVE "DECLARE what? CURSOR or TABLE" TO WS-MSG
                       PERFORM REPORT-ERROR
                   WHEN TK-WORD(WS-T) = "CURSOR"
                       PERFORM DECLARE-CURSOR
      *            DECLARE ... TABLE is documentation.
                   WHEN OTHER
                       CONTINUE
               END-EVALUATE
               PERFORM DO-NOTHING
           END-IF.

       DECLARE-CURSOR.
           PERFORM FIND-CURSOR
           EVALUATE TRUE
               WHEN WS-C > 0
                   STRING "cursor " FUNCTION TRIM(WS-NAME)
                       " is declared twice"
                       DELIMITED BY SIZE INTO WS-MSG
                   PERFORM REPORT-ERROR
               WHEN CU-COUNT >= 200
                   MOVE "more than 200 cursors" TO WS-MSG
                   PERFORM REPORT-ERROR
               WHEN OTHER
                   ADD 1 TO CU-COUNT
                   MOVE CU-COUNT TO WS-C
                   MOVE WS-NAME TO CU-NAME(WS-C)
                   MOVE "N" TO CU-HOLD(WS-C) CU-UPDATABLE(WS-C)
                   MOVE "N" TO CU-LOCK(WS-C) CU-DYNAMIC(WS-C)
                   ADD 1 TO WS-T
                   PERFORM UNTIL TK-WORD(WS-T) = "FOR"
                           OR WS-T >= TK-COUNT
                       IF TK-WORD(WS-T) = "HOLD"
                               AND TK-WORD(WS-T - 1) = "WITH"
                           MOVE "Y" TO CU-HOLD(WS-C)
                       END-IF
                       ADD 1 TO WS-T
                   END-PERFORM
                   ADD 1 TO WS-T
                   PERFORM TAKE-CURSOR-SELECT
           END-EVALUATE.

       TAKE-CURSOR-SELECT.
           EVALUATE TRUE
               WHEN WS-T >= TK-COUNT
                   MOVE "DECLARE CURSOR ... FOR what?" TO WS-MSG
                   PERFORM REPORT-ERROR
               WHEN TK-WORD(WS-T) = "SELECT" OR "WITH" OR "VALUES"
                       OR "("
                   PERFORM FIND-FOR-UPDATE
                   PERFORM BUILD-SQL
               WHEN OTHER
      *            A prepared statement, by the key COBSQL has it under.
                   MOVE "Y" TO CU-DYNAMIC(WS-C)
                   PERFORM READ-NAME
                   MOVE WS-PROGRAM-NAME TO WS-SQL
                   MOVE WS-NAME TO WS-SQL(33:30)
                   MOVE 62 TO WS-SQL-LEN
           END-EVALUATE
           PERFORM STORE-SQL
           MOVE WS-FROM TO CU-AT(WS-C)
           MOVE WS-SQL-LEN TO CU-LEN(WS-C)
           COMPUTE CU-FIRST-HOST(WS-C) = CU-HOST-COUNT + 1
           IF CU-HOST-COUNT + HV-COUNT > 2000
               MOVE "more than 2000 values in cursors" TO WS-MSG
               PERFORM REPORT-ERROR
               MOVE 0 TO HV-COUNT
           END-IF
           MOVE HV-COUNT TO CU-HOSTS(WS-C)
           PERFORM VARYING WS-I FROM 1 BY 1 UNTIL WS-I > HV-COUNT
               ADD 1 TO CU-HOST-COUNT
               MOVE HV-ITEM(WS-I) TO CV-ITEM(CU-HOST-COUNT)
               MOVE HV-INDICATOR(WS-I) TO CV-INDICATOR(CU-HOST-COUNT)
           END-PERFORM.

      * FOR UPDATE [OF columns] at the end is left to the drivers:
      * SQLite has none, and Postgres's OF wants tables. WS-T-END is
      * where the SELECT ends.
       FIND-FOR-UPDATE.
           MOVE TK-COUNT TO WS-T-END
           PERFORM VARYING WS-I FROM WS-T BY 1 UNTIL WS-I >= WS-T-END
               IF TK-WORD(WS-I) = "FOR" AND TK-WORD(WS-I + 1) = "UPDATE"
                       AND (WS-I + 2 = TK-COUNT
                           OR TK-WORD(WS-I + 2) = "OF" OR "WITH")
                   MOVE "Y" TO CU-LOCK(WS-C)
                   MOVE WS-I TO WS-T-END
               END-IF
           END-PERFORM.

      * WS-C is the cursor named WS-NAME, or 0.
       FIND-CURSOR.
           MOVE 0 TO WS-C
           PERFORM VARYING WS-I FROM 1 BY 1 UNTIL WS-I > CU-COUNT
               IF CU-NAME(WS-I) = WS-NAME
                   MOVE WS-I TO WS-C
               END-IF
           END-PERFORM.

       NEED-CURSOR.
           PERFORM READ-NAME
           PERFORM FIND-CURSOR
           IF WS-C = 0 AND WS-NAME NOT = SPACES
               STRING "cursor " FUNCTION TRIM(WS-NAME)
                   " is not declared above this line"
                   DELIMITED BY SIZE INTO WS-MSG
               PERFORM REPORT-ERROR
           END-IF.

      * OPEN sends the SELECT, with the values the host variables of
      * the DECLARE have now.
       DO-OPEN.
           MOVE 2 TO WS-T
           PERFORM NEED-CURSOR
           IF WS-C > 0
               PERFORM VARYING WS-I FROM 1 BY 1
                       UNTIL WS-I > CU-HOSTS(WS-C)
                   COMPUTE WS-J = CU-FIRST-HOST(WS-C) + WS-I - 1
                   MOVE "I" TO HV-WAY(WS-I)
                   MOVE CV-ITEM(WS-J) TO HV-ITEM(WS-I)
                   MOVE CV-INDICATOR(WS-J) TO HV-INDICATOR(WS-I)
               END-PERFORM
               MOVE CU-HOSTS(WS-C) TO HV-COUNT
               IF TK-WORD(WS-T) = "USING"
                   ADD 1 TO WS-T
                   MOVE "I" TO WS-WAY
                   PERFORM READ-HOST-LIST
               END-IF
               MOVE "OPEN" TO WS-OP
               PERFORM EMIT-SQL
           END-IF.

       DO-FETCH.
           MOVE 2 TO WS-T
           PERFORM UNTIL TK-WORD(WS-T) NOT = "NEXT" AND NOT = "FROM"
               ADD 1 TO WS-T
           END-PERFORM
           IF TK-WORD(WS-T) = "PRIOR" OR "FIRST" OR "LAST"
                   OR "ABSOLUTE" OR "RELATIVE" OR "CURRENT"
               MOVE "only FETCH NEXT is supported" TO WS-MSG
               PERFORM REPORT-ERROR
           ELSE
               PERFORM NEED-CURSOR
               IF TK-WORD(WS-T) NOT = "INTO"
                   MOVE "FETCH needs INTO :variable" TO WS-MSG
                   PERFORM REPORT-ERROR
               ELSE
                   ADD 1 TO WS-T
                   PERFORM READ-OUTPUTS
                   MOVE "FETCH" TO WS-OP
                   PERFORM EMIT-SQL
               END-IF
           END-IF.

       DO-CLOSE.
           MOVE 2 TO WS-T
           PERFORM NEED-CURSOR
           MOVE "CLOSE" TO WS-OP
           PERFORM EMIT-SQL.

      * UPDATE and DELETE may end in WHERE CURRENT OF cursor.
       DO-UPDATE.
           MOVE TK-COUNT TO WS-T-END
           PERFORM VARYING WS-K FROM 1 BY 1 UNTIL WS-K >= WS-T-END
               IF TK-WORD(WS-K) = "WHERE"
                       AND TK-WORD(WS-K + 1) = "CURRENT"
                       AND TK-WORD(WS-K + 2) = "OF"
                   MOVE WS-K TO WS-T-END
               END-IF
           END-PERFORM
           IF WS-T-END = TK-COUNT
               PERFORM DO-ANYTHING
           ELSE
               COMPUTE WS-T = WS-T-END + 3
               PERFORM NEED-CURSOR
               IF WS-C > 0
                   MOVE "Y" TO CU-UPDATABLE(WS-C)
               END-IF
               MOVE 1 TO WS-T
               PERFORM BUILD-SQL
               MOVE "EXECCUR" TO WS-OP
               PERFORM EMIT-SQL
           END-IF.

      *----------------------------------------------------------------*
      * Connections, transactions, dynamic SQL                         *
      *----------------------------------------------------------------*
       DO-CONNECT.
           MOVE 2 TO WS-T
           MOVE "I" TO WS-WAY
           EVALUATE TRUE
               WHEN TK-WORD(2) = "TO"
                   MOVE 3 TO WS-T
                   PERFORM TAKE-TEXT-OR-HOST
               WHEN TK-COUNT = 2
                   MOVE "DEFAULT" TO WS-SQL
                   MOVE 7 TO WS-SQL-LEN
           END-EVALUATE
           IF TK-WORD(WS-T) = "USER"
               ADD 1 TO WS-T
               PERFORM READ-CREDENTIAL
               IF TK-WORD(WS-T) = "USING" OR "IDENTIFIED"
                   IF TK-WORD(WS-T) = "IDENTIFIED"
                       ADD 1 TO WS-T
                   END-IF
                   ADD 1 TO WS-T
                   PERFORM READ-CREDENTIAL
               END-IF
           END-IF
           IF WS-T < TK-COUNT
               MOVE "write CONNECT TO target USER :name USING :password"
                   TO WS-MSG
               PERFORM REPORT-ERROR
           ELSE
               MOVE SPACES TO WS-NAME
               MOVE "CONNECT" TO WS-OP
               PERFORM EMIT-SQL
           END-IF.

      * Passwords don't belong in source, so literals aren't taken.
       READ-CREDENTIAL.
           IF TK-TYPE(WS-T) = "H"
               PERFORM READ-HOST
           ELSE
               MOVE "USER and USING take host variables" TO WS-MSG
               PERFORM REPORT-ERROR
               MOVE TK-COUNT TO WS-T
           END-IF.

      * A 'literal', a :variable or a name, at WS-T.
       TAKE-TEXT-OR-HOST.
           EVALUATE TK-TYPE(WS-T)
               WHEN "H"
                   PERFORM READ-HOST
               WHEN "S"
                   PERFORM UNQUOTE-TOKEN
                   MOVE WS-PIECE TO WS-SQL
                   MOVE WS-PIECE-LEN TO WS-SQL-LEN
                   ADD 1 TO WS-T
               WHEN "W"
                   PERFORM READ-NAME
                   MOVE WS-NAME TO WS-SQL
                   MOVE WS-NAME-LEN TO WS-SQL-LEN
               WHEN OTHER
                   MOVE "a 'literal' or a :variable is needed here"
                       TO WS-MSG
                   PERFORM REPORT-ERROR
           END-EVALUATE.

      * WS-PIECE is the string at WS-T without its quotes.
       UNQUOTE-TOKEN.
           MOVE SPACES TO WS-PIECE
           MOVE 0 TO WS-PIECE-LEN
           MOVE TX-TEXT(TK-AT(WS-T):1) TO WS-QUOTED
           COMPUTE WS-I = TK-AT(WS-T) + 1
           PERFORM UNTIL WS-I >= TK-AT(WS-T) + TK-SIZE(WS-T) - 1
               ADD 1 TO WS-PIECE-LEN
               MOVE TX-TEXT(WS-I:1) TO WS-PIECE(WS-PIECE-LEN:1)
               IF TX-TEXT(WS-I:1) = WS-QUOTED
                   ADD 1 TO WS-I
               END-IF
               ADD 1 TO WS-I
           END-PERFORM.

      * ROLLBACK TO SAVEPOINT is the database's; ROLLBACK is COBSQL's.
       DO-ROLLBACK.
           MOVE "ROLLBACK" TO WS-OP
           PERFORM VARYING WS-I FROM 2 BY 1 UNTIL WS-I >= TK-COUNT
               IF TK-WORD(WS-I) = "TO"
                   MOVE "EXEC" TO WS-OP
               END-IF
           END-PERFORM
           IF WS-OP = "EXEC"
               PERFORM DO-ANYTHING
           ELSE
               PERFORM EMIT-SQL
           END-IF.

       DO-PREPARE.
           MOVE 2 TO WS-T
           PERFORM READ-NAME
           MOVE WS-NAME TO WS-SAVED-NAME
           IF TK-WORD(WS-T) NOT = "FROM"
               MOVE "PREPARE name FROM :variable" TO WS-MSG
               PERFORM REPORT-ERROR
           ELSE
               ADD 1 TO WS-T
               MOVE "I" TO WS-WAY
               PERFORM TAKE-TEXT-OR-HOST
               MOVE WS-SAVED-NAME TO WS-NAME
               MOVE "PREPARE" TO WS-OP
               PERFORM EMIT-SQL
           END-IF.

       DO-EXECUTE.
           MOVE "I" TO WS-WAY
           IF TK-WORD(2) = "IMMEDIATE"
               MOVE 3 TO WS-T
               PERFORM TAKE-TEXT-OR-HOST
               MOVE SPACES TO WS-NAME
               MOVE "EXECIMM" TO WS-OP
           ELSE
               MOVE 2 TO WS-T
               PERFORM READ-NAME
               IF TK-WORD(WS-T) = "USING"
                   ADD 1 TO WS-T
                   PERFORM READ-HOST-LIST
               END-IF
               IF WS-T < TK-COUNT
                   MOVE "write EXECUTE name USING :variable, ..."
                       TO WS-MSG
                   PERFORM REPORT-ERROR
               END-IF
               MOVE "EXECUTE" TO WS-OP
           END-IF
           PERFORM EMIT-SQL.

      *----------------------------------------------------------------*
      * SQL text: tokens WS-T up to WS-T-END, host variables as $1...  *
      *----------------------------------------------------------------*
       BUILD-SQL.
           MOVE "I" TO WS-WAY
           PERFORM UNTIL WS-T >= WS-T-END
               IF TK-TYPE(WS-T) = "H"
                   PERFORM ADD-MARKERS
               ELSE
                   PERFORM ADD-TOKEN
               END-IF
           END-PERFORM.

      * One marker for a host variable, one for each field of a group.
       ADD-MARKERS.
           MOVE TK-SPACED(WS-T) TO WS-SPACED
           MOVE HV-COUNT TO WS-FROM
           PERFORM READ-HOST
           PERFORM VARYING WS-I FROM WS-FROM BY 1 UNTIL WS-I >= HV-COUNT
               IF WS-I > WS-FROM
                   MOVE "," TO WS-PIECE
                   MOVE 1 TO WS-PIECE-LEN
                   MOVE "N" TO WS-SPACED
                   PERFORM ADD-PIECE
               END-IF
               ADD 1 TO WS-MARKERS
               MOVE WS-MARKERS TO WS-ED
               MOVE SPACES TO WS-PIECE
               STRING "$" FUNCTION TRIM(WS-ED) DELIMITED BY SIZE
                   INTO WS-PIECE
               COMPUTE WS-PIECE-LEN =
                   1 + FUNCTION LENGTH(FUNCTION TRIM(WS-ED))
               PERFORM ADD-PIECE
           END-PERFORM.

      * DB2 spellings the other two don't know are written the way all
      * understand; everything else is copied.
       ADD-TOKEN.
           MOVE TK-SPACED(WS-T) TO WS-SPACED
           MOVE TX-TEXT(TK-AT(WS-T):TK-SIZE(WS-T)) TO WS-PIECE
           MOVE TK-SIZE(WS-T) TO WS-PIECE-LEN
           MOVE 1 TO WS-SKIP
           IF TK-TYPE(WS-T) = "W"
               PERFORM TRANSLATE-WORD
           END-IF
           IF WS-PIECE-LEN > 0
               PERFORM ADD-PIECE
           END-IF
           ADD WS-SKIP TO WS-T.

      * WS-SKIP is how many tokens WS-PIECE stands for.
       TRANSLATE-WORD.
           EVALUATE TK-WORD(WS-T)
               WHEN "CURRENT"
                   IF TK-WORD(WS-T + 1) = "DATE" OR "TIME"
                           OR "TIMESTAMP"
                       MOVE 2 TO WS-SKIP
                       MOVE SPACES TO WS-PIECE
                       STRING "CURRENT_" TK-WORD(WS-T + 1)
                           DELIMITED BY SIZE INTO WS-PIECE
                       COMPUTE WS-PIECE-LEN = 8 + TK-SIZE(WS-T + 1)
                   END-IF
               WHEN "FETCH"
                   IF TK-WORD(WS-T + 1) = "FIRST" OR "NEXT"
                       PERFORM TRANSLATE-LIMIT
                   END-IF
      *        The end of FETCH FIRST n ROWS ONLY.
               WHEN "ROWS"
                   IF TK-WORD(WS-T + 1) = "ONLY"
                       MOVE 2 TO WS-SKIP
                       MOVE 0 TO WS-PIECE-LEN
                   END-IF
               WHEN "ROW"
                   IF TK-WORD(WS-T + 1) = "ONLY"
                       MOVE 2 TO WS-SKIP
                       MOVE 0 TO WS-PIECE-LEN
                   END-IF
               WHEN "OPTIMIZE"
                   IF TK-WORD(WS-T + 1) = "FOR"
                       MOVE 4 TO WS-SKIP
                       MOVE 0 TO WS-PIECE-LEN
                   END-IF
               WHEN "FOR"
                   IF (TK-WORD(WS-T + 1) = "FETCH" OR "READ")
                           AND TK-WORD(WS-T + 2) = "ONLY"
                       MOVE 3 TO WS-SKIP
                       MOVE 0 TO WS-PIECE-LEN
                   END-IF
               WHEN "WITH"
                   IF (TK-WORD(WS-T + 1) = "UR" OR "CS" OR "RS" OR "RR")
                           AND WS-T > 1 AND WS-T + 2 >= WS-T-END
                       MOVE 2 TO WS-SKIP
                       MOVE 0 TO WS-PIECE-LEN
                   END-IF
               WHEN "FROM"
                   IF TK-WORD(WS-T + 1) = "SYSIBM"
                           AND TK-WORD(WS-T + 3) = "SYSDUMMY1"
                       MOVE 4 TO WS-SKIP
                       MOVE 0 TO WS-PIECE-LEN
                   END-IF
           END-EVALUATE.

      * FETCH FIRST n ROWS ONLY is LIMIT n, FETCH FIRST ROW ONLY is
      * LIMIT 1.
       TRANSLATE-LIMIT.
           IF TK-WORD(WS-T + 2) = "ROW" OR "ROWS"
               MOVE "LIMIT 1" TO WS-PIECE
               MOVE 7 TO WS-PIECE-LEN
           ELSE
               MOVE "LIMIT" TO WS-PIECE
               MOVE 5 TO WS-PIECE-LEN
           END-IF
           MOVE 2 TO WS-SKIP.

       ADD-PIECE.
           IF WS-SQL-LEN + WS-PIECE-LEN + 1 > LENGTH OF WS-SQL
               IF WS-SQL-LEN < LENGTH OF WS-SQL
                   MOVE "this statement is over 32000 characters"
                       TO WS-MSG
                   PERFORM REPORT-ERROR
                   MOVE LENGTH OF WS-SQL TO WS-SQL-LEN
               END-IF
           ELSE
               IF WS-SPACED = "Y" AND WS-SQL-LEN > 0
                   ADD 1 TO WS-SQL-LEN
               END-IF
               MOVE WS-PIECE(1:WS-PIECE-LEN)
                   TO WS-SQL(WS-SQL-LEN + 1:WS-PIECE-LEN)
               ADD WS-PIECE-LEN TO WS-SQL-LEN
           END-IF.

      * A cursor, statement or paragraph name at WS-T, in capitals;
      * SQL splits names at hyphens, so they're put together again.
       READ-NAME.
           MOVE SPACES TO WS-NAME
           MOVE 0 TO WS-NAME-LEN
           IF TK-TYPE(WS-T) NOT = "W" AND NOT = "H"
               MOVE "a name is needed here" TO WS-MSG
               PERFORM REPORT-ERROR
           ELSE
               MOVE "Y" TO WS-LIST
               PERFORM UNTIL LIST-DONE
                   PERFORM ADD-NAME-PART
               END-PERFORM
               IF WS-NAME(1:1) = ":"
                   MOVE WS-NAME(2:) TO WS-SAVED-NAME
                   MOVE WS-SAVED-NAME TO WS-NAME
                   SUBTRACT 1 FROM WS-NAME-LEN
               END-IF
               MOVE FUNCTION UPPER-CASE(WS-NAME) TO WS-NAME
               IF WS-NAME-LEN > 30
                   STRING "name over 30 characters: " WS-NAME
                       DELIMITED BY SIZE INTO WS-MSG
                   PERFORM REPORT-ERROR
               END-IF
           END-IF.

       ADD-NAME-PART.
           IF WS-NAME-LEN + TK-SIZE(WS-T) <= 80
               MOVE TX-TEXT(TK-AT(WS-T):TK-SIZE(WS-T))
                   TO WS-NAME(WS-NAME-LEN + 1:TK-SIZE(WS-T))
               ADD TK-SIZE(WS-T) TO WS-NAME-LEN
           END-IF
           ADD 1 TO WS-T
           IF TK-SPACED(WS-T) = "Y" OR (TK-TYPE(WS-T) NOT = "W"
                   AND TK-WORD(WS-T) NOT = "-")
               SET LIST-DONE TO TRUE
           END-IF.

      *----------------------------------------------------------------*
      * Host variables                                                 *
      *----------------------------------------------------------------*
      * ":A", ":A:B" and ":A INDICATOR :B" at WS-T, added to HV.
       READ-HOST.
           PERFORM FIND-ITEM
           MOVE WS-ITEM TO WS-LAST-ITEM
           ADD 1 TO WS-T
           MOVE 0 TO WS-INDICATOR
           IF TK-WORD(WS-T) = "INDICATOR" AND TK-TYPE(WS-T + 1) = "H"
               ADD 1 TO WS-T
           END-IF
           IF TK-TYPE(WS-T) = "H"
               PERFORM FIND-ITEM
               MOVE WS-ITEM TO WS-INDICATOR
               IF WS-ITEM > 0
                   IF DI-KIND(WS-ITEM) NOT = "N"
                           OR DI-SCALE(WS-ITEM) > 0
                       STRING "indicator "
                           FUNCTION TRIM(DI-NAME(WS-ITEM))
                           " must be a whole number, PIC S9(4) COMP"
                           DELIMITED BY SIZE INTO WS-MSG
                       PERFORM REPORT-ERROR
                   END-IF
               END-IF
               ADD 1 TO WS-T
           END-IF
           MOVE WS-LAST-ITEM TO WS-ITEM
           IF WS-ITEM > 0
               IF DI-KIND(WS-ITEM) = "G"
                   PERFORM ADD-GROUP
               ELSE
                   PERFORM ADD-HOST
               END-IF
           END-IF.

      * A group stands for its fields, in order.
       ADD-GROUP.
           MOVE WS-ITEM TO WS-GROUP
           PERFORM CHECK-VARCHAR
           IF DI-KIND(WS-GROUP) = "V"
               PERFORM ADD-HOST
           ELSE
               IF WS-INDICATOR > 0
                   MOVE "a group can't have an indicator" TO WS-MSG
                   PERFORM REPORT-ERROR
               END-IF
               COMPUTE WS-ITEM = WS-GROUP + 1
               PERFORM UNTIL WS-ITEM > DI-COUNT
                       OR DI-LEVEL(WS-ITEM) <= DI-LEVEL(WS-GROUP)
                   PERFORM ADD-MEMBER
               END-PERFORM
           END-IF.

       ADD-MEMBER.
           IF DI-REDEFINES(WS-ITEM) = "Y"
               STRING ":" FUNCTION TRIM(DI-NAME(WS-GROUP))
                   " has a REDEFINES in it; name its fields"
                   DELIMITED BY SIZE INTO WS-MSG
               PERFORM REPORT-ERROR
           END-IF
           IF DI-KIND(WS-ITEM) = "G"
               PERFORM CHECK-VARCHAR
           END-IF
           IF DI-KIND(WS-ITEM) NOT = "G"
               PERFORM ADD-HOST
           END-IF
           IF DI-KIND(WS-ITEM) = "V"
               ADD 2 TO WS-ITEM
           END-IF
           ADD 1 TO WS-ITEM.

      * Two level-49 items, a length and a text, are a VARCHAR.
       CHECK-VARCHAR.
           IF WS-ITEM + 2 <= DI-COUNT
               IF DI-LEVEL(WS-ITEM + 1) = 49
                       AND DI-LEVEL(WS-ITEM + 2) = 49
                       AND DI-KIND(WS-ITEM + 1) = "N"
                       AND DI-KIND(WS-ITEM + 2) = "C"
                   MOVE "V" TO DI-KIND(WS-ITEM)
                   MOVE DI-SIZE(WS-ITEM + 2) TO DI-SIZE(WS-ITEM)
               END-IF
           END-IF.

       ADD-HOST.
           EVALUATE TRUE
               WHEN DI-KIND(WS-ITEM) = "U"
                   STRING ":" FUNCTION TRIM(DI-NAME(WS-ITEM))
                       " has a type cobsql can't use (docs/SQL.md)"
                       DELIMITED BY SIZE INTO WS-MSG
                   PERFORM REPORT-ERROR
               WHEN DI-OCCURS(WS-ITEM) = "Y"
                   STRING ":" FUNCTION TRIM(DI-NAME(WS-ITEM))
                       " is in a table; MOVE it to a plain item"
                       DELIMITED BY SIZE INTO WS-MSG
                   PERFORM REPORT-ERROR
               WHEN DI-NAME(WS-ITEM) = SPACES
                   MOVE "a FILLER in a group can't be a column"
                       TO WS-MSG
                   PERFORM REPORT-ERROR
               WHEN HV-COUNT >= 500
                   MOVE "more than 500 host variables" TO WS-MSG
                   PERFORM REPORT-ERROR
               WHEN OTHER
                   ADD 1 TO HV-COUNT
                   MOVE WS-WAY TO HV-WAY(HV-COUNT)
                   MOVE WS-ITEM TO HV-ITEM(HV-COUNT)
                   MOVE WS-INDICATOR TO HV-INDICATOR(HV-COUNT)
           END-EVALUATE.

      * WS-ITEM is the item the token at WS-T names, or 0 after an
      * error. ":GROUP.FIELD" is COBOL's FIELD OF GROUP.
       FIND-ITEM.
           MOVE FUNCTION UPPER-CASE(
               TX-TEXT(TK-AT(WS-T) + 1:TK-SIZE(WS-T) - 1))
               TO WS-LOOK-FOR
           MOVE FUNCTION TRIM(WS-LOOK-FOR) TO WS-LOOK-FOR
           MOVE 0 TO WS-PART-COUNT
           MOVE 1 TO WS-J
           PERFORM UNTIL WS-J > 80 OR WS-PART-COUNT >= 10
               ADD 1 TO WS-PART-COUNT
               UNSTRING WS-LOOK-FOR DELIMITED BY "." OR ALL SPACE
                   INTO WS-PART(WS-PART-COUNT) WITH POINTER WS-J
           END-PERFORM
           MOVE 0 TO WS-ITEM
           MOVE 0 TO WS-MATCHES
           PERFORM VARYING WS-I FROM 1 BY 1 UNTIL WS-I > DI-COUNT
               IF DI-NAME(WS-I) = WS-PART(WS-PART-COUNT)
                   PERFORM MATCH-QUALIFIERS
               END-IF
           END-PERFORM
           EVALUATE TRUE
               WHEN WS-MATCHES = 0
                   STRING ":" FUNCTION TRIM(WS-LOOK-FOR)
                       " is not declared in the DATA DIVISION"
                       DELIMITED BY SIZE INTO WS-MSG
                   PERFORM REPORT-ERROR
               WHEN WS-MATCHES > 1
                   STRING ":" FUNCTION TRIM(WS-LOOK-FOR)
                       " is ambiguous; write :GROUP.FIELD"
                       DELIMITED BY SIZE INTO WS-MSG
                   PERFORM REPORT-ERROR
           END-EVALUATE.

       MATCH-QUALIFIERS.
           COMPUTE WS-Q = WS-PART-COUNT - 1
           MOVE DI-PARENT(WS-I) TO WS-PARENT
           PERFORM UNTIL WS-Q = 0 OR WS-PARENT = 0
               IF DI-NAME(WS-PARENT) = WS-PART(WS-Q)
                   SUBTRACT 1 FROM WS-Q
               END-IF
               MOVE DI-PARENT(WS-PARENT) TO WS-PARENT
           END-PERFORM
           IF WS-Q = 0
               ADD 1 TO WS-MATCHES
               MOVE WS-I TO WS-ITEM
           END-IF.

      * WS-REF is how COBOL names WS-ITEM: with every group it is in
      * when its name alone isn't unique.
       NAME-ITEM.
           MOVE SPACES TO WS-REF
           MOVE 0 TO WS-MATCHES
           PERFORM VARYING WS-J FROM 1 BY 1 UNTIL WS-J > DI-COUNT
               IF DI-NAME(WS-J) = DI-NAME(WS-ITEM)
                   ADD 1 TO WS-MATCHES
               END-IF
           END-PERFORM
           MOVE 1 TO WS-REF-AT
           STRING DI-NAME(WS-ITEM) DELIMITED BY SPACE
               INTO WS-REF WITH POINTER WS-REF-AT
           IF WS-MATCHES > 1
               MOVE DI-PARENT(WS-ITEM) TO WS-PARENT
               PERFORM UNTIL WS-PARENT = 0
                   IF DI-NAME(WS-PARENT) NOT = SPACES
                       STRING " OF " DELIMITED BY SIZE
                           DI-NAME(WS-PARENT) DELIMITED BY SPACE
                           INTO WS-REF WITH POINTER WS-REF-AT
                   END-IF
                   MOVE DI-PARENT(WS-PARENT) TO WS-PARENT
               END-PERFORM
           END-IF.

      *----------------------------------------------------------------*
      * The CALLs for one statement                                    *
      *----------------------------------------------------------------*
       EMIT-SQL.
           EVALUATE TRUE
               WHEN NOT IN-PROCEDURE
                   MOVE "this belongs in the PROCEDURE DIVISION"
                       TO WS-MSG
                   PERFORM REPORT-ERROR
      *        There is no output after an error, only more errors.
               WHEN WS-ERRORS > 0
                   CONTINUE
               WHEN ST-COUNT >= 3000
                   MOVE "more than 3000 statements" TO WS-MSG
                   PERFORM REPORT-ERROR
               WHEN OTHER
                   PERFORM ADD-STATEMENT
                   PERFORM EMIT-CALLS
           END-EVALUATE.

       EMIT-CALLS.
           MOVE ST-COUNT TO WS-ED
           MOVE SPACES TO WS-CODE
           STRING "CALL ""COBSQL"" USING SQLCA CSQL-S"
               FUNCTION TRIM(WS-ED) DELIMITED BY SIZE INTO WS-CODE
           PERFORM EMIT-CODE
           PERFORM VARYING WS-N FROM 1 BY 1 UNTIL WS-N > HV-COUNT
               IF HV-WAY(WS-N) = "I"
                   PERFORM EMIT-INPUT
               END-IF
           END-PERFORM
           MOVE "CALL ""COBSQL"" USING SQLCA CSQL-GO" TO WS-CODE
           PERFORM EMIT-CODE
           IF WS-OP = "SELECT" OR "FETCH"
               PERFORM VARYING WS-N FROM 1 BY 1 UNTIL WS-N > HV-COUNT
                   IF HV-WAY(WS-N) = "O"
                       PERFORM EMIT-OUTPUT
                   END-IF
               END-PERFORM
               MOVE "CALL ""COBSQL"" USING SQLCA CSQL-END" TO WS-CODE
               PERFORM EMIT-CODE
           END-IF
           PERFORM EMIT-WHENEVER.

       ADD-STATEMENT.
           ADD 1 TO ST-COUNT
           MOVE WS-OP TO ST-OP(ST-COUNT)
           MOVE WS-NAME TO ST-NAME(ST-COUNT)
           MOVE WS-C TO ST-CURSOR(ST-COUNT)
           IF WS-OP = "OPEN"
               MOVE CU-AT(WS-C) TO ST-AT(ST-COUNT)
               MOVE CU-LEN(WS-C) TO ST-LEN(ST-COUNT)
           ELSE
               PERFORM STORE-SQL
               MOVE WS-FROM TO ST-AT(ST-COUNT)
               MOVE WS-SQL-LEN TO ST-LEN(ST-COUNT)
           END-IF.

      * Leaves WS-FROM where WS-SQL went in the pool.
       STORE-SQL.
           COMPUTE WS-FROM = ST-POOL-USED + 1
           IF ST-POOL-USED + WS-SQL-LEN > LENGTH OF ST-POOL
               MOVE "more than 1 MB of SQL in one program" TO WS-MSG
               PERFORM REPORT-ERROR
           ELSE
               IF WS-SQL-LEN > 0
                   MOVE WS-SQL(1:WS-SQL-LEN)
                       TO ST-POOL(WS-FROM:WS-SQL-LEN)
                   ADD WS-SQL-LEN TO ST-POOL-USED
               END-IF
           END-IF.

      * Numbers go through CSQL-Nscale, so COBOL's own MOVE converts
      * from and to COMP-3, COMP or DISPLAY; characters go straight.
       EMIT-INPUT.
           MOVE "IN" TO DS-OP
           PERFORM DESCRIBE-HOST
           IF HV-INDICATOR(WS-N) > 0
               MOVE HV-INDICATOR(WS-N) TO WS-ITEM
               PERFORM NAME-ITEM
               MOVE SPACES TO WS-CODE
               STRING "MOVE " FUNCTION TRIM(WS-REF) " TO CSQL-IND"
                   DELIMITED BY SIZE INTO WS-CODE
               PERFORM EMIT-CODE
           END-IF
           MOVE HV-ITEM(WS-N) TO WS-ITEM
           EVALUATE DI-KIND(WS-ITEM)
               WHEN "N"
                   PERFORM NAME-ITEM
                   MOVE SPACES TO WS-CODE
                   STRING "MOVE " FUNCTION TRIM(WS-REF) " TO CSQL-N"
                       FUNCTION TRIM(WS-ED-2)
                       DELIMITED BY SIZE INTO WS-CODE
                   PERFORM EMIT-CODE
               WHEN "V"
                   ADD 1 TO WS-ITEM
                   PERFORM NAME-ITEM
                   MOVE SPACES TO WS-CODE
                   STRING "MOVE " FUNCTION TRIM(WS-REF) " TO CSQL-VLEN"
                       DELIMITED BY SIZE INTO WS-CODE
                   PERFORM EMIT-CODE
           END-EVALUATE
           PERFORM EMIT-HOST-CALL.

       EMIT-HOST-CALL.
           PERFORM NAME-HOST-DATA
           MOVE SPACES TO WS-CODE
           STRING "CALL ""COBSQL"" USING SQLCA CSQL-V"
               FUNCTION TRIM(WS-ED) " " FUNCTION TRIM(WS-REF)
               " CSQL-WORK" DELIMITED BY SIZE INTO WS-CODE
           PERFORM EMIT-CODE.

      * WS-REF is what COBSQL reads or writes for host variable WS-N.
       NAME-HOST-DATA.
           MOVE HV-ITEM(WS-N) TO WS-ITEM
           EVALUATE DI-KIND(WS-ITEM)
               WHEN "N"
                   MOVE SPACES TO WS-REF
                   STRING "CSQL-N" FUNCTION TRIM(WS-ED-2)
                       DELIMITED BY SIZE INTO WS-REF
               WHEN "V"
                   ADD 2 TO WS-ITEM
                   PERFORM NAME-ITEM
               WHEN OTHER
                   PERFORM NAME-ITEM
           END-EVALUATE.

      * CSQL-SET is "Y" when there is a value, "0" for NULL and "N"
      * when there was no row: then nothing of the program changes.
       EMIT-OUTPUT.
           MOVE "OUT" TO DS-OP
           PERFORM DESCRIBE-HOST
           PERFORM EMIT-HOST-CALL
           MOVE HV-ITEM(WS-N) TO WS-ITEM
           EVALUATE DI-KIND(WS-ITEM)
               WHEN "N"
                   PERFORM NAME-ITEM
                   MOVE SPACES TO WS-CODE
                   STRING "IF CSQL-SET = ""Y"" MOVE CSQL-N"
                       FUNCTION TRIM(WS-ED-2) " TO "
                       FUNCTION TRIM(WS-REF) " END-IF"
                       DELIMITED BY SIZE INTO WS-CODE
                   PERFORM EMIT-CODE
               WHEN "V"
                   ADD 1 TO WS-ITEM
                   PERFORM NAME-ITEM
                   MOVE SPACES TO WS-CODE
                   STRING "IF CSQL-SET = ""Y"" MOVE CSQL-VLEN TO "
                       FUNCTION TRIM(WS-REF) " END-IF"
                       DELIMITED BY SIZE INTO WS-CODE
                   PERFORM EMIT-CODE
           END-EVALUATE
           IF HV-INDICATOR(WS-N) > 0
               MOVE HV-INDICATOR(WS-N) TO WS-ITEM
               PERFORM NAME-ITEM
               MOVE SPACES TO WS-CODE
               STRING "IF CSQL-SET NOT = ""N"" MOVE CSQL-IND TO "
                   FUNCTION TRIM(WS-REF) " END-IF"
                   DELIMITED BY SIZE INTO WS-CODE
               PERFORM EMIT-CODE
           END-IF.

      * WS-ED is the number of the descriptor for host variable WS-N,
      * a new one unless there is one already; WS-ED-2 is its scale.
       DESCRIBE-HOST.
           MOVE HV-ITEM(WS-N) TO WS-ITEM
           MOVE DI-KIND(WS-ITEM) TO DS-TYPE
           MOVE DI-SIZE(WS-ITEM) TO DS-SIZE
           MOVE DI-SCALE(WS-ITEM) TO DS-SCALE
           MOVE DI-SIGNED(WS-ITEM) TO DS-SIGNED
           MOVE DI-BYTES(WS-ITEM) TO DS-BYTES
           MOVE DI-NAME(WS-ITEM) TO DS-NAME
           MOVE "N" TO DS-INDICATOR
           IF HV-INDICATOR(WS-N) > 0
               MOVE "Y" TO DS-INDICATOR
           END-IF
           IF DS-TYPE = "N"
               MOVE "Y" TO WS-BUFFER(DS-SCALE + 1)
           END-IF
           MOVE DS-SCALE TO WS-ED-2
           PERFORM VARYING WS-I FROM 1 BY 1 UNTIL WS-I > VD-COUNT
                   OR VD(WS-I) = WS-DESCRIPTOR
               CONTINUE
           END-PERFORM
           IF WS-I > VD-COUNT
               IF VD-COUNT >= 3000
                   MOVE "more than 3000 host variables" TO WS-MSG
                   PERFORM REPORT-ERROR
                   MOVE 1 TO WS-I
               ELSE
                   ADD 1 TO VD-COUNT
                   MOVE WS-DESCRIPTOR TO VD(VD-COUNT)
               END-IF
           END-IF
           MOVE WS-I TO WS-ED.

       EMIT-WHENEVER.
           IF WH-SQLERROR NOT = SPACES
               MOVE SPACES TO WS-CODE
               STRING "IF SQLCODE < 0 " FUNCTION TRIM(WH-SQLERROR)
                   " END-IF" DELIMITED BY SIZE INTO WS-CODE
               PERFORM EMIT-CODE
           END-IF
           IF WH-NOT-FOUND NOT = SPACES
               MOVE SPACES TO WS-CODE
               STRING "IF SQLCODE = 100 " FUNCTION TRIM(WH-NOT-FOUND)
                   " END-IF" DELIMITED BY SIZE INTO WS-CODE
               PERFORM EMIT-CODE
           END-IF
           IF WH-SQLWARNING NOT = SPACES
               MOVE SPACES TO WS-CODE
               STRING "IF SQLWARN0 = ""W"" "
                   FUNCTION TRIM(WH-SQLWARNING) " END-IF"
                   DELIMITED BY SIZE INTO WS-CODE
               PERFORM EMIT-CODE
           END-IF.

      *----------------------------------------------------------------*
      * WORKING-STORAGE, when the program is complete                  *
      *----------------------------------------------------------------*
       FINISH-PROGRAM.
           IF ST-COUNT > 0 AND NS-COUNT < 200
               ADD 1 TO NS-COUNT
               MOVE WS-INSERT-AT TO NS-AFTER(NS-COUNT)
               COMPUTE NS-FIRST(NS-COUNT) = GL-COUNT + 1
               MOVE "Y" TO WS-TO-STORAGE
               PERFORM EMIT-STORAGE
               MOVE "N" TO WS-TO-STORAGE
               MOVE GL-COUNT TO NS-LAST(NS-COUNT)
           END-IF
           MOVE SPACES TO WS-PROGRAM-NAME WS-WHENEVER WS-DIVISION
           MOVE "N" TO WS-NAME-NEXT WS-ENDING WS-HAS-SQLCA
           MOVE "N" TO WS-HAS-DATA WS-HAS-WS
           MOVE 0 TO WS-INSERT-AT DI-COUNT ST-COUNT ST-POOL-USED
           MOVE 0 TO CU-COUNT CU-HOST-COUNT VD-COUNT
           MOVE ALL "N" TO WS-BUFFERS
           SET DE-SKIPS TO TRUE.

       EMIT-STORAGE.
           IF WS-HAS-DATA = "N"
               MOVE "       DATA DIVISION." TO WS-OUT
               PERFORM ADD-LINE
           END-IF
           IF WS-HAS-WS = "N"
               MOVE "       WORKING-STORAGE SECTION." TO WS-OUT
               PERFORM ADD-LINE
           END-IF
           MOVE "      *> Added by cobsqlpp: what the CALLs pass."
               TO WS-OUT
           PERFORM ADD-LINE
           IF WS-HAS-SQLCA = "N"
               MOVE "       COPY SQLCA." TO WS-OUT
               PERFORM ADD-LINE
           END-IF
           MOVE "       01  CSQL-GO PIC X(8) VALUE ""GO""." TO WS-OUT
           PERFORM ADD-LINE
           MOVE "       01  CSQL-END PIC X(8) VALUE ""END""." TO WS-OUT
           PERFORM ADD-LINE
           MOVE "       01  CSQL-WORK." TO WS-OUT
           PERFORM ADD-LINE
           MOVE "           05  CSQL-SET PIC X." TO WS-OUT
           PERFORM ADD-LINE
           MOVE "05  CSQL-IND PIC S9(9) SIGN LEADING SEPARATE."
               TO WS-OUT(12:)
           PERFORM ADD-LINE
           MOVE "05  CSQL-VLEN PIC S9(9) SIGN LEADING SEPARATE."
               TO WS-OUT(12:)
           PERFORM ADD-LINE
           PERFORM VARYING WS-I FROM 1 BY 1 UNTIL WS-I > 39
               IF WS-BUFFER(WS-I) = "Y"
                   PERFORM EMIT-BUFFER
               END-IF
           END-PERFORM
           PERFORM VARYING WS-N FROM 1 BY 1 UNTIL WS-N > VD-COUNT
               PERFORM EMIT-VARIABLE
           END-PERFORM
           PERFORM VARYING WS-N FROM 1 BY 1 UNTIL WS-N > ST-COUNT
               PERFORM EMIT-STATEMENT
           END-PERFORM.

       EMIT-BUFFER.
           COMPUTE WS-ED = WS-I - 1
           COMPUTE WS-ED-2 = 39 - WS-I
           MOVE SPACES TO WS-OUT
           EVALUATE WS-I
               WHEN 1
                   MOVE "01  CSQL-N0 PIC S9(38) SIGN LEADING SEPARATE."
                       TO WS-OUT(8:)
               WHEN 39
                   MOVE "01  CSQL-N38 PIC SV9(38)" TO WS-OUT(8:)
                   MOVE "SIGN LEADING SEPARATE." TO WS-OUT(33:)
               WHEN OTHER
                   STRING "01  CSQL-N" FUNCTION TRIM(WS-ED) " PIC S9("
                       FUNCTION TRIM(WS-ED-2) ")V9("
                       FUNCTION TRIM(WS-ED) ") SIGN LEADING SEPARATE."
                       DELIMITED BY SIZE INTO WS-OUT(8:)
           END-EVALUATE
           PERFORM ADD-LINE.

       EMIT-VARIABLE.
           MOVE VD(WS-N) TO WS-DESCRIPTOR
           MOVE WS-N TO WS-ED
           MOVE SPACES TO WS-OUT
           STRING "01  CSQL-V" FUNCTION TRIM(WS-ED) "."
               DELIMITED BY SIZE INTO WS-OUT(8:)
           PERFORM ADD-LINE
           MOVE SPACES TO WS-OUT
           STRING "05  PIC X(19) VALUE """ WS-DESCRIPTOR(1:19) """."
               DELIMITED BY SIZE INTO WS-OUT(12:)
           PERFORM ADD-LINE
           MOVE SPACES TO WS-OUT
           STRING "05  PIC X(40) VALUE """
               FUNCTION TRIM(DS-NAME) """."
               DELIMITED BY SIZE INTO WS-OUT(12:)
           PERFORM ADD-LINE.

      * The fields of CSQL-STMT (CSQLREC.cpy). The name has the
      * program's before it: two programs may each have a cursor C1.
       EMIT-STATEMENT.
           MOVE WS-N TO WS-ED
           MOVE SPACES TO WS-OUT
           STRING "01  CSQL-S" FUNCTION TRIM(WS-ED) "."
               DELIMITED BY SIZE INTO WS-OUT(8:)
           PERFORM ADD-LINE
           MOVE SPACES TO WS-OUT
           STRING "05  PIC X(8)  VALUE """
               FUNCTION TRIM(ST-OP(WS-N)) """."
               DELIMITED BY SIZE INTO WS-OUT(12:)
           PERFORM ADD-LINE
           MOVE SPACES TO WS-OUT
           STRING "05  PIC X(32) VALUE """
               FUNCTION TRIM(WS-PROGRAM-NAME) """."
               DELIMITED BY SIZE INTO WS-OUT(12:)
           PERFORM ADD-LINE
           MOVE SPACES TO WS-OUT
           IF ST-NAME(WS-N) = SPACES
               MOVE "05  PIC X(30) VALUE SPACES." TO WS-OUT(12:)
           ELSE
               STRING "05  PIC X(30) VALUE """
                   FUNCTION TRIM(ST-NAME(WS-N)) """."
                   DELIMITED BY SIZE INTO WS-OUT(12:)
           END-IF
           PERFORM ADD-LINE
           MOVE SPACES TO WS-OUT
           MOVE "NNNN" TO WS-ACTION
           IF ST-CURSOR(WS-N) > 0
               MOVE ST-CURSOR(WS-N) TO WS-C
               MOVE CU-HOLD(WS-C) TO WS-ACTION(1:1)
               MOVE CU-UPDATABLE(WS-C) TO WS-ACTION(2:1)
               MOVE CU-LOCK(WS-C) TO WS-ACTION(3:1)
               MOVE CU-DYNAMIC(WS-C) TO WS-ACTION(4:1)
           END-IF
           STRING "05  PIC X(4)  VALUE """ WS-ACTION(1:4) """."
               DELIMITED BY SIZE INTO WS-OUT(12:)
           PERFORM ADD-LINE
           MOVE ST-LEN(WS-N) TO WS-ED
           MOVE SPACES TO WS-OUT
           STRING "05  PIC 9(5)  VALUE " FUNCTION TRIM(WS-ED) "."
               DELIMITED BY SIZE INTO WS-OUT(12:)
           PERFORM ADD-LINE
           PERFORM EMIT-TEXT.

      * The SQL in pieces that fit a line, with its quotes doubled.
       EMIT-TEXT.
           MOVE ST-AT(WS-N) TO WS-K
           COMPUTE WS-UNTIL = ST-AT(WS-N) + ST-LEN(WS-N)
           PERFORM UNTIL WS-K >= WS-UNTIL
               MOVE SPACES TO WS-CODE
               MOVE 0 TO WS-J
               MOVE 0 TO WS-I
               PERFORM UNTIL WS-K >= WS-UNTIL OR WS-J >= 33
                   ADD 1 TO WS-J
                   ADD 1 TO WS-I
                   MOVE ST-POOL(WS-K:1) TO WS-CODE(WS-J:1)
                   IF ST-POOL(WS-K:1) = QUOTE
                       ADD 1 TO WS-J
                       MOVE QUOTE TO WS-CODE(WS-J:1)
                   END-IF
                   ADD 1 TO WS-K
               END-PERFORM
               MOVE SPACES TO WS-OUT
               MOVE WS-I TO WS-ED
               STRING "05  PIC X(" FUNCTION TRIM(WS-ED) ") VALUE """
                   WS-CODE(1:WS-J) """."
                   DELIMITED BY SIZE INTO WS-OUT(12:)
               PERFORM ADD-LINE
           END-PERFORM.

      *----------------------------------------------------------------*
      * Output                                                         *
      *----------------------------------------------------------------*
      * WS-CODE, one statement, from column 12, broken between words
      * so that column 72 is left for a period.
       EMIT-CODE.
           MOVE SPACES TO WS-OUT
           MOVE 11 TO WS-COL
           PERFORM VARYING WS-CODE-LEN FROM 1000 BY -1
                   UNTIL WS-CODE-LEN = 0
                       OR WS-CODE(WS-CODE-LEN:1) NOT = SPACE
               CONTINUE
           END-PERFORM
           MOVE 1 TO WS-FROM
           PERFORM UNTIL WS-FROM > WS-CODE-LEN
               MOVE 0 TO WS-J
               INSPECT WS-CODE(WS-FROM:) TALLYING WS-J
                   FOR CHARACTERS BEFORE INITIAL SPACE
               IF WS-COL + WS-J > 71
                   PERFORM ADD-LINE
                   MOVE SPACES TO WS-OUT
                   MOVE 15 TO WS-COL
               END-IF
               MOVE WS-CODE(WS-FROM:WS-J) TO WS-OUT(WS-COL + 1:)
               ADD WS-J TO WS-COL
               ADD 1 TO WS-COL
               ADD WS-J TO WS-FROM
               ADD 1 TO WS-FROM
           END-PERFORM
           PERFORM ADD-LINE.

       ADD-LINE.
           EVALUATE TRUE
               WHEN WS-TO-STORAGE = "Y"
                   IF GL-COUNT < MAX-LINES
                       ADD 1 TO GL-COUNT
                       MOVE WS-OUT TO GL-TEXT(GL-COUNT)
                   END-IF
                   MOVE SPACES TO WS-OUT
               WHEN SCAN-ONLY
                   CONTINUE
               WHEN OL-COUNT >= MAX-LINES
                   MOVE "more than 40000 lines" TO WS-MSG
                   PERFORM REPORT-ERROR
               WHEN OTHER
                   ADD 1 TO OL-COUNT
                   MOVE WS-OUT TO OL-TEXT(OL-COUNT)
                   MOVE WS-LINE-FILE TO OL-FILE(OL-COUNT)
                   MOVE WS-LINE-NO TO OL-LINE(OL-COUNT)
           END-EVALUATE.

       WRITE-OUTPUT.
           IF WS-OUT-PATH = SPACES
               MOVE "/dev/stdout" TO WS-OUT-PATH
           END-IF
           OPEN OUTPUT OUT-FILE
           IF WS-OUT-STATUS(1:1) NOT = "0"
               DISPLAY "cobsqlpp: cannot write "
                   FUNCTION TRIM(WS-OUT-PATH) UPON SYSERR
               MOVE 2 TO RETURN-CODE
               STOP RUN
           END-IF
           IF WS-MAP-PATH NOT = SPACES
               OPEN OUTPUT MAP-FILE
           END-IF
           MOVE 1 TO WS-N
           PERFORM VARYING WS-I FROM 1 BY 1 UNTIL WS-I > OL-COUNT
               MOVE OL-TEXT(WS-I) TO OUT-REC
               PERFORM WRITE-LINE
               IF WS-N <= NS-COUNT
                   IF NS-AFTER(WS-N) = WS-I
                       PERFORM VARYING WS-J FROM NS-FIRST(WS-N) BY 1
                               UNTIL WS-J > NS-LAST(WS-N)
                           MOVE GL-TEXT(WS-J) TO OUT-REC
                           PERFORM WRITE-LINE
                       END-PERFORM
                       ADD 1 TO WS-N
                   END-IF
               END-IF
           END-PERFORM
           CLOSE OUT-FILE
           IF WS-MAP-PATH NOT = SPACES
               CLOSE MAP-FILE
           END-IF.

       WRITE-LINE.
           WRITE OUT-REC
           IF WS-MAP-PATH NOT = SPACES
               MOVE OL-LINE(WS-I) TO WS-ED
               MOVE SPACES TO MAP-REC
               STRING FUNCTION TRIM(FI-PATH(OL-FILE(WS-I))) ":"
                   FUNCTION TRIM(WS-ED) DELIMITED BY SIZE INTO MAP-REC
               WRITE MAP-REC
           END-IF.

      * file:line: error: what is wrong. No output is written after
      * one, but the rest is still checked.
       REPORT-ERROR.
           ADD 1 TO WS-ERRORS
           MOVE WS-LINE-NO TO WS-ED
           IF WS-LINE-NO = 0
               DISPLAY "cobsqlpp: " FUNCTION TRIM(WS-MSG) UPON SYSERR
           ELSE
               DISPLAY FUNCTION TRIM(FI-PATH(WS-LINE-FILE)) ":"
                   FUNCTION TRIM(WS-ED) ": error: "
                   FUNCTION TRIM(WS-MSG) UPON SYSERR
           END-IF
           MOVE SPACES TO WS-MSG
           IF WS-ERRORS >= 100
               DISPLAY "cobsqlpp: too many errors" UPON SYSERR
               MOVE 1 TO RETURN-CODE
               STOP RUN
           END-IF.
