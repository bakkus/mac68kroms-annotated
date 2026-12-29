; SetCursor.s
; Changes the image of the cursor
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetCursor
;
; Changes the image of the cursor. It makes 4 arguments from the Cursor record and calls the cursor
; code through the vector JSetCrsr.
;
; In:    4(SP).L  the address of a Cursor record: data, mask, hotSpot
; Out:   none. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/LCursor.m.a:53-66
;---------------------------------------------------------------------------------------------------
SetCursor:
        MOVEA.L   4(SP),A0
        MOVE.L    hotSpot(A0),-(SP)
        MOVE.W    #$10,-(SP)                    ; the height: always 16 rows
        PEA       (A0)                          ; data
        PEA       mask(A0)
        MOVEA.L   JSetCrsr,A0
        JSR       (A0)                          ; CoreSetCursor (CoreSetBWCursor in the Mac II). It removes its 14 bytes of arguments
        MOVE.L    (SP)+,(SP)                    ; the return address replaces the argument
        RTS
