      *> SPDX-License-Identifier: MIT
      *> SPIC-REC: the call interface of SQLPIC (specs: host-variables).
       01  SPIC-REC.
           05  SPIC-PICTURE            PIC X(50).
           05  SPIC-STATUS             PIC X(2).
               88  SPIC-OK                 VALUE "00".
               88  SPIC-UNSUPPORTED        VALUE "10".
      *>       "C" characters, "N" a number.
           05  SPIC-CATEGORY           PIC X.
               88  SPIC-IS-CHAR            VALUE "C".
               88  SPIC-IS-NUMBER          VALUE "N".
      *>       Characters: the length. Numbers: the digits.
           05  SPIC-SIZE               PIC 9(5).
           05  SPIC-SCALE              PIC 9(5).
           05  SPIC-SIGNED             PIC X.
               88  SPIC-IS-SIGNED          VALUE "Y".
