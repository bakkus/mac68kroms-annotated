; GetFreeAux.s
; Gets the free record at the end of a queue of mark records or icon records
; $015944-$01597C
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetFreeAux                                                                                $015944
;
; Gets the free record at the end of a queue of mark records or icon records.
;
; Each of these queues has a free record at the end, because AddAuxRec adds one, if necessary,
; in each call of
; NMTASK. Thus a request can get its record while the interrupts are off, without a call of the
; Memory Manager.
;
; Name:  Apple, NotificationMgr.c:316
; In:    4(SP).L  the queue
; Out:   D0.L  the free record, or 0
; Uses:  D0
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:314-322
;---------------------------------------------------------------------------------------------------
GetFreeAux:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        MOVEA.L   qTail(A4),A3                  ; A3 = the last record
        MOVE.L    A3,D0
        BEQ.S     GetFreeAux.none               ; the queue has no record
        TST.W     qType(A3)                     ; 0 = free
        BNE.S     GetFreeAux.none
        MOVE.L    A3,D0
        BRA.S     GetFreeAux.done
GetFreeAux.none:
        MOVEQ     #0,D0
GetFreeAux.done:
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $80+10,'GetFreeAux',0         ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
