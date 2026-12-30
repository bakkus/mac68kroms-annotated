; MarkItem.s
; Step 1 of a request: the diamond mark in the Apple menu
; $016100-$01615C
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MarkItem                                                                                  $016100
;
; Step 1 of a request: the diamond mark in the Apple menu. The interrupts are off at the start. If
; there is no free mark record, the flag stays 0, and the next NMTASK does the step again.
;
; Name:  Apple, NotificationMgr.c:636
; In:    4(SP).L  the request (NMRec)
;        8(SP).L  the interrupt level before NMTASK
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:634-648
;---------------------------------------------------------------------------------------------------
MarkItem:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        TST.W     nmMark(A4)
        BEQ.S     MarkItem.noMark               ; the request wants no mark
        MOVE.L    A4,-(SP)
        JSR       InsertMarkRec(PC)
        MOVEA.L   D0,A3
        MOVE.L    A3,D0
        ADDQ.L    #4,SP
        BEQ.S     MarkItem.done                 ; no free record: the next NMTASK does this step again
        ORI.W     #nmfMarked,nmFlags(A4)
        MOVE.L    $C(A6),-(SP)
        JSR       spl(PC)                       ; interrupts on: this routine does not use the request from here on
        MOVE.L    A3,-(SP)
        MOVEQ     #noMark,D0
        MOVE.W    D0,-(SP)
        MOVEQ     #diamondMark,D1
        MOVE.W    D1,-(SP)
        JSR       SWAPDAMARK(PC)
        ADDQ.L    #4,SP
        BRA.S     MarkItem.done
MarkItem.noMark:
        ORI.W     #nmfMarked,nmFlags(A4)
MarkItem.done:
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $80+8,'MarkItem',0            ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
