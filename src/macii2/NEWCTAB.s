; NEWCTAB.s
; Makes a block for a color table with 2 entries
; $01EAC0-$01EAD0
;
; The start of OPENCPORT.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; NEWCTAB                                                                                   $01EAC0
;
; Makes a block for a color table with 2 entries. The block is all 0, and the caller fills it.
;
; In:    none
; Out:   4(SP).L  the handle. The caller makes the space for it before the call
; Uses:  D0, A0, A1
; Apple: QuickDraw/ColorAsm.a:433-445
;---------------------------------------------------------------------------------------------------
NEWCTAB:
        CLR.L     -(SP)
        MOVE.W    #ctRec+(2*ctEntrySize),-(SP)
        JSR       NewHandle(PC)
        MOVE.L    (SP)+,4(SP)                   ; the result, above the return address
        RTS
