; RgnBlt.s
; QuickDraw: bit transfer through regions with its loops for each mode (QuickDraw/RgnBlt.a)
; $01C76C-$01D0DA
;
; RgnBlt does the same transfer as BitBlt, but only in the pixels where 3 regions and a rectangle
; intersect. StretchBits is its only caller. RgnBlt replaces BitBlt there if the first or the third
; region is not a rectangle. It also does so if the part of the second region in the rectangle is
; not a rectangle. RgnBlt uses the frame of StretchBits, which has the PixMaps, the colors, the mode
; and the rectangle qfMinRect. The text of BitBlt.s tells about the modes, the colors and the
; highlight.
;
; THE MASK. A region is a list of the places where a row is different from the row above it. A loop
; for pixels cannot use such a list directly. Thus RgnBlt has a mask for one row on the stack, with
; a 1 in each bit that can change. For each row, the routine at qfSeekMask makes this mask:
;
;     1. Each region that is not a rectangle moves to the row. Such a region has a state record in
;        the frame, and a buffer with 1 bit for each pixel.
;     2. If 2 or 3 regions are not rectangles, the result is the AND of their buffers.
;     3. If a pixel has more than 1 bit, the routine at qfExpand makes that number of equal bits
;        from each bit of the result.
;
; If no region changed from the row before, the mask stays and steps 2 and 3 do not occur. With 1
; bit for each pixel and only one region that is not a rectangle, its buffer has no use. The region
; goes directly into the mask. GETSEEK selects the 2 routines by the regions and the depth. A region
; that is a rectangle has no buffer, because its limits are in qfMinRect.
;
; HOW RgnBlt WORKS. It makes the mask and the state records, and then selects the loop. For a source
; in the same bitmap, it selects the direction as BitBlt does. A copy that goes down starts with the
; bottom row. A copy to the right in the same rows starts each row at its right end. For each row,
; RgnBlt calls the routine at qfSeekMask and jumps to the loop at qfModeCase. The loop jumps back to
; the code for the next row:
;
;     NEXTSRC_RgnBlt      the source modes
;     NEXTPAT_RgnBlt      a small pattern
;     NEXTBIGPAT_RgnBlt   a large pattern
;     NXTNEWSRC_RgnBlt    the arithmetic modes, and the highlight with RSLOWHILITE
;     BUMPV_RgnBlt        the highlight with RHILITE. The others also continue here
;
; THE LOOPS. There are 25, and each has an entry in the trap table, from trap $AB5A (RMASK0) to
; $AB72 (RHILITE). Thus a patch can replace one of them. These are the loops for the modes from 0 to
; 15:
;
;     mode    source, black and white   source, colors   small pattern   large pattern
;     copy    RMASK0                    RCMASK0          RMASK8          RXMASK8
;     OR      RMASK1                    RCMASK1          RMASK9          RXMASK9
;     XOR     RMASK2                    RMASK2           RMASK10         RXMASK10
;     BIC     RMASK3                    RCMASK3          RMASK11         RXMASK11
;
; They do 32 bits at a time, and do not use the depth. There are 9 loops that do one pixel at a
; time, for a source and for a pattern. RSLOWHILITE is one of them. The others are for the
; arithmetic modes: RAVG, RADDPIN, RADDOVER, RSUBPIN, RTRANSPARENT, RMAX, RSUBOVER and RMIN. If 32
; bits are all background, RTRANSPARENT ignores them in one step. RHILITE is for a small pattern
; that is all ones. It writes 32 bits in one step if their pixels in the mask have only one of the 2
; colors.
;
; A row has no masks for its left and right edge, as it has in BitBlt. The mask of the regions is 0
; at the pixels that are not in the area. It can be longer than the area, because the number of its
; long words is a multiple of the depth. Most loops then read long words after the area and write
; the same values again.
;
; FAULTS. RgnBlt, INITONE_RgnBlt, RXMASK8 and RTRANSPARENT have faults.

;---------------------------------------------------------------------------------------------------
; RgnBlt                                                                                    $01C76C
;
; Moves pixels or fills with a pattern, only where the destination rectangle and 3 regions
; intersect. StretchBits calls it for a pattern, or for a source without a mask that has the size,
; depth and color table of the destination. The start of this file tells for which regions.
;
; It has no frame of its own. It uses the frame of StretchBits, and that routine already has the
; PixMaps, the modes, the colors and the rectangle qfMinRect. For each row the routine makes a mask
; from the regions: 1 in each bit of a pixel that can change. Then it jumps to the loop for the
; mode. The address of each loop comes from the trap table, thus a patch can replace one loop.
;
; The mask has as many bits for each pixel as the destination. Its left side is at a long word
; boundary of the destination.
;
; In:    A3.L  address of the destination rectangle
;        A5.L  the PixMap of the destination, in the frame
;        D4.W  its depth as a shift count: 0 = 1 bit, 1 = 2, 2 = 4, 3 = 8
;        A6.L  frame of StretchBits
; Out:   none
; Uses:  D0-D7, A0-A5
; Apple: QuickDraw/RgnBlt.a:76-823. Later: it adds a second method with run lengths for the mask
; Map:   RGNBLT
;---------------------------------------------------------------------------------------------------
RgnBlt:
        MOVE.L    SP,-qfSaveStk2(A6)            ; the buffers go below this
        ; qfBufLeft = the first pixel of the long word that has the left side of the area. The step
        ; to bits and back is necessary: 32 pixels are a long word only if a pixel has 1 bit.
        MOVE.W    left-qfMinRect(A6),D1
        SUB.W     bounds+left(A5),D1            ; relative to the bitmap
        EXT.L     D1
        LSL.L     D4,D1                         ; pixels to bits
        ANDI.W    #$FFE0,D1                     ; back to a long word boundary
        LSR.L     D4,D1
        ADD.W     bounds+left(A5),D1            ; to local coordinates again
        MOVE.W    D1,-qfBufLeft(A6)
        ; Calculate the size of the mask. SeekRgn makes 1 bit for each pixel, in full long words.
        ; The expansion multiplies this by the depth.
        ; The size is thus a multiple of the depth, and can be more than the area has. With 8 bits,
        ; an area 8 pixels wide needs 2 or 3 long words and gets 8.
        ; The loops go through all of them. The mask is 0 there, but most loops read the destination
        ; after the area and write the same value again, also after the end of the bitmap. Apple's
        ; later version calculates the width of the area exactly, and a patch of the System does so
        ; for this ROM (PatchIIROM.a:514).
        MOVE.W    right-qfMinRect(A6),D0
        SUB.W     D1,D0                         ; width from the first pixel of the mask
        LSR.W     #5,D0                         ; 32 pixels in a long word with 1 bit each
        ADDQ.W    #1,D0
        LSL.W     D4,D0                         ; times the depth
        SUBQ.W    #1,D0
        MOVE.W    D0,-qfBufSize(A6)
RgnBlt.CLRMASK:
        CLR.L     -(SP)                         ; the mask starts with no pixel
        DBF       D0,RgnBlt.CLRMASK
        MOVE.L    SP,-qfRgnBuf(A6)
        ; The state records of the 3 regions first get the values of a rectangle: no row has a
        ; change.
        MOVE.W    #$7FFF,D0
        MOVE.W    D0,nextV-qfStateA(A6)
        MOVE.W    D0,nextV-qfStateB(A6)         ; the next change is never
        MOVE.W    D0,nextV-qfStateC(A6)
        NEG.W     D0
        MOVE.W    D0,thisV-qfStateA(A6)         ; the last change was before all rows
        MOVE.W    D0,thisV-qfStateB(A6)
        MOVE.W    D0,thisV-qfStateC(A6)
        ; Then each region that is not a rectangle gets its own buffer on the stack. D5 collects the
        ; flags.
        CLR.W     D5
        MOVEA.L   qfRgnA(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,(A0)                 ; size 10: a rectangle
        BEQ.S     RgnBlt.ARECT
        ADDQ.W    #2,D5
        LEA       -qfStateA(A6),A1
        BSR.S     INITONE_RgnBlt
RgnBlt.ARECT:
        MOVEA.L   qfRgnB(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,(A0)                 ; size 10: a rectangle
        BEQ.S     RgnBlt.BRECT
        ADDQ.W    #4,D5
        LEA       -qfStateB(A6),A1
        BSR.S     INITONE_RgnBlt
RgnBlt.BRECT:
        MOVEA.L   qfRgnC(A6),A0
        MOVEA.L   (A0),A0
        CMPI.W    #rgnData,(A0)                 ; size 10: a rectangle
        BEQ.S     CRECT_RgnBlt
        ADDQ.W    #8,D5
        LEA       -qfStateC(A6),A1
        PEA       CRECT_RgnBlt(PC)              ; the return address for INITONE_RgnBlt, which follows

;---------------------------------------------------------------------------------------------------
; INITONE_RgnBlt                                                                            $01C804
;
; Prepares the playback of one region that is not a rectangle. A local routine of RgnBlt. For the
; first 2 regions RgnBlt calls it. For the third, RgnBlt pushes the address CRECT_RgnBlt and falls
; into it. The code from CRECT_RgnBlt on is the last part of RgnBlt: the set-up for the mode, and
; the loop for all rows.
;
; In:    A0.L  the region (not its handle)
;        A1.L  its state record in the frame
;        A6.L  frame of StretchBits
; Out:   SP    lower: the buffer of the region stays on the stack
; Uses:  D0-D2, A0
; Name:  Apple, QuickDraw/Classic/RgnBlt.m.a:290 (INITONE)
;---------------------------------------------------------------------------------------------------
INITONE_RgnBlt:
        MOVE.W    left-qfMinRect(A6),D0         ; no pixel to the left of this is necessary
        MOVE.W    right-qfMinRect(A6),D1        ; no pixel from here on is necessary
        MOVE.W    -qfBufLeft(A6),D2             ; coordinate of the first bit of the buffer
        JMP       InitRgn(PC)                   ; it makes the buffer and returns to RgnBlt
CRECT_RgnBlt:
        MOVE.W    D5,-qfRectFlag(A6)            ; 2 for A, plus 4 for B, plus 8 for C
        MOVE.L    -qfRgnBuf(A6),D7
        ; With 1 bit for each pixel and only one region that is not a rectangle, that region is the
        ; mask. Its state record gets the address of the mask, and SeekRgn writes into the mask
        ; directly.
        TST.W     D4
        BNE.S     INITONE_RgnBlt.COK            ; more bits: the mask needs an expansion
        CMPI.W    #2,D5                         ; only the first region?
        BNE.S     INITONE_RgnBlt.AOK
        MOVE.L    D7,scanBuf-qfStateA(A6)
        BRA.S     INITONE_RgnBlt.COK
INITONE_RgnBlt.AOK:
        CMPI.W    #4,D5                         ; only the second?
        BNE.S     INITONE_RgnBlt.BOK
        MOVE.L    D7,scanBuf-qfStateB(A6)
        BRA.S     INITONE_RgnBlt.COK
INITONE_RgnBlt.BOK:
        CMPI.W    #8,D5                         ; only the third?
        BNE.S     INITONE_RgnBlt.COK            ; 2 or 3 regions: each keeps its buffer
        MOVE.L    D7,scanBuf-qfStateC(A6)
        ; GETSEEK selects the routine that makes the mask, by the regions and by the depth, and puts
        ; it in qfSeekMask.
INITONE_RgnBlt.COK:
        MOVE.W    D4,-(SP)                      ; the depth as a shift count
        JSR       ([$1A34.W,ZA0,ZA0.W])         ; trap $AB0D: GETSEEK
        ; Prepare for the usual direction: down, and to the right.
        MOVE.W    top-qfMinRect(A6),-qfFirstV(A6)
        MOVE.W    bottom-qfMinRect(A6),-qfLastV(A6)
        MOVE.L    #$40001,-qfHBump(A6)          ; qfHBump = 4 bytes, qfVBump = 1 row
        MOVE.L    D7,-qfRgnAddr(A6)
        ; Find the loop for the mode. Modes below $20 are the old ones, $20 to $2F the arithmetic
        ; ones, $32 and $3A highlight. Bit 3 = with a pattern. Another mode draws nothing.
        MOVE.W    -qfLocMode(A6),D2
        MOVE.W    D2,D1                         ; the mode for the test of the pattern bit
        CMPI.W    #$20,D2
        BCS.S     INITONE_RgnBlt.doOldWay       ; an old mode
        CMPI.W    #$40,D2
        BCC.W     INITONE_RgnBlt.DONE
        CMPI.W    #$30,D2
        BLT.S     INITONE_RgnBlt.newMode        ; an arithmetic mode
        CMPI.W    #$32,D2
        BEQ.S     INITONE_RgnBlt.newMode        ; highlight through a source
        CMPI.W    #$3A,D2                       ; highlight through a pattern?
        BNE.W     INITONE_RgnBlt.DONE
        ; Highlight with a solid pattern has its own fast loop. A program gets it for example with
        ; InvertRect when the highlight bit is clear.
        TST.W     -qfPatRow(A6)
        BNE.S     INITONE_RgnBlt.newMode        ; a large pattern
        MOVEA.L   -qfExPat(A6),A0
        MOVEQ     #-1,D0
        MOVEQ     #$F,D3                        ; 16 rows of a small pattern
INITONE_RgnBlt.nextPatRow:
        CMP.L     (A0)+,D0
        DBNE      D3,INITONE_RgnBlt.nextPatRow
        BNE.S     INITONE_RgnBlt.newMode        ; a row with a 0: the slow loop
        MOVEA.L   $1BC8,A0                      ; trap $AB72: RHILITE
        MOVE.L    A0,-qfModeCase(A6)
        MOVE.W    #$10,-qfLocMode(A6)           ; a mark for the fast highlight loop. A fault: a program can also give mode 16
        MOVE.W    pixelSize-qfDstPix(A6),D7
        BFEXTU    -qfHilitColor(A6){0:D7},D3    ; D3 = one highlight pixel
        BFEXTU    -qfTransColor(A6){0:D7},D6    ; D6 = one background pixel
        CLR.W     -qfPatRow(A6)                 ; the loop uses no pattern
        BRA.W     INITONE_RgnBlt.GETDST
        ; Arithmetic modes. The table has 4 bytes for each loop. D2 becomes 2 * (mode AND 7) + $18,
        ; and $2C for highlight. The index register has the scale 2.
INITONE_RgnBlt.newMode:
        ANDI.W    #$37,D2                       ; removes the pattern bit
        BCLR      #4,D2                         ; highlight?
        BEQ.S     INITONE_RgnBlt.noHilite
        ADDQ.W    #8,D2                         ; past the 8 arithmetic loops
INITONE_RgnBlt.noHilite:
        ADD.W     D2,D2                         ; 2 * the number of the loop
        SUBI.W    #$28,D2
        BRA.S     INITONE_RgnBlt.getCase
        ; Old modes. D2 becomes 0 to 6 for a source, 8 to $E for a small pattern, and $10 to $16 for
        ; a large one, in steps of 2. qfInvert or PatExpand inverts, thus this code removes bit 2 of
        ; the mode.
INITONE_RgnBlt.doOldWay:
        ANDI.W    #$B,D2
        MOVEQ     #3,D0
        AND.W     D2,D0
        ADD.W     D0,D2
        CMPI.W    #8,D2
        BGE.S     INITONE_RgnBlt.checkBigPat    ; a pattern
        CMPI.W    #4,D2
        BEQ.S     INITONE_RgnBlt.getCase        ; XOR has no colors
        ; Black on white, foreground -1 and background 0, has simple loops without colors. ColorMap
        ; gives the same 2 values for text in a color font.
        MOVE.L    -qfFColor(A6),D0
        NOT.L     D0                            ; 0 if the foreground is black
        OR.L      -qfBColor(A6),D0              ; and the background is white
        BEQ.S     INITONE_RgnBlt.getCase        ; yes: the simple loops
        ADDI.W    #$28,D2                       ; the loops RCMASK0, RCMASK1 and RCMASK3: $28, $2A, $2E
INITONE_RgnBlt.checkBigPat:
        TST.W     -qfPatRow(A6)                 ; is it a large pattern?
        BEQ.S     INITONE_RgnBlt.getCase
        ADDQ.W    #8,D2                         ; the loops for a large pattern
INITONE_RgnBlt.getCase:
        LEA       $1B68,A0                      ; trap $AB5A: RMASK0, the first of 25 loops in the trap table
        MOVE.L    0(A0,D2.W*2),-qfModeCase(A6)
        MOVE.L    -qfInvert(A6),D7              ; for the source modes
        BTST      #3,D1                         ; a pattern?
        BEQ.S     INITONE_RgnBlt.USESRC         ; no, a source
        ; Large pattern: D6 = the byte offset of the pattern row for the top of the area. The rows
        ; align to the coordinates of the port.
        MOVE.W    -qfPatRow(A6),D1
        BEQ.S     INITONE_RgnBlt.smallPat       ; a small pattern
        MOVEQ     #0,D6
        MOVE.W    -qfPatVMask(A6),D6
        ADDQ.W    #1,D6                         ; size of the pattern in bytes
        DIVU.W    -qfPatRow(A6),D6              ; number of rows
        SUBQ.W    #1,D6                         ; a power of 2, thus this is a mask
        AND.W     top-qfMinRect(A6),D6          ; the row
        MULU.W    D1,D6
        SWAP      D6                            ; the low word gets the horizontal offset later, then the words change places again
        MOVEA.L   -qfExPat(A6),A0
        MOVE.L    A0,-qfSrcAddr(A6)
        MOVE.W    -qfPatHMask(A6),D7            ; the loops wrap with it at the end of a pattern row
        BRA.W     INITONE_RgnBlt.GETDST
        ; Small pattern: 16 rows of one long word each. D7 = the row, D6 = its 32 bits.
INITONE_RgnBlt.smallPat:
        MOVEQ     #$F,D7
        AND.W     top-qfMinRect(A6),D7          ; vertical coordinate modulo 16
        MOVE.L    ([-qfExPat.W,A6],D7.W*4),D6
        BRA.W     INITONE_RgnBlt.GETDST
        ; Source: if source and destination are in the same bitmap, they can overlap. Find a
        ;         direction that reads each long word before it writes there.
INITONE_RgnBlt.USESRC:
        MOVEA.L   qfSrcRect(A6),A2
        LEA       -qfSrcPix(A6),A4
        MOVE.L    baseAddr(A4),D0
        CMP.L     baseAddr(A5),D0               ; the same baseAddr?
        BNE.S     INITONE_RgnBlt.SRCOK          ; no: no overlap
        MOVE.W    top(A3),D0
        SUB.W     bounds+top(A5),D0             ; destination top, counted from the first row of the bitmap
        MOVE.W    top(A2),D1
        SUB.W     bounds+top(A4),D1             ; the same for the source
        SUB.W     D1,D0
        BLT.S     INITONE_RgnBlt.SRCOK          ; the copy moves up: down is the correct direction
        BGT.S     INITONE_RgnBlt.UPSIDE         ; the copy moves down
        MOVE.W    left(A3),D0
        SUB.W     bounds+left(A5),D0
        MOVE.W    left(A2),D1
        SUB.W     bounds+left(A4),D1
        SUB.W     D1,D0
        BLE.S     INITONE_RgnBlt.SRCOK          ; the copy moves left or not at all: correct
        NEG.W     -qfHBump(A6)                  ; the copy moves right: start each row at its right end
        BRA.S     INITONE_RgnBlt.SRCOK
        ; The copy moves down: start with the last row and go up.
INITONE_RgnBlt.UPSIDE:
        NEG.W     -qfVBump(A6)
        NEG.L     -qfSrcRow(A6)
        NEG.L     -qfDstRow(A6)
        MOVE.W    bottom-qfMinRect(A6),-qfFirstV(A6)
        SUBQ.W    #1,-qfFirstV(A6)              ; bottom - 1 is the last row
        MOVE.W    top-qfMinRect(A6),-qfLastV(A6)
        SUBQ.W    #1,-qfLastV(A6)
        ; D6 = the horizontal distance from source to destination modulo 32, as a negative number of
        ; bits. The loops read with BFEXTU at this offset: it gives 32 bits that start at any bit,
        ; thus they have no shift.
INITONE_RgnBlt.SRCOK:
        MOVE.W    left(A3),D6
        SUB.W     bounds+left(A5),D6
        EXT.L     D6
        LSL.L     D4,D6                         ; pixels to bits
        MOVE.W    left(A2),D1
        SUB.W     bounds+left(A4),D1
        EXT.L     D1
        LSL.L     D4,D1
        SUB.L     D1,D6                         ; from source to destination
        MOVEQ     #$1F,D0                       ; full long words are in the address
        AND.L     D0,D6
        NEG.L     D6
        ; Calculate the address of the first source long word.
        MOVE.W    -qfFirstV(A6),D0
        SUB.W     top(A3),D0                    ; row in the destination rectangle
        ADD.W     top(A2),D0                    ; row in the source coordinates
        SUB.W     bounds+top(A4),D0
        MOVE.W    pmRowBytes(A4),D1
        ANDI.W    #$1FFF,D1                     ; without the flag bits. A row has less than $2000 bytes
        MULU.W    D1,D0
        MOVEA.L   baseAddr(A4),A0
        ADDA.L    D0,A0
        MOVE.W    left-qfMinRect(A6),D0
        SUB.W     left(A3),D0                   ; the same for the column
        ADD.W     left(A2),D0
        SUB.W     bounds+left(A4),D0
        EXT.L     D0
        LSL.L     D4,D0                         ; pixels to bits
        SUB.L     D6,D0                         ; plus the distance, because D6 is negative
        ASR.L     #5,D0                         ; bits to long words
        LSL.L     #2,D0                         ; long words to bytes
        ADDA.L    D0,A0
        MOVE.L    A0,-qfSrcAddr(A6)
        ; Calculate the address of the first destination long word. It is at the boundary where the
        ; mask starts.
INITONE_RgnBlt.GETDST:
        MOVE.W    -qfFirstV(A6),D0
        SUB.W     bounds+top(A5),D0
        MOVE.W    pmRowBytes(A5),D1
        ANDI.W    #$1FFF,D1
        MULU.W    D1,D0
        MOVEA.L   baseAddr(A5),A0
        ADDA.L    D0,A0
        MOVE.W    left-qfMinRect(A6),D0
        SUB.W     bounds+left(A5),D0
        EXT.L     D0
        LSL.L     D4,D0
        LSR.L     #5,D0
        LSL.L     #2,D0
        MOVE.W    D0,D1                         ; the byte offset of this long word in the row
        ADD.L     A0,D0
        MOVE.L    D0,-qfDstAddr(A6)
        TST.W     -qfPatRow(A6)
        BEQ.S     INITONE_RgnBlt.NOTBIGPAT      ; no large pattern
        ; Large pattern: the start column in the pattern is the column in the bitmap, modulo the
        ; width.
        AND.W     D7,D1
        MOVE.W    D1,-qfPatHPos(A6)             ; for each new row
        MOVE.W    D1,D6
        SWAP      D6                            ; high word = column, low word = row, both in bytes
INITONE_RgnBlt.NOTBIGPAT:
        MOVE.W    -qfLocMode(A6),D2             ; the mode selects the loop
        MOVE.L    -qfHilitColor(A6),D4          ; for the fast highlight loop
        MOVE.L    -qfTransColor(A6),D5
        CMPI.W    #$10,D2
        BEQ.S     INITONE_RgnBlt.skipBump       ; it goes only to the right
        ; To the left: each pointer starts at the last long word of its row.
        TST.W     -qfHBump(A6)
        BPL.S     INITONE_RgnBlt.HBUMPOK        ; to the right
        MOVE.W    -qfBufSize(A6),D0             ; long words - 1
        EXT.L     D0
        LSL.L     #2,D0
        ADD.L     D0,-qfDstAddr(A6)
        ADD.L     D0,-qfRgnAddr(A6)
        ADD.L     D0,-qfSrcAddr(A6)
INITONE_RgnBlt.HBUMPOK:
        MOVE.W    -qfHBump(A6),D3               ; 4 or -4, for the loops
        ; From here on, D5 is the background of the drawing (qfBColor), and not that of the port
        ; (qfTransColor). RTRANSPARENT uses this value.
        MOVE.L    -qfFColor(A6),D4
        MOVE.L    -qfBColor(A6),D5
INITONE_RgnBlt.skipBump:
        MOVE.W    -qfFirstV(A6),-qfVert(A6)     ; the first row
        ; The arithmetic and highlight loops draw one pixel at a time, with bit fields. Their values
        ; are bit offsets from A3, A4 and A5, and not steps of 4 bytes.
        BTST      #5,D2                         ; an arithmetic or highlight mode?
        BEQ.W     INITONE_RgnBlt.NXTMASK        ; no
        MOVEQ     #0,D1
        MOVE.W    pixelSize-qfDstPix(A6),D1     ; D1 = bits in a pixel
        BTST      #3,D2                         ; with a pattern?
        BEQ.S     INITONE_RgnBlt.newSource
        TST.W     -qfPatRow(A6)
        BEQ.S     INITONE_RgnBlt.smallPattern
        MOVE.B    #1,-qfEndSwitch(A6)           ; a large pattern
        MOVE.W    D6,-qfPatPos(A6)              ; the row, as a byte offset
        MOVEA.L   -qfSrcAddr(A6),A0
        ADDA.W    D6,A0
        MOVE.L    A0,-qfSrcAddr(A6)             ; address of the pattern row
        CLR.W     D6
        SWAP      D6                            ; the column, in bytes
        ASL.L     #3,D6                         ; bytes to bits
        MOVE.L    D6,-qfPatOffset(A6)
        MOVE.W    D1,D3
        SUBQ.W    #1,D3
        NOT.W     D3                            ; -8 for 8 bits: the offset stays at the start of a pixel
        MOVE.W    -qfPatRow(A6),D0
        ASL.W     #3,D0                         ; bits in a pattern row
        SUBQ.W    #1,D0
        AND.W     D3,D0
        MOVE.W    D0,-qfPatHMask(A6)
        BRA.S     INITONE_RgnBlt.skipMaskSetup
INITONE_RgnBlt.smallPattern:
        CLR.B     -qfEndSwitch(A6)              ; a small pattern
        LEA       ([-qfExPat.W,A6],D7.W*4),A3   ; address of its row
        MOVE.L    A3,-qfSrcAddr(A6)
        MOVE.W    D7,-qfPatPos(A6)              ; the number of the row
        MOVEQ     #0,D6
        MOVE.L    D6,-qfPatOffset(A6)
        MOVE.W    #$1F,-qfPatHMask(A6)          ; offsets go from 0 to 31 bits in the row
        BRA.S     INITONE_RgnBlt.skipMaskSetup
INITONE_RgnBlt.newSource:
        ST        -qfEndSwitch(A6)              ; a source
        MOVE.L    D6,-qfPatOffset(A6)           ; the distance, 0 to -31 bits
        MOVE.W    #-1,-qfPatHMask(A6)           ; no limit for the offset
INITONE_RgnBlt.skipMaskSetup:
        MOVE.W    D1,D7                         ; D7 = bits in a pixel
        ANDI.W    #$37,D2
        CMPI.W    #$24,D2                       ; transparent keeps the background in D5
        BEQ.S     INITONE_RgnBlt.skipColorTable
        MOVE.W    -qfInvSize(A6),D5             ; for the index into the inverse table
INITONE_RgnBlt.skipColorTable:
        CMPI.W    #$32,D2                       ; highlight?
        BNE.S     INITONE_RgnBlt.notHilite
        BFEXTU    -qfHilitColor(A6){0:D7},D5    ; D5 = one highlight pixel
INITONE_RgnBlt.notHilite:
        MOVEQ     #$20,D0                       ; pixels in a long word
        DIVU.W    D7,D0
        MOVE.W    D0,-qfPixInLong(A6)
        MOVE.W    D0,D2
        MOVEQ     #0,D4                         ; the first pixel is at bit 0
        MOVE.L    D7,D3                         ; D3 = the step to the next pixel
        MOVEQ     #$20,D1
        TST.W     -qfHBump(A6)
        BPL.S     INITONE_RgnBlt.bumpOK
        ; A fault. To the left, the first offset has to be 32 minus the bits in a pixel, but D0 has
        ; the pixels in a long word. The result is wrong at each depth: 16 and not 30 for 2 bits, 24
        ; and not 28 for 4 bits, 28 and not 24 for 8 bits.
        ; The offset goes into D4 and D6, thus with 8 bits each access has the halves of 2 pixels.
        ; This occurs only for an arithmetic mode or a highlight, in a copy to the right in the same
        ; rows of one bitmap.
        NEG.L     D3
        NEG.W     D1
        MOVEQ     #$20,D4
        SUB.W     D0,D4
        ADD.L     D4,D6                         ; the source offset starts at the same place
INITONE_RgnBlt.bumpOK:
        MOVE.W    D4,-qfDestPixOff(A6)
        MOVE.W    D1,-qfLongBump(A6)
        MOVE.W    -qfBufSize(A6),D0
        ADDQ.W    #1,D0
        MULU.W    D2,D0                         ; the counter is now in pixels
        SUBQ.W    #1,D0
        MOVE.W    D0,-qfBufSize(A6)
        ; Draw one row: make the mask for it, load the pointers, and jump to the loop of the mode.
        ; The loop goes back to one of the 5 entries below.
INITONE_RgnBlt.NXTMASK:
        JSR       ([-qfSeekMask.W,A6,ZA0.W])    ; the mask for row qfVert
        MOVEA.L   -qfSrcAddr(A6),A3
        MOVEA.L   -qfDstAddr(A6),A5             ; A5 is not the globals until StretchBits gets it back
        MOVEA.L   -qfRgnAddr(A6),A4
        MOVE.W    -qfBufSize(A6),D2             ; counter for DBF
        MOVEA.L   -qfModeCase(A6),A2
        JMP       (A2)
NEXTSRC_RgnBlt:
        ; The source modes come here after each row.
        MOVE.L    -qfSrcRow(A6),D0
        ADD.L     D0,-qfSrcAddr(A6)
        BRA.S     BUMPV_RgnBlt
NEXTBIGPAT_RgnBlt:
        ; The modes with a large pattern come here after each row.
        MOVE.W    -qfPatHPos(A6),D6             ; start again at the first column
        SWAP      D6                            ; D6.W = the row, as a byte offset
        ADD.W     -qfPatRow(A6),D6
        AND.W     -qfPatVMask(A6),D6            ; after the last row comes the first
        BRA.S     BUMPV_RgnBlt
NEXTPAT_RgnBlt:
        ; The modes with a small pattern come here after each row.
        ADDQ.W    #1,D7
        ANDI.W    #$F,D7                        ; after row 15 comes row 0
        MOVE.L    ([-qfExPat.W,A6],D7.W*4),D6
BUMPV_RgnBlt:
        ; The next row for all modes. RHILITE comes here directly.
        MOVE.L    -qfDstRow(A6),D0
        ADD.L     D0,-qfDstAddr(A6)
        MOVE.W    -qfVert(A6),D0
        ADD.W     -qfVBump(A6),D0               ; up or down
        MOVE.W    D0,-qfVert(A6)
        CMP.W     -qfLastV(A6),D0
        BNE.S     INITONE_RgnBlt.NXTMASK
INITONE_RgnBlt.DONE:
        MOVEA.L   -qfSaveStk2(A6),SP            ; removes the mask and the buffers of the regions
        RTS
NXTNEWSRC_RgnBlt:
        ; The arithmetic modes and RSLOWHILITE come here after each row. They changed D4 and D6.
        MOVE.W    -qfDestPixOff(A6),D4          ; only the low word: a fault if the loop goes to the left
        MOVE.L    -qfPatOffset(A6),D6           ; D6 does not get its first offset again: a fault if the loop goes to the left
        TST.B     -qfEndSwitch(A6)
        BEQ.S     INITONE_RgnBlt.nxtNewPat      ; a small pattern
        BMI.S     NEXTSRC_RgnBlt                ; a source
        MOVE.W    -qfPatPos(A6),D0
        SUBA.W    D0,A3                         ; back to the first row of the pattern
        ADD.W     -qfPatRow(A6),D0
        AND.W     -qfPatVMask(A6),D0            ; after the last row comes the first
        ADDA.W    D0,A3
        MOVE.W    D0,-qfPatPos(A6)
        BRA.S     INITONE_RgnBlt.saveSrcAddr
INITONE_RgnBlt.nxtNewPat:
        MOVE.W    -qfPatPos(A6),D0              ; the next row of a small pattern
        ADDQ.W    #1,D0
        ANDI.W    #$F,D0                        ; after row 15 comes row 0
        LEA       ([-qfExPat.W,A6],D0.W*4),A3
        MOVE.W    D0,-qfPatPos(A6)
INITONE_RgnBlt.saveSrcAddr:
        MOVE.L    A3,-qfSrcAddr(A6)
        BRA.S     BUMPV_RgnBlt

;---------------------------------------------------------------------------------------------------
; RMASK0                                                                                    $01CBF8
;
; Row loop of RgnBlt for srcCopy and notSrcCopy in black on white. It replaces each pixel where the
; mask is 1.
;
; RgnBlt jumps here through the trap table (trap $AB5A). The loop has no RTS: it goes back into
; RgnBlt. The other source loops have the same registers.
;
; In:    A3.L  address of the source row
;        A4.L  address of the mask row: 1 in each bit that can change
;        A5.L  address of the destination row
;        D2.W  long words in the row, minus 1
;        D3.W  4 = to the right, -4 = to the left
;        D6.L  bit offset of the source, 0 to -31
;        D7.L  -1 = invert the source, 0 = do not
;        A6.L  frame of StretchBits
; Out:   it goes to NEXTSRC_RgnBlt
; Uses:  D0-D2, A0, A1, A3-A5. A0 and A1 change for the next row
; Apple: QuickDraw/RgnBlt.a:1042-1067. Later: a different loop, with run lengths
;---------------------------------------------------------------------------------------------------
RMASK0:
        BFEXTU    (A3){D6:32},D0                ; 32 bits from any bit position
        ADDA.W    D3,A3
        EOR.L     D7,D0                         ; notSrcCopy
        MOVE.L    (A4),D1
        ADDA.W    D3,A4
        AND.L     D1,D0                         ; source where the mask is 1
        NOT.L     D1
        AND.L     (A5),D1                       ; destination where the mask is 0
        OR.L      D1,D0
        MOVE.L    D0,(A5)
        ADDA.W    D3,A5
        DBF       D2,RMASK0
        BRA.W     NEXTSRC_RgnBlt                ; next row

;---------------------------------------------------------------------------------------------------
; RMASK1                                                                                    $01CC18
;
; Row loop of RgnBlt for srcOr and notSrcOr in black on white. It sets the bits that are 1 in the
; source and in the mask.
;
; In:    as RMASK0
; Out:   it goes to NEXTSRC_RgnBlt
; Uses:  D0-D2, A0, A1, A3-A5. D1, A0 and A1 change for the next row
;---------------------------------------------------------------------------------------------------
RMASK1:
        BFEXTU    (A3){D6:32},D0                ; 32 bits of the source
        ADDA.W    D3,A3
        EOR.L     D7,D0                         ; notSrcOr
        AND.L     (A4),D0                       ; only where the mask is 1
        ADDA.W    D3,A4
        OR.L      D0,(A5)
        ADDA.W    D3,A5
        DBF       D2,RMASK1
        BRA.W     NEXTSRC_RgnBlt                ; next row

;---------------------------------------------------------------------------------------------------
; RMASK2                                                                                    $01CC30
;
; Row loop of RgnBlt for srcXor and notSrcXor, for all colors. It inverts the bits that are 1 in the
; source and in the mask.
;
; In:    as RMASK0
; Out:   it goes to NEXTSRC_RgnBlt
; Uses:  D0-D2, A0, A1, A3-A5. D1, A0 and A1 change for the next row
;---------------------------------------------------------------------------------------------------
RMASK2:
        BFEXTU    (A3){D6:32},D0                ; 32 bits of the source
        ADDA.W    D3,A3
        EOR.L     D7,D0                         ; notSrcXor
        AND.L     (A4),D0                       ; only where the mask is 1
        ADDA.W    D3,A4
        EOR.L     D0,(A5)
        ADDA.W    D3,A5
        DBF       D2,RMASK2
        BRA.W     NEXTSRC_RgnBlt                ; next row

;---------------------------------------------------------------------------------------------------
; RMASK3                                                                                    $01CC48
;
; Row loop of RgnBlt for srcBic and notSrcBic in black on white. It clears the bits that are 1 in
; the source and in the mask.
;
; In:    as RMASK0
; Out:   it goes to NEXTSRC_RgnBlt
; Uses:  D0-D2, A0, A1, A3-A5. D1, A0 and A1 change for the next row
;---------------------------------------------------------------------------------------------------
RMASK3:
        BFEXTU    (A3){D6:32},D0                ; 32 bits of the source
        ADDA.W    D3,A3
        EOR.L     D7,D0                         ; notSrcBic
        AND.L     (A4),D0                       ; only where the mask is 1
        ADDA.W    D3,A4
        NOT.L     D0
        AND.L     D0,(A5)
        ADDA.W    D3,A5
        DBF       D2,RMASK3
        BRA.W     NEXTSRC_RgnBlt                ; next row

;---------------------------------------------------------------------------------------------------
; RCMASK0                                                                                   $01CC62
;
; Row loop of RgnBlt for srcCopy and notSrcCopy with colors. Where the source is 1, the pixel
; becomes the foreground, and where it is 0 the background.
;
; This gives a correct pixel only if all bits of the source pixel are equal, that is, if the source
; is black and white. Other values mix the bits of the 2 colors. Inside Macintosh says the same: the
; colors must be black and white before a copy of a PixMap.
;
; In:    as RMASK0, and
;        D4.L  foreground pixel, repeated
;        D5.L  background pixel, repeated
; Out:   it goes to NEXTSRC_RgnBlt
; Uses:  D0-D2, A0, A1, A3-A5. A0 and A1 change for the next row
; Doc:   Inside Macintosh V, The Color Graphics Port, page V-58
;---------------------------------------------------------------------------------------------------
RCMASK0:
        BFEXTU    (A3){D6:32},D0                ; 32 bits of the source
        ADDA.W    D3,A3
        EOR.L     D7,D0                         ; notSrcCopy
        MOVE.L    D0,D1
        NOT.L     D0
        AND.L     D5,D0                         ; background where the source is 0
        AND.L     D4,D1                         ; foreground where it is 1
        OR.L      D1,D0
        MOVE.L    (A4),D1
        ADDA.W    D3,A4
        AND.L     D1,D0                         ; the new pixels where the mask is 1
        NOT.L     D1
        AND.L     (A5),D1                       ; destination where the mask is 0
        OR.L      D1,D0
        MOVE.L    D0,(A5)
        ADDA.W    D3,A5
        DBF       D2,RCMASK0
        BRA.W     NEXTSRC_RgnBlt                ; next row

;---------------------------------------------------------------------------------------------------
; RCMASK1                                                                                   $01CC8C
;
; Row loop of RgnBlt for srcOr and notSrcOr with colors. Where the source and the mask are 1, the
; pixel becomes the foreground.
;
; In:    as RCMASK0
; Out:   it goes to NEXTSRC_RgnBlt
; Uses:  D0-D2, A0, A1, A3-A5. D1, A0 and A1 change for the next row
;---------------------------------------------------------------------------------------------------
RCMASK1:
        BFEXTU    (A3){D6:32},D0                ; 32 bits of the source
        ADDA.W    D3,A3
        EOR.L     D7,D0                         ; notSrcOr
        AND.L     (A4),D0                       ; only where the mask is 1
        ADDA.W    D3,A4
        NOT.L     D0
        AND.L     D0,(A5)                       ; clear these bits first
        NOT.L     D0                            ; D0 = the source through the mask again
        AND.L     D4,D0                         ; then put the color there
        OR.L      D0,(A5)
        ADDA.W    D3,A5
        DBF       D2,RCMASK1
        BRA.W     NEXTSRC_RgnBlt                ; next row

;---------------------------------------------------------------------------------------------------
; RCMASK3                                                                                   $01CCAC
;
; Row loop of RgnBlt for srcBic and notSrcBic with colors. Where the source and the mask are 1, the
; pixel becomes the background.
;
; In:    as RCMASK0
; Out:   it goes to NEXTSRC_RgnBlt
; Uses:  D0-D2, A0, A1, A3-A5. D1, A0 and A1 change for the next row
;---------------------------------------------------------------------------------------------------
RCMASK3:
        BFEXTU    (A3){D6:32},D0                ; 32 bits of the source
        ADDA.W    D3,A3
        EOR.L     D7,D0                         ; notSrcBic
        AND.L     (A4),D0                       ; only where the mask is 1
        ADDA.W    D3,A4
        NOT.L     D0
        AND.L     D0,(A5)                       ; clear these bits first
        NOT.L     D0                            ; D0 = the source through the mask again
        AND.L     D5,D0                         ; then put the background there
        OR.L      D0,(A5)
        ADDA.W    D3,A5
        DBF       D2,RCMASK3
        BRA.W     NEXTSRC_RgnBlt                ; next row

;---------------------------------------------------------------------------------------------------
; RMASK8                                                                                    $01CCCC
;
; Row loop of RgnBlt for patCopy and notPatCopy with a small pattern. It replaces each pixel where
; the mask is 1.
;
; The loops with a small pattern have no shift, because D6 has 32 bits of the pattern that repeat.
; They go only to the right.
;
; In:    A4.L  address of the mask row
;        A5.L  address of the destination row
;        D2.W  long words in the row, minus 1
;        D6.L  32 bits of the pattern for this row
;        A6.L  frame of StretchBits
; Out:   it goes to NEXTPAT_RgnBlt
; Uses:  D0-D2, D6, D7, A0, A1, A4, A5. D6, D7, A0 and A1 change for the next row
;---------------------------------------------------------------------------------------------------
RMASK8:
        MOVE.L    D6,D0
        MOVE.L    (A4)+,D1
        AND.L     D1,D0                         ; pattern where the mask is 1
        NOT.L     D1
        AND.L     (A5),D1                       ; destination where the mask is 0
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        DBF       D2,RMASK8
        BRA.W     NEXTPAT_RgnBlt                ; next row

;---------------------------------------------------------------------------------------------------
; RMASK9                                                                                    $01CCE2
;
; Row loop of RgnBlt for patOr and notPatOr with a small pattern. Where the pattern and the mask are
; 1, the pixel becomes the foreground. For black, D4 is -1, and this is a simple OR.
;
; In:    A4.L  address of the mask row
;        A5.L  address of the destination row
;        D2.W  long words in the row, minus 1
;        D4.L  foreground pixel, repeated
;        D6.L  32 bits of the pattern for this row
;        A6.L  frame of StretchBits
; Out:   it goes to NEXTPAT_RgnBlt
; Uses:  D0-D2, D6, D7, A0, A1, A4, A5. D6, D7, A0 and A1 change for the next row
;---------------------------------------------------------------------------------------------------
RMASK9:
        MOVE.L    (A4)+,D0
        AND.L     D6,D0                         ; pattern through the mask
        MOVE.L    D0,D1
        AND.L     D4,D1                         ; the color where this is 1
        NOT.L     D0
        AND.L     (A5),D0                       ; destination where it is 0
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        DBF       D2,RMASK9
        BRA.W     NEXTPAT_RgnBlt                ; next row

;---------------------------------------------------------------------------------------------------
; RMASK10                                                                                   $01CCFA
;
; Row loop of RgnBlt for patXor and notPatXor with a small pattern. It inverts the bits that are 1
; in the pattern and in the mask.
;
; In:    as RMASK8
; Out:   it goes to NEXTPAT_RgnBlt
; Uses:  D0-D2, D6, D7, A0, A1, A4, A5. D1, D6, D7, A0 and A1 change for the next row
;---------------------------------------------------------------------------------------------------
RMASK10:
        MOVE.L    D6,D0
        AND.L     (A4)+,D0                      ; pattern through the mask
        EOR.L     D0,(A5)+
        DBF       D2,RMASK10
        BRA.W     NEXTPAT_RgnBlt                ; next row

;---------------------------------------------------------------------------------------------------
; RMASK11                                                                                   $01CD08
;
; Row loop of RgnBlt for patBic and notPatBic with a small pattern. Where the pattern and the mask
; are 1, the pixel becomes the background.
;
; In:    as RMASK9, but D5.L in place of D4: background pixel, repeated
; Out:   it goes to NEXTPAT_RgnBlt
; Uses:  D0-D2, D6, D7, A0, A1, A4, A5. D6, D7, A0 and A1 change for the next row
;---------------------------------------------------------------------------------------------------
RMASK11:
        MOVE.L    (A4)+,D0
        AND.L     D6,D0                         ; pattern through the mask
        MOVE.L    D0,D1
        AND.L     D5,D1                         ; the background where this is 1
        NOT.L     D0
        AND.L     (A5),D0                       ; destination where it is 0
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        DBF       D2,RMASK11
        BRA.W     NEXTPAT_RgnBlt                ; next row

;---------------------------------------------------------------------------------------------------
; RXMASK8                                                                                   $01CD20
;
; Row loop of RgnBlt for patCopy and notPatCopy with a large pattern. The pattern can be wider than
; one long word, thus an offset goes through its row and starts again at the end.
;
; In:    A3.L  address of the pattern
;        A4.L  address of the mask row
;        A5.L  address of the destination row
;        D2.W  long words in the row, minus 1
;        D6.L  high word = first byte in the pattern row, low word = byte offset of the row
;        D7.W  mask for the offset in the row
;        A6.L  frame of StretchBits
; Out:   it goes to NEXTBIGPAT_RgnBlt. D6 has the 2 words in the other order
; Uses:  D0-D2, D6, A0, A1, A3-A5. A0 and A1 change for the next row
; Apple: QuickDraw/RgnBlt.a:1916. Later: a different loop
;---------------------------------------------------------------------------------------------------
RXMASK8:
        ; The row offset is a word with a sign: from $8000 on, this addition goes to an address
        ; before the pattern, also in RXMASK9 to RXMASK11. A later version of Apple uses it without
        ; a sign.
        ADDA.W    D6,A3
        SWAP      D6                            ; D6.W = the offset in the row
RXMASK8.nextLong:
        MOVE.L    0(A3,D6.W),D0
        ADDQ.W    #4,D6
        AND.W     D7,D6                         ; after the end of the row comes its start
        MOVE.L    (A4)+,D1
        AND.L     D1,D0                         ; pattern where the mask is 1
        NOT.L     D1
        AND.L     (A5),D1                       ; destination where the mask is 0
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        DBF       D2,RXMASK8.nextLong
        BRA.W     NEXTBIGPAT_RgnBlt             ; next row

;---------------------------------------------------------------------------------------------------
; RXMASK9                                                                                   $01CD40
;
; Row loop of RgnBlt for patOr and notPatOr with a large pattern. Where the pattern and the mask are
; 1, the pixel becomes the foreground.
;
; In:    as RXMASK8, and D4.L  foreground pixel, repeated
; Out:   it goes to NEXTBIGPAT_RgnBlt
; Uses:  D0-D2, D6, A0, A1, A3-A5. A0 and A1 change for the next row
;---------------------------------------------------------------------------------------------------
RXMASK9:
        ADDA.W    D6,A3                         ; A3 = the row of the pattern
        SWAP      D6                            ; D6.W = the offset in the row
RXMASK9.nextLong:
        MOVE.L    (A4)+,D0
        AND.L     0(A3,D6.W),D0                 ; pattern through the mask
        ADDQ.W    #4,D6
        AND.W     D7,D6                         ; after the end of the row comes its start
        MOVE.L    D0,D1
        AND.L     D4,D1                         ; the color where the pattern is 1
        NOT.L     D0
        AND.L     (A5),D0                       ; destination where it is 0
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        DBF       D2,RXMASK9.nextLong
        BRA.W     NEXTBIGPAT_RgnBlt             ; next row

;---------------------------------------------------------------------------------------------------
; RXMASK10                                                                                  $01CD62
;
; Row loop of RgnBlt for patXor and notPatXor with a large pattern. It inverts the bits that are 1
; in the pattern and in the mask.
;
; In:    as RXMASK8
; Out:   it goes to NEXTBIGPAT_RgnBlt
; Uses:  D0-D2, D6, A0, A1, A3-A5. D1, A0 and A1 change for the next row
;---------------------------------------------------------------------------------------------------
RXMASK10:
        ADDA.W    D6,A3                         ; A3 = the row of the pattern
        SWAP      D6                            ; D6.W = the offset in the row
RXMASK10.nextLong:
        MOVE.L    (A4)+,D0
        AND.L     0(A3,D6.W),D0                 ; pattern through the mask
        ADDQ.W    #4,D6
        AND.W     D7,D6                         ; after the end of the row comes its start
        EOR.L     D0,(A5)+
        DBF       D2,RXMASK10.nextLong
        BRA.W     NEXTBIGPAT_RgnBlt             ; next row

;---------------------------------------------------------------------------------------------------
; RXMASK11                                                                                  $01CD7A
;
; Row loop of RgnBlt for patBic and notPatBic with a large pattern. Where the pattern and the mask
; are 1, the pixel becomes the background.
;
; In:    as RXMASK8, and D5.L  background pixel, repeated
; Out:   it goes to NEXTBIGPAT_RgnBlt
; Uses:  D0-D2, D6, A0, A1, A3-A5. A0 and A1 change for the next row
;---------------------------------------------------------------------------------------------------
RXMASK11:
        ADDA.W    D6,A3                         ; A3 = the row of the pattern
        SWAP      D6                            ; D6.W = the offset in the row
RXMASK11.nextLong:
        MOVE.L    (A4)+,D0
        AND.L     0(A3,D6.W),D0                 ; pattern through the mask
        ADDQ.W    #4,D6
        AND.W     D7,D6                         ; after the end of the row comes its start
        MOVE.L    D0,D1
        AND.L     D5,D1                         ; the background where the pattern is 1
        NOT.L     D0
        AND.L     (A5),D0                       ; destination where it is 0
        OR.L      D1,D0
        MOVE.L    D0,(A5)+
        DBF       D2,RXMASK11.nextLong
        BRA.W     NEXTBIGPAT_RgnBlt             ; next row

;---------------------------------------------------------------------------------------------------
; RADDOVER                                                                                  $01CD9C
;
; Row loop of RgnBlt for addOver. The new pixel has the sum of the colors of source and destination.
; A sum above 65535 loses its carry.
;
; The arithmetic modes except transparent work with colors, one pixel at a time. The color table of
; the device gives red, green and blue of each of the 2 pixel values. The loop adds each part, and
; keeps the high qfInvSize bits of each sum. These bits together are an index into the inverse color
; table, and the byte there is the pixel value nearest to that color.
;
; The loop collects the index in the high word of D0. Each sum goes into the low word, and a shift
; moves its high bits up.
;
; The source and the pattern use the same loop. For a pattern, qfPatHMask keeps the offset D6 in its
; row. For a source, this mask is -1.
;
; In:    A3.L  address of the source or pattern row
;        A4.L  address of the mask row
;        A5.L  address of the destination row
;        D2.W  pixels in the row, minus 1
;        D3.L  the bits from one pixel to the next, negative = to the left
;        D4.L  bit offset of the first pixel in the mask and in the destination
;        D5.W  qfInvSize
;        D6.L  bit offset of the first pixel in the source or pattern
;        D7.W  bits in a pixel
;        A6.L  frame of StretchBits
; Out:   it goes to NXTNEWSRC_RgnBlt
; Uses:  D0-D2, D4, D6, A0-A3, A5. A3 and A5 change for the next row
; Apple: QuickDraw/RgnBlt.a:2205
; Doc:   Inside Macintosh V, Arithmetic Drawing Modes, page V-59
;---------------------------------------------------------------------------------------------------
RADDOVER:
        MOVEA.L   -qfColorTable(A6),A0          ; red of color 0. Each entry of the table has 8 bytes
        MOVE.W    -qfPatHMask(A6),D1
RADDOVER.loopTop:
        AND.W     D1,D6
        BFEXTU    (A4){D4:D7},D0
        BEQ.S     RADDOVER.skip                 ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A0,D0.W*8),A2               ; A2 = color of the source pixel
        BFEXTU    (A5){D4:D7},D0
        LEA       0(A0,D0.W*8),A1               ; A1 = color of the destination pixel
        MOVE.W    (A2)+,D0
        ADD.W     (A1)+,D0                      ; red
        ASL.L     D5,D0
        MOVE.W    (A2)+,D0
        ADD.W     (A1)+,D0                      ; green
        ASL.L     D5,D0
        MOVE.W    (A2)+,D0
        ADD.W     (A1)+,D0                      ; blue
        ASL.L     D5,D0
        SWAP      D0                            ; the index
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table. Its data starts at 6
        BFINS     D0,(A5){D4:D7}                ; the new pixel
RADDOVER.skip:
        ADD.L     D3,D6
        ADD.L     D3,D4
        DBF       D2,RADDOVER.loopTop
        BRA.W     NXTNEWSRC_RgnBlt              ; next row

;---------------------------------------------------------------------------------------------------
; RADDPIN                                                                                   $01CDE8
;
; Row loop of RgnBlt for addPin. It adds the colors as RADDOVER does, but no part of the sum becomes
; larger than the limit in qfWeight. The limit is OpColor of the port, or white for an old port.
;
; In:    as RADDOVER
; Out:   it goes to NXTNEWSRC_RgnBlt
; Uses:  D0-D2, D4, D6, A0-A3, A5. A3 and A5 change for the next row
; Apple: QuickDraw/RgnBlt.a:2378-2409
;---------------------------------------------------------------------------------------------------
RADDPIN:
        MOVEA.L   -qfColorTable(A6),A0
RADDPIN.loopTop:
        AND.W     -qfPatHMask(A6),D6
        BFEXTU    (A4){D4:D7},D0
        BEQ.S     RADDPIN.skip                  ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A0,D0.W*8),A2               ; A2 = color of the source pixel
        BFEXTU    (A5){D4:D7},D0
        LEA       0(A0,D0.W*8),A1               ; A1 = color of the destination pixel
        MOVEQ     #2,D1                         ; 3 parts. qfWeight has them in the opposite order: blue, green, red
RADDPIN.nextColor:
        MOVE.W    (A2)+,D0
        ADD.W     (A1)+,D0
        BCS.S     RADDPIN.tooBig                ; more than 65535
        CMP.W     (-qfWeight.W,A6,D1.W*2),D0
        BLS.S     RADDPIN.notTooBig             ; not more than the limit
RADDPIN.tooBig:
        MOVE.W    (-qfWeight.W,A6,D1.W*2),D0    ; the limit
RADDPIN.notTooBig:
        ASL.L     D5,D0                         ; its high bits go into the index
        DBF       D1,RADDPIN.nextColor
        SWAP      D0
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table
        BFINS     D0,(A5){D4:D7}
RADDPIN.skip:
        ADD.L     D3,D6
        ADD.L     D3,D4
        DBF       D2,RADDPIN.loopTop
        BRA.W     NXTNEWSRC_RgnBlt              ; next row

;---------------------------------------------------------------------------------------------------
; RSUBOVER                                                                                  $01CE3C
;
; Row loop of RgnBlt for subOver. The new pixel has the color of the destination minus that of the
; source. A result below 0 wraps to the high end.
;
; In:    as RADDOVER
; Out:   it goes to NXTNEWSRC_RgnBlt
; Uses:  D0-D2, D4, D6, A0-A3, A5. A3 and A5 change for the next row
; Apple: QuickDraw/RgnBlt.a:2615-2644
;---------------------------------------------------------------------------------------------------
RSUBOVER:
        MOVEA.L   -qfColorTable(A6),A0
        MOVE.W    -qfPatHMask(A6),D1
RSUBOVER.loopTop:
        AND.W     D1,D6
        BFEXTU    (A4){D4:D7},D0
        BEQ.S     RSUBOVER.skip                 ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A0,D0.W*8),A2               ; A2 = color of the source pixel
        BFEXTU    (A5){D4:D7},D0
        LEA       0(A0,D0.W*8),A1               ; A1 = color of the destination pixel
        MOVE.W    (A1)+,D0
        SUB.W     (A2)+,D0                      ; red
        ASL.L     D5,D0
        MOVE.W    (A1)+,D0
        SUB.W     (A2)+,D0                      ; green
        ASL.L     D5,D0
        MOVE.W    (A1)+,D0
        SUB.W     (A2)+,D0                      ; blue
        ASL.L     D5,D0
        SWAP      D0                            ; the index
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table
        BFINS     D0,(A5){D4:D7}
RSUBOVER.skip:
        ADD.L     D3,D6
        ADD.L     D3,D4
        DBF       D2,RSUBOVER.loopTop
        BRA.W     NXTNEWSRC_RgnBlt              ; next row

;---------------------------------------------------------------------------------------------------
; RSUBPIN                                                                                   $01CE88
;
; Row loop of RgnBlt for subPin. It subtracts the color of the source from that of the destination,
; but no part of the result becomes smaller than the limit in qfWeight. The limit is OpColor of the
; port, or black for an old port.
;
; In:    as RADDOVER
; Out:   it goes to NXTNEWSRC_RgnBlt
; Uses:  D0-D2, D4, D6, A0-A3, A5. A3 and A5 change for the next row
; Apple: QuickDraw/RgnBlt.a:2786-2817
;---------------------------------------------------------------------------------------------------
RSUBPIN:
        MOVEA.L   -qfColorTable(A6),A0
RSUBPIN.loopTop:
        AND.W     -qfPatHMask(A6),D6
        BFEXTU    (A4){D4:D7},D0
        BEQ.S     RSUBPIN.skip                  ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A0,D0.W*8),A2               ; A2 = color of the source pixel
        BFEXTU    (A5){D4:D7},D0
        LEA       0(A0,D0.W*8),A1               ; A1 = color of the destination pixel
        MOVEQ     #2,D1                         ; 3 parts. qfWeight has them in the opposite order: blue, green, red
RSUBPIN.nextColor:
        MOVE.W    (A1)+,D0
        SUB.W     (A2)+,D0
        BCS.S     RSUBPIN.tooBig                ; less than 0
        CMP.W     (-qfWeight.W,A6,D1.W*2),D0
        BCC.S     RSUBPIN.notTooBig             ; not less than the limit
RSUBPIN.tooBig:
        MOVE.W    (-qfWeight.W,A6,D1.W*2),D0    ; the limit
RSUBPIN.notTooBig:
        ASL.L     D5,D0                         ; its high bits go into the index
        DBF       D1,RSUBPIN.nextColor
        SWAP      D0
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table
        BFINS     D0,(A5){D4:D7}
RSUBPIN.skip:
        ADD.L     D3,D6
        ADD.L     D3,D4
        DBF       D2,RSUBPIN.loopTop
        BRA.W     NXTNEWSRC_RgnBlt              ; next row

;---------------------------------------------------------------------------------------------------
; RMAX                                                                                      $01CEDC
;
; Row loop of RgnBlt for adMax. Each of red, green and blue becomes the larger of the 2 values in
; source and destination.
;
; In:    as RADDOVER
; Out:   it goes to NXTNEWSRC_RgnBlt
; Uses:  D0-D2, D4, D6, A0-A3, A5. A3 and A5 change for the next row
; Apple: QuickDraw/RgnBlt.a:3026-3065
;---------------------------------------------------------------------------------------------------
RMAX:
        MOVEA.L   -qfColorTable(A6),A0
        MOVE.W    -qfPatHMask(A6),D1
RMAX.loopTop:
        AND.W     D1,D6
        BFEXTU    (A4){D4:D7},D0
        BEQ.S     RMAX.skip                     ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A0,D0.W*8),A2               ; A2 = color of the source pixel
        BFEXTU    (A5){D4:D7},D0
        LEA       0(A0,D0.W*8),A1               ; A1 = color of the destination pixel
        MOVE.W    (A2)+,D0                      ; red
        CMP.W     (A1),D0
        BCC.S     RMAX.gotTheMaxRed
        MOVE.W    (A1),D0
RMAX.gotTheMaxRed:
        ADDQ.W    #2,A1                         ; next: green
        ASL.L     D5,D0
        MOVE.W    (A2)+,D0
        CMP.W     (A1),D0
        BCC.S     RMAX.gotTheMaxGreen
        MOVE.W    (A1),D0
RMAX.gotTheMaxGreen:
        ADDQ.W    #2,A1                         ; next: blue
        ASL.L     D5,D0
        MOVE.W    (A2)+,D0
        CMP.W     (A1),D0
        BCC.S     RMAX.gotTheMaxBlue
        MOVE.W    (A1),D0
RMAX.gotTheMaxBlue:
        ASL.L     D5,D0                         ; the 3 parts are complete
        SWAP      D0
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table
        BFINS     D0,(A5){D4:D7}
RMAX.skip:
        ADD.L     D3,D6
        ADD.L     D3,D4
        DBF       D2,RMAX.loopTop
        BRA.W     NXTNEWSRC_RgnBlt              ; next row

;---------------------------------------------------------------------------------------------------
; RMIN                                                                                      $01CF38
;
; Row loop of RgnBlt for adMin. Each of red, green and blue becomes the smaller of the 2 values in
; source and destination.
;
; In:    as RADDOVER
; Out:   it goes to NXTNEWSRC_RgnBlt
; Uses:  D0-D2, D4, D6, A0-A3, A5. A3 and A5 change for the next row
; Apple: QuickDraw/RgnBlt.a:3225-3264
;---------------------------------------------------------------------------------------------------
RMIN:
        MOVEA.L   -qfColorTable(A6),A0
        MOVE.W    -qfPatHMask(A6),D1
RMIN.loopTop:
        AND.W     D1,D6
        BFEXTU    (A4){D4:D7},D0
        BEQ.S     RMIN.skip                     ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       0(A0,D0.W*8),A2               ; A2 = color of the source pixel
        BFEXTU    (A5){D4:D7},D0
        LEA       0(A0,D0.W*8),A1               ; A1 = color of the destination pixel
        MOVE.W    (A2)+,D0                      ; red
        CMP.W     (A1),D0
        BLS.S     RMIN.gotTheMinRed
        MOVE.W    (A1),D0
RMIN.gotTheMinRed:
        ADDQ.W    #2,A1                         ; next: green
        ASL.L     D5,D0
        MOVE.W    (A2)+,D0
        CMP.W     (A1),D0
        BLS.S     RMIN.gotTheMinGreen
        MOVE.W    (A1),D0
RMIN.gotTheMinGreen:
        ADDQ.W    #2,A1                         ; next: blue
        ASL.L     D5,D0
        MOVE.W    (A2)+,D0
        CMP.W     (A1),D0
        BLS.S     RMIN.gotTheMinBlue
        MOVE.W    (A1),D0
RMIN.gotTheMinBlue:
        ASL.L     D5,D0                         ; the 3 parts are complete
        SWAP      D0
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table
        BFINS     D0,(A5){D4:D7}
RMIN.skip:
        ADD.L     D3,D6
        ADD.L     D3,D4
        DBF       D2,RMIN.loopTop
        BRA.W     NXTNEWSRC_RgnBlt              ; next row

;---------------------------------------------------------------------------------------------------
; RAVG                                                                                      $01CF94
;
; Row loop of RgnBlt for blend. Each of red, green and blue becomes
;
;     source * weight / 65536 + destination * (65536 - weight) / 65536
;
; The weight is OpColor of the port, or 50 % for an old port. ColorMap changes a weight of 0 to 1,
; because 65536 - 0 does not fit in the word of qfNotWeight.
;
; The 2 products use more registers. Thus D3 goes to A0 during the loop, and the index is a word on
; the stack.
;
; In:    as RADDOVER. This loop reads qfInvSize in the frame and not D5
; Out:   it goes to NXTNEWSRC_RgnBlt
; Uses:  D0-D2, D4-D6, A0-A3, A5. A3 and A5 change for the next row
; Apple: QuickDraw/RgnBlt.a:3422
;---------------------------------------------------------------------------------------------------
RAVG:
        MOVEA.L   D3,A0                         ; the step to the next pixel
RAVG.loopTop:
        AND.W     -qfPatHMask(A6),D6
        BFEXTU    (A4){D4:D7},D0
        BEQ.S     RAVG.skip                     ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        LEA       ([-qfColorTable.W,A6],D0.W*8),A2 ; A2 = color of the source pixel
        BFEXTU    (A5){D4:D7},D0
        LEA       ([-qfColorTable.W,A6],D0.W*8),A1 ; A1 = color of the destination pixel
        MOVEQ     #2,D0                         ; 3 parts. qfWeight has them in the opposite order: blue, green, red
        MOVE.W    -qfInvSize(A6),D3
        ADD.W     D3,D3                         ; red goes to the top of the index: 2 * qfInvSize
        CLR.W     -(SP)                         ; the index
RAVG.nextColor:
        MOVE.W    (A2)+,D1
        MULU.W    (-qfWeight.W,A6,D0.W*2),D1
        MOVE.W    (A1)+,D5
        MULU.W    (-qfNotWeight.W,A6,D0.W*2),D5
        ADD.L     D5,D1
        SWAP      D1                            ; divided by 65536
        MOVE.W    -qfRtShift(A6),D5
        LSR.W     D5,D1                         ; only the high qfInvSize bits
        LSL.W     D3,D1
        OR.W      D1,(SP)
        SUB.W     -qfInvSize(A6),D3             ; 1 * qfInvSize for green, 0 for blue
        DBF       D0,RAVG.nextColor
        MOVE.W    (SP)+,D0
        MOVE.B    ([-qfInvColor.W,A6],D0.W,iTTable.W),D0 ; the inverse color table
        BFINS     D0,(A5){D4:D7}
RAVG.skip:
        ADD.L     A0,D6
        ADD.L     A0,D4
        DBF       D2,RAVG.loopTop
        MOVE.L    A0,D3
        BRA.W     NXTNEWSRC_RgnBlt              ; next row

;---------------------------------------------------------------------------------------------------
; RHILITE                                                                                   $01D000
;
; Row loop of RgnBlt that highlights with a solid pattern. In the mask, it exchanges 2 pixel values:
; the background becomes the highlight color, and the highlight color becomes the background. All
; other pixels stay. A second call thus gives the first picture again.
;
; It compares 32 bits at a time. If the pixels of the mask are all background, or all highlight, it
; writes a full long word. Only a mixed long word goes pixel by pixel.
;
; D4 is the color to write and D5 the color to find. After a long word of the highlight color the 2
; change their roles and stay so, also for the next rows: the next long word is probably the same.
;
; In:    A4.L  address of the mask row
;        A5.L  address of the destination row
;        D2.W  long words in the row, minus 1
;        D3.L  one highlight pixel
;        D4.L  highlight pixel, repeated
;        D5.L  background pixel, repeated
;        D6.L  one background pixel
;        D7.W  bits in a pixel
;        A6.L  frame of StretchBits
; Out:   it goes to BUMPV_RgnBlt. D4 and D5 can have the other order
; Uses:  D0-D2, D4, D5, A0, A1, A4, A5. A0 and A1 change for the next row
; Apple: QuickDraw/RgnBlt.a:3863. Later: a different loop, with run lengths
; Doc:   Inside Macintosh V, The Hilite Mode, page V-61
;---------------------------------------------------------------------------------------------------
RHILITE:
        MOVE.L    (A4),D0
        AND.L     D5,D0                         ; the color to find, through the mask
        MOVE.L    (A5),D1
        AND.L     (A4),D1                       ; the destination, through the mask
        CMP.L     D1,D0
        BNE.S     RHILITE.tryOther              ; not all pixels have this color
RHILITE.write:
        MOVE.L    D4,D0                         ; the other color, through the mask
        AND.L     (A4),D0
        MOVE.L    (A4)+,D1
        NOT.L     D1
        AND.L     D1,(A5)                       ; clear these pixels, then put the color there
        OR.L      D0,(A5)+
RHILITE.next:
        DBF       D2,RHILITE
        BRA.W     BUMPV_RgnBlt                  ; next row
        ; Do all pixels have the other color? Then change the roles.
RHILITE.tryOther:
        MOVE.L    (A4),D0
        AND.L     D4,D0
        CMP.L     D1,D0
        BEQ.S     RHILITE.swap                  ; yes
        ; Mixed colors: one pixel at a time, from the right end of the long word.
        MOVEQ     #$20,D1
        SUB.W     D7,D1                         ; bit offset of the last pixel
RHILITE.nextPixel:
        BFEXTU    (A4){D1:D7},D0
        BEQ.S     RHILITE.skip                  ; the mask is 0: keep this pixel
        BFEXTU    (A5){D1:D7},D0
        CMP.W     D6,D0
        BNE.S     RHILITE.notBack               ; not the background
        BFINS     D3,(A5){D1:D7}                ; background becomes highlight
        BRA.S     RHILITE.skip
RHILITE.notBack:
        CMP.W     D3,D0
        BNE.S     RHILITE.skip                  ; another color: it stays
        BFINS     D6,(A5){D1:D7}                ; highlight becomes background
RHILITE.skip:
        SUB.W     D7,D1
        BPL.S     RHILITE.nextPixel
        ADDQ.W    #4,A4
        ADDQ.W    #4,A5
        BRA.S     RHILITE.next
RHILITE.swap:
        EXG       D4,D5
        BRA.S     RHILITE.write

;---------------------------------------------------------------------------------------------------
; RSLOWHILITE                                                                               $01D056
;
; Row loop of RgnBlt that highlights through a source or a pattern. RHILITE does it when a small
; pattern is solid. Where the source pixel is not 0, it exchanges the background and the highlight
; color. It goes pixel by pixel.
;
; In:    as RADDOVER, but D5.L  one highlight pixel
; Out:   it goes to NXTNEWSRC_RgnBlt
; Uses:  D0-D2, D4, D6, A0, A1, A3, A5. A1, A3 and A5 change for the next row
; Apple: QuickDraw/RgnBlt.a:4060. Later: it compares the source with the background and not with 0
;---------------------------------------------------------------------------------------------------
RSLOWHILITE:
        BFEXTU    -qfTransColor(A6){0:D7},D1    ; D1 = one background pixel
        MOVEA.L   D3,A0                         ; the step to the next pixel
        MOVE.W    -qfPatHMask(A6),D3
RSLOWHILITE.nextPixel:
        AND.W     D3,D6
        BFEXTU    (A4){D4:D7},D0
        BEQ.S     RSLOWHILITE.skip              ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        BEQ.S     RSLOWHILITE.skip              ; the source pixel is 0: keep it
        BFEXTU    (A5){D4:D7},D0
        CMP.W     D5,D0
        BNE.S     RSLOWHILITE.notHilite         ; not the highlight color
        BFINS     D1,(A5){D4:D7}                ; highlight becomes background
        BRA.S     RSLOWHILITE.skip
RSLOWHILITE.notHilite:
        CMP.W     D1,D0
        BNE.S     RSLOWHILITE.skip              ; another color: it stays
        BFINS     D5,(A5){D4:D7}                ; background becomes highlight
RSLOWHILITE.skip:
        ADD.L     A0,D6
        ADD.L     A0,D4
        DBF       D2,RSLOWHILITE.nextPixel
        MOVE.L    A0,D3
        BRA.W     NXTNEWSRC_RgnBlt              ; next row

;---------------------------------------------------------------------------------------------------
; RTRANSPARENT                                                                              $01D094
;
; Row loop of RgnBlt for the mode transparent (36). It copies each source pixel that is not of the
; background color.
;
; To go faster over background, it first compares 32 bits of the source with 32 bits of background.
; If they are equal, it skips a full long word of pixels.
;
; This test has 2 faults, and Apple removed it later. To the left, it compares the current pixel and
; those to its right, but then it skips the pixels to its left. They do not get into the copy,
; whatever their color. With a pattern, the 32 bits can go past the end of the pattern row, thus the
; test sees pixels of the next row and not those from the start of this row.
;
; There is one more fault. D5 is not the background of the port, but qfBColor. For a PixPat with
; colors this is 0. Thus the pixels with the value 0 stay out, and the pixels of the background
; color of the port go into the copy. BTRANSPARENT and SLTRANSPARENT use the correct color.
;
; In:    as RADDOVER, but D5.L  qfBColor, the background pixel or 0, repeated
; Out:   it goes to NXTNEWSRC_RgnBlt
; Uses:  D0-D2, D4, D6, A0-A3, A5. A3 and A5 change for the next row
; Apple: QuickDraw/RgnBlt.a:4110-4139 without the test. QuickDraw/Patches/QDciPatchROM.a:938 has the
;        reason
;---------------------------------------------------------------------------------------------------
RTRANSPARENT:
        MOVE.W    -qfPatHMask(A6),D1
        MOVEA.W   -qfPixInLong(A6),A0           ; pixels in a long word
        MOVEA.W   -qfLongBump(A6),A2            ; 32 or -32
        BFEXTU    D5{0:D7},D0
        MOVEA.L   D0,A1                         ; A1 = one background pixel
RTRANSPARENT.loopTop:
        AND.W     D1,D6
        BFEXTU    (A3){D6:32},D0
        CMP.L     D0,D5
        BEQ.S     RTRANSPARENT.skipLong         ; all background: skip a long word
        BFEXTU    (A4){D4:D7},D0
        BEQ.S     RTRANSPARENT.skip             ; the mask is 0: keep this pixel
        BFEXTU    (A3){D6:D7},D0
        CMPA.L    D0,A1
        BEQ.S     RTRANSPARENT.skip             ; background: keep the destination
        BFINS     D0,(A5){D4:D7}
RTRANSPARENT.skip:
        ADD.L     D3,D6
        ADD.L     D3,D4
        DBF       D2,RTRANSPARENT.loopTop
        BRA.W     NXTNEWSRC_RgnBlt              ; next row
RTRANSPARENT.skipLong:
        ADD.L     A2,D6
        ADD.L     A2,D4
        SUB.W     A0,D2                         ; that many pixels less
        BGE.S     RTRANSPARENT.loopTop
        BRA.W     NXTNEWSRC_RgnBlt              ; next row
