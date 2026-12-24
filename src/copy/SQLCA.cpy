      *> SPDX-License-Identifier: MIT
      *> SQLCA: what every SQL statement reports. The layout is DB2's,
      *> so programs that look at SQLERRD(3) or SQLWARN0 keep working.
      *> Written to be valid in both fixed and free format.
       01  SQLCA.
           05  SQLCAID             PIC X(8)            VALUE "SQLCA".
           05  SQLCABC             PIC S9(9) COMP-5    VALUE 136.
           05  SQLCODE             PIC S9(9) COMP-5    VALUE 0.
           05  SQLERRM.
               10  SQLERRML        PIC S9(4) COMP-5    VALUE 0.
               10  SQLERRMC        PIC X(70)           VALUE SPACES.
           05  SQLERRP             PIC X(8)            VALUE "COBSQL".
           05  SQLERRD             PIC S9(9) COMP-5    VALUE 0
                                   OCCURS 6 TIMES.
           05  SQLWARN.
               10  SQLWARN0        PIC X               VALUE SPACE.
               10  SQLWARN1        PIC X               VALUE SPACE.
               10  SQLWARN2        PIC X               VALUE SPACE.
               10  SQLWARN3        PIC X               VALUE SPACE.
               10  SQLWARN4        PIC X               VALUE SPACE.
               10  SQLWARN5        PIC X               VALUE SPACE.
               10  SQLWARN6        PIC X               VALUE SPACE.
               10  SQLWARN7        PIC X               VALUE SPACE.
           05  SQLEXT.
               10  SQLWARN8        PIC X               VALUE SPACE.
               10  SQLWARN9        PIC X               VALUE SPACE.
               10  SQLWARNA        PIC X               VALUE SPACE.
               10  SQLSTATE        PIC X(5)            VALUE "00000".
