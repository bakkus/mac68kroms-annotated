; SNDAPPDEAD.s
; Releases each sound channel that has its record in the heap of the application, and then turns the
; sound off
; $00F806-$00F85E
;
; The start of CallPascal.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SNDAPPDEAD                                                                                $00F806
;
; Releases each sound channel that has its record in the heap of the application, and then turns the
; sound off. The routine is also the trap $A0B8. VIAZINIT calls it through JSoundDead, before it
; makes a new heap zone for a program.
;
; In:    none
; Out:   none
; Uses:  D0-D2, A0, A1 and what a synthesizer or a modifier changes
;---------------------------------------------------------------------------------------------------
SNDAPPDEAD:
        LINK.W    A6,#0
        MOVEM.L   D3/A3-A4,-(SP)
        JSR       SMGlobalLoc(PC)
        MOVEA.L   D0,A0
        MOVEQ     #-1,D0                        ; SMGlobals = -1: the Sound Manager has no globals
        CMP.L     (A0),D0
        BEQ.S     SNDAPPDEAD.off
        JSR       SMGlobalLoc(PC)
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVEA.L   (A0),A3                       ; smFirstChan
        BRA.S     SNDAPPDEAD.check
SNDAPPDEAD.nextChan:
        MOVEA.L   nextChan(A3),A4               ; read it before the record goes away
        MOVE.L    A3,-(SP)
        JSR       inAppHeap(PC)
        TST.B     D0
        ADDQ.L    #4,SP
        BEQ.S     SNDAPPDEAD.next               ; not in this heap: the channel stays
        MOVE.L    A3,-(SP)
        JSR       disposChannel(PC)
        ADDQ.L    #4,SP
SNDAPPDEAD.next:
        MOVEA.L   A4,A3
SNDAPPDEAD.check:
        MOVE.L    A3,D0
        BNE.S     SNDAPPDEAD.nextChan
SNDAPPDEAD.off:
        JSR       SndAllOff(PC)
        MOVEM.L   -$C(A6),D3/A3-A4
        UNLK      A6
        RTS
        DC.B      $8A,'SNDAPPDEAD',0            ; the name of the routine, for a debugger
        DC.W      0                             ; no constants follow the name
