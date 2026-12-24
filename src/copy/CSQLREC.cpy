      *> SPDX-License-Identifier: MIT
      *> What generated programs pass to COBSQL (specs: runtime).
      *> A descriptor is a statement or a host variable; both start
      *> with the operation.
       01  CSQL-STMT.
           05  CSQL-OP                 PIC X(8).
           05  CSQL-NAME               PIC X(62).
           05  CSQL-HOLD               PIC X.
           05  CSQL-UPDATABLE          PIC X.
           05  CSQL-LOCK               PIC X.
           05  CSQL-DYNAMIC            PIC X.
           05  CSQL-LEN                PIC 9(5).
           05  CSQL-TEXT               PIC X(32000).
       01  CSQL-VAR REDEFINES CSQL-STMT.
           05  FILLER                  PIC X(8).
           05  CSQL-VAR-TYPE           PIC X.
               88  CSQL-VAR-CHAR           VALUE "C".
               88  CSQL-VAR-VARCHAR        VALUE "V".
               88  CSQL-VAR-NUMBER         VALUE "N".
           05  CSQL-VAR-SIZE           PIC 9(5).
           05  CSQL-VAR-SCALE          PIC 9(2).
           05  CSQL-VAR-SIGNED         PIC X.
           05  CSQL-VAR-BYTES          PIC 9.
           05  CSQL-VAR-INDICATOR      PIC X.
           05  CSQL-VAR-NAME           PIC X(40).
