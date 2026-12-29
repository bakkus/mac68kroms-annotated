; EnableDynWait.s
; Selector 5 of _InternalWait: the start waits
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; EnableDynWait
;
; Selector 5 of _InternalWait. After this, the start waits for the internal disk.
;
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1496-1500
;---------------------------------------------------------------------------------------------------
EnableDynWait:
        MOVEA.W   #kGetWaitFlags,A0
        _InternalWait
        BCLR      #DynWaitBit,D0
        MOVEA.W   #kSetWaitFlags,A0
        _InternalWait
        RTS
