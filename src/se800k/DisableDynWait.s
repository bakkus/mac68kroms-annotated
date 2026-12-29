; DisableDynWait.s
; Selector 4 of _InternalWait: the start does not wait
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; DisableDynWait
;
; Selector 4 of _InternalWait. After this, the start does not wait for the internal disk.
;
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1483-1487
;---------------------------------------------------------------------------------------------------
DisableDynWait:
        MOVEA.W   #kGetWaitFlags,A0
        _InternalWait
        BSET      #DynWaitBit,D0
        MOVEA.W   #kSetWaitFlags,A0
        _InternalWait
        RTS
