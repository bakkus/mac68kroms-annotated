; InitSCCGlobals.s
; Puts the addresses of the serial chip (SCC) into low memory
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitSCCGlobals
;
; Puts the addresses of the serial chip (SCC) into low memory. In the SE and the Portable, the chip
; has different addresses for reads and for writes. In the Mac II they are the same.
;
; Out:   SCCWr, SCCRd
;        PollProc   0 = no routine gets the serial data while a disk driver stops the interrupts
; Uses:  none
;---------------------------------------------------------------------------------------------------
InitSCCGlobals:
        MOVE.L    #SCCWBase,SCCWr
        MOVE.L    #SCCRBase,SCCRd
        CLR.L     PollProc
        RTS
