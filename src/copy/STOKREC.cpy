      *> SPDX-License-Identifier: MIT
      *> STOK-REC: the call interface of SQLTOK (specs: translator).
      *> Set STOK-LINE, STOK-LEN, STOK-MODE and STOK-POS = 1, then CALL
      *> until STOK-END; STOK-POS moves past each token.
       01  STOK-REC.
           05  STOK-MODE               PIC X.
               88  STOK-COBOL              VALUE "C".
               88  STOK-SQL                VALUE "S".
               88  STOK-PICTURE            VALUE "P".
           05  STOK-LINE               PIC X(256).
           05  STOK-LEN                PIC 9(3).
           05  STOK-POS                PIC 9(3).
           05  STOK-STATUS             PIC X(2).
               88  STOK-OK                 VALUE "00".
               88  STOK-OPEN-STRING        VALUE "10".
               88  STOK-BAD-MODE           VALUE "90".
           05  STOK-TYPE               PIC X.
               88  STOK-WORD               VALUE "W".
               88  STOK-STRING             VALUE "S".
               88  STOK-PUNCT              VALUE "P".
               88  STOK-HOST               VALUE "H".
               88  STOK-END                VALUE "E".
           05  STOK-START              PIC 9(3).
           05  STOK-SIZE               PIC 9(3).
      *>       "Y" when a blank, or the start of the line, is before it.
           05  STOK-SPACED             PIC X.
