; InitTimerMgr.s
; Makes the variables of the Time Manager
;
; The start of GNEFilter.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; InitTimerMgr
;
; Makes the variables of the Time Manager: 8 bytes for its data, and the queue of its tasks after
; them.
;
; Out:   TimeVars   the block, 18 bytes in the system heap
; Uses:  D0, A0, A1
;---------------------------------------------------------------------------------------------------
InitTimerMgr:
        MOVEQ     #18,D0
        _NewPtrSysClear
        MOVE.L    A0,TimeVars
        LEA       MSQueue(A0),A1                ; the queue
        JSR       InitQueue(PC)
        RTS
