; 0149F4-QDBitBlt.s
; QuickDraw: bit transfer, standard routine for round rectangles (BitBlt.a, RgnBlt.a, RRects.a)
; $0149F4-$015472
;
; This module writes the pixels for most of QuickDraw. BitBlt fills or copies one rectangle. RgnBlt
; does the same through 3 clip regions. It calls BitBlt if one rectangle is sufficient. The routines
; for rectangles and regions, ScrollRect and StretchBits call RgnBlt. DrawLine calls it for most
; horizontal and vertical lines. Only RgnBlt calls BitBlt. The last routine, StdRRect, is not a part
; of the transfer. It gives a round rectangle to DrawArc.
;
; MODES. The transfer mode has 3 parts:
;
;     bits 0-1    0 = copy, 1 = OR, 2 = XOR, 3 = BIC (clear where the source is 1)
;     bit 2       invert the source or the pattern first
;     bit 3       use the pattern in place of the source bitmap
;
; Thus 4 types of loop are sufficient for the 8 source modes, and 4 for the 8 pattern modes. A
; register inverts the source: it is all ones or 0, and the loop does an EOR with it. PatExpand
; inverts a pattern one time, before the first row. RgnBlt calls ColorMap, which can change the mode
; for the colors of the port. BitBlt does not do this.
;
; COORDINATES AND SHIFT. The rectangles are in the local coordinates of their bitmaps. The code
; subtracts the top left corner of bounds, and multiplies the row by rowBytes. A destination starts
; at a full word. The source pixels can have a different position in their word. Thus the loops read
; a long, shift it to the right by 0 to 15 bits, and use its low word. No code compares the source
; rectangle with the bounds of its bitmap. Thus a copy can read memory that is not in the bitmap.
;
; OVERLAP. If the 2 bitmaps have the same baseAddr, a copy must read each source pixel before it
; writes there. A copy that goes down starts with the bottom row. A copy to the right in the same
; rows starts each row at its right end. All other copies do the rows from top to bottom, and each
; row from left to right.
;
; HOW RGNBLT CLIPS. First it finds the rectangle that the destination, the bitmap and the boxes of
; the 3 regions share. If it is empty, the routine stops. If the cursor touches this area, the
; routine hides it. BitBlt does the work if the first and the third region are rectangles, and the
; second region is one in this area. The second region is usually visRgn.
;
; If no part of the second region is in this area, the routine stops. In the other cases, it makes a
; mask of one row on the stack, with a 1 for each pixel that can change. SeekRgn moves each region
; that is not a rectangle to the current row. If there are 2 or 3 such regions, the mask is the AND
; of their rows. It stays as it is if no region changed. The loops do 32 pixels at a time.
;
; THE FAST LOOPS OF BITBLT. They are for rows of 2 words or more: srcCopy without a shift, patCopy
; and patXor. If the direction is to the right, a list of 16 instructions does the full words. Each
; does 2 words. For an odd number up to 31, the last instruction does 1 word. The width selects the
; entry into the list, thus there is no counter. For more than 32 words, the code uses the list
; again. The first and the last word go through a mask.
;
; WHERE TO START. Read RgnBlt first, up to the call of BitBlt. Then read BitBlt up to BltExit, with
; the loops BltEnd0 and BltMain0. The other loops are almost the same.

;---------------------------------------------------------------------------------------------------
; BitBlt                                                                                    $0149F4
;
; Moves a rectangle of pixels to a bitmap, or fills a rectangle of it with a pattern. It clips
; nothing and does not hide the cursor: the caller does that. The size comes from the destination
; rectangle. From the source rectangle, the routine uses only the top left corner.
;
; The first part calculates the addresses, the shift, the masks for the first and the last word, and
; the loop for the mode. Each loop does one row and jumps back to BltNextSrc or BltNextPat.
; Only BltWord8 does all rows. These are the registers in the loops:
;
;     A0  2 or -2, the direction in a row          D0  temporary data
;     A1  the loop for the mode                    D1  the mask for this word
;     A2  the entry in the row of MOVE.L           D2  number of words after this one
;     A3  from the end of a row to the next row    D3  number of rows, minus 1
;     A4  source word                              D4  the mask for the first word
;     A5  destination word                         D5  the mask for the last word
;     D6  the shift, or the pattern for this row
;     D7  all ones to invert the source, or the offset of the row in the pattern
;
; The overlap test compares only the first addresses of the 2 bitmaps. If 2 bitmaps have different
; addresses but use the same memory, the copy can destroy source pixels before it uses them.
;
; PROCEDURE BitBlt(srcBits, dstBits: BitMap; srcRect, dstRect: Rect; mode: INTEGER; pat: Pattern)
;
; In:    22(SP).L  address of the source BitMap
;        18(SP).L  address of the destination BitMap
;        14(SP).L  address of the source rectangle
;        10(SP).L  address of the destination rectangle
;        8(SP).W  the transfer mode: 0 to 7 = source, 8 to 15 = pattern
;        4(SP).L  address of the pattern
; Out:   none
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/BitBlt.m.a:22-476
;---------------------------------------------------------------------------------------------------
BitBlt:
        LINK.W    A6,#-bbFrameSize
        MOVEM.L   D3-D7/A2-A5,-(SP)
        MOVE.L    A5,-bbSaveA5(A6)
        MOVEA.L   bbSrcRect(A6),A2
        MOVEA.L   bbDstRect(A6),A3
        MOVEA.L   bbSrcBits(A6),A4
        MOVEA.L   bbDstBits(A6),A5
        MOVE.W    bottom(A3),D0
        SUB.W     top(A3),D0
        BLE.W     BltExit                       ; no rows
        MOVE.W    D0,-bbHeight(A6)
        ; Assume the usual direction: from top to bottom and from left to right.
        MOVEQ     #2,D3                         ; D3 = 2: to the right
        MOVE.W    top(A2),D0
        SUB.W     bounds+top(A4),D0
        MOVE.W    D0,-bbSrcV(A6)
        MOVE.W    top(A3),D0
        SUB.W     bounds+top(A5),D0
        MOVE.W    D0,-bbDstV(A6)
        MOVE.W    rowBytes(A4),-bbSrcRow(A6)
        MOVE.W    rowBytes(A5),-bbDstRow(A6)
        ; Bit 2 of the mode: invert the source or the pattern. Bit 3: use the pattern.
        CLR.W     D7
        MOVE.W    bbMode(A6),D0
        BTST      #2,D0
        BEQ.S     BitBlt.notInverted
        NOT.W     D7                            ; D7 = all ones
BitBlt.notInverted:
        BTST      #3,D0
        BEQ.S     BitBlt.source                 ; use the source
        ; Pattern: expand it to 16 longs, and select the long for the first row by its local
        ;          coordinate.
        MOVE.W    bounds+left(A5),D2
        MOVEA.L   bbPat(A6),A0
        LEA       -bbExPat(A6),A1
        MOVEA.L   -bbSaveA5(A6),A5              ; PatExpand uses the globals
        JSR       PatExpand(PC)
        MOVEA.L   bbDstBits(A6),A5
        MOVEQ     #$F,D7
        AND.W     top(A3),D7
        LSL.W     #2,D7
        MOVE.L    -bbExPat(A6,D7.W),D6
        BRA.S     BitBlt.destination
        ; Source: if the 2 bitmaps are the same, select the direction that reads each source word
        ;         before the copy writes to it.
BitBlt.source:
        MOVE.L    baseAddr(A4),D0
        CMP.L     baseAddr(A5),D0
        BNE.S     BitBlt.align                  ; different bitmaps
        MOVE.W    -bbSrcV(A6),D0
        CMP.W     -bbDstV(A6),D0
        BGT.S     BitBlt.align                  ; the copy goes up: from top to bottom is correct
        BLT.S     BitBlt.fromBottom             ; the copy goes down: start at the bottom
        MOVE.W    left(A2),D0
        SUB.W     bounds+left(A4),D0
        MOVE.W    left(A3),D1
        SUB.W     bounds+left(A5),D1
        CMP.W     D1,D0
        BGE.S     BitBlt.align                  ; the copy goes to the left
        NEG.W     D3                            ; the copy goes to the right: start at the right side
        BRA.S     BitBlt.align
BitBlt.fromBottom:
        MOVE.W    -bbHeight(A6),D0
        SUBQ.W    #1,D0
        ADD.W     D0,-bbSrcV(A6)
        ADD.W     D0,-bbDstV(A6)
        NEG.W     -bbSrcRow(A6)
        NEG.W     -bbDstRow(A6)
        ; D6 = the shift to the right that aligns source pixels with destination words, 0 to 15.
BitBlt.align:
        MOVE.W    left(A3),D6
        SUB.W     bounds+left(A5),D6
        MOVE.W    left(A2),D1
        SUB.W     bounds+left(A4),D1
        SUB.W     D1,D6
        ANDI.W    #$F,D6
        ; A4 = address of the source word with the last pixels for the first destination word. The
        ; word before it has the other pixels. Thus the loops read a long at -2(A4).
        MOVE.W    -bbSrcV(A6),D0
        MULU.W    rowBytes(A4),D0
        MOVEA.L   baseAddr(A4),A4
        ADDA.L    D0,A4
        ADD.W     D6,D1
        ASR.W     #3,D1                         ; 8 pixels for each byte
        ANDI.W    #$FFFE,D1                     ; an even address
        ADDA.W    D1,A4
        ; A5 = address of the first destination word.
BitBlt.destination:
        MOVE.W    left(A3),D1
        SUB.W     bounds+left(A5),D1
        MOVE.W    -bbDstV(A6),D0
        MULU.W    rowBytes(A5),D0
        MOVEA.L   baseAddr(A5),A5
        ADDA.L    D0,A5
        MOVE.W    D1,D0
        ASR.W     #4,D1                         ; 16 pixels for each word
        ADD.W     D1,D1
        ADDA.W    D1,A5
        ; D4 = the mask for the first word. D5 = the mask for the last word.
        MOVE.W    D0,D1
        JSR       LeftMask(PC)
        MOVE.W    D0,D4
        ANDI.W    #$F,D1                        ; number of pixels before the rectangle in its first word
        MOVE.W    right(A3),D0
        SUB.W     left(A3),D0
        BLE.W     BltExit                       ; no width
        ADD.W     D1,D0
        MOVE.W    D0,D1
        JSR       RightMask(PC)
        MOVE.W    D0,D5
        ASR.W     #4,D1
        MOVE.W    D1,-bbWordCnt(A6)             ; 0: the row is only in one word
        MOVE.W    D1,D2
        ; D0 = number of bytes that a loop goes over in one row, negative if the direction is to the
        ; left. Subtract it from rowBytes to get the distance to the next row.
        ADD.W     D1,D1
        MOVE.W    D1,D0
        ADDQ.W    #2,D0
        MOVEA.W   D3,A0                         ; A0 = 2 or -2
        TST.W     D3
        BPL.S     BitBlt.direction              ; to the right
        NEG.W     D0
        ADDA.W    D1,A5                         ; start at the last word
        ADDA.W    D1,A4
        EXG       D4,D5                         ; the first word is the one at the right side
BitBlt.direction:
        MOVE.W    -bbSrcRow(A6),-bbSrcBump(A6)
        SUB.W     D0,-bbSrcBump(A6)
        MOVEA.W   -bbDstRow(A6),A3
        SUBA.W    D0,A3
        ; Select the loop. There are fast loops for srcCopy without a shift and with 2 words or
        ; more.
        MOVE.W    bbMode(A6),D0
        BNE.S     BitBlt.table                  ; not srcCopy
        TST.W     D6
        BNE.S     BitBlt.table                  ; shift
        TST.W     -bbWordCnt(A6)
        BLE.S     BitBlt.table                  ; only one word
        LEA       BltSetup0(PC),A1
        TST.W     D3
        BPL.S     BitBlt.rows                   ; to the right
        LEA       BltLeft0(PC),A1
        BRA.S     BitBlt.rows
        ; The table has one word for each of the modes 0 to 3 and 8 to 11, and 8 more for rows of
        ; one word. D1 = the mode without the invert bit, plus its low 2 bits. This is 2 * the index
        ; in the table.
BitBlt.table:
        ANDI.W    #$B,D0
        MOVE.W    D0,D1
        ANDI.W    #3,D0
        ADD.W     D0,D1
        TST.W     D2
        BNE.S     BitBlt.lookUp                 ; more than one word
        ADDI.W    #$10,D1
BitBlt.lookUp:
        LEA       BitBlt.modeTable(PC),A1
        ADDA.W    0(A1,D1.W),A1
        ; The loop for all rows. On the first row, A1 can point to a setup routine. It puts the fast
        ; loop in A1.
BitBlt.rows:
        MOVE.W    -bbHeight(A6),D3
        SUBQ.W    #1,D3
BitBlt.row:
        MOVE.W    D4,D1
        MOVE.W    -bbWordCnt(A6),D2
BltDoRow:
        JMP       (A1)
BltNextSrc:
        ADDA.W    -bbSrcBump(A6),A4
        ADDA.W    A3,A5
        DBF       D3,BitBlt.row
        BRA.S     BltExit
BltNextPat:
        ADDQ.W    #4,D7                         ; the next long of the pattern
        ANDI.W    #$3F,D7                       ; after 16 rows, the pattern starts again
        MOVE.L    -bbExPat(A6,D7.W),D6
        ADDA.W    A3,A5
        DBF       D3,BitBlt.row
BltExit:
        MOVEM.L   (SP)+,D3-D7/A2-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #22,SP                        ; remove the arguments
        JMP       (A0)
BitBlt.11:
BitBlt.modeTable:
        DC.W      BltMain0-BitBlt.modeTable     ; 2 words or more: srcCopy, notSrcCopy
        DC.W      BltMain1-BitBlt.modeTable     ; srcOr, notSrcOr
        DC.W      BltMain2-BitBlt.modeTable     ; srcXor, notSrcXor
        DC.W      BltMain3-BitBlt.modeTable     ; srcBic, notSrcBic
        DC.W      BltSetup8-BitBlt.modeTable    ; patCopy, notPatCopy
        DC.W      BltMain9-BitBlt.modeTable     ; patOr, notPatOr
        DC.W      BltSetup10-BitBlt.modeTable   ; patXor, notPatXor
        DC.W      BltMain11-BitBlt.modeTable    ; patBic, notPatBic
        DC.W      BltEnd0-BitBlt.modeTable      ; only one word: srcCopy, notSrcCopy
        DC.W      BltEnd1-BitBlt.modeTable      ; srcOr, notSrcOr
        DC.W      BltEnd2-BitBlt.modeTable      ; srcXor, notSrcXor
        DC.W      BltEnd3-BitBlt.modeTable      ; srcBic, notSrcBic
        DC.W      BltWord8-BitBlt.modeTable     ; patCopy, notPatCopy
        DC.W      BltEnd9-BitBlt.modeTable      ; patOr, notPatOr
        DC.W      BltEnd10-BitBlt.modeTable     ; patXor, notPatXor
        DC.W      BltEnd11-BitBlt.modeTable     ; patBic, notPatBic
BltLeft0:
        ; srcCopy without a shift, from right to left. The predecrement mode copies 2 longs in each
        ; turn of the loop.
        MOVE.W    (A4),D0                       ; the first word, with its mask
        ADDA.W    A0,A4
        AND.W     D1,D0
        NOT.W     D1
        AND.W     (A5),D1                       ; the destination pixels that stay
        OR.W      D1,D0
        MOVE.W    D0,(A5)
        ADDA.W    A0,A5
        MOVEQ     #-1,D1                        ; no mask for the next words
        SUBQ.W    #1,D2
        BEQ.S     BltEnd0                       ; only the last word stays
        SUBA.W    A0,A4                         ; predecrement uses addresses that are 1 word higher
        SUBA.W    A0,A5
        LSR.W     #1,D2                         ; D2 = number of longs, carry = one more word
        BCC.S     BitBlt.leftOne                ; even
        MOVE.W    -(A4),-(A5)
        SUBQ.W    #1,D2
        BRA.S     BitBlt.leftMore
BitBlt.leftTwo:
        MOVE.L    -(A4),-(A5)
BitBlt.leftOne:
        MOVE.L    -(A4),-(A5)
        SUBQ.W    #2,D2
BitBlt.leftMore:
        BGT.S     BitBlt.leftTwo                ; 2 longs or more stay
        BEQ.S     BitBlt.leftOne                ; 1 long stays
        ADDA.W    A0,A4                         ; back to the address of the next word
        ADDA.W    A0,A5
        BRA.S     BltEnd0                       ; D2 is negative: BltEnd0 stops after one word
BltSetup0:
        ; srcCopy without a shift, from left to right. The setup runs only for the first row: it
        ; puts the loop in A1 and the entry for the full words in A2.
        LEA       BltFast0(PC),A1
        LEA       COPYBIG(PC),A2
        BRA.W     BltSetupLoop
BltFast0:
        MOVE.W    (A4)+,D0                      ; the first word, with its mask
        AND.W     D1,D0
        NOT.W     D1
        AND.W     (A5),D1
        OR.W      D1,D0
        MOVE.W    D0,(A5)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BEQ.S     BltEnd0                       ; only the last word stays
        JSR       (A2)                          ; copies the D2 full words and changes D2
        MOVEQ     #-1,D2                        ; thus stop after the last word
BltEnd0:
        ; srcCopy and notSrcCopy, for all shifts. Each turn reads a long from 2 source words and
        ; shifts it. The low word then has the pixels for one destination word.
        AND.W     D5,D1                         ; the last word: also use the last mask
BltMain0:
        MOVE.L    -2(A4),D0
        ADDA.W    A0,A4                         ; left or right
        LSR.L     D6,D0
        EOR.W     D7,D0                         ; inverts for notSrcCopy
        AND.W     D1,D0
        NOT.W     D1
        AND.W     (A5),D1                       ; the destination pixels that stay
        OR.W      D1,D0
        MOVE.W    D0,(A5)
        ADDA.W    A0,A5
        MOVEQ     #-1,D1                        ; no mask for the next word
        SUBQ.W    #1,D2
        BGT.S     BltMain0                      ; more full words
        BEQ.S     BltEnd0                       ; now the last word
        BRA.W     BltNextSrc

;---------------------------------------------------------------------------------------------------
; COPYBIG                                                                                   $014C5A
;
; Copies the full words of a row for BitBlt, if the row has more than 32 words after the first one.
; COPY32 copies 32 words with 16 MOVE.L instructions and no loop. COPYBIG calls it for each 32
; words. For the words that stay, it jumps into the middle of COPY32.
;
; FILLBIG and XORBIG have the same layout. Thus the calculation at BltSetupLoop is correct for all
; 3.
;
; In:    D2.W  number of words
;        A4.L  source
;        A5.L  destination
; Out:   A4, A5  after the last word
; Uses:  D2, A4, A5
; Name:  Apple, BitBlt.m.a:483
; Apple: QuickDraw/Classic/BitBlt.m.a:483-491
;---------------------------------------------------------------------------------------------------
COPYBIG:
        BCLR      #0,D2                         ; make the number even
        BEQ.S     COPYBIG.next32
        MOVE.W    (A4)+,(A5)+                   ; odd: copy one word
COPYBIG.next32:
        SUBI.W    #$20,D2
        BLE.S     COPYBIG.rest                  ; 32 words or less stay
        BSR.S     COPY32
        BRA.S     COPYBIG.next32
        ; Each MOVE.L has 2 bytes of code and copies 2 words. Thus 32 - the number of words is also
        ; the distance in bytes into COPY32.
COPYBIG.rest:
        NEG.W     D2
BltCopyJump:
        JMP       COPY32(PC,D2.W)

;---------------------------------------------------------------------------------------------------
; COPY32                                                                                    $014C72
;
; Copies an even number of words from 0 to 32 for BitBlt. The caller selects the number: it enters
; at one of the labels.
;
; In:    A4.L  source
;        A5.L  destination
; Out:   A4, A5  after the last word
; Uses:  A4, A5
; Name:  Apple, BitBlt.m.a:493
; Apple: QuickDraw/Classic/BitBlt.m.a:493-509
;---------------------------------------------------------------------------------------------------
COPY32:
        MOVE.L    (A4)+,(A5)+
BltCopy30:
        MOVE.L    (A4)+,(A5)+
BltCopy28:
        MOVE.L    (A4)+,(A5)+
BltCopy26:
        MOVE.L    (A4)+,(A5)+
BltCopy24:
        MOVE.L    (A4)+,(A5)+
BltCopy22:
        MOVE.L    (A4)+,(A5)+
BltCopy20:
        MOVE.L    (A4)+,(A5)+
BltCopy18:
        MOVE.L    (A4)+,(A5)+
BltCopy16:
        MOVE.L    (A4)+,(A5)+
BltCopy14:
        MOVE.L    (A4)+,(A5)+
BltCopy12:
        MOVE.L    (A4)+,(A5)+
BltCopy10:
        MOVE.L    (A4)+,(A5)+
BltCopy8:
        MOVE.L    (A4)+,(A5)+
BltCopy6:
        MOVE.L    (A4)+,(A5)+
BltCopy4:
        MOVE.L    (A4)+,(A5)+
BltCopy2:
        MOVE.L    (A4)+,(A5)+
        RTS                                     ; entry for 0 words

;---------------------------------------------------------------------------------------------------
; COPY31                                                                                    $014C94
;
; Copies an odd number of words from 1 to 31 for BitBlt. BltSetupLoop calculates the entry.
;
; After it come the loops of BitBlt for the modes 1 to 3 and the start of mode 8. They are not part
; of this routine. The description of BitBlt gives their registers.
;
; In:    A4.L  source
;        A5.L  destination
; Out:   A4, A5  after the last word
; Uses:  A4, A5
; Name:  Apple, BitBlt.m.a:512
; Apple: QuickDraw/Classic/BitBlt.m.a:512-644
;---------------------------------------------------------------------------------------------------
COPY31:
        MOVE.L    (A4)+,(A5)+                   ; entry for 31 words, then 2 less for each line
        MOVE.L    (A4)+,(A5)+
        MOVE.L    (A4)+,(A5)+
        MOVE.L    (A4)+,(A5)+
        MOVE.L    (A4)+,(A5)+
        MOVE.L    (A4)+,(A5)+
        MOVE.L    (A4)+,(A5)+
        MOVE.L    (A4)+,(A5)+
        MOVE.L    (A4)+,(A5)+
        MOVE.L    (A4)+,(A5)+
        MOVE.L    (A4)+,(A5)+
        MOVE.L    (A4)+,(A5)+
        MOVE.L    (A4)+,(A5)+
        MOVE.L    (A4)+,(A5)+
        MOVE.L    (A4)+,(A5)+
        MOVE.W    (A4)+,(A5)+                   ; entry for 1 word
        RTS
BltEnd1:
        ; srcOr and notSrcOr: set the bits of the source in the destination.
        AND.W     D5,D1                         ; the last word: also use the last mask
BltMain1:
        MOVE.L    -2(A4),D0
        ADDA.W    A0,A4
        LSR.L     D6,D0
        EOR.W     D7,D0                         ; inverts for notSrcOr
        AND.W     D1,D0
        OR.W      D0,(A5)
        ADDA.W    A0,A5
        MOVEQ     #-1,D1                        ; no mask for the next word
        SUBQ.W    #1,D2
        BGT.S     BltMain1                      ; more full words
        BEQ.S     BltEnd1                       ; now the last word
        BRA.W     BltNextSrc
BltEnd2:
        ; srcXor and notSrcXor: invert the destination where the source is 1.
        AND.W     D5,D1
BltMain2:
        MOVE.L    -2(A4),D0
        ADDA.W    A0,A4
        LSR.L     D6,D0
        EOR.W     D7,D0                         ; inverts for notSrcXor
        AND.W     D1,D0
        EOR.W     D0,(A5)
        ADDA.W    A0,A5
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     BltMain2                      ; more full words
        BEQ.S     BltEnd2                       ; now the last word
        BRA.W     BltNextSrc
BltEnd3:
        ; srcBic and notSrcBic: clear the destination where the source is 1.
        AND.W     D5,D1
BltMain3:
        MOVE.L    -2(A4),D0
        ADDA.W    A0,A4
        LSR.L     D6,D0
        EOR.W     D7,D0                         ; inverts for notSrcBic
        AND.W     D1,D0
        NOT.W     D0
        AND.W     D0,(A5)
        ADDA.W    A0,A5
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BGT.S     BltMain3                      ; more full words
        BEQ.S     BltEnd3                       ; now the last word
        BRA.W     BltNextSrc
BltWord8:
        ; patCopy in only one word, for example a vertical line. This loop does all rows and goes
        ; directly to the exit.
        AND.W     D5,D1                         ; one mask from the first and the last mask
        MOVE.W    D1,D5
        NOT.W     D5                            ; D5 = the pixels that stay
COPY31.wordRow:
        AND.W     D1,D6
        MOVE.W    (A5),D0
        AND.W     D5,D0
        OR.W      D6,D0                         ; the pattern and the old pixels
        MOVE.W    D0,(A5)+
        ADDA.W    A3,A5
        ADDQ.W    #4,D7                         ; the next row of the pattern
        ANDI.W    #$3F,D7
        MOVE.W    -bbExPat(A6,D7.W),D6
        DBF       D3,COPY31.wordRow
        BRA.W     BltExit
BltSetup8:
        ; patCopy in 2 words or more. The setup runs only for the first row.
        LEA       BltFast8(PC),A1
        LEA       FILLBIG(PC),A2
BltSetupLoop:
        ; Select how to do the full words, for copy, fill and invert. D2 = number of words after the
        ; first. The last of these has a mask, thus there are D2 - 1 full words.
        ; More than 32: A2 stays at COPYBIG, FILLBIG or XORBIG. If not: A2 = the entry for D2 - 1
        ; words.
        CMPI.W    #$20,D2
        BGT.S     BltFirstRow
        ADDA.W    #COPY31-COPYBIG-1,A2          ; the second byte of the RTS of COPY32
        BTST      #0,D2
        BNE.S     COPY31.entry                  ; D2 - 1 is even: an entry in COPY32
        ADDA.W    #$21,A2                       ; D2 - 1 is odd: the RTS of COPY31
COPY31.entry:
        SUBA.W    D2,A2                         ; go back 1 byte of code for each word
BltFirstRow:
        JMP       (A1)                          ; do the first row
BltFast8:
        MOVE.W    D6,D0                         ; the first word, with its mask
        AND.W     D1,D0
        NOT.W     D1
        AND.W     (A5),D1
        OR.W      D1,D0
        MOVE.W    D0,(A5)+
        SUBQ.W    #1,D2
        BEQ.S     COPY31.lastFill               ; only the last word stays
        JSR       (A2)                          ; fills the full words
COPY31.lastFill:
        MOVE.W    D5,D1                         ; the last word, with its mask
        AND.W     D1,D6
        NOT.W     D1
        AND.W     (A5),D1
        OR.W      D1,D6
        MOVE.W    D6,(A5)+
        BRA.W     BltNextPat

;---------------------------------------------------------------------------------------------------
; FILLBIG                                                                                   $014D78
;
; Fills the full words of a row with the pattern, if the row has more than 32 words after the first
; one. It works as COPYBIG.
;
; In:    D2.W  number of words
;        D6.L  the pattern for the row
;        A5.L  destination
; Out:   A5    after the last word
; Uses:  D2, A5
; Name:  Apple, BitBlt.m.a:651
; Apple: QuickDraw/Classic/BitBlt.m.a:651-659
;---------------------------------------------------------------------------------------------------
FILLBIG:
        BCLR      #0,D2                         ; make the number even
        BEQ.S     FILLBIG.next32
        MOVE.W    D6,(A5)+                      ; odd: fill one word
FILLBIG.next32:
        SUBI.W    #$20,D2
        BLE.S     FILLBIG.rest                  ; 32 words or less stay
        BSR.S     FILL32
        BRA.S     FILLBIG.next32
FILLBIG.rest:
        NEG.W     D2                            ; jump over the words that are not necessary, as in COPYBIG
BltFillJump:
        JMP       FILL32(PC,D2.W)

;---------------------------------------------------------------------------------------------------
; FILL32                                                                                    $014D90
;
; Fills an even number of words from 0 to 32 with the pattern. The caller selects the number: it
; enters at one of the labels.
;
; In:    D6.L  the pattern for the row
;        A5.L  destination
; Out:   A5    after the last word
; Uses:  A5
; Name:  Apple, BitBlt.m.a:661
; Apple: QuickDraw/Classic/BitBlt.m.a:661-677
;---------------------------------------------------------------------------------------------------
FILL32:
        MOVE.L    D6,(A5)+
BltFill30:
        MOVE.L    D6,(A5)+
BltFill28:
        MOVE.L    D6,(A5)+
BltFill26:
        MOVE.L    D6,(A5)+
BltFill24:
        MOVE.L    D6,(A5)+
BltFill22:
        MOVE.L    D6,(A5)+
BltFill20:
        MOVE.L    D6,(A5)+
BltFill18:
        MOVE.L    D6,(A5)+
BltFill16:
        MOVE.L    D6,(A5)+
BltFill14:
        MOVE.L    D6,(A5)+
BltFill12:
        MOVE.L    D6,(A5)+
BltFill10:
        MOVE.L    D6,(A5)+
BltFill8:
        MOVE.L    D6,(A5)+
BltFill6:
        MOVE.L    D6,(A5)+
BltFill4:
        MOVE.L    D6,(A5)+
BltFill2:
        MOVE.L    D6,(A5)+
        RTS                                     ; entry for 0 words

;---------------------------------------------------------------------------------------------------
; FILL31                                                                                    $014DB2
;
; Fills an odd number of words from 1 to 31 with the pattern. BltSetupLoop calculates the entry.
;
; After it come the loops of BitBlt for the modes 9 and 10. They are not part of this routine.
;
; In:    D6.L  the pattern for the row
;        A5.L  destination
; Out:   A5    after the last word
; Uses:  A5
; Name:  Apple, BitBlt.m.a:679
; Apple: QuickDraw/Classic/BitBlt.m.a:679-734
;---------------------------------------------------------------------------------------------------
FILL31:
        MOVE.L    D6,(A5)+                      ; entry for 31 words, then 2 less for each line
        MOVE.L    D6,(A5)+
        MOVE.L    D6,(A5)+
        MOVE.L    D6,(A5)+
        MOVE.L    D6,(A5)+
        MOVE.L    D6,(A5)+
        MOVE.L    D6,(A5)+
        MOVE.L    D6,(A5)+
        MOVE.L    D6,(A5)+
        MOVE.L    D6,(A5)+
        MOVE.L    D6,(A5)+
        MOVE.L    D6,(A5)+
        MOVE.L    D6,(A5)+
        MOVE.L    D6,(A5)+
        MOVE.L    D6,(A5)+
        MOVE.W    D6,(A5)+                      ; entry for 1 word
        RTS
BltEnd9:
        ; patOr and notPatOr: set the bits of the pattern in the destination. PatExpand inverted the
        ; pattern before, if necessary.
        AND.W     D5,D1                         ; the last word: also use the last mask
BltMain9:
        MOVE.W    D6,D0
        AND.W     D1,D0
        OR.W      D0,(A5)+
        MOVEQ     #-1,D1                        ; no mask for the next word
        SUBQ.W    #1,D2
        BGT.S     BltMain9                      ; more full words
        BEQ.S     BltEnd9                       ; now the last word
        BRA.W     BltNextPat
BltSetup10:
        ; patXor and notPatXor: invert the destination where the pattern is 1. The setup runs only
        ; for the first row.
        LEA       BltFast10(PC),A1
        LEA       XORBIG(PC),A2
        BRA.W     BltSetupLoop
BltFast10:
        MOVE.W    D6,D0                         ; the first word, with its mask
        AND.W     D1,D0
        EOR.W     D0,(A5)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2
        BEQ.S     BltEnd10                      ; only the last word stays
        JSR       (A2)                          ; inverts the full words
        MOVEQ     #-1,D2
BltEnd10:
        AND.W     D5,D1                         ; the last word, with its mask
        AND.W     D1,D6
        EOR.W     D6,(A5)+
        BRA.W     BltNextPat

;---------------------------------------------------------------------------------------------------
; XORBIG                                                                                    $014E0E
;
; Inverts the full words of a row where the pattern is 1, if the row has more than 32 words after
; the first one. It works as COPYBIG.
;
; In:    D2.W  number of words
;        D6.L  the pattern for the row
;        A5.L  destination
; Out:   A5    after the last word
; Uses:  D2, A5
; Name:  Apple, BitBlt.m.a:741
; Apple: QuickDraw/Classic/BitBlt.m.a:741-749
;---------------------------------------------------------------------------------------------------
XORBIG:
        BCLR      #0,D2                         ; make the number even
        BEQ.S     XORBIG.next32
        EOR.W     D6,(A5)+                      ; odd: do one word
XORBIG.next32:
        SUBI.W    #$20,D2
        BLE.S     XORBIG.rest                   ; 32 words or less stay
        BSR.S     XOR32
        BRA.S     XORBIG.next32
XORBIG.rest:
        NEG.W     D2                            ; jump over the words that are not necessary, as in COPYBIG
BltXorJump:
        JMP       XOR32(PC,D2.W)

;---------------------------------------------------------------------------------------------------
; XOR32                                                                                     $014E26
;
; Inverts an even number of words from 0 to 32 where the pattern is 1. The caller selects the
; number: it enters at one of the labels.
;
; In:    D6.L  the pattern for the row
;        A5.L  destination
; Out:   A5    after the last word
; Uses:  A5
; Name:  Apple, BitBlt.m.a:751
; Apple: QuickDraw/Classic/BitBlt.m.a:751-767
;---------------------------------------------------------------------------------------------------
XOR32:
        EOR.L     D6,(A5)+
BltXor30:
        EOR.L     D6,(A5)+
BltXor28:
        EOR.L     D6,(A5)+
BltXor26:
        EOR.L     D6,(A5)+
BltXor24:
        EOR.L     D6,(A5)+
BltXor22:
        EOR.L     D6,(A5)+
BltXor20:
        EOR.L     D6,(A5)+
BltXor18:
        EOR.L     D6,(A5)+
BltXor16:
        EOR.L     D6,(A5)+
BltXor14:
        EOR.L     D6,(A5)+
BltXor12:
        EOR.L     D6,(A5)+
BltXor10:
        EOR.L     D6,(A5)+
BltXor8:
        EOR.L     D6,(A5)+
BltXor6:
        EOR.L     D6,(A5)+
BltXor4:
        EOR.L     D6,(A5)+
BltXor2:
        EOR.L     D6,(A5)+
        RTS                                     ; entry for 0 words

;---------------------------------------------------------------------------------------------------
; XOR31                                                                                     $014E48
;
; Inverts an odd number of words from 1 to 31 where the pattern is 1. BltSetupLoop calculates the
; entry.
;
; After it come the loop of BitBlt for mode 11 and a copyright text. They are not part of this
; routine.
;
; In:    D6.L  the pattern for the row
;        A5.L  destination
; Out:   A5    after the last word
; Uses:  A5
; Name:  Apple, BitBlt.m.a:769
; Apple: QuickDraw/Classic/BitBlt.m.a:769-805
;---------------------------------------------------------------------------------------------------
XOR31:
        EOR.L     D6,(A5)+                      ; entry for 31 words, then 2 less for each line
        EOR.L     D6,(A5)+
        EOR.L     D6,(A5)+
        EOR.L     D6,(A5)+
        EOR.L     D6,(A5)+
        EOR.L     D6,(A5)+
        EOR.L     D6,(A5)+
        EOR.L     D6,(A5)+
        EOR.L     D6,(A5)+
        EOR.L     D6,(A5)+
        EOR.L     D6,(A5)+
        EOR.L     D6,(A5)+
        EOR.L     D6,(A5)+
        EOR.L     D6,(A5)+
        EOR.L     D6,(A5)+
        EOR.W     D6,(A5)+                      ; entry for 1 word
        RTS
BltEnd11:
        ; patBic and notPatBic: clear the destination where the pattern is 1.
        AND.W     D5,D1                         ; the last word: also use the last mask
BltMain11:
        MOVE.W    D6,D0
        AND.W     D1,D0
        NOT.W     D0
        AND.W     D0,(A5)+
        MOVEQ     #-1,D1                        ; no mask for the next word
        SUBQ.W    #1,D2
        BGT.S     BltMain11                     ; more full words
        BEQ.S     BltEnd11                      ; now the last word
        BRA.W     BltNextPat
        DC.B      '(c) Apple Computer Inc., 1983-1985' ; no code uses it

;---------------------------------------------------------------------------------------------------
; RgnBlt                                                                                    $014EA2
;
; Moves a rectangle of pixels to a bitmap, or fills a rectangle of it with a pattern, only where 3
; regions and the destination bitmap intersect. The routines for lines, rectangles and regions,
; ScrollRect and StretchBits use it.
;
; First it calculates the rectangle that can show. If the first and the third region are
; rectangles, and the second is one in that area, it clips the 2 rectangles and calls BitBlt. If
; not, it makes a mask for each row from the regions and draws the row through the mask.
;
; The regions are usually the clip region, the visible region, and the region of the caller, or
; wideOpen if the caller has none.
;
; PROCEDURE RgnBlt(srcBits, dstBits: BitMap; srcRect, dstRect: Rect; mode: INTEGER; pat: Pattern;
; rgnA, rgnB, rgnC: RgnHandle)
;
; In:    34(SP).L  address of the source BitMap
;        30(SP).L  address of the destination BitMap
;        26(SP).L  address of the source rectangle
;        22(SP).L  address of the destination rectangle
;        20(SP).W  the transfer mode: 0 to 7 = source, 8 to 15 = pattern
;        16(SP).L  address of the pattern
;        12(SP).L  handle of the first region
;        8(SP).L  handle of the second region
;        4(SP).L  handle of the third region
; Out:   none
; Uses:  A0, A1
; Apple: QuickDraw/Classic/RgnBlt.m.a:28-289
;---------------------------------------------------------------------------------------------------
RgnBlt:
        LINK.W    A6,#-rbFrameSize
        MOVEM.L   D0-D7/A2-A5,-(SP)
        MOVE.L    SP,-rbSaveStk(A6)             ; the masks go below, with different sizes
        MOVE.L    A5,-rbSaveA5(A6)
        ; ColorMap changes the mode and the pattern for the color plane that colrBit of the port
        ; selects.
        MOVE.W    rbMode(A6),-(SP)
        MOVE.L    rbPat(A6),-(SP)
        JSR       ColorMap(PC)
        MOVE.L    (SP)+,rbPat(A6)
        MOVE.W    (SP)+,rbMode(A6)
        ; Calculate the rectangle that can show: where the destination rectangle, the bitmap and the
        ; boxes of the 3 regions intersect.
        MOVEA.L   rbRgnA(A6),A1
        MOVEA.L   (A1),A1
        MOVEA.L   rbRgnB(A6),A2
        MOVEA.L   (A2),A2
        MOVEA.L   rbRgnC(A6),A3
        MOVEA.L   (A3),A3
        MOVE.L    rbDstRect(A6),-(SP)
        MOVEA.L   rbDstBits(A6),A4              ; A4 = the destination bitmap
        PEA       bounds(A4)
        PEA       rgnBBox(A1)
        PEA       rgnBBox(A2)
        PEA       rgnBBox(A3)
        MOVE.W    #5,-(SP)
        PEA       -rbMinRect(A6)
        JSR       RSect(PC)
        BEQ.W     GOHOME_RgnBlt                 ; no part shows
        PEA       -rbMinRect(A6)
        MOVE.L    bounds(A4),-(SP)
        JSR       ShieldCursor(PC)              ; hides the cursor if it touches the area
        ; Is one rectangle sufficient? Regions A and C must be rectangles. Region B, usually the
        ; visible region, must be one only in this area.
        CMPI.W    #rgnData,(A1)                 ; size 10: a rectangle
        BNE.S     RgnBlt.useMask
        CMPI.W    #rgnData,(A3)
        BNE.S     RgnBlt.useMask
        CMPI.W    #rgnData,(A2)
        BEQ.S     RgnBlt.useBitBlt
        MOVE.L    rbRgnB(A6),-(SP)
        PEA       -rbMinRect(A6)
        JSR       TrimRect(PC)
        BLT.W     DONE_RgnBlt                   ; LT: no part shows
        BGT.S     RgnBlt.useMask                ; GT: not a rectangle
        ; One rectangle. Move the top left corner of the source as much as the clip moved the corner
        ; of the destination. BitBlt uses only this corner, thus the bottom and right side stay
        ; without a value.
RgnBlt.useBitBlt:
        MOVEA.L   rbSrcRect(A6),A2
        LEA       -rbSrcRect2(A6),A0
        MOVEA.L   rbDstRect(A6),A3
        MOVE.W    top-rbMinRect(A6),D0
        SUB.W     top(A3),D0
        ADD.W     top(A2),D0
        MOVE.W    D0,top(A0)
        MOVE.W    left-rbMinRect(A6),D0
        SUB.W     left(A3),D0
        ADD.W     left(A2),D0
        MOVE.W    D0,left(A0)
        MOVE.L    rbSrcBits(A6),-(SP)
        MOVE.L    A4,-(SP)
        MOVE.L    A0,-(SP)
        PEA       -rbMinRect(A6)
        MOVE.W    rbMode(A6),-(SP)
        MOVE.L    rbPat(A6),-(SP)
        JSR       BitBlt(PC)
        BRA.W     DONE_RgnBlt
        ; The area is not a rectangle. Make a mask for one row on the stack, all bits 0. It starts
        ; at a word boundary of the bitmap.
RgnBlt.useMask:
        MOVE.W    left-rbMinRect(A6),D1
        SUB.W     bounds+left(A4),D1
        ANDI.W    #$FFF0,D1
        ADD.W     bounds+left(A4),D1
        MOVE.W    D1,-rbBufLeft(A6)
        MOVE.W    right-rbMinRect(A6),D0
        SUB.W     D1,D0
        LSR.W     #5,D0                         ; 32 pixels for each long
        MOVE.W    D0,-rbBufSize(A6)
RgnBlt.clearMask:
        CLR.L     -(SP)
        DBF       D0,RgnBlt.clearMask
        MOVE.L    SP,-rbMaskBuf(A6)
        ; Prepare a state record for each region. First give all 3 the values for a rectangle: no
        ; row with a change.
        MOVE.W    #$7FFF,D0
        MOVE.W    D0,nextV-rbStateA(A6)
        MOVE.W    D0,nextV-rbStateB(A6)
        MOVE.W    D0,nextV-rbStateC(A6)
        NEG.W     D0
        MOVE.W    D0,thisV-rbStateA(A6)
        MOVE.W    D0,thisV-rbStateB(A6)
        MOVE.W    D0,thisV-rbStateC(A6)
        ; Then each region that is not a rectangle gets a separate mask on the stack. D5 = the flags
        ; of these regions. The code loads each region pointer again.
        CLR.W     D5
        MOVEA.L   rbRgnA(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,(A0)
        BEQ.S     RgnBlt.regionB
        ADDQ.W    #2,D5
        LEA       -rbStateA(A6),A1
        BSR.S     INITONE_RgnBlt
RgnBlt.regionB:
        MOVEA.L   rbRgnB(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,(A0)
        BEQ.S     RgnBlt.regionC
        ADDQ.W    #4,D5
        LEA       -rbStateB(A6),A1
        BSR.S     INITONE_RgnBlt
RgnBlt.regionC:
        MOVEA.L   rbRgnC(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,(A0)
        BEQ.S     CRECT_RgnBlt
        ADDQ.W    #8,D5
        LEA       -rbStateC(A6),A1
        PEA       CRECT_RgnBlt(PC)              ; the return address for INITONE_RgnBlt, which follows

;---------------------------------------------------------------------------------------------------
; INITONE_RgnBlt                                                                            $014FFA
;
; Prepares the playback of one region that is not a rectangle. A local routine of RgnBlt. For rgnA
; and rgnB, RgnBlt calls it. For rgnC, RgnBlt pushes the address CRECT_RgnBlt and falls into it.
; Thus the code from CRECT_RgnBlt on is the last part of RgnBlt: the set-up of the addresses, and
; the loop for all rows. Each row goes through a mask, which is the intersection of the 3 regions on
; that row.
;
; In:    A0.L  the region (not its handle)
;        A1.L  its state record in the frame
;        A6.L  frame of RgnBlt
; Out:   SP    lower: the scan line buffer of the region stays on the stack
; Uses:  D0-D2, A0
; Name:  Apple, RgnBlt.m.a:290 (INITONE)
; Apple: QuickDraw/Classic/RgnBlt.m.a:290-544
;---------------------------------------------------------------------------------------------------
INITONE_RgnBlt:
        MOVE.W    -rbMinRect+left(A6),D0        ; no pixel to the left of this is necessary
        MOVE.W    -rbMinRect+right(A6),D1       ; no pixel from here on is necessary
        MOVE.W    -rbBufLeft(A6),D2             ; coordinate of the first bit of the buffer
        JMP       InitRgn(PC)                   ; it allocates the buffer and returns to RgnBlt
CRECT_RgnBlt:
        ; If only one region is not a rectangle, that region is the mask. Then its state record gets
        ; the address of the mask, and SeekRgn writes into the mask directly. The buffer that
        ; InitRgn allocated for it has no function then.
        MOVE.L    -rbMaskBuf(A6),D7
        MOVE.W    D5,-rbRectFlag(A6)            ; D5: 2 for A, plus 4 for B, plus 8 for C
        CMPI.W    #2,D5                         ; only rgnA?
        BNE.S     INITONE_RgnBlt.notA
        MOVE.L    D7,-rbStateA+scanBuf(A6)
        BRA.S     INITONE_RgnBlt.down
INITONE_RgnBlt.notA:
        CMPI.W    #4,D5                         ; only rgnB?
        BNE.S     INITONE_RgnBlt.notB
        MOVE.L    D7,-rbStateB+scanBuf(A6)
        BRA.S     INITONE_RgnBlt.down
INITONE_RgnBlt.notB:
        CMPI.W    #8,D5                         ; only rgnC?
        BNE.S     INITONE_RgnBlt.down           ; 2 or 3 regions: each has its buffer
        MOVE.L    D7,-rbStateC+scanBuf(A6)
        ; Prepare for the usual direction: down, and from left to right.
INITONE_RgnBlt.down:
        MOVE.W    -rbMinRect+top(A6),-rbFirstV(A6)
        MOVE.W    -rbMinRect+bottom(A6),-rbLastV(A6)
        MOVE.L    #$40001,-rbHBump(A6)          ; rbHBump = 4 bytes and rbVBump = 1 row
        MOVE.W    rowBytes(A4),D0               ; A4 = destination BitMap
        EXT.L     D0
        MOVE.L    D0,-rbDstRow(A6)
        MOVE.L    D7,-rbMaskAddr(A6)
        ; D7 inverts the source or the pattern, if the mode has bit 2 (modes 4-7 and 12-15).
        MOVEQ     #0,D7                         ; do not invert
        MOVE.W    rbMode(A6),D2
        BMI.W     DONE_RgnBlt                   ; a negative mode does not draw
        BCLR      #2,D2
        BEQ.S     INITONE_RgnBlt.mode
        NOT.L     D7                            ; invert all bits
        ; Find the loop for the mode. D2 is 0-3 here (source) or 8-11 (pattern). D2 plus its 2 low
        ; bits gives 0, 2, 4, 6, 8, 10, 12, 14, which is the index into a table of words.
INITONE_RgnBlt.mode:
        ANDI.W    #$F,D2                        ; other bits of the mode have no effect
        MOVEQ     #3,D0
        AND.W     D2,D0
        ADD.W     D0,D2
        LEA       RgnBltModes(PC),A0
        ADDA.W    0(A0,D2.W),A0
        MOVE.L    A0,-rbModeCase(A6)
        BTST      #3,D2                         ; from a pattern?
        BEQ.S     INITONE_RgnBlt.source         ; no, from a source bitmap
        ; Pattern: make 16 rows of 32 pixels from it, aligned to the bitmap and not to the
        ;          rectangle. PatExpand also inverts it with D7. After that, D7 is free for the row
        ;          index.
        MOVE.W    bounds+left(A4),D2
        MOVEA.L   rbPat(A6),A0
        LEA       -rbExPat(A6),A1
        JSR       PatExpand(PC)
        MOVEQ     #$F,D7
        AND.W     -rbMinRect+top(A6),D7         ; row of the pattern = vertical coordinate modulo 16
        LSL.W     #2,D7                         ; 4 bytes for each row
        MOVE.L    -rbExPat(A6,D7.W),D6          ; D6 = pattern of the first row
        BRA.W     INITONE_RgnBlt.dest
        ; Source: if source and destination are in the same bitmap, they can overlap, for example
        ;         when a window scrolls. Find a direction that reads each long word before it writes
        ;         there.
INITONE_RgnBlt.source:
        MOVEA.L   rbDstRect(A6),A1
        MOVEA.L   rbSrcRect(A6),A2
        MOVEA.L   rbSrcBits(A6),A3
        MOVE.W    rowBytes(A3),D0
        EXT.L     D0
        MOVE.L    D0,-rbSrcRow(A6)
        MOVE.L    (A3),D0
        CMP.L     (A4),D0                       ; the same baseAddr?
        BNE.S     INITONE_RgnBlt.shift          ; no: no overlap
        MOVE.W    (A1),D0
        SUB.W     bounds+top(A4),D0             ; top of the destination, counted from the first row of the bitmap
        MOVE.W    (A2),D1
        SUB.W     bounds+top(A3),D1             ; the same for the source
        SUB.W     D1,D0
        BLT.S     INITONE_RgnBlt.shift          ; the copy moves up: down is the correct direction
        BGT.S     INITONE_RgnBlt.upward         ; the copy moves down
        MOVE.W    left(A1),D0
        SUB.W     bounds+left(A4),D0
        MOVE.W    left(A2),D1
        SUB.W     bounds+left(A3),D1
        SUB.W     D1,D0
        BLE.S     INITONE_RgnBlt.shift          ; the copy moves left or not at all: correct
        NEG.W     -rbHBump(A6)                  ; the copy moves right: start each row at its right end
        BRA.S     INITONE_RgnBlt.shift
        ; The copy moves down: start with the bottom row and go up.
INITONE_RgnBlt.upward:
        NEG.W     -rbVBump(A6)
        NEG.L     -rbSrcRow(A6)
        NEG.L     -rbDstRow(A6)
        MOVE.W    -rbMinRect+bottom(A6),-rbFirstV(A6)
        SUBQ.W    #1,-rbFirstV(A6)              ; bottom - 1 is the last row of the rectangle
        MOVE.W    -rbMinRect+top(A6),-rbLastV(A6)
        SUBQ.W    #1,-rbLastV(A6)
        ; D6 = how many pixels the source bits must shift to the right in their word.
INITONE_RgnBlt.shift:
        MOVE.W    left(A1),D6
        SUB.W     bounds+left(A4),D6
        MOVE.W    left(A2),D1
        SUB.W     bounds+left(A3),D1
        SUB.W     D1,D6                         ; horizontal distance from source to destination
        ANDI.W    #$F,D6                        ; the remainder is a distance in full words
        ; Calculate the address of the first source long word.
        MOVE.W    -rbFirstV(A6),D0
        SUB.W     (A1),D0                       ; row in dstRect
        ADD.W     (A2),D0                       ; row in the source coordinates
        SUB.W     bounds+top(A3),D0
        MULU.W    rowBytes(A3),D0
        MOVEA.L   (A3),A0
        ADDA.L    D0,A0
        MOVE.W    -rbMinRect+left(A6),D0
        SUB.W     left(A1),D0
        ADD.W     left(A2),D0
        SUB.W     bounds+left(A3),D0
        ADD.W     D6,D0                         ; the word that gives the first bits after the shift
        LSR.W     #4,D0                         ; pixels to words
        ADD.W     D0,D0                         ; words to bytes
        ADDA.W    D0,A0
        MOVE.L    A0,-rbSrcAddr(A6)
        ; Calculate the address of the first destination long word. It starts at a full word, the
        ; same as the mask.
INITONE_RgnBlt.dest:
        MOVE.W    -rbFirstV(A6),D0
        SUB.W     bounds+top(A4),D0
        MULU.W    rowBytes(A4),D0
        MOVEA.L   (A4),A0
        ADDA.L    D0,A0
        MOVE.W    -rbMinRect+left(A6),D0
        SUB.W     bounds+left(A4),D0
        LSR.W     #4,D0
        ADD.W     D0,D0
        ADDA.W    D0,A0
        MOVE.L    A0,-rbDstAddr(A6)
        TST.W     -rbHBump(A6)
        BPL.S     INITONE_RgnBlt.start          ; from left to right
        ; From right to left: each pointer starts at the last long word of its row.
        MOVE.W    -rbBufSize(A6),D0
        ASL.W     #2,D0
        EXT.L     D0
        ADD.L     D0,-rbDstAddr(A6)
        ADD.L     D0,-rbSrcAddr(A6)
        ADD.L     D0,-rbMaskAddr(A6)
INITONE_RgnBlt.start:
        MOVE.W    -rbFirstV(A6),-rbVert(A6)
        ; Draw one row: get the mask for it, load the pointers, and jump to the loop of the mode.
        ; The loop goes back to NEXTSRC_RgnBlt or NEXTPAT_RgnBlt.
INITONE_RgnBlt.row:
        JSR       SEEKMASK_RgnBlt(PC)
        MOVEA.L   -rbSrcAddr(A6),A3
        MOVEA.L   -rbDstAddr(A6),A5             ; A5 is not the globals until DONE_RgnBlt
        MOVEA.L   -rbMaskAddr(A6),A4
        MOVE.W    -rbBufSize(A6),D2             ; counter for DBF
        MOVEA.L   -rbModeCase(A6),A2
RgnBltRow:
        JMP       (A2)
NEXTSRC_RgnBlt:
        ; Source modes come here after each row.
        MOVE.L    -rbSrcRow(A6),D0
        ADD.L     D0,-rbSrcAddr(A6)
        BRA.S     INITONE_RgnBlt.next
NEXTPAT_RgnBlt:
        ; Pattern modes come here after each row.
        ADDQ.W    #4,D7                         ; next of the 16 pattern rows
        ANDI.W    #$3F,D7                       ; after row 15 comes row 0
        MOVE.L    -rbExPat(A6,D7.W),D6
INITONE_RgnBlt.next:
        MOVE.L    -rbDstRow(A6),D0
        ADD.L     D0,-rbDstAddr(A6)
        MOVE.W    -rbVert(A6),D0
        ADD.W     -rbVBump(A6),D0               ; up or down
        MOVE.W    D0,-rbVert(A6)
        CMP.W     -rbLastV(A6),D0
        BNE.S     INITONE_RgnBlt.row            ; more rows
DONE_RgnBlt:
        ; All rows are complete, or the mode does not draw.
        MOVEA.L   -rbSaveA5(A6),A5              ; the A5 of the application. ShowCursor of this ROM does not use it
        JSR       ShowCursor(PC)                ; show the cursor again after ShieldCursor
GOHOME_RgnBlt:
        ; RgnBlt comes directly here when no pixel is visible. Then it did not call ShieldCursor.
        MOVEA.L   -rbSaveStk(A6),SP             ; release the mask and the region buffers
        MOVEM.L   (SP)+,D0-D7/A2-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #rbParams,SP
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SEEKMASK_RgnBlt                                                                           $0151F6
;
; Makes the mask for the current row: the intersection of the regions that are not rectangles. A
; local routine of RgnBlt. SeekRgn moves each region to the row. If no region changed since the last
; row, the mask stays correct, and the AND loop is not necessary. The regions that are rectangles
; have no part in the mask, because rbMinRect includes their limits.
;
; In:    A6.L  frame of RgnBlt, with rbVert, rbRectFlag and the state records
; Out:   the mask at rbMaskBuf
; Uses:  D0, D1, A0-A3
; Name:  Apple, RgnBlt.a:539 of 1984 (SEEKMASK)
; Apple: QuickDraw 1984: RgnBlt.a:539-661
;---------------------------------------------------------------------------------------------------
SEEKMASK_RgnBlt:
        MOVE.W    -rbVert(A6),D0                ; D0 = row for SeekRgn
        MOVE.W    -rbRectFlag(A6),D1            ; an even number, thus directly the index
        MOVE.W    SEEKMASK_RgnBlt.cases(PC,D1.W),D1
SeekMaskJump_RgnBlt:
        JMP       SEEKMASK_RgnBlt.cases(PC,D1.W)
SEEKMASK_RgnBlt.cases:
        DC.W      SeekOK_RgnBlt-SEEKMASK_RgnBlt.cases ; 0  all are rectangles: not used, RgnBlt calls BitBlt then
        DC.W      SeekA_RgnBlt-SEEKMASK_RgnBlt.cases ; 2  only rgnA
        DC.W      SeekB_RgnBlt-SEEKMASK_RgnBlt.cases ; 4  only rgnB
        DC.W      SeekAB_RgnBlt-SEEKMASK_RgnBlt.cases ; 6  rgnA and rgnB
        DC.W      SeekC_RgnBlt-SEEKMASK_RgnBlt.cases ; 8  only rgnC
        DC.W      SeekAC_RgnBlt-SEEKMASK_RgnBlt.cases ; 10  rgnA and rgnC
        DC.W      SeekBC_RgnBlt-SEEKMASK_RgnBlt.cases ; 12  rgnB and rgnC
        DC.W      SeekABC_RgnBlt-SEEKMASK_RgnBlt.cases ; 14  all 3
SeekA_RgnBlt:
        LEA       -rbStateA(A6),A1
        BRA.S     SEEKMASK_RgnBlt.one
SeekB_RgnBlt:
        LEA       -rbStateB(A6),A1
        BRA.S     SEEKMASK_RgnBlt.one
SeekC_RgnBlt:
        LEA       -rbStateC(A6),A1
        ; One region: SeekRgn writes into the mask. CRECT_RgnBlt put this address there, thus the
        ;             MOVE is not necessary.
SEEKMASK_RgnBlt.one:
        MOVE.L    -rbMaskBuf(A6),scanBuf(A1)
        JMP       SeekRgn(PC)                   ; its RTS returns to RgnBlt
SeekAB_RgnBlt:
        LEA       -rbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)                      ; D1 = 1 if the region changed
        LEA       -rbStateB(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1                      ; did one of them change?
        BEQ.S     SeekOK_RgnBlt                 ; no: the mask stays correct
        MOVEA.L   -rbStateA+scanBuf(A6),A0
        MOVEA.L   -rbStateB+scanBuf(A6),A1
        BRA.S     SEEKMASK_RgnBlt.and2
SeekAC_RgnBlt:
        LEA       -rbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -rbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     SeekOK_RgnBlt                 ; no change
        MOVEA.L   -rbStateA+scanBuf(A6),A0
        MOVEA.L   -rbStateC+scanBuf(A6),A1
        BRA.S     SEEKMASK_RgnBlt.and2
SeekBC_RgnBlt:
        LEA       -rbStateB(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)
        LEA       -rbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     SeekOK_RgnBlt                 ; no change
        MOVEA.L   -rbStateB+scanBuf(A6),A0
        MOVEA.L   -rbStateC+scanBuf(A6),A1
        ; 2 regions: mask = region 1 AND region 2.
SEEKMASK_RgnBlt.and2:
        MOVEA.L   -rbMaskBuf(A6),A2
        MOVE.W    -rbBufSize(A6),D1
SEEKMASK_RgnBlt.loop2:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A2)+
        DBF       D1,SEEKMASK_RgnBlt.loop2
SeekOK_RgnBlt:
        RTS
SeekABC_RgnBlt:
        LEA       -rbStateA(A6),A1
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)                      ; collect the 3 results in one word
        LEA       -rbStateB(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,(SP)
        LEA       -rbStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BEQ.S     SEEKMASK_RgnBlt.same          ; no change
        ; 3 regions: mask = region A AND region B AND region C.
        MOVEA.L   -rbStateA+scanBuf(A6),A0
        MOVEA.L   -rbStateB+scanBuf(A6),A1
        MOVEA.L   -rbStateC+scanBuf(A6),A2
        MOVEA.L   -rbMaskBuf(A6),A3
        MOVE.W    -rbBufSize(A6),D1
SEEKMASK_RgnBlt.loop3:
        MOVE.L    (A0)+,D0
        AND.L     (A1)+,D0
        AND.L     (A2)+,D0
        MOVE.L    D0,(A3)+
        DBF       D1,SEEKMASK_RgnBlt.loop3
SEEKMASK_RgnBlt.same:
        RTS
RgnBltModes:
        ; The loops of RgnBlt for one row. The index is the mode without bit 2 (bit 2 only inverts),
        ; as RgnBlt changes it. In each loop: A3 = source, A4 = mask, A5 = destination, D2 = number
        ; of long words minus 1. For a source, D6 = shift, and D7 = 0 or all ones to invert. For a
        ; pattern, D6 = 32 pixels of the pattern.
        DC.W      MASK0_RgnBlt-RgnBltModes      ; srcCopy, notSrcCopy
        DC.W      MASK1_RgnBlt-RgnBltModes      ; srcOr, notSrcOr
        DC.W      MASK2_RgnBlt-RgnBltModes      ; srcXor, notSrcXor
        DC.W      MASK3_RgnBlt-RgnBltModes      ; srcBic, notSrcBic
        DC.W      MASK8_RgnBlt-RgnBltModes      ; patCopy, notPatCopy
        DC.W      MASK9_RgnBlt-RgnBltModes      ; patOr, notPatOr
        DC.W      MASK10_RgnBlt-RgnBltModes     ; patXor, notPatXor
        DC.W      MASK11_RgnBlt-RgnBltModes     ; patBic, notPatBic
MASK0_RgnBlt:
        ; srcCopy: the source where the mask is 1, the initial destination where it is 0. 2 long
        ; reads, one word apart, give 48 source bits.
        ; After the shift, the low word of each is complete, and the SWAP puts the first one into
        ; the high word.
        MOVE.L    -2(A3),D0                     ; starts 1 word before the source pointer
        LSR.L     D6,D0
        SWAP      D0                            ; high word = the left 16 pixels
        MOVE.L    (A3),D1
        ADDA.W    -rbHBump(A6),A3               ; 4 or -4
        LSR.L     D6,D1
        MOVE.W    D1,D0                         ; D0 = 32 source pixels, aligned to the destination
        EOR.L     D7,D0                         ; invert them, if the mode has bit 2
        MOVE.L    (A4),D1
        ADDA.W    -rbHBump(A6),A4
        AND.L     D1,D0                         ; source where the mask is 1
        NOT.L     D1
        AND.L     (A5),D1                       ; destination where the mask is 0
        OR.L      D1,D0
        MOVE.L    D0,(A5)
        ADDA.W    -rbHBump(A6),A5
        DBF       D2,MASK0_RgnBlt
        BRA.W     NEXTSRC_RgnBlt                ; row complete
MASK1_RgnBlt:
        ; srcOr: set the destination bits where the source and the mask are 1.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3),D1
        ADDA.W    -rbHBump(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0                         ; D0 = 32 source pixels, as in MASK0_RgnBlt
        EOR.L     D7,D0
        AND.L     (A4),D0                       ; only where the mask is 1
        ADDA.W    -rbHBump(A6),A4
        OR.L      D0,(A5)
        ADDA.W    -rbHBump(A6),A5
        DBF       D2,MASK1_RgnBlt
        BRA.W     NEXTSRC_RgnBlt
MASK2_RgnBlt:
        ; srcXor: invert the destination bits where the source and the mask are 1.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3),D1
        ADDA.W    -rbHBump(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0                         ; D0 = 32 source pixels
        EOR.L     D7,D0
        AND.L     (A4),D0                       ; only where the mask is 1
        ADDA.W    -rbHBump(A6),A4
        EOR.L     D0,(A5)
        ADDA.W    -rbHBump(A6),A5
        DBF       D2,MASK2_RgnBlt
        BRA.W     NEXTSRC_RgnBlt
MASK3_RgnBlt:
        ; srcBic: clear the destination bits where the source and the mask are 1.
        MOVE.L    -2(A3),D0
        LSR.L     D6,D0
        SWAP      D0
        MOVE.L    (A3),D1
        ADDA.W    -rbHBump(A6),A3
        LSR.L     D6,D1
        MOVE.W    D1,D0                         ; D0 = 32 source pixels
        EOR.L     D7,D0
        AND.L     (A4),D0                       ; only where the mask is 1
        ADDA.W    -rbHBump(A6),A4
        NOT.L     D0                            ; 0 = clear this bit
        AND.L     D0,(A5)
        ADDA.W    -rbHBump(A6),A5
        DBF       D2,MASK3_RgnBlt
        BRA.W     NEXTSRC_RgnBlt
MASK8_RgnBlt:
        ; These are the pattern loops. D6 has 32 pixels of the pattern. They do not shift, and they
        ; go only to the right.
        MOVE.L    D6,D0                         ; patCopy
        MOVE.L    (A4)+,D1
        AND.L     D1,D0                         ; pattern where the mask is 1
        NOT.L     D1
        AND.L     (A5),D1                       ; destination where the mask is 0
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        DBF       D2,MASK8_RgnBlt
        BRA.W     NEXTPAT_RgnBlt
MASK9_RgnBlt:
        MOVE.L    D6,D0                         ; patOr
        AND.L     (A4)+,D0
        OR.L      D0,(A5)+
        DBF       D2,MASK9_RgnBlt
        BRA.W     NEXTPAT_RgnBlt
MASK10_RgnBlt:
        MOVE.L    D6,D0                         ; patXor
        AND.L     (A4)+,D0
        EOR.L     D0,(A5)+
        DBF       D2,MASK10_RgnBlt
        BRA.W     NEXTPAT_RgnBlt
MASK11_RgnBlt:
        MOVE.L    D6,D0                         ; patBic
        AND.L     (A4)+,D0
        NOT.L     D0                            ; 0 = clear this bit
        AND.L     D0,(A5)+
        DBF       D2,MASK11_RgnBlt
        BRA.W     NEXTPAT_RgnBlt

;---------------------------------------------------------------------------------------------------
; StdRRect                                                                                  $0153E0
;
; The standard routine for round rectangles, for all 5 verbs. CallRRect uses it if the port has no
; grafProcs. It has up to 3 steps: record the shape in an open picture, add the outline to an open
; region (only to frame), and draw. To draw, a round rectangle is an arc of 360 degrees, and DrawArc
; does all the work.
;
; In:    4(SP).W  height of the corner ovals
;        6(SP).W  width of the corner ovals
;        8(SP).L  address of the rectangle
;        $C(SP).B verb: 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: RRects.a:19-87
;---------------------------------------------------------------------------------------------------
StdRRect:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.B    srrVerb(A6),D7
        JSR       CheckPic(PC)                  ; A3 = port, A4 = QuickDraw globals
        BLE.S     StdRRect.draw                 ; no open picture, or a program hid the pen one more time
        ; Record in the picture: first the pen and the patterns that this verb uses, if they
        ; changed.
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)
        MOVEA.L   picSave(A3),A0
        MOVEA.L   (A0),A0
        ; The size of the corners has a special opcode. Write it only if it is not the same as the
        ; last one in this picture.
        MOVE.L    srrOvSize(A6),D0              ; height and width together
        CMP.L     picOvSize(A0),D0
        BEQ.S     StdRRect.rrect                ; the same
        MOVE.L    D0,picOvSize(A0)
        MOVE.L    D0,-(SP)                      ; for PutPicLong
        MOVEQ     #$B,D0                        ; opcode OvSize
        JSR       DPutPicByte(PC)
        JSR       PutPicLong(PC)
StdRRect.rrect:
        MOVEQ     #$40,D0                       ; opcodes $40-$44: round rectangle, plus the verb
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        MOVE.L    srrRect(A6),-(SP)
        JSR       PutPicRect(PC)
StdRRect.draw:
        MOVE.L    srrRect(A6),-(SP)             ; for DrawArc: the rectangle
        CLR.B     -(SP)                         ; hollow = false
        TST.B     D7
        BNE.S     StdRRect.args                 ; not frame: solid
        TST.L     rgnSave(A3)
        BEQ.S     StdRRect.hollow               ; no open region
        ; Frame with an open region: add the outline to the region.
        MOVE.L    srrRect(A6),-(SP)
        MOVE.L    srrOvSize(A6),-(SP)
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       PutOval(PC)
StdRRect.hollow:
        MOVE.B    #1,(SP)                       ; change hollow to true
StdRRect.args:
        MOVE.L    srrOvSize(A6),-(SP)           ; size of the corners
        JSR       PushVerb(PC)                  ; mode and pattern for the verb in D7
        CLR.W     -(SP)                         ; startAngle = 0
        MOVE.W    #360,-(SP)                    ; arcAngle = 360: complete
        JSR       DrawArc(PC)
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP
        JMP       (A0)
