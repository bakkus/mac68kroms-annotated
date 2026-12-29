; REV8CHK.s
; Finds the type of the main board
; $00073E-$00074C
;
; The start of MYROM.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; REV8CHK                                                                                   $00073E
;
; Finds the type of the main board. The addresses of some chips are different on the first boards.
;
; Out:   Z     1 = a board of revision 8 or later, 0 = a board before it
;        A0.L  VIA1
; Uses:  A0
;---------------------------------------------------------------------------------------------------
REV8CHK:
        MOVEA.L   #$50F00000,A0
        BTST      #vRev8Bd,vBufA(A0)
        RTS
