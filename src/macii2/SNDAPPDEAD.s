; SNDAPPDEAD.s
; Releases each sound channel that has its record in the heap of the application
; $005746-$005782
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SNDAPPDEAD                                                                                $005746
;
; Releases each sound channel that has its record in the heap of the application. The routine is
; also the trap $A0B8. VIAZINIT calls it through JSoundDead, before it makes a new heap zone for a
; program.
;
; In:    none
; Out:   none
; Uses:  D0, D1, A0, A1
;---------------------------------------------------------------------------------------------------
SNDAPPDEAD:
        MOVEM.L   A2-A3,-(SP)
        MOVEQ     #-1,D0                        ; SMGlobals = -1: the Sound Manager has no globals
        CMP.L     SMGlobals,D0
        BEQ.S     SNDAPPDEAD.off
        MOVEA.L   SMGlobals,A0
        MOVEA.L   (A0),A2                       ; the first channel
        BRA.S     SNDAPPDEAD.check
SNDAPPDEAD.channel:
        MOVEA.L   nextChan(A2),A3               ; read it before the record goes away
        MOVE.L    A2,-(SP)
        JSR       inAppHeap(PC)
        MOVE.B    D0,D0                         ; test the result, a byte
        ADDQ.L    #4,SP
        BEQ.S     SNDAPPDEAD.next               ; not in this heap: the channel stays
        MOVE.L    A2,-(SP)
        JSR       disposChannel(PC)
        ADDQ.L    #4,SP
SNDAPPDEAD.next:
        MOVEA.L   A3,A2
SNDAPPDEAD.check:
        MOVE.L    A2,D0
        BNE.W     SNDAPPDEAD.channel
SNDAPPDEAD.off:
        JSR       SndAllOff(PC)
        MOVEM.L   (SP)+,A2-A3
        RTS
