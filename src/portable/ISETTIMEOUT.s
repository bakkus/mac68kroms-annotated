; ISETTIMEOUT.s
; Selector 1 of _InternalWait
; $002FBA-$002FD6
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ISETTIMEOUT                                                                               $002FBA
;
; Selector 1 of _InternalWait. It sets the maximum wait for the internal disk and keeps the wait
; flags.
;
; In:    D0.B  the time in seconds. A value above 31 becomes 31
; Out:   none
; Uses:  D0, D1, A0
; Apple: OS/StartMgr/StartSearch.a:1405-1416
;---------------------------------------------------------------------------------------------------
ISETTIMEOUT:
        MOVE.B    D0,-(SP)
        JSR       GetRawTimeOut(PC)
        MOVE.B    (SP)+,D1                      ; the new time
        CMPI.B    #31,D1                        ; the maximum for 5 bits
        BLS.S     ISETTIMEOUT.inRange
        MOVE.B    #31,D1
ISETTIMEOUT.inRange:
        ANDI.B    #$E0,D0                       ; the wait flags
        OR.B      D1,D0
        JMP       SetRawTimeOut(PC)             ; returns to the caller
