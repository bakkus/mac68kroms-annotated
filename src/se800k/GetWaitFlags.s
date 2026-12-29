; GetWaitFlags.s
; Selector 2 of _InternalWait: gives the wait flags
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetWaitFlags
;
; Selector 2 of _InternalWait. It gives the wait flags.
;
; Out:   D0.L  bits 7-5 = the flags, all other bits 0
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1391-1394
;
;---------------------------------------------------------------------------------------------------
GetWaitFlags:
        JSR       GetRawTimeOut(PC)
        ANDI.B    #$E0,D0
        RTS
