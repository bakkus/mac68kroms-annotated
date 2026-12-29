; StdTxMeas.s
; The standard routine that measures text
;
; The start of StdText.s also tells about this file.
;
; FAULTS. StdTxMeas has 2 faults.

;---------------------------------------------------------------------------------------------------
; StdTxMeas
;
; The standard routine that measures text. It gets the font of the current port from the Font
; Manager, and adds the widths of the characters. The width does not include the scale: the routine
; gives the scale to the caller, which must use it.
;
; The routine also writes 2 values into the QuickDraw globals. fontPtr is the address of the output
; record of the Font Manager, for DrText and GetFontInfo. fontAdj is the width with its fraction. No
; code in this ROM reads it by its name.
;
; In:    4(SP).L  the address of a FontInfo record
;        8(SP).L  the address of denom, a Point
;        12(SP).L  the address of numer, a Point
;        16(SP).L  the address of the characters
;        20(SP).W  the number of characters
; Out:   (SP).W  the width in pixels, before the scale
;        numer, denom  the scale that stays to do, after the Font Manager selected a size
;        FontInfo  ascent, descent, widMax and leading, before the scale
; Uses:  D0-D2, A0, A1, and what ResErrProc changes
; Apple: QuickDraw 1984: Text.a:435-512
;---------------------------------------------------------------------------------------------------
StdTxMeas:
        LINK.W    A6,#-$10
        MOVE.L    A4,-(SP)
        MOVEA.L   GrafGlobals(A5),A4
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
        CLR.L     -(SP)
        PEA       -stmInput(A6)
        MOVEA.L   JSwapFont,A0
        JSR       (A0)                          ; FMSwapFont
        MOVEA.L   (SP)+,A1
        MOVE.L    A1,fontPtr(A4)                ; DrText reads it
        ; Fill the FontInfo record. The output record has bytes, and FontInfo has words.
        MOVEA.L   stmInfo(A6),A0
        CLR.L     (A0)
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
        MOVEA.L   WidthPtr,A1                   ; 256 widths, Fixed
        MOVEQ     #0,D1
        MOVE.W    stmCount(A6),D2
        BRA.S     StdTxMeas.test
StdTxMeas.nextChar:
        CLR.W     D0
        MOVE.B    (A0)+,D0
        LSL.W     #2,D0
        ADD.L     0(A1,D0.W),D1                 ; add the width of this character
StdTxMeas.test:
        DBF       D2,StdTxMeas.nextChar
        MOVE.L    D1,fontAdj(A4)
        ; A fault: this removes the fraction, but DrText starts with a fraction of one half. Thus the
        ;          measured width can be 1 pixel less than the drawn text. A text in 2 parts can
        ;          then have a different length than the same text in 1 part.
        SWAP      D1                            ; the integer part
        MOVE.W    D1,stmResult(A6)
        MOVEA.L   (SP)+,A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$12,SP
        JMP       (A0)
