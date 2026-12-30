; COPYSTRING.s
; Copies a Pascal string
; $015C98-$015CD4
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; COPYSTRING                                                                                $015C98
;
; Copies a Pascal string. The routine removes its arguments, as a Pascal procedure does.
;
; Name:  Apple, NotificationMgr.c:483
; In:    8(SP).L  the string
;        4(SP).L  the place for the copy
; Out:   none
; Uses:  D0, A0, A1
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:481-486
;---------------------------------------------------------------------------------------------------
COPYSTRING:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   8(A6),A4
        MOVEA.L   $C(A6),A3
        MOVEQ     #0,D0
        MOVE.B    (A3),D0                       ; the length
        ADDQ.L    #1,D0                         ; plus 1 for the length byte
        MOVE.L    D0,-(SP)
        MOVE.L    A4,-(SP)
        MOVE.L    A3,-(SP)
        JSR       BlockMove(PC)
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP
        JMP       (A0)
        DC.B      $80+10,'COPYSTRING',0         ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
