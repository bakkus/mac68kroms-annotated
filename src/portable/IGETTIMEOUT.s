; IGETTIMEOUT.s
; Selector 0 of _InternalWait
; $002FB0-$002FBA
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; IGETTIMEOUT                                                                               $002FB0
;
; Selector 0 of _InternalWait. It gives the maximum wait for the internal disk.
;
; Out:   D0.L  the time in seconds, or 0 for the usual time
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1377-1380
;---------------------------------------------------------------------------------------------------
IGETTIMEOUT:
        JSR       GetRawTimeOut(PC)
        ANDI.B    #$1F,D0
        RTS
