; MouseInit.s
; Sets the speed of the mouse
; $0034C6-$003510
;
; The start of FindStartupDevice.s also tells about this file.
;
; FAULTS. MouseInit has a fault.

;---------------------------------------------------------------------------------------------------
; MouseInit                                                                                 $0034C6
;
; Sets the speed of the mouse. The parameter RAM contains a number from 0 to 4, and the 'mcky'
; resource with this number contains the 8 limits for the mouse routine. InitCrsrMgr gives the
; default limits.
;
; In:    SPVolCtl      bits 2-0 = sound volume, bits 6-3 = mouse speed, bit 7 = the alarm is on
;        MickeyBytes   the block for the mouse speed
; Out:   none
; Uses:  D0, A0, A1
; Apple: OS/Mouse.a:83-121
;---------------------------------------------------------------------------------------------------
MouseInit:
        MOVEQ     #0,D0
        MOVE.B    SPVolCtl,D0
        ANDI.W    #$78,D0                       ; only bits 6-3: the mouse speed
        LSR.B     #3,D0                         ; 0 to 15
        CMPI.B    #4,D0
        BLE.S     MouseInit.haveID              ; a good number
        ; A bad number: use 2, and write it into SPVolCtl. The mask $57 also clears bit 7, which
        ; stops the alarm. It keeps bits 4 and 6, thus a number of 8 or more becomes 10, and
        ; not 2.
        MOVE.L    D3,-(SP)
        MOVE.W    #2,D0
        MOVE.W    D0,D3
        ANDI.B    #$57,SPVolCtl
        LSL.B     #3,D3
        OR.B      D3,SPVolCtl
        MOVE.L    (SP)+,D3
MouseInit.haveID:
        SUBQ.W    #4,SP
        MOVE.L    #'mcky',-(SP)
        MOVE.W    D0,-(SP)
        _GetResource
        MOVE.L    (SP)+,D0
        BEQ.S     MouseInit.exit                ; not found: keep the default limits
        MOVEA.L   D0,A0
        MOVEA.L   (A0),A0
        MOVEA.L   MickeyBytes,A1
        ADDA.W    #mckTable,A1                  ; the limits are the last 8 bytes of the block
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0),(A1)
MouseInit.exit:
        RTS
