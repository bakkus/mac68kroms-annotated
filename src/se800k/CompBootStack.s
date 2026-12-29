; CompBootStack.s
; Gives the address of the stack during the boot
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CompBootStack
;
; Gives the address of the stack during the boot: the middle of the RAM, less $400 bytes.
; The RAM ends at MemTop, and in the Portable at BufPtr.
;
; In:    bootMemEnd  the variable with the end of this RAM: MemTop or BufPtr (Values.inc)
; Out:   A0.L  the address for SP
; Uses:  D0, A0
; Apple: OS/StartMgr/StartInit.a:2314-2322 (the same task with a different calculation)
;---------------------------------------------------------------------------------------------------
CompBootStack:
        MOVE.L    bootMemEnd,D0                 ; a low-memory variable (Values.inc)
        LSR.L     #1,D0
        MOVEA.L   D0,A0
        SUBA.W    #$400,A0                      ; space for QuickDraw and the GrafPort of BootRetry
        RTS
