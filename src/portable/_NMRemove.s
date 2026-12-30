; _NMRemove.s
; The body of the trap _NMRemove ($A05F): removes a request from the queue
; $015BDE-$015C3E
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; _NMRemove                                                                                 $015BDE
;
; The body of the trap _NMRemove ($A05F): removes a request from the queue. The next NMTASK removes
; its mark, if no other request uses it. An icon on the screen stays until the next picture.
; If the alert of this request is on the screen, a flag tells NMFILTER to
; close it.
;
; Name:  Apple, NotificationMgr.c:466
; In:    4(SP).L  the request (NMRec)
; Out:   D0.W  0, nmTypErr: qType is not nmType, or qErr (-1): it is not in the queue
; Uses:  D0, A0, A1
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:460-479
; Doc:   Inside Macintosh VI, chapter 24; Technical Note 184
;---------------------------------------------------------------------------------------------------
_NMRemove:
        LINK.W    A6,#0
        MOVEM.L   D7/A3,-(SP)
        MOVEA.L   8(A6),A3
        MOVEQ     #nmType,D0
        CMP.W     qType(A3),D0
        BEQ.S     _NMRemove.typeOK
        MOVE.W    #nmTypErr,D0
        BRA.S     _NMRemove.done
_NMRemove.typeOK:
        MOVEA.L   BNMQHd,A0
        MOVE.L    A0,-(SP)
        MOVE.L    A3,-(SP)
        JSR       Dequeue(PC)
        MOVE.W    D0,D7                         ; D7 = the result
        ADDQ.L    #8,SP
        BNE.S     _NMRemove.result              ; not in the queue
        MOVEQ     #nmfAlertUp+nmfAlertDone,D0
        AND.W     nmFlags(A3),D0
        CMPI.W    #nmfAlertUp,D0
        BNE.S     _NMRemove.unlink              ; there is no alert, or the user closed it
        MOVEA.L   BNMQHd,A0
        ORI.W     #nmfAlertOff,(A0)             ; NMFILTER closes the alert at the next event
_NMRemove.unlink:
        MOVE.L    A3,-(SP)
        JSR       UnLinkAuxRecs(PC)
        ADDQ.L    #4,SP
_NMRemove.result:
        MOVE.W    D7,D0
_NMRemove.done:
        MOVEM.L   -8(A6),D7/A3
        UNLK      A6
        RTS
        DC.B      $80+9,'_NMRemove'             ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
