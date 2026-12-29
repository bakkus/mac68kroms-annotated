; DTCORE.s
; The trap _DTInstall: puts a deferred task into the queue DTQueue
; $005DB2-$005DCA
;
; The start of SINTCORE.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DTINSTALL                                                                                 $005DB2
;
; _DTInstall: puts a deferred task at the end of the queue DTQueue. The end of an interrupt routine
; calls these tasks, when all interrupts are possible again. An interrupt routine can call this code
; through jDTInstall and does not need the trap.
;
; Map:   DTINSTALL and DTCORE
; In:    A0.L  queue element: dtType = 7, dtAddr, dtParm
; Out:   D0.L  0 or vTypErr
; Uses:  D0, A1
; Apple: OS/DeferredTaskMgr.a:102-127 (without the test of SR in the file of 1994)
; Doc:   Inside Macintosh V, The Deferred Task Manager
;---------------------------------------------------------------------------------------------------
DTINSTALL:
DTCORE:
        CMPI.W    #dtQType,dtType(A0)
        BEQ.S     DTINSTALL.good
        MOVEQ     #vTypErr,D0
        BRA.S     DTINSTALL.exit
DTINSTALL.good:
        LEA       DTQueue,A1
        JSR       Enqueue(PC)                   ; _Enqueue
        MOVEQ     #0,D0
DTINSTALL.exit:
        RTS
