; INITDTQUEUE.s
; Makes an empty queue for the Deferred Task Manager
; $00099E-$0009B0
;
; The start of InitIOMgr.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; INITDTQUEUE                                                                               $00099E
;
; Makes an empty queue for the Deferred Task Manager. It puts the address of the routine that adds a
; task into low memory.
;
; Out:   DTQueue      an empty queue
;        JDTInstall   DTINSTALL
; Uses:  A1
;---------------------------------------------------------------------------------------------------
INITDTQUEUE:
        LEA       DTQueue,A1
        JSR       InitQueue(PC)
        LEA       DTINSTALL(PC),A1              ; this routine adds a task to the queue
        MOVE.L    A1,JDTInstall
        RTS
