; TextWidth.s
; Gives the width of some characters in pixels
; $01984A-$0198B0
;
; The start of StdText.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; TextWidth                                                                                 $01984A
;
; Gives the width of some characters in pixels. It calls the measure routine of the current port, or
; StdTxMeas. That routine gives the width before the scale, and TextWidth multiplies by the scale.
;
; The routine cuts the fraction of the result. The source of 1984 adds a half of the denominator
; first and gets the nearest integer (Text.a:425-427). This ROM does not.
;
; In:    4(SP).W  the number of characters
;        6(SP).W  the offset of the first character
;        8(SP).L  the address of the text
; Out:   (SP).W  the width, 0 if the number of characters is 0 or negative
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port and ResErrProc change
; Apple: QuickDraw/Text.a:1083-1132
;---------------------------------------------------------------------------------------------------
TextWidth:
        LINK.W    A6,#-$10                      ; the frame has a FontInfo record, numer and denom
        CLR.W     twdResult(A6)
        CLR.W     -(SP)                         ; space for the result of the measure routine
        MOVE.W    twdCount(A6),-(SP)
        BLE.S     TextWidth.GOHOME              ; no characters. UNLK removes the words on the stack
        MOVEA.L   twdText(A6),A0
        ADDA.W    twdFirst(A6),A0
        MOVE.L    A0,-(SP)
        MOVE.L    #$10001,D0                    ; a scale of 1:1
        MOVE.L    D0,-twdNumer(A6)
        MOVE.L    D0,-twdDenom(A6)
        PEA       -twdNumer(A6)                 ; numer and denom can change
        PEA       -twdDenom(A6)
        PEA       -twdInfo(A6)                  ; a FontInfo record that nothing reads
        MOVEA.L   GrafGlobals(A5),A0
        MOVEA.L   thePort(A0),A0
        MOVE.L    grafProcs(A0),D0
        MOVEA.L   JStdTxMeas,A0
        BEQ.S     TextWidth.USESTD              ; no grafProcs: use the standard routine
        MOVEA.L   D0,A0
        MOVEA.L   txMeasProc(A0),A0
TextWidth.USESTD:
        JSR       (A0)
        MOVE.W    (SP)+,D1
        MOVE.W    h-twdNumer(A6),D0             ; the horizontal numerator
        MOVE.W    h-twdDenom(A6),D2             ; the horizontal denominator
        CMP.W     D2,D0
        BEQ.S     TextWidth.DONE                ; no scale
        MULU.W    D0,D1
        DIVU.W    D2,D1
TextWidth.DONE:
        MOVE.W    D1,twdResult(A6)
TextWidth.GOHOME:
        UNLK      A6
        RTD       #8
