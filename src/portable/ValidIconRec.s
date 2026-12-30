; ValidIconRec.s
; Finds the first icon record with a request, from a given record to the end of the queue
; $015B02-$015B58
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ValidIconRec                                                                              $015B02
;
; Finds the first icon record with a request, from a given record to the end of the queue. The
; routine removes each record before it that has no request, and disposes of its memory. A free
; record (type 0) stays in the queue.
;
; Name:  Apple, NotificationMgr.c:414
; In:    4(SP).L  the first record to look at, or 0
; Out:   D0.L  a record with a request, or 0: end of the queue
; Uses:  D0, A0, A1
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:410-431 (a later version: it starts at the record
;        after the given one)
;---------------------------------------------------------------------------------------------------
ValidIconRec:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        BRA.S     ValidIconRec.test
ValidIconRec.look:
        MOVEA.L   (A4),A3                       ; A3 = the next record
        TST.W     qType(A4)
        BEQ.S     ValidIconRec.next             ; free: keep it
        MOVEA.L   BNMQHd,A0
        PEA       nmhIcons(A0)
        MOVE.L    A4,-(SP)
        JSR       Dequeue(PC)
        MOVE.L    A4,-(SP)
        JSR       DisposPtr_017354(PC)
        LEA       $C(SP),SP
ValidIconRec.next:
        MOVEA.L   A3,A4
ValidIconRec.test:
        MOVE.L    A4,D0
        BEQ.S     ValidIconRec.done
        TST.W     nmxRefs(A4)
        BEQ.S     ValidIconRec.look
ValidIconRec.done:
        MOVE.L    A4,D0
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $80+12,'ValidIconRec',0       ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
