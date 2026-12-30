; initGlobals.s
; Makes the globals of the Sound Manager in the system heap, without a channel and with the timer off
; $00F064-$00F0BE
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; initGlobals                                                                               $00F064
;
; Makes the globals of the Sound Manager in the system heap, without a channel and with the timer
; off.
;
; In:    none
; Out:   D0.L  0, or the memory error in the low word
;        SMGlobals.L  the globals, or -1 if there is no memory
; Uses:  D0, D1, A0
;---------------------------------------------------------------------------------------------------
initGlobals:
        LINK.W    A6,#0
        ; The block has 16 bytes. No code of this module uses the last 4.
        MOVEQ     #$10,D0
        MOVE.L    D0,-(SP)
        JSR       NewSysPtr(PC)
        MOVE.L    D0,-(SP)
        JSR       SMGlobalLoc(PC)
        MOVE.L    D0,D1
        MOVE.L    (SP)+,D0
        MOVEA.L   D1,A0
        MOVE.L    D0,(A0)                       ; SMGlobals = the block, or 0
        JSR       SMGlobalLoc(PC)
        MOVEA.L   D0,A0
        TST.L     (A0)
        ADDQ.L    #4,SP
        BNE.S     initGlobals.ok
        JSR       SMGlobalLoc(PC)
        MOVEA.L   D0,A0
        MOVEQ     #-1,D0                        ; -1 = the Sound Manager has no globals
        MOVE.L    D0,(A0)
        JSR       MemError(PC)
        BRA.S     initGlobals.exit
initGlobals.ok:
        JSR       SMGlobalLoc(PC)
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVEQ     #0,D0
        MOVE.L    D0,(A0)                       ; smFirstChan = 0: no channel
        JSR       InitTimer(PC)
        MOVEQ     #0,D0
initGlobals.exit:
        UNLK      A6
        RTS
        DC.B      $8B,'initGlobals'             ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
