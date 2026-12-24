      *================================================================*
      * SPDX-License-Identifier: MIT                                   *
      * SQLCOD -- the SQLCODE DB2 programs test for, from the SQLSTATE *
      * the database reported. Component: lib (project.yaml). Pure.    *
      * Contract: specs/implemented/sqlcodes/SPEC.md                   *
      *================================================================*
       IDENTIFICATION DIVISION.
       PROGRAM-ID. SQLCOD.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       LINKAGE SECTION.
       COPY SCODREC.
       PROCEDURE DIVISION USING SCOD-REC.
       MAIN-LOGIC.
           PERFORM MAP-STATE
           GOBACK.

       MAP-STATE.
           EVALUATE SCOD-STATE
               WHEN "00000" MOVE 0 TO SCOD-CODE
               WHEN "02000" MOVE 100 TO SCOD-CODE
               WHEN "07001" MOVE -313 TO SCOD-CODE
               WHEN "07003" MOVE -518 TO SCOD-CODE
               WHEN "08003" MOVE -900 TO SCOD-CODE
               WHEN "21000" MOVE -811 TO SCOD-CODE
               WHEN "22001" MOVE -404 TO SCOD-CODE
               WHEN "22002" MOVE -305 TO SCOD-CODE
               WHEN "22003" MOVE -406 TO SCOD-CODE
               WHEN "22007" MOVE -181 TO SCOD-CODE
               WHEN "22008" MOVE -181 TO SCOD-CODE
               WHEN "22012" MOVE -802 TO SCOD-CODE
               WHEN "22P02" MOVE -420 TO SCOD-CODE
               WHEN "23502" MOVE -407 TO SCOD-CODE
               WHEN "23503" MOVE -530 TO SCOD-CODE
               WHEN "23505" MOVE -803 TO SCOD-CODE
               WHEN "23514" MOVE -545 TO SCOD-CODE
               WHEN "24501" MOVE -501 TO SCOD-CODE
               WHEN "24502" MOVE -502 TO SCOD-CODE
               WHEN "24504" MOVE -508 TO SCOD-CODE
               WHEN "26501" MOVE -514 TO SCOD-CODE
               WHEN "40001" MOVE -911 TO SCOD-CODE
               WHEN "40P01" MOVE -911 TO SCOD-CODE
               WHEN "42501" MOVE -551 TO SCOD-CODE
               WHEN "42601" MOVE -104 TO SCOD-CODE
               WHEN "42703" MOVE -206 TO SCOD-CODE
               WHEN "42705" MOVE -1013 TO SCOD-CODE
               WHEN "42806" MOVE -303 TO SCOD-CODE
               WHEN "42883" MOVE -440 TO SCOD-CODE
               WHEN "42P01" MOVE -204 TO SCOD-CODE
               WHEN "42P07" MOVE -601 TO SCOD-CODE
               WHEN "55P03" MOVE -913 TO SCOD-CODE
               WHEN "57014" MOVE -952 TO SCOD-CODE
               WHEN OTHER PERFORM MAP-CLASS
           END-EVALUATE.

      * No code of its own: go by the class, the first two characters.
       MAP-CLASS.
           EVALUATE SCOD-STATE(1:2)
               WHEN "01" MOVE 0 TO SCOD-CODE
               WHEN "08" MOVE -30081 TO SCOD-CODE
               WHEN "28" MOVE -30082 TO SCOD-CODE
               WHEN OTHER MOVE -901 TO SCOD-CODE
           END-EVALUATE.
