; ALLOCCURSOR.s
; Makes the data of the color cursor for each screen, in the depth that the screen has at this time
; $01D6F8-$01D706
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ALLOCCURSOR                                                                               $01D6F8
;
; Makes the data of the color cursor for each active screen, in the depth that it has at this time.
; InitGraf calls it. The work is in the cursor code, at the address in the second table of vectors.
; If the table is empty, the routine uses ALLOCCRSR in the ROM.
;
; In:    NewCrsrJTbl  the address of the routine, or 0
; Out:   none
; Uses:  D0, A0
; Apple: QuickDraw/LCursor.a:36-47
; Map:   ALLOCCURSOR
;---------------------------------------------------------------------------------------------------
ALLOCCURSOR:
        LEA       ALLOCCRSR(PC),A0
        MOVE.L    NewCrsrJTbl,D0
        BEQ.S     ALLOCCURSOR.call              ; the vectors are not ready
        MOVEA.L   D0,A0
ALLOCCURSOR.call:
        JMP       (A0)
