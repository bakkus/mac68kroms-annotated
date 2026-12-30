; IDISABLEPERMWAIT.s
; Selector 6 of _InternalWait
; $00301A-$00302C
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; IDISABLEPERMWAIT                                                                          $00301A
;
; Selector 6 of _InternalWait. It sets the mark that WaitForInternal uses for a crash of the disk
; driver.
;
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1509-1513
;---------------------------------------------------------------------------------------------------
IDISABLEPERMWAIT:
        MOVEA.W   #kGetWaitFlags,A0
        _InternalWait
        BSET      #PermWaitBit,D0
        MOVEA.W   #kSetWaitFlags,A0
        _InternalWait
        RTS
