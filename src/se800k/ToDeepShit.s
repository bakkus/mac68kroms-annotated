; ToDeepShit.s
; The CPU exceptions that have no other handler
; $001320-$00136C
;
; The start of SysErrInit.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ToDeepShit                                                                                $001320
;
; The CPU exceptions that have no other handler come here from the table `GenExcps`. The routine
; finds the number of the exception, saves the state of the program, and continues in `SysErr2`.
;
; When the debugger is active (bit 7 of `MacJmp`), the routine does not save the new state. Then the
; registers, PC and SR of the first error stay. The 8 more bytes of a bus or address error go into
; `errBusInfo` each time.
;
; In:    (SP).L  return address of the BSR in `GenExcps`
;        4(SP)   exception frame of the CPU
; Out:   D0.W    number of the exception, 1-13, for `SysErr2`
; Uses:  none. `SysErr2` gets the registers back from the save area
; Apple: OS/StartMgr/StartErr.a:302-339
;---------------------------------------------------------------------------------------------------
ToDeepShit:
        MOVE.W    #$2700,SR
        TST.B     MacJmp
        BMI.S     ToDeepShit.number             ; the debugger is active: do not save
        MOVEM.L   D0-SP,seRegs
        ; The number of the BSR comes from its return address: (return address - table) / 2. The
        ; first BSR gives 1.
ToDeepShit.number:
        LEA       GenExcps(PC),A0
        MOVE.L    (SP)+,D0
        SUB.L     A0,D0
        LSR.W     #1,D0
        ; On a 68000, errors 1 and 2 put 4 more words on top of SR and PC. Move them to the save
        ; area.
        TST.B     CPUFlag                       ; 0 = 68000
        BNE.S     ToDeepShit.popState
        CMPI.W    #2,D0                         ; only errors 1 and 2 have more words
        BGT.S     ToDeepShit.popState
        MOVE.L    (SP)+,errBusInfo
        MOVE.L    (SP)+,errBusInfo+4
ToDeepShit.popState:
        TST.B     MacJmp
        BMI.S     ToDeepShit.skipState
        MOVE.W    (SP)+,errSR
        MOVE.L    (SP)+,errPC
        BRA.S     ToDeepShit.go
ToDeepShit.skipState:
        ADDQ.L    #6,SP                         ; the debugger is active: ignore SR and PC
ToDeepShit.go:
        BRA.S     SysErr2
