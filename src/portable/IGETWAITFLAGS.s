; IGETWAITFLAGS.s
; Selector 2 of _InternalWait
; $002FD6-$002FE0
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; IGETWAITFLAGS                                                                             $002FD6
;
; Selector 2 of _InternalWait. It gives the wait flags.
;
; Out:   D0.L  bits 7-5 = the flags, all other bits 0
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1391-1394
;---------------------------------------------------------------------------------------------------
IGETWAITFLAGS:
        JSR       GetRawTimeOut(PC)
        ANDI.B    #$E0,D0
        RTS
