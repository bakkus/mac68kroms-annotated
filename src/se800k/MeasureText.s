; MeasureText.s
; Gives the position of each character of a text
;
; The start of StdText.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MeasureText
;
; Gives the position of each character of a text. Thus a program can find the character below the
; mouse with one call. The table has one more entry than the text: the last entry is the width of
; the text.
;
; If the port has its own measure routine, MeasureText calls it one time for each entry, through
; TextWidth. The first entry is 0 without a call. This procedure is slow. Apple's source gives the
; reason: Macintosh Pascal of Think draws styles in TextEdit with these routines
; (PatchPlusROM.a:771-775).
;
; In:    4(SP).L  the address of the table: one word for each character, and one more
;        8(SP).L  the address of the characters
;        12(SP).W  the number of characters
; Out:   the table. The routine removes the arguments
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port and ResErrProc change
; Apple: Patches/PatchPlusROM.a:764-831, QuickDraw 1984: Text.a:517-592
;---------------------------------------------------------------------------------------------------
MeasureText:
        LINK.W    A6,#-$10
        MOVEM.L   D3-D6/A2-A4,-(SP)
        MOVEA.L   mtxText(A6),A2                ; the characters
        MOVEA.L   mtxTable(A6),A3
        MOVE.W    mtxCount(A6),D3
        MOVEQ     #0,D4
        MOVEA.L   GrafGlobals(A5),A4
        MOVEA.L   thePort(A4),A0
        MOVE.L    grafProcs(A0),D0
        BEQ.S     MeasureText.useSwapFont       ; no grafProcs
        MOVEA.L   D0,A1
        MOVE.L    txMeasProc(A1),D0
        CMP.L     JStdTxMeas,D0
        BEQ.S     MeasureText.useSwapFont       ; grafProcs has the standard routine
        MOVEQ     #0,D6                         ; D6 = the last width
        MOVEQ     #0,D5                         ; D5 = the sum to add
        SUBQ.W    #2,SP                         ; space for the result, for all calls
        ; The measure routine of the port: measure the first 0, 1, 2 characters, and so on, to the
        ; full text.
MeasureText.nextChar:
        MOVE.L    A2,-(SP)
        CLR.W     -(SP)                         ; firstByte = 0
        MOVE.W    D4,-(SP)                      ; D4 = 0 to the number of characters
        JSR       TextWidth(PC)
        ; If a width is smaller than the last one, the last width goes into the sum. Thus no
        ; position is smaller than the one before it. VPIXEL2CHAR goes back from the last one.
        MOVE.W    (SP),D0
        CMP.W     D6,D0
        BGE.S     MeasureText.notSmaller        ; the width did not decrease
        ADD.W     D6,D5                         ; it did: put this part after the part before it
MeasureText.notSmaller:
        ADD.W     D5,D0
        MOVE.W    D0,(A3)+
        MOVE.W    (SP),D6
        ADDQ.W    #1,D4
        CMP.W     D3,D4
        BLE.S     MeasureText.nextChar          ; one time more than the number of characters
        ADDQ.W    #2,SP
        BRA.S     MeasureText.NOSCALE
MeasureText.useSwapFont:
        LEA       -mtxInput(A6),A1              ; a font input record
        MOVE.W    txFont(A0),(A1)+
        MOVE.W    txSize(A0),(A1)+
        MOVE.B    txFace(A0),(A1)+
        ST        (A1)+                         ; fmInNeedBits
        MOVE.W    device(A0),(A1)+
        MOVE.L    #$10001,(A1)+                 ; fmInNumer: no scale
        MOVE.L    #$10001,(A1)+                 ; fmInDenom
        CLR.L     -(SP)
        PEA       -mtxInput(A6)
        MOVEA.L   JSwapFont,A0
        JSR       (A0)                          ; FMSwapFont. The result stays on the stack
        MOVEA.L   WidthPtr,A1                   ; 256 widths, Fixed
MeasureText.NEXTCH:
        SWAP      D4                            ; the integer part of the position
        MOVE.W    D4,(A3)+
        SWAP      D4
        CLR.W     D0
        MOVE.B    (A2)+,D0
        LSL.W     #2,D0
        ADD.L     0(A1,D0.W),D4                 ; add the width of this character
        DBF       D3,MeasureText.NEXTCH         ; the last cycle adds the byte after the text, but nothing reads that sum
        ; Multiply each entry by the horizontal scale.
        MOVEA.L   (SP)+,A0                      ; the font output record
        MOVE.W    fmOutNumer+h(A0),D3
        MOVE.W    fmOutDenom+h(A0),D4
        CMP.W     D3,D4
        BEQ.S     MeasureText.NOSCALE           ; no scale
        MOVEA.L   mtxTable(A6),A2
        MOVE.W    mtxCount(A6),D2
MeasureText.NEXTCH2:
        MOVE.W    (A2),D0
        MULU.W    D3,D0
        DIVU.W    D4,D0
        MOVE.W    D0,(A2)+
        DBF       D2,MeasureText.NEXTCH2
MeasureText.NOSCALE:
        MOVEM.L   (SP)+,D3-D6/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP
        JMP       (A0)
