; DEFBUTPROC.s
; Draws the thick frame of the default button
; $015DE8-$015E40
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DEFBUTPROC                                                                                $015DE8
;
; Draws the thick frame of the default button. It is the procedure of item 2 of the alert, a user
; item around the button. The Dialog Manager calls it for each update.
;
; Name:  Apple, NotificationMgr.c:546
; In:    6(SP).L  the dialog
;        4(SP).W  the item number
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:545-559
;---------------------------------------------------------------------------------------------------
DEFBUTPROC:
        LINK.W    A6,#-$20
        MOVE.L    A3,-(SP)
        MOVEA.L   $A(A6),A3
        PEA       -$20(A6)
        _GetPenState                            ; keep the pen of the caller
        MOVEQ     #3,D0
        MOVE.W    D0,-(SP)
        MOVE.W    D0,-(SP)
        _PenSize
        MOVE.L    A3,-(SP)
        MOVE.W    8(A6),-(SP)
        PEA       -$E(A6)
        PEA       -$C(A6)
        PEA       -8(A6)
        _GetDItem                               ; the rectangle of the item
        PEA       -8(A6)
        MOVEQ     #$10,D0                       ; corners of 16 by 16
        MOVE.W    D0,-(SP)
        MOVE.W    D0,-(SP)
        _FrameRoundRect
        PEA       -$20(A6)
        _SetPenState
        MOVEA.L   -$24(A6),A3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP
        JMP       (A0)
        DC.B      $80+10,'DEFBUTPROC',0         ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
