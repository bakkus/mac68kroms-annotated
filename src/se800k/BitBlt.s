; BitBlt.s
; Copies a rectangle of pixels, or fills it with a pattern
;
; This introduction is about the 3 files from BitBlt.s to StdRRect.s.
;
; These files write the pixels for most of QuickDraw. BitBlt fills or copies one rectangle. RgnBlt
; does the same through 3 clip regions. It calls BitBlt if one rectangle is sufficient. The routines
; for rectangles and regions, ScrollRect and StretchBits call RgnBlt. DrawLine calls it for the
; horizontal and vertical lines that FASTLINE does not draw. Only RgnBlt calls BitBlt. The last
; routine, StdRRect, is not a part of the transfer. It gives a round rectangle to DrawArc.
;
; Some routines write pixels with other loops: DrText, CopyMask, and StretchBits if the sizes are
; different. DrawSlab does it for the rows of other lines and of arcs. In the Portable, it also does
; it for the rows of polygons.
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
; a long, shift it to the right by 0 to 15 bits, and use its low word. BitBlt and RgnBlt do not
; compare the source rectangle with the bounds of its bitmap. Thus a copy can read memory that is
; not in the bitmap.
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
; If the first and the third region are rectangles, and no part of the second region is in this
; area, the routine stops. In the other cases, it makes a mask of one row on the stack, with a 1 for
; each pixel that can change. SeekRgn moves each region that is not a rectangle to the current row.
; If there are 2 or 3 such regions, the mask is the AND of their rows. It stays as it is if no
; region changed. The loops do 32 pixels at a time.
;
; THE FAST LOOPS OF BITBLT. They are for rows of 2 words or more: srcCopy without a shift, patCopy
; and patXor, and also notPatCopy and notPatXor. If the direction is to the right, a list of 16
; instructions does the full words. Each does 2 words. For an odd number up to 31, the last
; instruction does 1 word. The width selects the entry into the list, thus there is no counter. For
; more than 32 words, the code uses the list again. The first and the last word go through a mask.
;
; WHERE TO START. Read RgnBlt first, up to the call of BitBlt. Then read BitBlt up to BltExit, with
; the loops BltEnd0 and BltMain0. The other loops are almost the same.
;
; FAULTS. BitBlt has a fault.

;---------------------------------------------------------------------------------------------------
; BitBlt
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
        BEQ.S     BitBlt.MODEOK
        NOT.W     D7                            ; D7 = all ones
BitBlt.MODEOK:
        BTST      #3,D0
        BEQ.S     BitBlt.DIREC                  ; use the source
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
        BRA.S     BitBlt.NOTSRC
        ; Source: if the 2 bitmaps are the same, select the direction that reads each source word
        ;         before the copy writes to it.
BitBlt.DIREC:
        MOVE.L    baseAddr(A4),D0
        CMP.L     baseAddr(A5),D0
        BNE.S     BitBlt.GETSRC                 ; different bitmaps
        MOVE.W    -bbSrcV(A6),D0
        CMP.W     -bbDstV(A6),D0
        BGT.S     BitBlt.GETSRC                 ; the copy goes up: from top to bottom is correct
        BLT.S     BitBlt.UPSIDE                 ; the copy goes down: start at the bottom
        MOVE.W    left(A2),D0
        SUB.W     bounds+left(A4),D0
        MOVE.W    left(A3),D1
        SUB.W     bounds+left(A5),D1
        CMP.W     D1,D0
        BGE.S     BitBlt.GETSRC                 ; the copy goes to the left, or stays at its position
        NEG.W     D3                            ; the copy goes to the right: start at the right side
        BRA.S     BitBlt.GETSRC
BitBlt.UPSIDE:
        MOVE.W    -bbHeight(A6),D0              ; start at the last row
        SUBQ.W    #1,D0
        ADD.W     D0,-bbSrcV(A6)
        ADD.W     D0,-bbDstV(A6)
        NEG.W     -bbSrcRow(A6)
        NEG.W     -bbDstRow(A6)
        ; D6 = the shift to the right that aligns source pixels with destination words, 0 to 15.
BitBlt.GETSRC:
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
BitBlt.NOTSRC:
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
        MOVE.W    D1,-bbWordCnt(A6)             ; 0: only one word. If the right side is at the end of a word, the word after it counts too
        MOVE.W    D1,D2
        ; D0 = number of bytes that a loop goes over in one row, negative if the direction is to the
        ; left. Subtract it from rowBytes to get the distance to the next row.
        ADD.W     D1,D1
        MOVE.W    D1,D0
        ADDQ.W    #2,D0
        MOVEA.W   D3,A0                         ; A0 = 2 or -2
        TST.W     D3
        BPL.S     BitBlt.DIROK                  ; to the right
        NEG.W     D0
        ADDA.W    D1,A5                         ; start at the last word
        ADDA.W    D1,A4
        EXG       D4,D5                         ; the first word is the one at the right side
BitBlt.DIROK:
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
        BPL.S     BitBlt.NEXTROW                ; to the right
        LEA       BltLeft0(PC),A1
        BRA.S     BitBlt.NEXTROW
        ; The table has one word for each of the modes 0 to 3 and 8 to 11, and 8 more for rows of
        ; one word. D1 = the mode without the invert bit, plus its low 2 bits. This is 2 * the index
        ; in the table.
BitBlt.table:
        ANDI.W    #$B,D0
        MOVE.W    D0,D1
        ANDI.W    #3,D0
        ADD.W     D0,D1
        TST.W     D2
        BNE.S     BitBlt.DOMAIN                 ; more than one word
        ADDI.W    #$10,D1
BitBlt.DOMAIN:
        LEA       BitBlt.modeTable(PC),A1       ; get the loop for the mode
        ADDA.W    0(A1,D1.W),A1
        ; The loop for all rows. On the first row, A1 can point to a setup routine. It puts the fast
        ; loop in A1.
BitBlt.NEXTROW:
        MOVE.W    -bbHeight(A6),D3
        SUBQ.W    #1,D3
BitBlt.ROWLOOP:
        MOVE.W    D4,D1
        MOVE.W    -bbWordCnt(A6),D2
BltDoRow:
        JMP       (A1)
BltNextSrc:
        ; In QuickDraw 1984 this is NXTSRC (BitBlt.a:339).
        ADDA.W    -bbSrcBump(A6),A4
        ADDA.W    A3,A5
        DBF       D3,BitBlt.ROWLOOP
        BRA.S     BltExit
BltNextPat:
        ADDQ.W    #4,D7                         ; the next long of the pattern
        ANDI.W    #$3F,D7                       ; after 16 rows, the pattern starts again
        MOVE.L    -bbExPat(A6,D7.W),D6
        ADDA.W    A3,A5
        DBF       D3,BitBlt.ROWLOOP
BltExit:
        ; In QuickDraw 1984 this is GOHOME (BitBlt.a:351).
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
        BCC.S     BitBlt.LONE0                  ; even
        MOVE.W    -(A4),-(A5)
        SUBQ.W    #1,D2
        BRA.S     BitBlt.LMORE0
BitBlt.LTWO0:
        MOVE.L    -(A4),-(A5)
BitBlt.LONE0:
        MOVE.L    -(A4),-(A5)
        SUBQ.W    #2,D2
BitBlt.LMORE0:
        BGT.S     BitBlt.LTWO0                  ; 2 longs or more stay
        BEQ.S     BitBlt.LONE0                  ; 1 long stays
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
        JSR       (A2)                          ; copies the D2 full words. Only COPYBIG changes D2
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
; COPYBIG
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
; COPY32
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
COPY32.COPY0:
        RTS                                     ; entry for 0 words

;---------------------------------------------------------------------------------------------------
; COPY31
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
COPY31.WORD8A:
        AND.W     D1,D6
        MOVE.W    (A5),D0
        AND.W     D5,D0
        OR.W      D6,D0                         ; the pattern and the old pixels
        MOVE.W    D0,(A5)+
        ADDA.W    A3,A5
        ADDQ.W    #4,D7                         ; the next row of the pattern
        ANDI.W    #$3F,D7
        MOVE.W    -bbExPat(A6,D7.W),D6
        DBF       D3,COPY31.WORD8A
        BRA.W     BltExit
BltSetup8:
        ; patCopy in 2 words or more. The setup runs only for the first row.
        LEA       BltFast8(PC),A1
        LEA       FILLBIG(PC),A2
BltSetupLoop:
        ; In QuickDraw 1984 this is CALCLP (BitBlt.a:604).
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
        BEQ.S     COPY31.END8                   ; only the last word stays
        JSR       (A2)                          ; fills the full words
COPY31.END8:
        MOVE.W    D5,D1                         ; the last word, with its mask
        AND.W     D1,D6
        NOT.W     D1
        AND.W     (A5),D1
        OR.W      D1,D6
        MOVE.W    D6,(A5)+
        BRA.W     BltNextPat

;---------------------------------------------------------------------------------------------------
; FILLBIG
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
; FILL32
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
; FILL31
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
; XORBIG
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
; XOR32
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
; XOR31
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
