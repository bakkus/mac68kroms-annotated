; GetFontInfo.s
; Gives the ascent, descent, maximum width and leading of the current font
; $019A74-$019B16
;
; The start of StdText.s also tells about this file.
;
; FAULTS. Scale has a fault.

;---------------------------------------------------------------------------------------------------
; GetFontInfo                                                                               $019A74
;
; Gives the ascent, descent, maximum width and leading of the font in the current port. It measures
; an empty text to get them. Then it adds the effects of the style and multiplies by the scale.
;
; In:    4(SP).L  the address of a FontInfo record
; Out:   the record. The routine removes the argument
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port and ResErrProc change
; Apple: QuickDraw/Text.a:1648-1724. It rounds widMax to the nearest integer, as the ROM does.
;        QuickDraw 1984 takes the next higher integer (Text.a:715-722).
;---------------------------------------------------------------------------------------------------
GetFontInfo:
        LINK.W    A6,#-8                        ; the frame has numer and denom
        MOVE.L    #$10001,-gfiNumer(A6)         ; numer = 1,1
        MOVE.L    #$10001,-gfiDenom(A6)         ; denom = 1,1
        CLR.L     -(SP)                         ; the result, and 0 characters
        CLR.L     -(SP)                         ; no text
        PEA       -gfiNumer(A6)
        PEA       -gfiDenom(A6)
        MOVE.L    gfiInfo(A6),-(SP)
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    grafProcs(A0),D0
        MOVEA.L   JStdTxMeas,A0
        BEQ.S     GetFontInfo.USESTD            ; no grafProcs: use the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   txMeasProc(A0),A0
GetFontInfo.USESTD:
        JSR       (A0)
        TST.W     (SP)+                         ; remove the width
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   fontPtr(A0),A0                ; the font output record, from StdTxMeas
        MOVEA.L   gfiInfo(A6),A1
        MOVE.B    fmOutExtra(A0),D0             ; a style can make each character wider
        EXT.W     D0
        ADD.W     D0,widMax(A1)
        CLR.W     D0
        MOVE.B    fmOutShadow(A0),D0
        BEQ.S     GetFontInfo.NOTSHAD           ; no outline and no shadow
        ADDQ.W    #1,(A1)                       ; ascent: the outline is 1 pixel above the character
        ADD.W     D0,descent(A1)
GetFontInfo.NOTSHAD:
        MOVE.L    -gfiNumer(A6),D0
        CMP.L     -gfiDenom(A6),D0
        BEQ.S     GetFontInfo.NOSCALE           ; no scale
        BSR.S     Scale                         ; ascent
        BSR.S     Scale                         ; descent
        ; widMax uses the horizontal scale. The other 3 use the vertical scale, in Scale.
        MOVE.W    (A1),D0
        MULU.W    h-gfiNumer(A6),D0
        MOVE.W    h-gfiDenom(A6),D1             ; add a half of the denominator, thus the result is the nearest integer
        LSR.W     #1,D1
        EXT.L     D1
        ADD.L     D1,D0
        DIVU.W    h-gfiDenom(A6),D0
        MOVE.W    D0,(A1)+                      ; widMax
        BSR.S     Scale                         ; leading
GetFontInfo.NOSCALE:
        UNLK      A6
        RTD       #4

;---------------------------------------------------------------------------------------------------
; Scale                                                                                     $019AFE
;
; Multiplies a word of the FontInfo record by the vertical scale. It uses the stack frame of
; GetFontInfo. The result is the nearest integer.
;
; The routine is for positive numbers. MULU and DIVU see a negative leading as a number from 32768
; to 65535. If the vertical scale is not 1:1, the result is incorrect. For example, at a scale of
; 1:2 a leading of -2 becomes 32767.
;
; In:    A1.L  the address of the word
;        -4(A6).W  the vertical numerator
;        -8(A6).W  the vertical denominator
; Out:   A1.L  the address of the next word
; Uses:  D0, D1, A1
; Apple: QuickDraw/Text.a:1727-1735. QuickDraw 1984 rounds up (Text.a:729-737).
;---------------------------------------------------------------------------------------------------
Scale:
        MOVE.W    (A1),D0
        MULU.W    -gfiNumer(A6),D0
        MOVE.W    -gfiDenom(A6),D1
        LSR.W     #1,D1                         ; a half of the denominator
        EXT.L     D1
        ADD.L     D1,D0
        DIVU.W    -gfiDenom(A6),D0
        MOVE.W    D0,(A1)+
        RTS
