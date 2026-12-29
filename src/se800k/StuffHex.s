; StuffHex.s
; Writes the bytes that a string of hexadecimal digits gives into memory
;
; The start of InitCursor.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; StuffHex
;
; Writes the bytes that a string of hexadecimal digits gives into memory. It ignores the last digit
; if the number of digits is odd. It makes no check of the digits or of the space.
;
; In:    4(SP).L  the address of the Pascal string
;        8(SP).L  the address for the bytes
; Out:   none. The routine removes the arguments
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Util.m.a:557-580
;---------------------------------------------------------------------------------------------------
StuffHex:
        MOVEA.L   4(SP),A0
        MOVEA.L   8(SP),A1
        MOVE.L    (SP),8(SP)                    ; move the return address above the arguments
        ADDQ.W    #8,SP
        MOVE.B    (A0)+,D2
        ANDI.W    #$FE,D2                       ; an even number of digits
        BEQ.S     StuffHex.done                 ; none
StuffHex.nextByte:
        BSR.S     NextHex
        MOVE.B    D0,D1
        BSR.S     NextHex
        LSL.B     #4,D1                         ; the first digit is the high one
        ADD.B     D0,D1
        MOVE.B    D1,(A1)+
        SUBQ.W    #2,D2
        BNE.S     StuffHex.nextByte
StuffHex.done:
        RTS

;---------------------------------------------------------------------------------------------------
; NextHex
;
; Gets the next hexadecimal digit of a string as a number. The digits A to F and a to f are correct,
; because the routine uses only the low 4 bits. For other characters the result has no meaning.
;
; In:    A0.L  the address of the character
; Out:   D0.B  the number, 0 to 15
;        A0.L  the address of the next character
; Uses:  D0, A0
; Apple: QuickDraw/Classic/Util.m.a:584-589
;---------------------------------------------------------------------------------------------------
NextHex:
        MOVE.B    (A0)+,D0
        CMPI.B    #$39,D0                       ; '9'
        BLE.S     NextHex.digit                 ; a digit: the low 4 bits are the number
        ADDI.B    #9,D0                         ; A is $41 and a is $61: add 9 to get 10 in the low 4 bits
NextHex.digit:
        ANDI.B    #$F,D0
        RTS
