; DrawSlab.s
; Draws one row between 2 coordinates. SlabMode and FastSlabMode select its loop
; $01DD26-$01E3F0
;
; The start of InitCursor.s also tells about this file.
;
; FAULTS. DrawSlab, SLXMASK8 and arithSetup have faults.

;---------------------------------------------------------------------------------------------------
; DrawSlab                                                                                  $01DD26
;
; Draws a horizontal line of pixels with the pattern, through a mask row. It first cuts the line at
; the sides of a rectangle. Then it calculates the edge masks and jumps to the loop for the mode,
; whose address is in A4.
;
; SlabMode or FastSlabMode gives the address. The loop starts with the condition codes of the number
; of long words, and its RTS returns to the caller of DrawSlab. DrawLine and DrawArc call it for
; each row.
;
; In:    D0.W  the depth as a shift count
;        D1.W  the left coordinate, from the start of the row
;        D2.W  the right coordinate, this pixel is not in the line
;        D4.L  foreground pixel, repeated
;        D5.L  background pixel, repeated
;        D6.L  32 bits of the pattern for this row
;        A0.L  the address of this row in a small pattern
;        A1.L  the start of the row in the bitmap
;        A2.L  the start of the row in the mask
;        A3.L  the rectangle
;        A4.L  the loop for the mode
;        A6.L  frame of DrawLine or DrawArc
; Out:   the row in the bitmap
; Uses:  D0-D6, A0-A3
; Apple: QuickDraw/QDUtil.a:1746-1827
;---------------------------------------------------------------------------------------------------
DrawSlab:
        CMP.W     left(A3),D1
        BGE.S     DrawSlab.leftOK
        MOVE.W    left(A3),D1
DrawSlab.leftOK:
        CMP.W     right(A3),D2
        BLE.S     DrawSlab.rightOK
        MOVE.W    right(A3),D2
DrawSlab.rightOK:
        CMP.W     D2,D1
        BGE.S     DrawSlab.DONESLAB             ; no pixels are in the rectangle
        LSL.W     D0,D1                         ; pixels to bits
        LSL.W     D0,D2
        MOVE.W    D1,-(SP)                      ; keep the left bit offset
        MOVEQ     #$1F,D0
        AND.W     D0,D1
        MOVEQ     #-1,D3
        LSR.L     D1,D3                         ; D3 = the pixels from the left side on
        AND.W     D2,D0
        MOVEQ     #-1,D1
        LSR.L     D0,D1                         ; D1 = the pixels before the right side
        NOT.L     D1
        MOVE.W    (SP)+,D0
        ASR.W     #5,D2                         ; bits to long words
        ASR.W     #5,D0
        SUB.W     D0,D2                         ; D2 = the long words from the first to the last, 1 too many if D1 = 0
        ADD.W     D0,D0                         ; D0 = the byte offset of the first. The loops for large patterns use it
        ADD.W     D0,D0
        ADDA.W    D0,A1                         ; the first long word in the bitmap
        ADDA.W    D0,A2                         ; the first long word in the mask
        TST.W     D2
        JMP       (A4)                          ; the loop uses these condition codes
DrawSlab.DONESLAB:
        RTS
END8_DrawSlab:
        ; The loop of SLMASK8. The entry of each of the next 4 loops is at its end, at the test of
        ; the number of long words. Here is the last long word.
        AND.L     D1,D3                         ; the last long word: the left and right side
NEXT8:
        MOVE.L    D6,D0                         ; the pattern
        AND.L     (A2)+,D3                      ; not where the mask is 0
        AND.L     D3,D0
        NOT.L     D3
        AND.L     (A1),D3                       ; destination where the mask is 0
        OR.L      D0,D3
        MOVE.L    D3,(A1)+
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2

;---------------------------------------------------------------------------------------------------
; SLMASK8                                                                                   $01DD7E
;
; Slab loop for patCopy and notPatCopy with a small pattern. DrawSlab jumps here with the address
; that SlabMode gets from the trap table. Its body is at NEXT8, before this entry.
;
; All slab loops have the same registers. D3 is the mask for the current long word: first the left
; side, then all bits. For the last long word the loop also applies D1. If the line is in one long
; word, D2 is 0, and the loop starts with the last one.
;
; In:    A1.L  address of the first long word in the bitmap
;        A2.L  address of the first long word in the mask
;        D1.L  mask for the right side
;        D2.W  long words from the first to the last. The condition codes tell if it is 0
;        D3.L  mask for the left side
;        D6.L  32 bits of the pattern
; Out:   the row in the bitmap
; Uses:  D0, D2, D3, A1, A2
; Apple: QuickDraw/QDUtil.a:1931-1943 (slMASK8)
; Map:   SLMASK8
;---------------------------------------------------------------------------------------------------
SLMASK8:
        BGT.S     NEXT8                         ; more long words follow
        BEQ.S     END8_DrawSlab                 ; the last one
        RTS
END9_DrawSlab:
        AND.L     D1,D3                         ; the last long word: the left and right side
NEXT9:
        AND.L     D6,D3                         ; the pattern through the masks
        AND.L     (A2)+,D3
        MOVE.L    D3,D0
        AND.L     D4,D0                         ; the color where the pattern is 1
        NOT.L     D3
        AND.L     (A1),D3                       ; destination where it is 0
        OR.L      D3,D0
        MOVE.L    D0,(A1)+
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2

;---------------------------------------------------------------------------------------------------
; SLMASK9                                                                                   $01DD9A
;
; Slab loop for patOr and notPatOr with a small pattern. Where the pattern is 1, the pixel becomes
; the foreground. Its body is at NEXT9.
;
; In:    as SLMASK8, and D4.L  foreground pixel, repeated
; Out:   the row in the bitmap
; Uses:  D0, D2, D3, A1, A2
; Map:   SLMASK9
;---------------------------------------------------------------------------------------------------
SLMASK9:
        BGT.S     NEXT9                         ; more long words follow
        BEQ.S     END9_DrawSlab                 ; the last one
        RTS
END10_DrawSlab:
        AND.L     D1,D3                         ; the last long word: the left and right side
NEXT10:
        AND.L     D6,D3                         ; the pattern through the masks
        AND.L     (A2)+,D3
        EOR.L     D3,(A1)+                      ; invert the destination where it is 1
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2

;---------------------------------------------------------------------------------------------------
; SLMASK10                                                                                  $01DDAC
;
; Slab loop for patXor and notPatXor with a small pattern. It inverts the bits where the pattern is
; 1. Its body is at NEXT10.
;
; In:    as SLMASK8
; Out:   the row in the bitmap
; Uses:  D2, D3, A1, A2
; Map:   SLMASK10
;---------------------------------------------------------------------------------------------------
SLMASK10:
        BGT.S     NEXT10                        ; more long words follow
        BEQ.S     END10_DrawSlab                ; the last one
        RTS
END11_DrawSlab:
        AND.L     D1,D3                         ; the last long word: the left and right side
NEXT11:
        AND.L     D6,D3                         ; the pattern through the masks
        AND.L     (A2)+,D3
        MOVE.L    D3,D0
        AND.L     D5,D0                         ; the background where the pattern is 1
        NOT.L     D3
        AND.L     (A1),D3                       ; destination where it is 0
        OR.L      D3,D0
        MOVE.L    D0,(A1)+
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2

;---------------------------------------------------------------------------------------------------
; SLMASK11                                                                                  $01DDC8
;
; Slab loop for patBic and notPatBic with a small pattern. Where the pattern is 1, the pixel becomes
; the background. Its body is at NEXT11.
;
; In:    as SLMASK8, and D5.L  background pixel, repeated
; Out:   the row in the bitmap
; Uses:  D0, D2, D3, A1, A2
; Map:   SLMASK11
;---------------------------------------------------------------------------------------------------
SLMASK11:
        BGT.S     NEXT11                        ; more long words follow
        BEQ.S     END11_DrawSlab                ; the last one
        RTS

;---------------------------------------------------------------------------------------------------
; SLXMASK8                                                                                  $01DDCE
;
; Slab loop for patCopy and notPatCopy with a large pattern. An offset goes through the row of the
; pattern and starts again at its end.
;
; In:    as SLMASK8, but D6 has no function, and
;        D0.W  byte offset of the first long word in the row
;        A6.L  frame of DrawLine or DrawArc, with qfExPat, qfPatVPos, qfPatHPos and qfPatHMask
; Out:   the row in the bitmap
; Uses:  D0, D2, D3, D6, A1-A3
; Apple: QuickDraw/QDUtil.a:2187-2213 (slXMASK8big). It adds the vertical offset as a long
; Map:   SLXMASK8
;---------------------------------------------------------------------------------------------------
SLXMASK8:
        MOVE.W    D7,-(SP)                      ; D7 = mask for the offset, in bytes
        MOVE.W    -qfPatHMask(A6),D7
        MOVE.W    D0,D6
        ADD.W     -qfPatHPos(A6),D6             ; the start of the row aligns to the bitmap
        AND.W     D7,D6                         ; D6 = the offset in the pattern row
        MOVEA.L   -qfExPat(A6),A3
        ADDA.W    -qfPatVPos(A6),A3             ; A3 = the row of the pattern. The offset has a sign: a fault from $8000 on
        TST.W     D2                            ; one long word only?
        BRA.S     SLXMASK8.XDO8
SLXMASK8.XEND8:
        AND.L     D1,D3                         ; the last long word: the left and right side
SLXMASK8.XNEXT8:
        MOVE.L    0(A3,D6.W),D0                 ; the pattern
        ADDQ.W    #4,D6
        AND.W     D7,D6                         ; after the end of the row comes its start
        AND.L     (A2)+,D3                      ; not where the mask is 0
        AND.L     D3,D0
        NOT.L     D3
        AND.L     (A1),D3                       ; destination where the mask is 0
        OR.L      D0,D3
        MOVE.L    D3,(A1)+
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2
SLXMASK8.XDO8:
        BGT.S     SLXMASK8.XNEXT8               ; are there more long words?
        BEQ.S     SLXMASK8.XEND8
        MOVE.W    (SP)+,D7
        RTS

;---------------------------------------------------------------------------------------------------
; SLXMASK9                                                                                  $01DE0A
;
; Slab loop for patOr and notPatOr with a large pattern. Where the pattern is 1, the pixel becomes
; the foreground.
;
; In:    as SLXMASK8, and D4.L  foreground pixel, repeated
; Out:   the row in the bitmap
; Uses:  D0, D2, D3, D6, A1-A3
; Map:   SLXMASK9
;---------------------------------------------------------------------------------------------------
SLXMASK9:
        MOVE.W    D7,-(SP)                      ; D7 = mask for the offset, in bytes
        MOVE.W    -qfPatHMask(A6),D7
        MOVE.W    D0,D6
        ADD.W     -qfPatHPos(A6),D6
        AND.W     D7,D6                         ; D6 = the offset in the pattern row
        MOVEA.L   -qfExPat(A6),A3
        ADDA.W    -qfPatVPos(A6),A3             ; A3 = the row of the pattern. The offset has a sign: a fault from $8000 on
        TST.W     D2                            ; one long word only?
        BRA.S     SLXMASK9.XDO9
SLXMASK9.XEND9:
        AND.L     D1,D3                         ; the last long word: the left and right side
SLXMASK9.XNEXT9:
        AND.L     0(A3,D6.W),D3                 ; the pattern through the edge mask
        ADDQ.W    #4,D6
        AND.W     D7,D6                         ; after the end of the row comes its start
        AND.L     (A2)+,D3                      ; and through the mask row
        MOVE.L    D3,D0
        AND.L     D4,D0                         ; the color where this is 1
        NOT.L     D3
        AND.L     (A1),D3                       ; destination where it is 0
        OR.L      D3,D0
        MOVE.L    D0,(A1)+
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2
SLXMASK9.XDO9:
        BGT.S     SLXMASK9.XNEXT9               ; are there more long words?
        BEQ.S     SLXMASK9.XEND9
        MOVE.W    (SP)+,D7
        RTS

;---------------------------------------------------------------------------------------------------
; SLXMASK10                                                                                 $01DE48
;
; Slab loop for patXor and notPatXor with a large pattern. It inverts the bits where the pattern is
; 1.
;
; In:    as SLXMASK8
; Out:   the row in the bitmap
; Uses:  D2, D3, D6, A1-A3
; Map:   SLXMASK10
;---------------------------------------------------------------------------------------------------
SLXMASK10:
        MOVE.W    D7,-(SP)                      ; D7 = mask for the offset, in bytes
        MOVE.W    -qfPatHMask(A6),D7
        MOVE.W    D0,D6
        ADD.W     -qfPatHPos(A6),D6
        AND.W     D7,D6                         ; D6 = the offset in the pattern row
        MOVEA.L   -qfExPat(A6),A3
        ADDA.W    -qfPatVPos(A6),A3             ; A3 = the row of the pattern. The offset has a sign: a fault from $8000 on
        TST.W     D2                            ; one long word only?
        BRA.S     SLXMASK10.XDO10
SLXMASK10.XEND10:
        AND.L     D1,D3                         ; the last long word: the left and right side
SLXMASK10.XNEXT10:
        AND.L     0(A3,D6.W),D3                 ; the pattern through the edge mask
        ADDQ.W    #4,D6
        AND.W     D7,D6                         ; after the end of the row comes its start
        AND.L     (A2)+,D3                      ; and through the mask row
        EOR.L     D3,(A1)+
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2
SLXMASK10.XDO10:
        BGT.S     SLXMASK10.XNEXT10             ; are there more long words?
        BEQ.S     SLXMASK10.XEND10
        MOVE.W    (SP)+,D7
        RTS

;---------------------------------------------------------------------------------------------------
; SLXMASK11                                                                                 $01DE7C
;
; Slab loop for patBic and notPatBic with a large pattern. Where the pattern is 1, the pixel becomes
; the background.
;
; In:    as SLXMASK8, and D5.L  background pixel, repeated
; Out:   the row in the bitmap
; Uses:  D0, D2, D3, D6, A1-A3
; Map:   SLXMASK11
;---------------------------------------------------------------------------------------------------
SLXMASK11:
        MOVE.W    D7,-(SP)                      ; D7 = mask for the offset, in bytes
        MOVE.W    -qfPatHMask(A6),D7
        MOVE.W    D0,D6
        ADD.W     -qfPatHPos(A6),D6
        AND.W     D7,D6                         ; D6 = the offset in the pattern row
        MOVEA.L   -qfExPat(A6),A3
        ADDA.W    -qfPatVPos(A6),A3             ; A3 = the row of the pattern. The offset has a sign: a fault from $8000 on
        TST.W     D2                            ; one long word only?
        BRA.S     SLXMASK11.XDO11
SLXMASK11.XEND11:
        AND.L     D1,D3                         ; the last long word: the left and right side
SLXMASK11.XNEXT11:
        AND.L     0(A3,D6.W),D3                 ; the pattern through the edge mask
        ADDQ.W    #4,D6
        AND.W     D7,D6                         ; after the end of the row comes its start
        AND.L     (A2)+,D3                      ; and through the mask row
        MOVE.L    D3,D0
        AND.L     D5,D0                         ; the background where this is 1
        NOT.L     D3
        AND.L     (A1),D3                       ; destination where it is 0
        OR.L      D3,D0
        MOVE.L    D0,(A1)+
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2
SLXMASK11.XDO11:
        BGT.S     SLXMASK11.XNEXT11             ; are there more long words?
        BEQ.S     SLXMASK11.XEND11
        MOVE.W    (SP)+,D7
        RTS

;---------------------------------------------------------------------------------------------------
; SLADDOVER                                                                                 $01DEBA
;
; Slab loop for addOver. The new pixel has the sum of the colors of the pattern and the destination.
; A sum above 65535 loses its carry.
;
; The slab loops for the arithmetic modes go pixel by pixel. arithSetup prepares their
; registers. The step to the next pattern pixel is at the start of the loop, thus D6 begins one
; pixel before the first one. D4 goes from 0 up through the full line. BFEXTU uses an offset in a
; data register modulo 32, thus the edge mask in D3 fits for each long word.
;
; The calculation is that of RADDOVER: the high bits of the 3 sums are an index into the inverse
; color table.
;
; In:    as SLMASK8, but D6 has no function, and
;        A0.L  address of the row in a small pattern
;        D0.W  for a large pattern the byte offset of the first long word in the row
;        A6.L  frame of DrawLine or DrawArc
; Out:   the row in the bitmap
; Uses:  D0, D2-D6, A0, A3
; Apple: QuickDraw/QDUtil.a:2507-2556
; Doc:   Inside Macintosh V, Arithmetic Drawing Modes, page V-59
; Map:   SLADDOVER
;---------------------------------------------------------------------------------------------------
SLADDOVER:
        MOVEM.L   D7/A4-A5,-(SP)
        BSR.S     arithSetup                    ; it changes A0, A3 and D4 to D7
        TST.W     D2
        BRA.S     SLADDOVER.loopEnd
SLADDOVER.loopRight:
        AND.L     D1,D3                         ; the last long word: the left and right side
SLADDOVER.loopTop:
        ADD.L     D7,D6                         ; the next pattern pixel
        AND.W     -qfPatHMask(A6),D6
        BFEXTU    D3{D4:D7},D0
        BEQ.S     SLADDOVER.skip                ; not in the line
        BFEXTU    (A2){D4:D7},D0
        BEQ.S     SLADDOVER.skip                ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A0,D0.W*8),A4               ; A4 = color of the pattern pixel
        BFEXTU    (A1){D4:D7},D0
        LEA       0(A0,D0.W*8),A5               ; A5 = color of the destination pixel
        MOVE.W    (A4)+,D0
        ADD.W     (A5)+,D0
        ASL.L     D5,D0
        MOVE.W    (A4)+,D0
        ADD.W     (A5)+,D0
        ASL.L     D5,D0
        MOVE.W    (A4)+,D0
        ADD.W     (A5)+,D0
        ASL.L     D5,D0
        SWAP      D0
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table
        BFINS     D0,(A1){D4:D7}
SLADDOVER.skip:
        ADD.L     D7,D4                         ; the next pixel
        MOVE.W    D4,D0
        ANDI.W    #$1F,D0
        BNE.S     SLADDOVER.loopTop             ; not at the end of the long word
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2
SLADDOVER.loopEnd:
        BGT.S     SLADDOVER.loopTop             ; more long words
        BEQ.S     SLADDOVER.loopRight           ; the last one
        MOVEM.L   (SP)+,D7/A4-A5
        RTS

;---------------------------------------------------------------------------------------------------
; arithSetup                                                                                $01DF20
;
; Prepares the registers for a slab loop of an arithmetic mode or a highlight.
;
; The calculation for a large pattern has a fault. D0 and qfPatHPos are offsets in bytes. The code
; multiplies them by the bits of a pixel, and not by 8. This is correct only for 8 bits. With 2 or 4
; bits the pattern starts at a wrong column. Apple's later version calculates in bits.
;
; In:    A0.L  address of the row in a small pattern
;        D0.W  for a large pattern the byte offset of the first long word in the row
;        A6.L  frame of DrawLine or DrawArc
; Out:   A0.L  address of the red word of color 0
;        A3.L  address of the row of the pattern
;        D4.L  0: bit offset of the first pixel in the mask and in the bitmap
;        D5.W  qfInvSize
;        D6.L  bit offset of the first pattern pixel, minus one pixel
;        D7.L  bits in a pixel
; Uses:  D4-D7, A0, A3
; Name:  Apple, QDUtil.a:2572
; Apple: QuickDraw/QDUtil.a:2561-2590
;---------------------------------------------------------------------------------------------------
arithSetup:
        MOVEQ     #0,D4
        MOVE.W    -qfInvSize(A6),D5
        MOVEQ     #0,D6
        MOVEQ     #0,D7
        MOVE.W    pixelSize-qfDstPix(A6),D7
        MOVEA.L   A0,A3                         ; the row of a small pattern
        CMPI.W    #4,-qfPatRow(A6)              ; bytes in a pattern row
        BLE.S     arithSetup.skipBig            ; a small pattern
        MOVE.W    D0,D6
        ADD.W     -qfPatHPos(A6),D6
        MULU.W    D7,D6                         ; the fault: 8 is correct
        MOVEA.L   -qfExPat(A6),A3
        ADDA.W    -qfPatVPos(A6),A3             ; the row of the large pattern. The offset has a sign: a fault from $8000 on
arithSetup.skipBig:
        SUB.L     D7,D6                         ; the loop starts with a step
        MOVEA.L   -qfColorTable(A6),A0          ; for the colors
        RTS

;---------------------------------------------------------------------------------------------------
; SLADDPIN                                                                                  $01DF50
;
; Slab loop for addPin. It adds the colors as SLADDOVER does, but no part of the sum becomes larger
; than the limit in qfWeight.
;
; In:    as SLADDOVER
; Out:   the row in the bitmap
; Uses:  D0, D2-D6, A0, A3
; Apple: QuickDraw/QDUtil.a:2601-2661
; Map:   SLADDPIN
;---------------------------------------------------------------------------------------------------
SLADDPIN:
        MOVEM.L   D7/A4-A5,-(SP)
        BSR.S     arithSetup                    ; it changes A0, A3 and D4 to D7
        TST.W     D2
        BRA.S     SLADDPIN.loopEnd
SLADDPIN.loopRight:
        AND.L     D1,D3                         ; the last long word: the left and right side
SLADDPIN.loopTop:
        ADD.L     D7,D6                         ; the next pattern pixel
        AND.W     -qfPatHMask(A6),D6
        BFEXTU    D3{D4:D7},D0
        BEQ.S     SLADDPIN.skip                 ; not in the line
        BFEXTU    (A2){D4:D7},D0
        BEQ.S     SLADDPIN.skip                 ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A0,D0.W*8),A4               ; A4 = color of the pattern pixel
        BFEXTU    (A1){D4:D7},D0
        LEA       0(A0,D0.W*8),A5               ; A5 = color of the destination pixel
        MOVE.W    (A4)+,D0                      ; red
        ADD.W     (A5)+,D0
        BCS.S     SLADDPIN.tooBigRed            ; more than 65535
        CMP.W     4-qfWeight(A6),D0
        BLS.S     SLADDPIN.notTooBigRed         ; not more than the limit
SLADDPIN.tooBigRed:
        MOVE.W    4-qfWeight(A6),D0
SLADDPIN.notTooBigRed:
        ASL.L     D5,D0                         ; the high bits go into the index
        MOVE.W    (A4)+,D0                      ; green
        ADD.W     (A5)+,D0
        BCS.S     SLADDPIN.tooBigGreen
        CMP.W     2-qfWeight(A6),D0
        BLS.S     SLADDPIN.notTooBigGreen
SLADDPIN.tooBigGreen:
        MOVE.W    2-qfWeight(A6),D0
SLADDPIN.notTooBigGreen:
        ASL.L     D5,D0
        MOVE.W    (A4)+,D0                      ; blue
        ADD.W     (A5)+,D0
        BCS.S     SLADDPIN.tooBigBlue
        CMP.W     -qfWeight(A6),D0
        BLS.S     SLADDPIN.notTooBigBlue
SLADDPIN.tooBigBlue:
        MOVE.W    -qfWeight(A6),D0
SLADDPIN.notTooBigBlue:
        ASL.L     D5,D0
        SWAP      D0
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table
        BFINS     D0,(A1){D4:D7}
SLADDPIN.skip:
        ADD.L     D7,D4                         ; the next pixel
        MOVE.W    D4,D0
        ANDI.W    #$1F,D0
        BNE.S     SLADDPIN.loopTop              ; not at the end of the long word
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2
SLADDPIN.loopEnd:
        BGT.S     SLADDPIN.loopTop              ; more long words
        BEQ.S     SLADDPIN.loopRight            ; the last one
        MOVEM.L   (SP)+,D7/A4-A5
        RTS

;---------------------------------------------------------------------------------------------------
; SLSUBOVER                                                                                 $01DFDA
;
; Slab loop for subOver. The new pixel has the color of the destination minus that of the pattern. A
; result below 0 wraps to the high end.
;
; In:    as SLADDOVER
; Out:   the row in the bitmap
; Uses:  D0, D2-D6, A0, A3
; Apple: QuickDraw/QDUtil.a:2673-2715
; Map:   SLSUBOVER
;---------------------------------------------------------------------------------------------------
SLSUBOVER:
        MOVEM.L   D7/A4-A5,-(SP)
        BSR.W     arithSetup                    ; it changes A0, A3 and D4 to D7
        TST.W     D2
        BRA.S     SLSUBOVER.loopEnd
SLSUBOVER.loopRight:
        AND.L     D1,D3                         ; the last long word: the left and right side
SLSUBOVER.loopTop:
        ADD.L     D7,D6                         ; the next pattern pixel
        AND.W     -qfPatHMask(A6),D6
        BFEXTU    D3{D4:D7},D0
        BEQ.S     SLSUBOVER.skip                ; not in the line
        BFEXTU    (A2){D4:D7},D0
        BEQ.S     SLSUBOVER.skip                ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A0,D0.W*8),A4               ; A4 = color of the pattern pixel
        BFEXTU    (A1){D4:D7},D0
        LEA       0(A0,D0.W*8),A5               ; A5 = color of the destination pixel
        MOVE.W    (A5)+,D0                      ; red
        SUB.W     (A4)+,D0
        ASL.L     D5,D0
        MOVE.W    (A5)+,D0                      ; green
        SUB.W     (A4)+,D0
        ASL.L     D5,D0
        MOVE.W    (A5)+,D0                      ; blue
        SUB.W     (A4)+,D0
        ASL.L     D5,D0
        SWAP      D0
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table
        BFINS     D0,(A1){D4:D7}
SLSUBOVER.skip:
        ADD.L     D7,D4                         ; the next pixel
        MOVE.W    D4,D0
        ANDI.W    #$1F,D0
        BNE.S     SLSUBOVER.loopTop             ; not at the end of the long word
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2
SLSUBOVER.loopEnd:
        BGT.S     SLSUBOVER.loopTop             ; more long words
        BEQ.S     SLSUBOVER.loopRight           ; the last one
        MOVEM.L   (SP)+,D7/A4-A5
        RTS

;---------------------------------------------------------------------------------------------------
; SLSUBPIN                                                                                  $01E042
;
; Slab loop for subPin. It subtracts the color of the pattern from that of the destination, but no
; part of the result becomes smaller than the limit in qfWeight.
;
; In:    as SLADDOVER
; Out:   the row in the bitmap
; Uses:  D0, D2-D6, A0, A3
; Apple: QuickDraw/QDUtil.a:2727-2787
; Map:   SLSUBPIN
;---------------------------------------------------------------------------------------------------
SLSUBPIN:
        MOVEM.L   D7/A4-A5,-(SP)
        BSR.W     arithSetup                    ; it changes A0, A3 and D4 to D7
        TST.W     D2
        BRA.S     SLSUBPIN.loopEnd
SLSUBPIN.loopRight:
        AND.L     D1,D3                         ; the last long word: the left and right side
SLSUBPIN.loopTop:
        ADD.L     D7,D6                         ; the next pattern pixel
        AND.W     -qfPatHMask(A6),D6
        BFEXTU    D3{D4:D7},D0
        BEQ.S     SLSUBPIN.skip                 ; not in the line
        BFEXTU    (A2){D4:D7},D0
        BEQ.S     SLSUBPIN.skip                 ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A0,D0.W*8),A4               ; A4 = color of the pattern pixel
        BFEXTU    (A1){D4:D7},D0
        LEA       0(A0,D0.W*8),A5               ; A5 = color of the destination pixel
        MOVE.W    (A5)+,D0                      ; red
        SUB.W     (A4)+,D0
        BCS.S     SLSUBPIN.tooBigRed            ; less than 0
        CMP.W     4-qfWeight(A6),D0
        BCC.S     SLSUBPIN.notTooBigRed         ; not less than the limit
SLSUBPIN.tooBigRed:
        MOVE.W    4-qfWeight(A6),D0
SLSUBPIN.notTooBigRed:
        ASL.L     D5,D0                         ; the high bits go into the index
        MOVE.W    (A5)+,D0                      ; green
        SUB.W     (A4)+,D0
        BCS.S     SLSUBPIN.tooBigGreen
        CMP.W     2-qfWeight(A6),D0
        BCC.S     SLSUBPIN.notTooBigGreen
SLSUBPIN.tooBigGreen:
        MOVE.W    2-qfWeight(A6),D0
SLSUBPIN.notTooBigGreen:
        ASL.L     D5,D0
        MOVE.W    (A5)+,D0                      ; blue
        SUB.W     (A4)+,D0
        BCS.S     SLSUBPIN.tooBigBlue
        CMP.W     -qfWeight(A6),D0
        BCC.S     SLSUBPIN.notTooBigBlue
SLSUBPIN.tooBigBlue:
        MOVE.W    -qfWeight(A6),D0
SLSUBPIN.notTooBigBlue:
        ASL.L     D5,D0
        SWAP      D0
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table
        BFINS     D0,(A1){D4:D7}
SLSUBPIN.skip:
        ADD.L     D7,D4                         ; the next pixel
        MOVE.W    D4,D0
        ANDI.W    #$1F,D0
        BNE.S     SLSUBPIN.loopTop              ; not at the end of the long word
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2
SLSUBPIN.loopEnd:
        BGT.S     SLSUBPIN.loopTop              ; more long words
        BEQ.S     SLSUBPIN.loopRight            ; the last one
        MOVEM.L   (SP)+,D7/A4-A5
        RTS

;---------------------------------------------------------------------------------------------------
; SLMAX                                                                                     $01E0CE
;
; Slab loop for adMax. Each of red, green and blue becomes the larger of the 2 values in pattern and
; destination.
;
; In:    as SLADDOVER
; Out:   the row in the bitmap
; Uses:  D0, D2-D6, A0, A3
; Apple: QuickDraw/QDUtil.a:2796-2849
; Map:   SLMAX
;---------------------------------------------------------------------------------------------------
SLMAX:
        MOVEM.L   D7/A4-A5,-(SP)
        BSR.W     arithSetup                    ; it changes A0, A3 and D4 to D7
        TST.W     D2
        BRA.S     SLMAX.loopEnd
SLMAX.loopRight:
        AND.L     D1,D3                         ; the last long word: the left and right side
SLMAX.loopTop:
        ADD.L     D7,D6                         ; the next pattern pixel
        AND.W     -qfPatHMask(A6),D6
        BFEXTU    D3{D4:D7},D0
        BEQ.S     SLMAX.skip                    ; not in the line
        BFEXTU    (A2){D4:D7},D0
        BEQ.S     SLMAX.skip                    ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A0,D0.W*8),A4               ; A4 = color of the pattern pixel
        BFEXTU    (A1){D4:D7},D0
        LEA       0(A0,D0.W*8),A5               ; A5 = color of the destination pixel
        MOVE.W    (A4)+,D0                      ; red
        CMP.W     (A5),D0
        BCC.S     SLMAX.gotTheMaxRed
        MOVE.W    (A5),D0
SLMAX.gotTheMaxRed:
        ADDQ.W    #2,A5                         ; red is complete, next: green
        ASL.L     D5,D0
        MOVE.W    (A4)+,D0
        CMP.W     (A5),D0
        BCC.S     SLMAX.gotTheMaxBlue
        MOVE.W    (A5),D0
SLMAX.gotTheMaxBlue:
        ADDQ.W    #2,A5                         ; green is complete, next: blue
        ASL.L     D5,D0
        MOVE.W    (A4)+,D0
        CMP.W     (A5),D0
        BCC.S     SLMAX.gotTheMaxGreen
        MOVE.W    (A5),D0
SLMAX.gotTheMaxGreen:
        ASL.L     D5,D0                         ; the 3 parts are complete
        SWAP      D0
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table
        BFINS     D0,(A1){D4:D7}
SLMAX.skip:
        ADD.L     D7,D4                         ; the next pixel
        MOVE.W    D4,D0
        ANDI.W    #$1F,D0
        BNE.S     SLMAX.loopTop                 ; not at the end of the long word
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2
SLMAX.loopEnd:
        BGT.S     SLMAX.loopTop                 ; more long words
        BEQ.S     SLMAX.loopRight               ; the last one
        MOVEM.L   (SP)+,D7/A4-A5
        RTS

;---------------------------------------------------------------------------------------------------
; SLMIN                                                                                     $01E146
;
; Slab loop for adMin. Each of red, green and blue becomes the smaller of the 2 values in pattern
; and destination.
;
; In:    as SLADDOVER
; Out:   the row in the bitmap
; Uses:  D0, D2-D6, A0, A3
; Apple: QuickDraw/QDUtil.a:2858-2911
; Map:   SLMIN
;---------------------------------------------------------------------------------------------------
SLMIN:
        MOVEM.L   D7/A4-A5,-(SP)
        BSR.W     arithSetup                    ; it changes A0, A3 and D4 to D7
        TST.W     D2
        BRA.S     SLMIN.loopEnd
SLMIN.loopRight:
        AND.L     D1,D3                         ; the last long word: the left and right side
SLMIN.loopTop:
        ADD.L     D7,D6                         ; the next pattern pixel
        AND.W     -qfPatHMask(A6),D6
        BFEXTU    D3{D4:D7},D0
        BEQ.S     SLMIN.skip                    ; not in the line
        BFEXTU    (A2){D4:D7},D0
        BEQ.S     SLMIN.skip                    ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A0,D0.W*8),A4               ; A4 = color of the pattern pixel
        BFEXTU    (A1){D4:D7},D0
        LEA       0(A0,D0.W*8),A5               ; A5 = color of the destination pixel
        MOVE.W    (A4)+,D0                      ; red
        CMP.W     (A5),D0
        BLS.S     SLMIN.gotTheMinRed
        MOVE.W    (A5),D0
SLMIN.gotTheMinRed:
        ADDQ.W    #2,A5                         ; red is complete, next: green
        ASL.L     D5,D0
        MOVE.W    (A4)+,D0
        CMP.W     (A5),D0
        BLS.S     SLMIN.gotTheMinBlue
        MOVE.W    (A5),D0
SLMIN.gotTheMinBlue:
        ADDQ.W    #2,A5                         ; green is complete, next: blue
        ASL.L     D5,D0
        MOVE.W    (A4)+,D0
        CMP.W     (A5),D0
        BLS.S     SLMIN.gotTheMinGreen
        MOVE.W    (A5),D0
SLMIN.gotTheMinGreen:
        ASL.L     D5,D0                         ; the 3 parts are complete
        SWAP      D0
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table
        BFINS     D0,(A1){D4:D7}
SLMIN.skip:
        ADD.L     D7,D4                         ; the next pixel
        MOVE.W    D4,D0
        ANDI.W    #$1F,D0
        BNE.S     SLMIN.loopTop                 ; not at the end of the long word
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2
SLMIN.loopEnd:
        BGT.S     SLMIN.loopTop                 ; more long words
        BEQ.S     SLMIN.loopRight               ; the last one
        MOVEM.L   (SP)+,D7/A4-A5
        RTS

;---------------------------------------------------------------------------------------------------
; SLAVG                                                                                     $01E1BE
;
; Slab loop for blend. Each of red, green and blue becomes the weighted sum that RAVG describes.
;
; There is no register for the right mask, thus it is on the stack. The loop applies it one time,
; for the last long word, and removes it then. The index is a word on the stack during the
; calculation.
;
; In:    as SLADDOVER
; Out:   the row in the bitmap
; Uses:  D0-D6, A0, A3
; Apple: QuickDraw/QDUtil.a:2920-2988
; Map:   SLAVG
;---------------------------------------------------------------------------------------------------
SLAVG:
        MOVEM.L   D7/A4-A5,-(SP)
        MOVE.L    D1,-(SP)                      ; the right mask
        BSR.W     arithSetup                    ; it changes A0, A3 and D4 to D7
        TST.W     D2
        BRA.W     SLAVG.loopEnd
SLAVG.loopRight:
        AND.L     (SP)+,D3                      ; the last long word: the left and right side
SLAVG.loopTop:
        ADD.L     D7,D6                         ; the next pattern pixel
        AND.W     -qfPatHMask(A6),D6
        BFEXTU    D3{D4:D7},D0
        BEQ.S     SLAVG.skip                    ; not in the line
        BFEXTU    (A2){D4:D7},D0
        BEQ.S     SLAVG.skip                    ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A0,D0.W*8),A4               ; A4 = color of the pattern pixel
        BFEXTU    (A1){D4:D7},D0
        LEA       0(A0,D0.W*8),A5               ; A5 = color of the destination pixel
        MOVE.W    (A4)+,D0                      ; red: pattern * weight
        MULU.W    4-qfWeight(A6),D0
        MOVE.W    (A5)+,D1                      ; plus destination * (65536 - weight)
        MULU.W    4-qfNotWeight(A6),D1
        ADD.L     D1,D0
        CLR.W     D0                            ; divided by 65536
        SWAP      D0
        ASL.L     D5,D0                         ; the high qfInvSize bits
        SWAP      D0
        ASL.W     D5,D0                         ; red goes to the top of the index
        ASL.W     D5,D0
        MOVE.W    D0,-(SP)                      ; the index
        MOVE.W    (A4)+,D0                      ; green
        MULU.W    2-qfWeight(A6),D0
        MOVE.W    (A5)+,D1
        MULU.W    2-qfNotWeight(A6),D1
        ADD.L     D1,D0
        CLR.W     D0
        SWAP      D0
        ASL.L     D5,D0
        SWAP      D0
        ASL.W     D5,D0                         ; to the center of the index
        OR.W      D0,(SP)
        MOVE.W    (A4)+,D0                      ; blue, at the bottom
        MULU.W    -qfWeight(A6),D0
        MOVE.W    (A5)+,D1
        MULU.W    -qfNotWeight(A6),D1
        ADD.L     D1,D0
        CLR.W     D0
        SWAP      D0
        ASL.L     D5,D0
        SWAP      D0
        OR.W      (SP)+,D0                      ; the index
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table
        BFINS     D0,(A1){D4:D7}
SLAVG.skip:
        ADD.L     D7,D4                         ; the next pixel
        MOVE.W    D4,D0
        ANDI.W    #$1F,D0
        BNE.W     SLAVG.loopTop                 ; not at the end of the long word
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2
SLAVG.loopEnd:
        BGT.W     SLAVG.loopTop                 ; more long words
        BEQ.W     SLAVG.loopRight               ; the last one
        MOVEM.L   (SP)+,D7/A4-A5
        RTS

;---------------------------------------------------------------------------------------------------
; SLHILITE                                                                                  $01E26A
;
; Slab loop that highlights through the pattern. Where the pattern pixel is not 0, it exchanges the
; background and the highlight color. All other colors stay.
;
; In:    as SLADDOVER
; Out:   the row in the bitmap
; Uses:  D0, D2-D6, A0, A3
; Apple: QuickDraw/QDUtil.a:2993-3047. Later: it compares the pattern with the background and not
;        with 0
; Doc:   Inside Macintosh V, The Hilite Mode, page V-61
; Map:   SLHILITE
;---------------------------------------------------------------------------------------------------
SLHILITE:
        MOVEM.L   D7/A4-A5,-(SP)
        BSR.W     arithSetup                    ; it changes A0, A3 and D4 to D7
        BFEXTU    -qfTransColor(A6){0:D7},D5    ; D5 = one background pixel
        BFEXTU    -qfHilitColor(A6){0:D7},D0
        MOVEA.L   D0,A0                         ; A0 = one highlight pixel
        TST.W     D2
        BRA.S     SLHILITE.loopEnd
SLHILITE.loopRight:
        AND.L     D1,D3                         ; the last long word: the left and right side
SLHILITE.loopTop:
        ADD.L     D7,D6                         ; the next pattern pixel
        AND.W     -qfPatHMask(A6),D6
        BFEXTU    D3{D4:D7},D0
        BEQ.S     SLHILITE.skip                 ; not in the line
        BFEXTU    (A2){D4:D7},D0
        BEQ.S     SLHILITE.skip                 ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        BEQ.S     SLHILITE.skip                 ; the pattern is 0: keep this pixel
        BFEXTU    (A1){D4:D7},D0                ; the destination
        CMP.L     D5,D0
        BNE.S     SLHILITE.tryNew               ; not the background
        MOVE.L    A0,D0                         ; background becomes highlight
        BFINS     D0,(A1){D4:D7}
        BRA.S     SLHILITE.skip
SLHILITE.tryNew:
        CMP.L     A0,D0                         ; not the background: is it the highlight color?
        BNE.S     SLHILITE.skip                 ; another color: it stays
        BFINS     D5,(A1){D4:D7}                ; highlight becomes background
SLHILITE.skip:
        ADD.L     D7,D4                         ; the next pixel
        MOVE.W    D4,D0
        ANDI.W    #$1F,D0
        BNE.S     SLHILITE.loopTop              ; not at the end of the long word
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2
SLHILITE.loopEnd:
        BGT.S     SLHILITE.loopTop              ; more long words
        BEQ.S     SLHILITE.loopRight            ; the last one
        MOVEM.L   (SP)+,D7/A4-A5
        RTS

;---------------------------------------------------------------------------------------------------
; SLTRANSPARENT                                                                             $01E2CE
;
; Slab loop for transparent. It copies each pattern pixel that is not of the background color.
;
; This loop compares with the background of the port (qfTransColor). RTRANSPARENT compares with
; qfBColor, which is 0 for text in a color font and for a PixPat with colors. It also has no test
; for 32 bits of background, thus
; the faults of RTRANSPARENT are not here.
;
; In:    as SLADDOVER
; Out:   the row in the bitmap
; Uses:  D0, D2-D6, A0, A3
; Apple: QuickDraw/QDUtil.a:3052-3091
; Map:   SLTRANSPARENT
;---------------------------------------------------------------------------------------------------
SLTRANSPARENT:
        MOVEM.L   D7/A4-A5,-(SP)
        BSR.W     arithSetup                    ; it changes A0, A3 and D4 to D7
        BFEXTU    -qfTransColor(A6){0:D7},D5    ; D5 = one background pixel
        TST.W     D2
        BRA.S     SLTRANSPARENT.loopEnd
SLTRANSPARENT.loopRight:
        AND.L     D1,D3                         ; the last long word: the left and right side
SLTRANSPARENT.loopTop:
        ADD.L     D7,D6                         ; the next pattern pixel
        AND.W     -qfPatHMask(A6),D6
        BFEXTU    D3{D4:D7},D0
        BEQ.S     SLTRANSPARENT.skip            ; not in the line
        BFEXTU    (A2){D4:D7},D0
        BEQ.S     SLTRANSPARENT.skip            ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        CMP.W     D5,D0
        BEQ.S     SLTRANSPARENT.skip            ; background: keep the destination
        BFINS     D0,(A1){D4:D7}
SLTRANSPARENT.skip:
        ADD.L     D7,D4                         ; the next pixel
        MOVE.W    D4,D0
        ANDI.W    #$1F,D0
        BNE.S     SLTRANSPARENT.loopTop         ; not at the end of the long word
        MOVEQ     #-1,D3                        ; the next long word has no left side
        SUBQ.W    #1,D2
SLTRANSPARENT.loopEnd:
        BGT.S     SLTRANSPARENT.loopTop         ; more long words
        BEQ.S     SLTRANSPARENT.loopRight       ; the last one
        MOVEM.L   (SP)+,D7/A4-A5
        RTS

;---------------------------------------------------------------------------------------------------
; SlabMode                                                                                  $01E318
;
; Gives the slab loop for a mode. The address comes from the trap table, thus a patch can replace
; one loop.
;
; The entries start at trap $AB80: 4 loops for a small pattern, 4 for a large one, 8 for the
; arithmetic modes in the sequence of their numbers, and the highlight loop.
;
; For an arithmetic mode or a highlight, the routine also changes qfPatHMask to bits, because these
; loops use bit offsets.
;
; In:    D2.W  the mode
;        A6.L  frame of DrawLine or DrawArc, with qfPatRow and qfDstPix
; Out:   A4.L  the address of the loop
;        qfPatHMask  for an arithmetic mode or a highlight
; Uses:  D2, A4
; Apple: QuickDraw/QDUtil.a:4366-4450
; Map:   SLABMODE
;---------------------------------------------------------------------------------------------------
SlabMode:
        ANDI.W    #$37,D2                       ; removes the pattern bit
        BCLR      #5,D2
        BEQ.S     SlabMode.clrInvBit            ; an old mode
        BCLR      #4,D2
        BEQ.S     SlabMode.skipHilite           ; an arithmetic mode: D2 = 0 to 7
        MOVEQ     #8,D2                         ; highlight: the entry after the 8 arithmetic ones
SlabMode.skipHilite:
        ADDQ.W    #8,D2                         ; after the 8 loops for the old modes
        MOVE.W    #$1F,-qfPatHMask(A6)          ; a small pattern: offsets from 0 to 31 bits
        CMPI.W    #4,-qfPatRow(A6)              ; bytes in a pattern row
        BLE.S     SlabMode.goTable              ; a small pattern
        MOVEM.L   D2-D3,-(SP)
        MOVE.W    pixelSize-qfDstPix(A6),D3
        SUBQ.W    #1,D3
        NOT.W     D3                            ; -8 for 8 bits: the offset stays at the start of a pixel
        MOVE.W    -qfPatRow(A6),D2
        ASL.W     #3,D2                         ; bits in a pattern row
        SUBQ.W    #1,D2
        AND.W     D3,D2
        MOVE.W    D2,-qfPatHMask(A6)
        MOVEM.L   (SP)+,D2-D3
        BRA.S     SlabMode.goTable
SlabMode.clrInvBit:
        ANDI.W    #3,D2                         ; 0 = copy, 1 = OR, 2 = XOR, 3 = BIC. The other bits have no function here
        CMPI.W    #4,-qfPatRow(A6)
        BLE.S     SlabMode.goTable              ; a small pattern
        ADDQ.W    #4,D2                         ; the 4 loops for a large pattern
SlabMode.goTable:
        LEA       $1C00,A4                      ; trap $AB80: SLMASK8, the first of 17 loops in the trap table
        MOVEA.L   0(A4,D2.W*4),A4
        RTS

;---------------------------------------------------------------------------------------------------
; FAST8                                                                                     $01E372
;
; Fast slab loop that writes the foreground color. It is for a black pattern and a rectangle, thus
; it does not read the pattern or the mask row. FastSlabMode gives its address.
;
; In:    A1.L  address of the first long word in the bitmap
;        D1.L  mask for the right side
;        D2.W  long words from the first to the last. The condition codes tell if it is 0
;        D3.L  mask for the left side
;        D4.L  foreground pixel, repeated
; Out:   the row in the bitmap
; Uses:  D0-D3, A1
; Name:  Apple, QuickDraw/QDUtil.a:4533
; Apple: QuickDraw/QDUtil.a:4533-4552
;---------------------------------------------------------------------------------------------------
FAST8:
        BEQ.S     FAST8.MERGE8                  ; the line is in one long word
        MOVE.L    D3,D0
        NOT.L     D0
        AND.L     (A1),D0                       ; destination to the left of the line
        AND.L     D4,D3                         ; the color in the line
        OR.L      D3,D0
        MOVE.L    D0,(A1)+
        SUBQ.W    #2,D2                         ; full long words minus 1, for DBF
        BLT.S     FAST8.LAST8                   ; none
FAST8.LOOP8:
        MOVE.L    D4,(A1)+                      ; one full long word
        DBF       D2,FAST8.LOOP8
        BRA.S     FAST8.LAST8
FAST8.MERGE8:
        AND.L     D3,D1                         ; the left and right side
FAST8.LAST8:
        MOVE.L    D1,D0                         ; the last long word, with its mask
        AND.L     D4,D0                         ; the color in the line
        NOT.L     D1
        AND.L     (A1),D1                       ; destination to the right of it
        OR.L      D1,D0
        MOVE.L    D0,(A1)+
        RTS

;---------------------------------------------------------------------------------------------------
; FAST10                                                                                    $01E39C
;
; Fast slab loop that inverts all bits of the line. It is for a black pattern and a rectangle.
;
; In:    as FAST8, without D4
; Out:   the row in the bitmap
; Uses:  D1, D2, A1
; Name:  Apple, QuickDraw/QDUtil.a:4560
; Apple: QuickDraw/QDUtil.a:4560
;---------------------------------------------------------------------------------------------------
FAST10:
        BEQ.S     FAST10.MERGE10                ; the line is in one long word
        EOR.L     D3,(A1)+                      ; the first long word
        SUBQ.W    #2,D2                         ; full long words minus 1, for DBF
        BLT.S     FAST10.LAST10                 ; none
FAST10.LOOP10:
        NOT.L     (A1)+
        DBF       D2,FAST10.LOOP10
        BRA.S     FAST10.LAST10
FAST10.MERGE10:
        AND.L     D3,D1                         ; the left and right side
FAST10.LAST10:
        EOR.L     D1,(A1)+
        RTS

;---------------------------------------------------------------------------------------------------
; FAST11                                                                                    $01E3B2
;
; Fast slab loop that writes the background color. It is for a black pattern and a rectangle. The
; code is that of FAST8 with D5 in place of D4.
;
; In:    as FAST8, but D5.L in place of D4: background pixel, repeated
; Out:   the row in the bitmap
; Uses:  D0-D3, A1
; Name:  Apple, QuickDraw/QDUtil.a:4531
;---------------------------------------------------------------------------------------------------
FAST11:
        BEQ.S     FAST11.MERGE11                ; the line is in one long word
        MOVE.L    D3,D0
        NOT.L     D0
        AND.L     (A1),D0                       ; destination to the left of the line
        AND.L     D5,D3                         ; the background in the line
        OR.L      D3,D0
        MOVE.L    D0,(A1)+
        SUBQ.W    #2,D2                         ; full long words minus 1, for DBF
        BLT.S     FAST11.LAST11                 ; none
FAST11.LOOP11:
        MOVE.L    D5,(A1)+                      ; one full long word
        DBF       D2,FAST11.LOOP11
        BRA.S     FAST11.LAST11
FAST11.MERGE11:
        AND.L     D3,D1                         ; the left and right side
FAST11.LAST11:
        MOVE.L    D1,D0                         ; the last long word, with its mask
        AND.L     D5,D0                         ; the background in the line
        NOT.L     D1
        AND.L     (A1),D1                       ; destination to the right of it
        OR.L      D1,D0
        MOVE.L    D0,(A1)+
        RTS

;---------------------------------------------------------------------------------------------------
; FastSlabMode                                                                              $01E3DC
;
; Gives the fast loop of DrawSlab for a black pattern and a rectangular clip area. The caller gives
; a number, not a QuickDraw mode.
;
; In:    D2.W  0 = black, 1 = XOR, 2 = white
; Out:   A4.L  the address of the loop
; Uses:  D2, A4
; Apple: QuickDraw/Classic/Util.m.a:864-881
;---------------------------------------------------------------------------------------------------
FastSlabMode:
        ANDI.W    #3,D2
        LEA       FastSlabMode.FASTTAB(PC),A4
        MOVE.B    0(A4,D2.W),D2                 ; the distance from the loop to the table
        SUBA.W    D2,A4
        RTS
        ; The distances back to the 3 loops.
FastSlabMode.FASTTAB:
        DC.B      FastSlabMode.FASTTAB-FAST8    ; 0 = black: the foreground color
        DC.B      FastSlabMode.FASTTAB-FAST10   ; 1 = XOR
        DC.B      FastSlabMode.FASTTAB-FAST11   ; 2 = white: the background color
        DC.B      0                             ; no mode 3, this byte makes the length even
