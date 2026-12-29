; EnablePermWait.s
; Selector 7 of _InternalWait: clears the mark of DisablePermWait
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; EnablePermWait
;
; Selector 7 of _InternalWait. It clears the mark of DisablePermWait.
;
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1522-1526
;---------------------------------------------------------------------------------------------------
EnablePermWait:
        MOVEA.W   #kGetWaitFlags,A0
        _InternalWait
        BCLR      #PermWaitBit,D0
        MOVEA.W   #kSetWaitFlags,A0
        _InternalWait
        RTS
