; StdTxMeas.s
; The trap _StdTxMeas, the standard routine to measure text
; $0198B0-$019978
;
; The start of StdText.s also tells about this file.
;
; FAULTS. StdTxMeas has a fault.

;---------------------------------------------------------------------------------------------------
; StdTxMeas                                                                                 $0198B0
;
; The trap _StdTxMeas, the standard routine to measure text. It gets the font from the Font Manager,
; fills in a FontInfo record and adds the widths of the characters. All values are before the scale.
; The caller multiplies them by numer and divides by denom.
;
; FUNCTION StdTxMeas(count: INTEGER; textAddr: Ptr; VAR numer, denom: Point; VAR info: FontInfo):
; INTEGER
;
; The function result has no fraction. DrText uses the full width in fontAdj. In a color port it
; keeps the fraction of the pen position (pnLocHFrac), and the pen can move 1 pixel more than the
; result.
;
; In:    4(SP).L  the address of the FontInfo record
;        8(SP).L  the address of denom
;        12(SP).L  the address of numer
;        16(SP).L  the address of the characters
;        20(SP).W  the number of characters
; Out:   (SP).W  the width
;        numer, denom  the scale that remains: the Font Manager can find a font of a different size
;        fontAdj  the width as a Fixed number
;        fontPtr  the font output record
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: QuickDraw/Text.a:1137-1352. There a font can be an outline, and the sum has an overflow
;        test
;---------------------------------------------------------------------------------------------------
StdTxMeas:
        LINK.W    A6,#-$14
        MOVE.L    A4,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        CLR.L     stmChExtra(A6)
        MOVEA.L   thePort(A4),A0
        ; Get the font from the Font Manager.
        LEA       -stmInput(A6),A1              ; a font input record
        MOVE.W    txFont(A0),(A1)+
        MOVE.W    txSize(A0),(A1)+
        MOVE.B    txFace(A0),(A1)+
        ST        (A1)+                         ; fmInNeedBits: the bitmaps of the font are necessary
        MOVE.W    device(A0),(A1)+
        MOVEA.L   stmNumer(A6),A0
        MOVE.L    (A0),(A1)+                    ; fmInNumer
        MOVEA.L   stmDenom(A6),A0
        MOVE.L    (A0),(A1)+                    ; fmInDenom
        CLR.L     -(SP)                         ; space for the result
        PEA       -stmInput(A6)
        MOVEA.L   JSwapFont,A0
        JSR       (A0)                          ; FMSwapFont
        MOVEA.L   (SP)+,A1                      ; A1 = the font output record
        MOVE.L    A1,fontPtr(A4)                ; DrText reads it
        MOVEA.L   (A4),A0
        TST.W     portVersion(A0)               ; negative in a color port
        BPL.S     StdTxMeas.info
        MOVE.W    chExtra(A0),D0
        BEQ.S     StdTxMeas.info                ; no extra width
        BSR.W     CALCCHAREXTRA
        MOVE.L    D0,stmChExtra(A6)
        ; Fill the FontInfo record. The output record has bytes, and FontInfo has words.
StdTxMeas.info:
        MOVEA.L   stmInfo(A6),A0
        CLR.L     (A0)                          ; the high bytes must be 0
        CLR.L     widMax(A0)
        MOVE.B    fmOutAscent(A1),ascent+1(A0)
        MOVE.B    fmOutDescent(A1),descent+1(A0)
        MOVE.B    fmOutWidMax(A1),widMax+1(A0)
        MOVE.B    fmOutLeading(A1),D0
        EXT.W     D0                            ; leading can be negative
        MOVE.W    D0,leading(A0)
        MOVEA.L   stmNumer(A6),A0
        MOVE.L    fmOutNumer(A1),(A0)
        MOVEA.L   stmDenom(A6),A0
        MOVE.L    fmOutDenom(A1),(A0)
        ; Add the widths of the characters. A fault: from 32768 pixels on, the width is incorrect.
        MOVEA.L   stmText(A6),A0
        MOVEA.L   WidthTabHandle,A1             ; A1 = the table of 256 widths, all Fixed
        MOVEA.L   (A1),A1
        MOVEQ     #0,D1                         ; D1 = the sum
        MOVE.W    stmCount(A6),D2
        BRA.S     StdTxMeas.test
StdTxMeas.nextChar:
        CLR.W     D0
        MOVE.B    (A0)+,D0
        LSL.W     #2,D0                         ; 4 bytes for each entry
        ADD.L     0(A1,D0.W),D1                 ; add the width of this character
        CMPI.W    #$80,D0                       ; $80 = 4 * $20: is it a space?
        BEQ.S     StdTxMeas.test                ; a space gets no chExtra. spExtra is part of its width in the table
        ADD.L     stmChExtra(A6),D1
StdTxMeas.test:
        DBF       D2,StdTxMeas.nextChar
        MOVE.L    D1,fontAdj(A4)
        SWAP      D1                            ; the integer part
        MOVE.W    D1,stmResult(A6)
        MOVEA.L   (SP)+,A4
        UNLK      A6
        RTD       #$12
