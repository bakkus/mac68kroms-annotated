; ToDeepShit.s
; The CPU exceptions that have no other handler come here from the table GenExcps
;
; The start of SysErrInit.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ToDeepShit
;
; The CPU exceptions that have no other handler come here from the table `GenExcps`. The routine
; finds the number of the
; exception, saves the state of the program, and continues in `SysErr2`.
;
; When the debugger is active (bit 7 of `MacJmp`), the registers, PC and SR of the first error
; stay. On a 68000, the 8 more bytes of a bus or address error go into `se000BE` each time.
;
; In:    (SP).L  return address of the BSR in `GenExcps`
;        4(SP)   exception frame of the CPU
; Out:   D0.W    number of the exception: 1-11, 13, or 19 in the Mac II, for `SysErr2`
;        (SP)    the exception frame of a 68020 without SR and PC: it starts at the format word. On
;                a 68000, nothing stays of the frame
; Uses:  none. `SysErr2` gets the registers back from the save area
; Apple: OS/StartMgr/StartErr.a:302-339
;---------------------------------------------------------------------------------------------------
ToDeepShit:
        MOVE.W    #$2700,SR
        TST.B     MacJmp
        BMI.S     ToDeepShit.number             ; the debugger is active: do not save
        MOVEM.L   D0-SP,SEVarBase
        ; The number of the BSR comes from its return address: (return address - table) / 2. The
        ; first BSR gives 1.
ToDeepShit.number:
        LEA       GenExcps(PC),A0
        MOVE.L    (SP)+,D0
        SUB.L     A0,D0
        LSR.W     #1,D0
        ; On a 68000, errors 1 and 2 put 4 more words on top of SR and PC. Move them to the save
        ; area. The 68020 of the Mac II does not use these lines.
        TST.B     CPUFlag                       ; 0 = 68000
        BNE.S     ToDeepShit.popState
        CMPI.W    #2,D0                         ; only errors 1 and 2 have more words
        BGT.S     ToDeepShit.popState
        MOVE.L    (SP)+,se000BE
        MOVE.L    (SP)+,se000BE+4
        ; On a 68020, the format word and all data after it stay on the stack, and the RTE in
        ; SysErr2 uses them again. On a 68000, the stack has no part of the frame after this step,
        ; and SysErr2 makes a new one for the RTE.
ToDeepShit.popState:
        TST.B     MacJmp
        BMI.S     ToDeepShit.skipState
        MOVE.W    (SP)+,seSR
        MOVE.L    (SP)+,sePC
        BRA.S     ToDeepShit.go
ToDeepShit.skipState:
        ADDQ.L    #6,SP                         ; the debugger is active: ignore SR and PC
ToDeepShit.go:
        BRA.S     SysErr2
