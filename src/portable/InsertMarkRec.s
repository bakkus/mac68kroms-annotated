; InsertMarkRec.s
; Finds or makes the mark record for a request, and links the two
; $015A3A-$015AB6
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InsertMarkRec                                                                             $015A3A
;
; Finds or makes the mark record for a request, and links the two. All requests of one program with
; the same nmMark use the same record.
;
; Name:  Apple, NotificationMgr.c:371
; In:    4(SP).L  the request (NMRec)
; Out:   D0.L  the mark record, or 0: there was no free record
; Uses:  D0, A0
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:366-390
;---------------------------------------------------------------------------------------------------
InsertMarkRec:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        MOVEA.L   BNMQHd,A0
        MOVEA.L   nmhMarks+qHead(A0),A3         ; the first mark record
        MOVE.W    nmReserved(A4),D6             ; D6 = the program, from GetPID
        MOVE.W    nmMark(A4),D7
        BRA.S     InsertMarkRec.test
InsertMarkRec.next:
        MOVEA.L   (A3),A3
InsertMarkRec.test:
        MOVE.L    A3,D0
        BEQ.S     InsertMarkRec.found
        CMP.W     nmxMark(A3),D7
        BNE.S     InsertMarkRec.other
        CMP.W     nmxPID(A3),D6
        BEQ.S     InsertMarkRec.found           ; the same program and mark: use this record
InsertMarkRec.other:
        TST.W     qType(A3)
        BNE.S     InsertMarkRec.next            ; in use for a different program or mark
InsertMarkRec.found:
        MOVE.L    A3,D0                         ; A3 = a record with the same data, the free record, or 0
        BNE.S     InsertMarkRec.link
        MOVEA.L   BNMQHd,A0
        PEA       nmhMarks(A0)
        JSR       GetFreeAux(PC)
        MOVEA.L   D0,A3
        ADDQ.L    #4,SP
InsertMarkRec.link:
        MOVE.L    A3,D0
        BEQ.S     InsertMarkRec.done            ; no record: NMTASK does this step again at the next call
        MOVE.W    D6,nmxPID(A3)
        MOVE.W    D7,nmxMark(A3)
        MOVE.L    A3,-(SP)
        MOVE.L    A4,-(SP)
        JSR       LinkAuxRec(PC)
        ADDQ.L    #8,SP
InsertMarkRec.done:
        MOVE.L    A3,D0
        MOVEM.L   -$10(A6),D6-D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $80+13,'InsertMarkRec'        ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
