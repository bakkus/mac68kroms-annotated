; SetWaitFlags.s
; Selector 3 of _InternalWait: sets the wait flags
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetWaitFlags
;
; Selector 3 of _InternalWait. It sets the wait flags and keeps the time.
;
; In:    D0.B  bits 7-5 = the flags
; Out:   none
; Uses:  D0, D1, A0
; Apple: OS/StartMgr/StartSearch.a:1427-1435
;---------------------------------------------------------------------------------------------------
SetWaitFlags:
        MOVE.B    D0,-(SP)
        JSR       GetRawTimeOut(PC)
        MOVE.B    (SP)+,D1                      ; the new flags
        ANDI.B    #$E0,D1
        ANDI.B    #$1F,D0                       ; the time
        OR.B      D1,D0
        JMP       SetRawTimeOut(PC)
