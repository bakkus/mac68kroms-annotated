; SETCCURSOR.s
; Sets the cursor to a color cursor
; $01D734-$01D742
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SETCCURSOR                                                                                $01D734
;
; Sets the cursor to a color cursor. The work is in the cursor code, at the address in JSetCCrsr.
;
; That code gets the address of the record from the handle one time, and then calls routines that
; can move memory. The handle is not locked here. A patch of the System for this ROM locks it before
; the call and restores its state after it.
;
; PROCEDURE SetCCursor(cCrsr: CCrsrHandle)
;
; In:    4(SP).L  handle of the color cursor
; Out:   none. The routine removes the argument
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/LCursor.a:79-99. The patch is Patches/PatchIIROM.a:3296-3321
; Map:   SETCCURSOR
;---------------------------------------------------------------------------------------------------
SETCCURSOR:
        MOVE.L    4(SP),-(SP)                   ; the handle again
        MOVEA.L   JSetCCrsr,A0
        JSR       (A0)                          ; $01AE8E, unless a program changed the vector. It removes its argument
        MOVE.L    (SP)+,(SP)                    ; the return address replaces the argument
        RTS
