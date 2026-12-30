; FindItem.s
; Finds a menu item by its text, from the last item to the first
; $015E40-$015E9C
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; FindItem                                                                                  $015E40
;
; Finds a menu item by its text, from the last item to the first. The comparison ignores the
; difference between capital and small letters, but not between accents.
;
; Name:  Apple, NotificationMgr.c:257
; In:    4(SP).L  the menu handle
;        8(SP).L  the text, a Pascal string
; Out:   D0.W  the item number, or 0: it is not in the menu
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:253-268
;---------------------------------------------------------------------------------------------------
FindItem:
        LINK.W    A6,#-$100
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        LEA       -$100(A6),A3                  ; A3 = space for the text of an item
        SUBQ.L    #2,SP
        MOVE.L    A4,-(SP)
        _CountMItems
        MOVE.W    (SP)+,D7                      ; D7 = the number of the last item
        BRA.S     FindItem.test
FindItem.look:
        MOVE.L    A4,-(SP)
        MOVE.W    D7,-(SP)
        MOVE.L    A3,-(SP)
        _GetItem
        SUBQ.L    #2,SP
        MOVE.L    $C(A6),-(SP)
        MOVE.L    A3,-(SP)
        MOVEQ     #0,D0                         ; FALSE: capital and small letters are the same
        MOVE.B    D0,-(SP)
        MOVEQ     #1,D1                         ; TRUE: a letter with an accent is different
        MOVE.B    D1,-(SP)
        JSR       EQUALSTRING(PC)
        TST.B     (SP)+
        BEQ.S     FindItem.next                 ; a different text
        MOVE.W    D7,D0
        BRA.S     FindItem.done
FindItem.next:
        SUBQ.W    #1,D7
FindItem.test:
        TST.W     D7
        BGT.S     FindItem.look
        MOVEQ     #0,D0
FindItem.done:
        MOVEM.L   -$10C(A6),D7/A3-A4
        UNLK      A6
        RTS
        DC.B      $80+8,'FindItem',0            ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
