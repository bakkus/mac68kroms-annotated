; SetRawTimeOut.s
; Writes the byte with the time and the wait flags to the parameter RAM
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SetRawTimeOut
;
; Writes the byte with the time and the wait flags to the parameter RAM.
;
; In:    D0.B  the byte
; Out:   none
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1446-1454
;---------------------------------------------------------------------------------------------------
SetRawTimeOut:
        MOVE.B    D0,-(SP)
        MOVEA.L   SP,A0
        MOVE.L    #$00010001,D0                 ; 1 byte at address 1
        _WriteXPRam
        MOVE.B    (SP)+,D0                      ; also removes the byte from the stack
        RTS
