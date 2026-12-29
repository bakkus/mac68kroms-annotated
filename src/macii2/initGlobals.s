; initGlobals.s
; Makes the globals of the Sound Manager in the system heap, without a channel and with the timer off
; $005156-$005182
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; initGlobals                                                                               $005156
;
; Makes the globals of the Sound Manager in the system heap, without a channel and with the timer
; off.
;
; In:    none
; Out:   D0.L  0, or the memory error
;        SMGlobals.L  the globals, or -1 if there is no memory
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
initGlobals:
        PEA       smSize
        JSR       NewSysPtr(PC)
        MOVE.L    D0,SMGlobals
        ADDQ.L    #4,SP
        BNE.S     initGlobals.ok
        MOVEQ     #-1,D0                        ; -1 = the Sound Manager has no globals
        MOVE.L    D0,SMGlobals
        JSR       MemError(PC)
        BRA.S     initGlobals.exit
initGlobals.ok:
        MOVEA.L   SMGlobals,A0
        CLR.L     smFirstChan(A0)               ; no channel
        JSR       InitTimer(PC)
        CLR.W     D0
initGlobals.exit:
        EXT.L     D0
        RTS
