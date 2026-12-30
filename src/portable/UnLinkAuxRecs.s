; UnLinkAuxRecs.s
; Takes all mark records and icon records away from a request
; $0159FC-$015A3A
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; UnLinkAuxRecs                                                                             $0159FC
;
; Takes all mark records and icon records away from a request. It only counts the users of each
; record down. NMTASK removes a record without a user later, when the interrupts are on.
;
; Name:  Apple, NotificationMgr.c:355
; In:    4(SP).L  the request (NMRec)
; Out:   none
; Uses:  D0
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:353-364
;---------------------------------------------------------------------------------------------------
UnLinkAuxRecs:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        MOVEA.L   nmPrivate(A4),A3              ; A3 = the first record
        MOVEQ     #0,D0
        MOVE.L    D0,nmPrivate(A4)
        BRA.S     UnLinkAuxRecs.test
UnLinkAuxRecs.next:
        SUBQ.W    #1,nmxRefs(A3)
        MOVEA.L   nmxLink(A3),A3
UnLinkAuxRecs.test:
        MOVE.L    A3,D0
        BNE.S     UnLinkAuxRecs.next
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $80+13,'UnLinkAuxRecs'        ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
