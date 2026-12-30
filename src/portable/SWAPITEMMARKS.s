; SWAPITEMMARKS.s
; Gives a menu item a new mark, but only if it has a specified old mark
; $015F7A-$015FC8
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SWAPITEMMARKS                                                                             $015F7A
;
; Gives a menu item a new mark, but only if it has a specified old mark. Thus a mark that the
; program made stays.
;
; Name:  Apple, NotificationMgr.c:596
; In:    $A(SP).L  the menu handle
;        8(SP).W  the item number
;        6(SP).W  the old mark
;        4(SP).W  the new mark
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:592-602
;---------------------------------------------------------------------------------------------------
SWAPITEMMARKS:
        LINK.W    A6,#-2
        MOVEM.L   D7/A3,-(SP)
        MOVE.W    $C(A6),D7
        MOVEA.L   $E(A6),A3
        MOVE.L    A3,-(SP)
        MOVE.W    D7,-(SP)
        PEA       -2(A6)
        _GetItmMark
        MOVE.W    -2(A6),D0
        CMP.W     $A(A6),D0                     ; is it the old mark?
        BNE.S     SWAPITEMMARKS.done
        MOVE.L    A3,-(SP)
        MOVE.W    D7,-(SP)
        MOVE.W    8(A6),-(SP)                   ; the new mark
        _SetItmMark
SWAPITEMMARKS.done:
        MOVEM.L   -$A(A6),D7/A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP
        JMP       (A0)
        DC.B      $80+13,'SWAPITEMMARKS'        ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
