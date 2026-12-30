; MeasureText.s
; The trap _MeasureText: gives the position of each character in a text, from the start of the text
; $019978-$019A74
;
; The start of StdText.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; MeasureText                                                                               $019978
;
; The trap _MeasureText: gives the position of each character in a text, from the start of the text.
; It calls the Font Manager only one time for the full text.
;
; PROCEDURE MeasureText(count: INTEGER; textAddr, charLocs: Ptr)
;
; A port can have its own measure routine in grafProcs. Then the routine calls _TextWidth for each
; position. That is slower, but the result agrees with that routine.
;
; In:    4(SP).L  the address of a table of words, one more than the number of characters
;        8(SP).L  the address of the characters
;        12(SP).W  the number of characters
; Out:   the table: entry n is the width of the first n characters, in pixels. The routine removes
;        the arguments
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port and ResErrProc change
; Apple: QuickDraw/Text.a:1356-1590
;---------------------------------------------------------------------------------------------------
MeasureText:
        LINK.W    A6,#-$14
        MOVEM.L   D3-D6/A2-A4,-(SP)
        MOVEA.L   mtxText(A6),A2                ; the characters
        MOVEA.L   mtxTable(A6),A3               ; the table
        MOVE.W    mtxCount(A6),D3
        MOVEQ     #0,D4                         ; D4 = the number of characters for this width
        MOVEA.L   GrafGlobals(A5),A4            ; A4 = the QuickDraw globals
        MOVEA.L   thePort(A4),A0
        CLR.L     mtxChExtra(A6)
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
        JSR       ([$1018.W,ZA0,ZA0.W])         ; _TextWidth
        ; If a width is smaller than the last one, the last width goes into the sum. Thus no
        ; position is smaller than the one before it. VPIXEL2CHAR goes back from the last one.
        MOVE.W    (SP),D0
        CMP.W     D6,D0
        BGE.S     MeasureText.notSmaller        ; the width did not decrease
        ADD.W     D6,D5                         ; it did: put this part after the part before it
MeasureText.notSmaller:
        ADD.W     D5,D0
        MOVE.W    D0,(A3)+
        MOVE.W    (SP),D6                       ; the result stays as the space for the next call
        ADDQ.W    #1,D4
        CMP.W     D3,D4
        BLE.S     MeasureText.nextChar          ; one time more than the number of characters
        ADDQ.W    #2,SP
        BRA.W     MeasureText.NOSCALE
        ; The usual way: get the font, and add the widths of its table.
MeasureText.useSwapFont:
        LEA       -mtxInput(A6),A1              ; a font input record
        MOVE.W    txFont(A0),(A1)+
        MOVE.W    txSize(A0),(A1)+
        MOVE.B    txFace(A0),(A1)+
        ST        (A1)+                         ; fmInNeedBits
        MOVE.W    device(A0),(A1)+
        MOVE.L    #$10001,(A1)+                 ; fmInNumer: no scale
        MOVE.L    #$10001,(A1)+                 ; fmInDenom
        CLR.L     -(SP)                         ; space for the result
        PEA       -mtxInput(A6)
        MOVEA.L   JSwapFont,A0
        JSR       (A0)                          ; FMSwapFont
        MOVEA.L   (SP)+,A0                      ; the font output record
        MOVE.W    fmOutNumer+h(A0),D3           ; D3 and D4 = the horizontal scale that remains
        MOVE.W    fmOutDenom+h(A0),D4
        MOVEA.L   (A4),A0
        TST.W     portVersion(A0)               ; negative in a color port
        BPL.S     MeasureText.noExtra
        MOVE.W    chExtra(A0),D0
        BEQ.S     MeasureText.noExtra           ; no extra width
        BSR.W     CALCCHAREXTRA
        MOVE.L    D0,mtxChExtra(A6)
MeasureText.noExtra:
        MOVEA.L   mtxText(A6),A0
        MOVEA.L   WidthTabHandle,A1             ; A1 = the table of 256 widths, all Fixed
        MOVEA.L   (A1),A1
        MOVEA.L   mtxTable(A6),A2
        MOVEQ     #0,D1                         ; D1 = the sum
        MOVE.W    mtxCount(A6),D2
MeasureText.NEXTCH:
        SWAP      D1                            ; the integer part
        MOVE.W    D1,(A2)+
        SWAP      D1                            ; the fraction stays in the sum
        CLR.W     D0
        ; The loop runs one time more than the number of characters. Thus the last pass reads the
        ; byte after the text, and does not use its width.
        MOVE.B    (A0)+,D0
        LSL.W     #2,D0                         ; 4 bytes for each entry
        ADD.L     0(A1,D0.W),D1
        CMPI.W    #$80,D0                       ; $80 = 4 * $20: a space gets no chExtra
        BEQ.S     MeasureText.MORE
        ADD.L     mtxChExtra(A6),D1
MeasureText.MORE:
        DBF       D2,MeasureText.NEXTCH         ; the next character
        ; Multiply each entry by the horizontal scale.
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
        RTD       #$A
