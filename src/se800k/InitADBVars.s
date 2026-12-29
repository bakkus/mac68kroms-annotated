; InitADBVars.s
; Makes the block of variables for the ADB Manager
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitADBVars
;
; Makes the block of variables for the ADB Manager, and puts the interrupt routine of the manager in
; the level-1 table. The shift register of the VIA receives the ADB bytes. Its interrupt tells the
; manager about each byte.
;
; Out:   ADBBase     the block: 370 bytes, all zero, in the system heap
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
InitADBVars:
        MOVE.W    #$172,D0
        _NewPtrSysClear
        MOVE.L    A0,ADBBase
        LEA       FDBShiftInt(PC),A0
        MOVE.L    A0,Lvl1DT+8                   ; the entry for the VIA shift register
        RTS
