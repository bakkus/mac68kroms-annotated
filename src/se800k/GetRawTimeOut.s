; GetRawTimeOut.s
; Reads the byte with the time and the wait flags from the parameter RAM
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GetRawTimeOut
;
; Reads the byte with the time and the wait flags from the parameter RAM.
;
; Out:   D0.L  the byte
;        Z     set: the byte is 0
; Uses:  D0, A0
; Apple: OS/StartMgr/StartSearch.a:1466-1474
;---------------------------------------------------------------------------------------------------
GetRawTimeOut:
        CLR.B     -(SP)                         ; 1 byte on the stack, for the result
        MOVEA.L   SP,A0
        MOVE.L    #$00010001,D0                 ; 1 byte at address 1
        _ReadXPRam
        MOVEQ     #0,D0
        MOVE.B    (SP)+,D0
        RTS
