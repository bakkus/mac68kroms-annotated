; ClearMarks.s
; Removes the diamond mark from all items of a menu
; $015FC8-$01600C
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ClearMarks                                                                                $015FC8
;
; Removes the diamond mark from all items of a menu.
;
; Name:  Apple, NotificationMgr.c:606
; In:    4(SP).L  the menu handle
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:604-611
;---------------------------------------------------------------------------------------------------
ClearMarks:
        LINK.W    A6,#0
        MOVEM.L   D7/A3,-(SP)
        MOVEA.L   8(A6),A3
        SUBQ.L    #2,SP
        MOVE.L    A3,-(SP)
        _CountMItems
        MOVE.W    (SP)+,D7                      ; D7 = the item number, from the last to 1
        BRA.S     ClearMarks.test
ClearMarks.next:
        MOVE.L    A3,-(SP)
        MOVE.W    D7,-(SP)
        SUBQ.W    #1,D7
        MOVEQ     #diamondMark,D0               ; the old mark
        MOVE.W    D0,-(SP)
        MOVEQ     #noMark,D1                    ; the new mark
        MOVE.W    D1,-(SP)
        JSR       SWAPITEMMARKS(PC)
ClearMarks.test:
        TST.W     D7
        BGT.S     ClearMarks.next
        MOVEM.L   -8(A6),D7/A3
        UNLK      A6
        RTS
        DC.B      $80+10,'ClearMarks',0         ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
