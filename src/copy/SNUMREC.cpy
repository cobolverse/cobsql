      *> SPDX-License-Identifier: MIT
      *> SNUM-REC: the call interface of SQLNUM (specs: sql-numbers).
      *> A number is a sign and 38 digits, the last SNUM-SCALE of them
      *> after the decimal point: the bytes of a
      *> PIC S9(38 - scale)V9(scale) SIGN LEADING SEPARATE item.
       01  SNUM-REC.
           05  SNUM-OP                 PIC X(6).
               88  SNUM-OP-FORMAT          VALUE "FORMAT".
               88  SNUM-OP-PARSE           VALUE "PARSE".
           05  SNUM-STATUS             PIC X(2).
               88  SNUM-OK                 VALUE "00".
               88  SNUM-NOT-NUMBER         VALUE "10".
               88  SNUM-OVERFLOW           VALUE "20".
               88  SNUM-BAD-OP             VALUE "90".
      *>       In: what the host variable can hold. SNUM-BYTES is the
      *>       size of a native binary (COMP-5) item, or 0.
           05  SNUM-DIGITS             PIC 9(2).
           05  SNUM-SCALE              PIC 9(2).
           05  SNUM-SIGNED             PIC X.
               88  SNUM-IS-SIGNED          VALUE "Y".
           05  SNUM-BYTES              PIC 9.
      *>       In: "Y" when the text came from a binary float, whose
      *>       digits after the 15th are noise.
           05  SNUM-APPROX             PIC X.
               88  SNUM-IS-APPROX          VALUE "Y".
           05  SNUM-VALUE              PIC X(39).
           05  SNUM-VALUE-PARTS REDEFINES SNUM-VALUE.
               10  SNUM-SIGN           PIC X.
               10  SNUM-DIGIT          PIC X OCCURS 38 TIMES.
      *>       Out: "Y" when nonzero digits after the point were cut.
           05  SNUM-CUT                PIC X.
               88  SNUM-WAS-CUT            VALUE "Y".
           05  SNUM-LEN                PIC 9(3).
           05  SNUM-TEXT               PIC X(200).
