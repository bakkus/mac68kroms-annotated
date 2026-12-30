; SystemError.s
; The trap _SysError, and SysErr2 for all errors
; $001386-$0013F4
;
; The start of SysErrInit.s also tells about this file.
;
; FAULTS. SysErr2 has faults.

;---------------------------------------------------------------------------------------------------
; SystemError                                                                               $001386
;
; The trap `_SysError`. Saves the registers, SR and the return address, and continues in `SysErr2`.
; If the error handler returns, the program continues after the trap.
;
; In:    D0.W  number of the system error
; Out:   all registers as before. If bit 7 of MacJmp is 1, SP is 4 bytes lower
; Uses:  none
; Apple: OS/StartMgr/StartErr.a:386-401
;---------------------------------------------------------------------------------------------------
SystemError:
        MOVEM.L   D0-SP,seRegs
        MOVE.W    SR,errSR
        MOVE.L    (SP)+,errPC                   ; off the stack: SysErr2 returns with an RTE
        TST.B     CPUFlag                       ; 0 = 68000
        BEQ.S     SysErr2
        CLR.W     -(SP)                         ; 68010 and above: the format word, for the RTE

;---------------------------------------------------------------------------------------------------
; SysErr2                                                                                   $0013A2
;
; The exceptions of `ToDeepShit` and all system errors come here. If a debugger can handle errors,
; the routine calls it. If not, it calls `DSErrorHandler`, which shows the alert. When the handler
; gives back 0, the program continues with the registers, SR and PC from the save area. The debugger
; can change them there.
;
; In:    D0.W  error number, 13 = interrupt
;        seRegs, errSR, errPC  state of the program
; Out:   all registers come from the save area
; Uses:  all. They come from the save area
; Apple: OS/StartMgr/StartErr.a:405-516
;---------------------------------------------------------------------------------------------------
SysErr2:
        TST.B     MacJmp
        BMI.S     SysErr2.number                ; the debugger is active: do not write errSP
        MOVE.L    SP,errSP                      ; the A7 slot of seRegs: SP without the return address
SysErr2.number:
        BSET      #dbgRunning,MacJmp            ; an error in the handler must not change the saved state
        MOVE.W    D0,DSErrCode
        BSR.W     DebugProlog
        BPL.S     SysErr2.Call2DS               ; no debugger that can handle errors
        BNE.S     SysErr2.CallDB                ; always goes: N = 1, thus the result is not zero
        ; The programmer's button gives error 13. Then call the debugger in MacJmp, if there is one,
        ; with error 0. Then it can start.
SysErr2.Call2DS:
        CMPI.W    #dsIrqErr,D0
        BNE.S     SysErr2.CallDS
        MOVEQ     #0,D0
        BRA.S     SysErr2.CallDB
SysErr2.CallDS:
        LEA       DSErrorHandler(PC),A1
SysErr2.CallDB:
        MOVE.L    A1,D1
        BEQ.S     SysErr2.CallDS                ; address 0: no debugger
        JSR       (A1)
        TST.W     D0
        BNE.S     SysErr2.CallDS                ; the handler did not repair the error: show the alert
        BCLR      #dbgRunning,MacJmp
        ; After a _SysError with bit 7 of MacJmp set, errSP is from the MOVEM of SystemError. Then SP
        ; keeps the return address of the trap, and the program continues with SP 4 bytes lower.
        ; This occurs at the first _SysError after the user clicks Resume in an alert, because that
        ; button does not clear the bit (see RunButtonProc). MacsBug 6.2.2 does not use _SysError.
        MOVEM.L   seRegs,D0-SP                  ; SP from errSP: without the return address of the trap
        MOVE.L    errPC,-(SP)                   ; the frame for the RTE
        MOVE.W    errSR,-(SP)
        RTE
