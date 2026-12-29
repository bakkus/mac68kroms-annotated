; GenExcps.s
; The entry points of the exception vectors, one BSR for each error
; $0020FA-$002120
;
; The start of SysErrInit.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GenExcps                                                                                  $0020FA
;
; The entry points of the exception vectors, one BSR for each error. All go to `ToDeepShit`. The
; return address of the BSR tells which exception occurred.
;
; In:    the exception frame of the CPU on the stack
; Out:   see `ToDeepShit`
; Uses:  none. `SysErr2` gets the registers back from the save area
; Apple: OS/StartMgr/StartErr.a:348-370
;---------------------------------------------------------------------------------------------------
GenExcps:
        BSR.S     ToDeepShit                    ; 1: bus error
        BSR.S     ToDeepShit                    ; 2: address error
        BSR.S     ToDeepShit                    ; 3: illegal instruction
        BSR.S     ToDeepShit                    ; 4: zero divide
        BSR.S     ToDeepShit                    ; 5: CHK
        BSR.S     ToDeepShit                    ; 6: TRAPV
        BSR.S     ToDeepShit                    ; 7: privilege violation
        BSR.S     ToDeepShit                    ; 8: trace
        BSR.S     ToDeepShit                    ; 9: line 1010
        BSR.S     ToDeepShit                    ; 10: line 1111
        BSR.S     ToDeepShit                    ; 11: all others
        BSR.S     ToDeepShit                    ; 12: no vector uses it
IRQEXCEPTION:
        BSR.S     ToDeepShit                    ; 13: interrupt of level 1-6 without a handler
NMIEXCP:
        ; The programmer's button. The flag lets only the first push through, until MicroBug reads a
        ; key. The next pushes have no effect.
        BSET      #7,NMIFlag
        BEQ.S     GenExcps.first                ; the first push
        RTE
GenExcps.first:
        BSR.S     ToDeepShit                    ; 19: its return address is 38 bytes after the start of the table
