; LinkAuxRec.s
; Gives a mark record or an icon record to a request
; $0159C0-$0159FC
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; LinkAuxRec                                                                                $0159C0
;
; Gives a mark record or an icon record to a request. nmPrivate of the request is the start of a
; list of its records.
;
; A mark record can have more than one request, but it has only one link. This is correct only
; because the mark comes first: its link is then always 0 (NotificationMgr.c:366-369).
;
; Name:  Apple, NotificationMgr.c:345
; In:    4(SP).L  the request (NMRec)
;        8(SP).L  the record
; Out:   none
; Uses:  none
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:343-351
;---------------------------------------------------------------------------------------------------
LinkAuxRec:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        MOVEA.L   $C(A6),A3
        MOVE.W    #-1,qType(A3)                 ; in use
        ADDQ.W    #1,nmxRefs(A3)
        MOVE.L    nmPrivate(A4),nmxLink(A3)     ; the record goes to the start of the list
        MOVE.L    A3,nmPrivate(A4)
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $80+10,'LinkAuxRec',0         ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
