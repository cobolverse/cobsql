      *> SPDX-License-Identifier: MIT
      *> CDRV-REC: what COBSQL asks of a database driver (CSQLLITE,
      *> CSQLPG). Specs: runtime. One statement at a time.
       01  CDRV-REC.
           05  CDRV-OP                 PIC X(8).
      *>       Open and close the connection; CDRV-TARGET, -USER and
      *>       -PASSWORD end in a NUL.
               88  CDRV-CONNECT            VALUE "CONNECT".
               88  CDRV-DISCONNECT         VALUE "DISCONN".
      *>       Run text with no values and no rows (BEGIN, COMMIT).
               88  CDRV-SIMPLE             VALUE "SIMPLE".
      *>       Run a statement and go to its first row, if any.
               88  CDRV-RUN                VALUE "RUN".
      *>       Open a cursor; then FETCH goes to its next row.
               88  CDRV-OPEN               VALUE "OPEN".
               88  CDRV-FETCH              VALUE "FETCH".
      *>       After RUN: is there another row?
               88  CDRV-NEXT               VALUE "NEXT".
      *>       Column CDRV-COLUMN of the current row, as text.
               88  CDRV-GET                VALUE "GET".
      *>       Forget the statement or cursor.
               88  CDRV-FREE               VALUE "FREE".
           05  CDRV-RESULT             PIC X.
               88  CDRV-ROW                VALUE "R".
               88  CDRV-DONE               VALUE "D".
               88  CDRV-ERROR              VALUE "E".
           05  CDRV-STATE              PIC X(5).
           05  CDRV-MESSAGE            PIC X(200).
           05  CDRV-DB                 USAGE POINTER.
           05  CDRV-TARGET             PIC X(1024).
           05  CDRV-USER               PIC X(256).
           05  CDRV-PASSWORD           PIC X(256).
      *>       The statement or cursor; COBSQL keeps one copy of this
      *>       group per open cursor.
           05  CDRV-STATEMENT.
               10  CDRV-HANDLE         USAGE POINTER.
               10  CDRV-CURSOR         PIC S9(9) COMP-5.
               10  CDRV-AT             PIC S9(9) COMP-5.
               10  CDRV-HAVE           PIC S9(9) COMP-5.
               10  CDRV-UPDATABLE      PIC X.
               10  CDRV-HOLD           PIC X.
               10  CDRV-LOCK           PIC X.
           05  CDRV-ROWS               PIC S9(18) COMP-5.
           05  CDRV-COLUMN             PIC S9(9) COMP-5.
           05  CDRV-COLUMNS            PIC S9(9) COMP-5.
           05  CDRV-VALUE              USAGE POINTER.
           05  CDRV-VALUE-LEN          PIC S9(9) COMP-5.
           05  CDRV-VALUE-NULL         PIC X.
           05  CDRV-VALUE-FLOAT        PIC X.
           05  CDRV-PARMS              PIC S9(9) COMP-5.
           05  CDRV-PARM               OCCURS 500 TIMES.
               10  CDRV-PARM-TYPE      PIC X.
                   88  CDRV-PARM-NULL      VALUE "0".
                   88  CDRV-PARM-NUMBER    VALUE "N" "D".
      *>               A number with decimals.
                   88  CDRV-PARM-DECIMAL   VALUE "D".
               10  CDRV-PARM-PTR       USAGE POINTER.
               10  CDRV-PARM-LEN       PIC S9(9) COMP-5.
           05  CDRV-SQL-LEN            PIC S9(9) COMP-5.
           05  CDRV-SQL                PIC X(34000).
