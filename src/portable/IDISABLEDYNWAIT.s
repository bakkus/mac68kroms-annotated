; IDISABLEDYNWAIT.s
; Selector 4 of _InternalWait
; $002FF6-$003008
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; IDISABLEDYNWAIT                                                                           $002FF6
;
; Selector 4 of _InternalWait. After this, the start does not wait for the internal disk.
;
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1483-1487
;---------------------------------------------------------------------------------------------------
IDISABLEDYNWAIT:
        MOVEA.W   #kGetWaitFlags,A0
        _InternalWait
        BSET      #DynWaitBit,D0
        MOVEA.W   #kSetWaitFlags,A0
        _InternalWait
        RTS
