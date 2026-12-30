; IENABLEPERMWAIT.s
; Selector 7 of _InternalWait
; $00302C-$00303E
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; IENABLEPERMWAIT                                                                           $00302C
;
; Selector 7 of _InternalWait. It clears the mark of IDISABLEPERMWAIT.
;
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1522-1526
;---------------------------------------------------------------------------------------------------
IENABLEPERMWAIT:
        MOVEA.W   #kGetWaitFlags,A0
        _InternalWait
        BCLR      #PermWaitBit,D0
        MOVEA.W   #kSetWaitFlags,A0
        _InternalWait
        RTS
