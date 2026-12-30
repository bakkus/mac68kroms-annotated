; InitEvents.s
; Makes the event queue
;
; The start of GNEFilter.s also tells about this file, in the Portable that of FindStartupDevice.s.

;---------------------------------------------------------------------------------------------------
; InitEvents
;
; Makes the event queue. Each element has 22 bytes. It fills all elements with $FF.
;
; In:    D0.W  the number of events that the queue can hold
; Out:   D0.W  the result of NewPtr. The routine does not examine it
; Uses:  D0-D2, A0, A1
; Apple: OS/OSEventMgr.a:159-182
;---------------------------------------------------------------------------------------------------
InitEvents:
        MOVE.W    D0,D2
        MOVEQ     #evtQBlkSize,D0
        MULU.W    D2,D0
        MOVE.L    D0,D1
        _NewPtrSysClear
        ; Fill the low-memory variables from the top down: EvtBufCnt, EventQueue, SysEvtBuf and
        ; SysEvtMask.
        LEA       EvtBufCnt,A1
        SUBQ.W    #1,D2
        MOVE.W    D2,(A1)
        CLR.L     -(A1)                         ; the last element: none
        CLR.L     -(A1)                         ; the first element: none
        CLR.W     -(A1)                         ; the queue flags
        MOVE.L    A0,-(A1)                      ; SysEvtBuf
InitEvents.InitEvLoop:
        NOT.W     (A0)+                         ; from 0 to $FFFF
        SUBQ.W    #2,D1
        BNE.S     InitEvents.InitEvLoop
        MOVE.W    #$FFEF,-(A1)                  ; SysEvtMask: all events but key up
        CLR.W     KeyLast                       ; no key is down
        RTS
