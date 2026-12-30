; AddrInRange.s
; Tests if an address is in a range
; $015C3E-$015C98
;
; The start of GetPID.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; AddrInRange                                                                               $015C3E
;
; Tests if an address is in a range. It removes the flags in the high byte of all 3 addresses first.
;
; Name:  Apple, NotificationMgr.c:233
; In:    4(SP).L  the address
;        8(SP).L  first address of the range
;        $C(SP).L  last address of the range
; Out:   D0.B  1 = the address is in the range, 0 = it is not
; Uses:  D0, D1
; Apple: Toolbox/NotificationMgr/NotificationMgr.c:231-237
;---------------------------------------------------------------------------------------------------
AddrInRange:
        LINK.W    A6,#0
        MOVEM.L   A3-A4,-(SP)
        MOVEA.L   $C(A6),A4
        MOVEA.L   8(A6),A3
        MOVE.L    A3,-(SP)
        JSR       StripAddress_0173C8(PC)
        MOVEA.L   D0,A3
        MOVEQ     #0,D0
        MOVE.L    D0,-(SP)
        MOVE.L    A4,-(SP)
        JSR       StripAddress_0173C8(PC)
        ADDQ.L    #4,SP
        MOVE.L    D0,D1
        MOVE.L    (SP)+,D0
        CMPA.L    D1,A3                         ; below the first address?
        BCS.S     AddrInRange.done              ; yes: D0 = 0
        MOVE.L    D0,-(SP)
        MOVE.L    $10(A6),-(SP)
        JSR       StripAddress_0173C8(PC)
        ADDQ.L    #4,SP
        MOVE.L    D0,D1
        MOVE.L    (SP)+,D0
        CMP.L     A3,D1                         ; above the last address?
        BCS.S     AddrInRange.done
        MOVEQ     #1,D0                         ; in the range
AddrInRange.done:
        MOVEM.L   -8(A6),A3-A4
        UNLK      A6
        RTS
        DC.B      $80+11,'AddrInRange'          ; the name of the routine for MacsBug
        DC.W      0                             ; the size of the constants after the name
