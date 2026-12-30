; RotateIcon.s
; Step 2 of a request: puts its icon into the queue of icons for the menu bar
; $01615C-$01619C
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; RotateIcon                                                                                $01615C
;
; Step 2 of a request: puts its icon into the queue of icons for the menu bar. The interrupts are
; off. The end of NMTASK draws the icon.
;
; Name:  Apple, NotificationMgr.c:652
; In:    4(SP).L  the request (NMRec)
;        8(SP).L  the interrupt level before NMTASK. Not used
; Out:   none
; Uses:  D0, A0
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:650-658
;---------------------------------------------------------------------------------------------------
RotateIcon:
        LINK.W    A6,#0
        MOVE.L    A3,-(SP)
        MOVEA.L   8(A6),A3
        TST.L     nmIcon(A3)
        BEQ.S     RotateIcon.noIcon             ; the request has no icon
        MOVE.L    A3,-(SP)
        JSR       InsertIconRec(PC)
        TST.L     D0
        ADDQ.L    #4,SP
        BEQ.S     RotateIcon.done               ; no free record: the next NMTASK does this step again
        ORI.W     #nmfIconIn,nmFlags(A3)
        BRA.S     RotateIcon.done
RotateIcon.noIcon:
        ORI.W     #nmfIconIn,nmFlags(A3)
RotateIcon.done:
        MOVEA.L   -4(A6),A3
        UNLK      A6
        RTS
        DC.B      $80+10,'RotateIcon',0         ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
