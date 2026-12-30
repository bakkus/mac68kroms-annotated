; InsertIconRec.s
; Puts the icon of a request into the queue of icons that take turns with the apple in the menu bar
; $015AB6-$015B02
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InsertIconRec                                                                             $015AB6
;
; Puts the icon of a request into the queue of icons that take turns with the apple in the menu bar.
; Each request has its own icon record.
;
; This version knows only small icons of 32 bytes (a 16 by 16 bitmap). It does not look at the size
; of the handle. The later source also has color icons and the Application menu.
;
; Name:  Apple, NotificationMgr.c:394
; In:    4(SP).L  the request (NMRec)
; Out:   D0.L  the icon record, or 0: there was no free record
; Uses:  D0, A0
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:392-408 (a later version)
;---------------------------------------------------------------------------------------------------
InsertIconRec:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        MOVEA.L   BNMQHd,A0
        PEA       nmhIcons(A0)
        JSR       GetFreeAux(PC)
        MOVEA.L   D0,A3
        MOVE.L    A3,D0
        ADDQ.L    #4,SP
        BEQ.S     InsertIconRec.done            ; no free record
        MOVE.L    nmIcon(A4),nmxIcon(A3)
        MOVE.L    A3,-(SP)
        MOVE.L    A4,-(SP)
        JSR       LinkAuxRec(PC)
        ADDQ.L    #8,SP
InsertIconRec.done:
        MOVE.L    A3,D0
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $80+13,'InsertIconRec'        ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
