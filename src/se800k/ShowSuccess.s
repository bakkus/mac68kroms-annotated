; ShowSuccess.s
; Draws the Happy Mac, after the search finds a good disk
;
; The start of FindStartupDevice.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ShowSuccess
;
; Draws the Happy Mac, after the search finds a good disk.
;
; Out:   none
; Uses:  D2-D5, A0-A2, A4 in the SE. D0-D2, A0, A1 in the Mac II. D0, D1, A0, A1 in the Portable
;---------------------------------------------------------------------------------------------------
ShowSuccess:
        _HideCursor
        MOVEM.L   A5-A6,-(SP)
        LEA       ShowSuccess.1(PC),A6          ; HappyMac returns through A6, not with RTS
        JMP       HappyMac(PC)
ShowSuccess.1:
        MOVEM.L   (SP)+,A5-A6
        RTS
