; SeedFill.s
; Makes a mask from a bitmap: SeedFill and CalcMask
; $024BCA-$024D22
;
; The start of StdBits.s also tells about this file.
;
; FAULTS. CalcMask has a fault.

;---------------------------------------------------------------------------------------------------
; SeedFill                                                                                  $024BCA
;
; Finds the dots that paint gets to if you put it at one dot, the seed. Black dots of the source
; stop the paint. The destination gets a 1 for each dot with paint.
;
; PROCEDURE SeedFill(srcPtr, dstPtr: Ptr; srcRow, dstRow, height, words, seedH, seedV: INTEGER)
;
; The routine puts one more argument, the edge, on the stack. Then it uses the code of CalcMask.
;
; In:    20(SP).L  address of the source image
;        16(SP).L  address of the destination image
;        14(SP).W  bytes in a source row
;        12(SP).W  bytes in a destination row
;        10(SP).W  height in rows
;        8(SP).W   width in words
;        6(SP).W   column of the seed
;        4(SP).W   row of the seed
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw 1984: Bitmaps.a:544-555
;---------------------------------------------------------------------------------------------------
SeedFill:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEQ     #-1,D0
        MOVE.L    D0,-(SP)                      ; edge = black: no paint comes from the outer side
        BRA.S     MakeMask

;---------------------------------------------------------------------------------------------------
; CalcMask                                                                                  $024BD2
;
; Finds the dots that paint does not get to if you put it around the image. Black dots of the source
; stop the paint. The destination gets a 1 for the black dots, and for the white dots with a closed
; black line around them.
;
; PROCEDURE CalcMask(srcPtr, dstPtr: Ptr; srcRow, dstRow, height, words: INTEGER)
;
; MakeMask does the work for CalcMask and SeedFill. It starts with a destination that is all 1, and
; a 0 is a dot with paint. From the edge, or from the seed, it moves the zeros to all sides where
; the source has no 1. In a cycle down, the work goes through each row to the right and back to the
; left. The next cycle goes up. The work ends when a cycle changes no dot.
;
; There is a fault: if the first cycle, which goes down, changes no dot, there is no cycle up. Then
; a seed at the lower end of a column does not go up. A later version of the file corrects this
; (QuickDraw/BitMaps.a:14-15).
;
; In:    16(SP).L  address of the source image
;        12(SP).L  address of the destination image
;        10(SP).W  bytes in a source row
;        8(SP).W   bytes in a destination row
;        6(SP).W   height in rows
;        4(SP).W   width in words
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/BitMaps.a:1842-2052. Later: the flag for a change is set before the first cycle
;---------------------------------------------------------------------------------------------------
CalcMask:
        MOVEA.L   (SP)+,A0                      ; return address
        MOVEQ     #-1,D0
        MOVE.L    D0,-(SP)                      ; seed = (-1,-1): no seed
        CLR.L     -(SP)                         ; edge = white: paint comes from all sides
MakeMask:
        MOVE.L    A0,-(SP)
        LINK.W    A6,#-mkSaveStk
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.L    SP,-mkSaveStk(A6)
        MOVE.W    mkWords(A6),D5                ; D5 = words - 1, for all parts below
        BLE.W     CalcMask.GOHOME               ; no width
        SUBQ.W    #1,D5
        SUBQ.W    #1,mkHeight(A6)
        BLT.W     CalcMask.GOHOME               ; no height
        ; Set the destination to 1 in all dots: no paint.
        MOVE.W    mkWords(A6),D0
        ADD.W     D0,D0
        MOVE.W    mkDstRow(A6),D1
        SUB.W     D0,D1                         ; bytes between the end of a row and the next row
        MOVE.W    D1,-mkDstBump(A6)
        MOVEA.L   mkDstPtr(A6),A2
        MOVEQ     #-1,D0
        MOVE.W    mkHeight(A6),D3
CalcMask.BLACK1:
        MOVE.W    D5,D2
CalcMask.BLACK2:
        MOVE.W    D0,(A2)+
        DBF       D2,CalcMask.BLACK2
        ADDA.W    D1,A2
        DBF       D3,CalcMask.BLACK1
        ; For SeedFill, put paint on the seed dot.
        MOVE.W    mkSeedV(A6),D0
        BLT.S     CalcMask.noSeed               ; no seed
        MULU.W    mkDstRow(A6),D0
        MOVEA.L   mkDstPtr(A6),A0
        ADDA.L    D0,A0
        MOVE.W    mkSeedH(A6),D0
        MOVE.W    D0,D1
        ASR.W     #3,D0
        NOT.W     D1                            ; bit 7 is the left dot. BCLR uses only the 3 low bits
        BCLR      D1,0(A0,D0.W)                 ; paint
        ; Make a row of edge dots on the stack. It takes the place of the row above the first row.
CalcMask.noSeed:
        MOVE.L    mkEdge(A6),D6
        MOVE.W    D5,D1
CalcMask.NEXTBUF:
        MOVE.W    D6,-(SP)                      ; one word of the edge
        DBF       D1,CalcMask.NEXTBUF
        MOVEA.L   mkSrcPtr(A6),A0
        MOVEA.L   mkDstPtr(A6),A2
        ; Each cycle starts here. A0 = source row, A2 = destination row, and A1 = the row before it
        ; in the direction of the cycle.
CalcMask.NXTPASS:
        SF        D7                            ; D7 = 0: no change
        MOVE.W    mkHeight(A6),D4
        MOVEA.L   SP,A1                         ; before the first row, there is the edge
        ; To the right. The high word of D1 is the result of the word at the left. Its lowest bit is
        ; the dot beside this word.
CalcMask.nextRow:
        MOVE.L    D6,D1                         ; at the left of the row, there is the edge
        MOVE.W    D5,D3
CalcMask.RNEXT:
        MOVE.W    (A2),D1                       ; the next word at the right
        BNE.S     CalcMask.RDSTOK               ; not full of paint
        ADDQ.W    #2,A0
        ADDQ.W    #2,A1
        ADDQ.W    #2,A2
        SWAP      D1                            ; all paint: go to the next word
        DBF       D3,CalcMask.RNEXT
        BRA.S     CalcMask.LSMEAR               ; end of the row
CalcMask.RDSTOK:
        MOVE.W    (A0)+,D2                      ; D2 = the source
        AND.W     (A1)+,D1                      ; paint from the row before
        OR.W      D2,D1                         ; but black dots get no paint
        BRA.S     CalcMask.RSTART
        ; Move the paint one dot to the right, until this makes no change. LSR.L also moves the
        ; lowest bit of the high word into this word.
CalcMask.RMORE:
        MOVE.W    D0,D1
CalcMask.RSTART:
        MOVE.L    D1,D0
        LSR.L     #1,D0                         ; the dots one to the right
        AND.W     D1,D0                         ; a dot gets paint from its left side
        OR.W      D2,D0                         ; but not a black dot
        CMP.W     D1,D0
        BNE.S     CalcMask.RMORE                ; a change: again
        CMP.W     (A2),D1
        BEQ.S     CalcMask.RSAME                ; the same as before this cycle
        ST        D7                            ; something changed: one more cycle is necessary
CalcMask.RSAME:
        MOVE.W    D1,(A2)+
        SWAP      D1                            ; this result is for the word at the right
        DBF       D3,CalcMask.RNEXT
        ; Back to the left, in the same row. The high word of D1 is now the word at the right. ROL.L
        ; moves its highest bit into bit 0.
CalcMask.LSMEAR:
        MOVE.L    D6,D1
        MOVE.W    D5,D3
CalcMask.LNEXT:
        MOVE.W    -(A2),D1                      ; the next word at the left
        BNE.S     CalcMask.LDSTOK               ; not full of paint
        SUBQ.W    #2,A0
        SUBQ.W    #2,A1
        SWAP      D1
        DBF       D3,CalcMask.LNEXT
        BRA.S     CalcMask.LDONE                ; start of the row
CalcMask.LDSTOK:
        MOVE.W    -(A0),D2
        AND.W     -(A1),D1                      ; paint from the row before
        OR.W      D2,D1                         ; but black dots get no paint
        BRA.S     CalcMask.LSTART
CalcMask.LMORE:
        MOVE.W    D0,D1
CalcMask.LSTART:
        MOVE.L    D1,D0
        ROL.L     #1,D0
        AND.W     D1,D0                         ; a dot gets paint from its right side
        OR.W      D2,D0
        CMP.W     D1,D0
        BNE.S     CalcMask.LMORE                ; a change: again
        CMP.W     (A2),D1
        BEQ.S     CalcMask.LSAME                ; the same
        ST        D7                            ; one more cycle is necessary
        MOVE.W    D1,(A2)
CalcMask.LSAME:
        SWAP      D1
        DBF       D3,CalcMask.LNEXT
CalcMask.LDONE:
        ADDA.W    mkSrcRow(A6),A0               ; the row is complete
        ADDA.W    mkDstRow(A6),A2
        MOVEA.L   A2,A1
        SUBA.W    mkDstRow(A6),A1               ; the row that is now complete
        DBF       D4,CalcMask.nextRow
        ; Turn the direction. The next cycle goes through the same rows from the other end. The edge
        ; row on the stack is good for the two ends.
        NEG.W     mkSrcRow(A6)
        NEG.W     mkDstRow(A6)
        ADDA.W    mkSrcRow(A6),A0
        ADDA.W    mkDstRow(A6),A2               ; back to the last row
        TST.B     D7
        BNE.W     CalcMask.NXTPASS              ; a change: one more cycle
        ; CalcMask is complete. For SeedFill, invert the result: 1 = paint.
        TST.W     D6
        BPL.S     CalcMask.GOHOME               ; edge = 0: CalcMask
        MOVE.W    -mkDstBump(A6),D1
        MOVEA.L   mkDstPtr(A6),A2
        MOVE.W    mkHeight(A6),D3
CalcMask.INVERT1:
        MOVE.W    D5,D2
CalcMask.INVERT2:
        NOT.W     (A2)+
        DBF       D2,CalcMask.INVERT2
        ADDA.W    D1,A2
        DBF       D3,CalcMask.INVERT1
CalcMask.GOHOME:
        MOVEA.L   -mkSaveStk(A6),SP             ; removes the edge row too
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        RTD       #$18
