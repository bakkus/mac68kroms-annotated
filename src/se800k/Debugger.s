; Debugger.s
; A routine for the trap _Debugger, and DebugProlog
; $0012C6-$001320
;
; The start of SysErrInit.s also tells about this file.
;
; FAULTS. Debugger has a fault.

;---------------------------------------------------------------------------------------------------
; Debugger                                                                                  $0012C6
;
; A routine for the trap `_Debugger`. No code of this ROM goes to it: the trap table has no routine
; for $A9FF, thus the trap goes to `BadTrap`. The purpose of the routine is to call the debugger in
; `MacJmp` with the arguments of the program. Without a debugger, it must have no effect.
;
; This code has an error and cannot call a debugger. It first sets the bit "debugger is active",
; which is the sign bit of the flag byte. The BLE tests N xor V. After the ADD.B in `DebugProlog`,
; N xor V is equal to that bit 7. Thus the BLE always goes to the exit, and the routine only removes
; the arguments. The source of 1994 has the same code.
;
; In:    (SP).L  return address
;        4(SP).W  command word for the debugger
;        6(SP).W  size of the arguments in bytes
;        8(SP)    the arguments
; Out:   all arguments are off the stack
; Uses:  A0
; Apple: OS/StartMgr/StartErr.a:245-271
;---------------------------------------------------------------------------------------------------
Debugger:
        MOVEM.L   D0-SP,seRegs                  ; all registers, with the stack pointer
        BSET      #dbgRunning,MacJmp
        LINK.W    A6,#0
        LEA       dbgArgs(A6),A0
        MOVE.W    (A0)+,D0                      ; command word
        MOVE.W    (A0)+,errCmdSize
        BSR.S     DebugProlog
        BLE.S     Debugger.DebugErr             ; always goes to the exit, see above
        BSET      #$F,D0                        ; no program comes here: tell the debugger that a trap called it
        JSR       (A1)                          ; A0 = the arguments
        BRA.S     Debugger.DebugAdios
Debugger.DebugErr:
        MOVEQ     #seNoDB,D0                    ; no effect: the MOVEM below changes D0 again
Debugger.DebugAdios:
        UNLK      A6                            ; all registers back
        MOVEM.L   seRegs,D0-SP
        MOVEA.L   (SP)+,A0
        ADDA.W    errCmdSize,SP                 ; remove the arguments
        ADDQ.L    #4,SP                         ; and the size and command words
        BCLR      #dbgRunning,MacJmp
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DebugProlog                                                                               $00130E
;
; Gets the debugger's address from `MacJmp` and tests its flags. The first byte of `MacJmp` is not
; part of the address. Bit 7 tells that the debugger is active, bit 6 that it can handle system
; errors, and bit 5 that it is in memory.
;
; In:    MacJmp.L  flags and address of the debugger
; Out:   A1    address of the debugger, or 0
;        N     bit 6: the debugger can handle system errors
; Uses:  D2, D3, A1
; Apple: OS/StartMgr/StartErr.a:277-284
; Doc:   Macsbug Reference and Debugging Guide, "How MacsBug Installs Itself", for the flags
;---------------------------------------------------------------------------------------------------
DebugProlog:
        MOVE.L    MacJmp,D2
        AND.L     Lo3Bytes,D2                   ; remove the flag byte
        MOVEA.L   D2,A1
        MOVE.B    MacJmp,D3
        ADD.B     D3,D3                         ; move bit 6 into the sign
        RTS
