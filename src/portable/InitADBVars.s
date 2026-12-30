; InitADBVars.s
; Makes the variables of the ADB Manager, and puts the addresses of 2 of its routines into low memory
; $000416-$000440
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitADBVars                                                                               $000416
;
; Makes the variables of the ADB Manager, and puts the addresses of 2 of its routines into low
; memory. The VIA has no interrupt for the ADB in this machine. PMGRINT calls the entry for the
; shift register if the power chip has data of a device.
;
; Out:   ADBBase   the variables, 370 bytes
;        JADBProc  ADBPROC
; Uses:  D0, A0
;---------------------------------------------------------------------------------------------------
InitADBVars:
        MOVE.L    #$172,D0
        _NewPtrSysClear
        MOVE.L    A0,ADBBase
InitADBVars.1:
        LEA       ADBPROC-InitADBVars.1.L,A0
        LEA       InitADBVars.1(PC,A0.L),A0
        MOVE.L    A0,JADBProc
InitADBVars.2:
        LEA       FDBShiftInt-InitADBVars.2.L,A0
        LEA       InitADBVars.2(PC,A0.L),A0
        MOVE.L    A0,Lvl1DT+8                   ; the entry of the shift register: FDBShiftInt
        RTS
