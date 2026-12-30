; SystemError.s
; The trap _SysError
; $002120-$002186
;
; The start of SysErrInit.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SystemError                                                                               $002120
;
; The trap `_SysError`. Saves the registers, SR and the return address, and continues in `SysErr2`.
; If the error handler returns, the program continues after the trap.
;
; SysErr2: the exceptions of `ToDeepShit` and all system errors come here. If a debugger can handle
;          errors, the routine
;          calls it. If not, it calls `DSErrorHandler`, which shows the alert. When the handler
;          gives back 0, the program continues with the registers, SR and PC from the save area. The
;          debugger can change them there.
;
; In:    D0.W  number of the system error
; Out:   all registers as before. If bit 7 of MacJmp is 1, SP is 2 bytes too high
; Uses:  none
; Apple: OS/StartMgr/StartErr.a:386-401, 405-516
;---------------------------------------------------------------------------------------------------
SystemError:
        MOVEM.L   D0-SP,SEVarBase
        MOVE.W    SR,seSR
        MOVE.L    (SP)+,sePC
        TST.B     CPUFlag                       ; 0 = 68000
        BEQ.S     SysErr2
        CLR.W     -(SP)                         ; 68010 and above: the format word, for the RTE
SysErr2:
        TST.B     MacJmp
        BMI.S     SystemError.number            ; the debugger is active: do not write seA7
        MOVE.L    SP,seA7                       ; at the format word
SystemError.number:
        BSET      #dbgRunning,MacJmp            ; an error in the handler must not change the saved state
        MOVE.W    D0,DSErrCode
        BSR.W     DebugProlog
        BPL.S     SystemError.Call2DS           ; no debugger that can handle errors
        BNE.S     SystemError.CallDB            ; always goes: N = 1, thus the result is not zero
        ; The programmer's button gives error 19, and an interrupt without a handler gives error 13.
        ; Then call the debugger in MacJmp, if there is one, with error 0. Then it can start.
SystemError.Call2DS:
        CMPI.W    #dsIrqErr,D0
        BEQ.S     SystemError.interrupt         ; an interrupt
        CMPI.W    #$13,D0                       ; the programmer's button
        BNE.S     SystemError.CallDS
SystemError.interrupt:
        MOVEQ     #0,D0
        BRA.S     SystemError.CallDB
SystemError.CallDS:
        LEA       DSErrorHandler(PC),A1         ; the usual error handler
SystemError.CallDB:
        MOVE.L    A1,D1
        BEQ.S     SystemError.CallDS            ; address 0: no debugger
        JSR       (A1)
        TST.W     D0
        BNE.S     SystemError.CallDS            ; the handler did not repair the error: show the alert
        BCLR      #dbgRunning,MacJmp
        ; The restored SP points to the format word. Thus SR, PC and this word are a full frame for
        ; the RTE. But if bit 7 of MacJmp is 1 at a _SysError, SP is that of the MOVEM of
        ; SystemError, 2 bytes lower. The RTE then finds a different format word (see BadTrap), and
        ; the program continues with SP 2 bytes too high.
        MOVEM.L   SEVarBase,D0-SP
        MOVE.L    sePC,-(SP)
        MOVE.W    seSR,-(SP)
        RTE
