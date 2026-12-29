; DrawSlab.s
; Draws one row between 2 coordinates. SlabMode and FastSlabMode select its loop
;
; The start of InitCursor.s also tells about this file.
;
; FAULTS. DrawSlab has a fault.

;---------------------------------------------------------------------------------------------------
; DrawSlab
;
; Draws a horizontal line of pixels with the pattern, through a mask row. It first cuts the line at
; the sides of a rectangle. Then it calculates the edge masks and jumps to the loop for the mode,
; whose address is in A4.
;
; SlabMode or FastSlabMode gives the address. The loop starts with the condition codes of the number
; of words, and its RTS returns to the caller of DrawSlab.
;
; In:    D1.W  the left coordinate
;        D2.W  the right coordinate, this pixel is not in the line
;        D6.W  the pattern for this row
;        A0.L  MASKTAB
;        A1.L  the start of the row in the bitmap
;        A2.L  the start of the row in the mask
;        A3.L  the rectangle
;        A4.L  the loop for the mode
; Out:   the row in the bitmap
; Uses:  D0-D3, A1, A2
; Apple: QuickDraw/Classic/Util.m.a:655-713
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
        ; Get the masks for the edges and the number of words.
        MOVEQ     #$F,D3
        MOVE.W    D1,D0
        AND.W     D3,D1
        ADD.W     D1,D1
        MOVE.W    maskTabLeft(A0,D1.W),D1       ; D1 = the left mask
        AND.W     D2,D3
        ADD.W     D3,D3
        MOVE.W    0(A0,D3.W),D3                 ; D3 = the right mask
        ASR.W     #4,D2                         ; pixels to words
        ASR.W     #4,D0
        SUB.W     D0,D2                         ; D2 = the words from the first to the last, 1 too many if D3 = 0
        ADD.W     D0,D0
        ADDA.W    D0,A1                         ; the first word in the bitmap
        ADDA.W    D0,A2                         ; the first word in the mask
        TST.W     D2
        JMP       (A4)                          ; the loop uses these condition codes
DrawSlab.DONESLAB:
        RTS
SlabCopyLast:
        ; The 4 loops for the modes have their entry at the end, at the test of the number of words.
        ; 0 means that this word is the last one, and the loop goes back to the instruction that
        ; adds the right mask. A negative number ends the loop.
        AND.W     D3,D1                         ; the last word: use the right mask also
SlabCopyNext:
        ; In QuickDraw 1984 this is NEXT8 (Util.a:691).
        MOVE.W    D6,D0
        AND.W     (A2)+,D1                      ; D1 = the pixels to change
        AND.W     D1,D0
        NOT.W     D1                            ; the pixels to keep
        AND.W     (A1),D1
        OR.W      D0,D1
        MOVE.W    D1,(A1)+
        MOVEQ     #-1,D1                        ; all pixels, after the first word
        SUBQ.W    #1,D2

;---------------------------------------------------------------------------------------------------
; SlabCopy
;
; The loop of DrawSlab for the modes patCopy and notPatCopy: the pattern replaces the pixels.
;
; In:    D1.W  the left mask
;        D2.W  the number of words less 1, with its condition codes
;        D3.W  the right mask
;        D6.W  the pattern
;        A1.L  the bitmap
;        A2.L  the mask row
; Out:   the row in the bitmap
; Uses:  D0-D2, A1, A2
; Name:  ours, MASK8 in Util.m.a:746
; Apple: QuickDraw/Classic/Util.m.a:736-748
;---------------------------------------------------------------------------------------------------
SlabCopy:
        BGT.S     SlabCopyNext
        BEQ.S     SlabCopyLast
        RTS                                     ; the row is complete
SlabOrLast:
        ; In QuickDraw 1984 this is END9 (Util.a:709).
        AND.W     D3,D1
SlabOrNext:
        ; In QuickDraw 1984 this is NEXT9 (Util.a:710).
        AND.W     D6,D1
        AND.W     (A2)+,D1
        OR.W      D1,(A1)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2

;---------------------------------------------------------------------------------------------------
; SlabOr
;
; The loop of DrawSlab for the modes patOr and notPatOr: the black pixels of the pattern become
; black in the bitmap.
;
; In:    as for SlabCopy
; Out:   the row in the bitmap
; Uses:  D1, D2, A1, A2
; Name:  ours, MASK9 in Util.m.a:761
; Apple: QuickDraw/Classic/Util.m.a:755-763
;---------------------------------------------------------------------------------------------------
SlabOr:
        BGT.S     SlabOrNext
        BEQ.S     SlabOrLast
        RTS
SlabXorLast:
        ; In QuickDraw 1984 this is END10 (Util.a:724).
        AND.W     D3,D1
SlabXorNext:
        ; In QuickDraw 1984 this is NEXT10 (Util.a:725).
        AND.W     D6,D1
        AND.W     (A2)+,D1
        EOR.W     D1,(A1)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2

;---------------------------------------------------------------------------------------------------
; SlabXor
;
; The loop of DrawSlab for the modes patXor and notPatXor: the black pixels of the pattern invert
; the bitmap.
;
; In:    as for SlabCopy
; Out:   the row in the bitmap
; Uses:  D1, D2, A1, A2
; Name:  ours, MASK10 in Util.m.a:776
; Apple: QuickDraw/Classic/Util.m.a:770-778
;---------------------------------------------------------------------------------------------------
SlabXor:
        BGT.S     SlabXorNext
        BEQ.S     SlabXorLast
        RTS
SlabBicLast:
        ; In QuickDraw 1984 this is END11 (Util.a:739).
        AND.W     D3,D1
SlabBicNext:
        ; In QuickDraw 1984 this is NEXT11 (Util.a:740).
        AND.W     D6,D1
        AND.W     (A2)+,D1
        NOT.W     D1
        AND.W     D1,(A1)+
        MOVEQ     #-1,D1
        SUBQ.W    #1,D2

;---------------------------------------------------------------------------------------------------
; SlabBic
;
; The loop of DrawSlab for the modes patBic and notPatBic: the black pixels of the pattern become
; white in the bitmap.
;
; In:    as for SlabCopy
; Out:   the row in the bitmap
; Uses:  D1, D2, A1, A2
; Name:  ours, MASK11 in Util.m.a:792
; Apple: QuickDraw/Classic/Util.m.a:785-794
;
;---------------------------------------------------------------------------------------------------
SlabBic:
        BGT.S     SlabBicNext
        BEQ.S     SlabBicLast
        RTS

;---------------------------------------------------------------------------------------------------
; SlabMode
;
; Gives the loop of DrawSlab for a pattern mode. Only bits 0 and 1 of the mode are important,
; because PatExpand does the inversion that bit 2 asks for.
;
; In:    D2.W  the mode
; Out:   A4.L  the address of the loop
; Uses:  D2, A4
; Apple: QuickDraw/Classic/Util.m.a:796-813
;---------------------------------------------------------------------------------------------------
SlabMode:
        ANDI.W    #3,D2
        LEA       SlabMode.loops(PC),A4
        MOVE.B    0(A4,D2.W),D2                 ; the distance from the loop to the table
        SUBA.W    D2,A4
        RTS
SlabMode.loops:                                 ; the distance back to each loop
        DC.B      SlabMode.loops-SlabCopy       ; patCopy
        DC.B      SlabMode.loops-SlabOr         ; patOr
        DC.B      SlabMode.loops-SlabXor        ; patXor
        DC.B      SlabMode.loops-SlabBic        ; patBic

;---------------------------------------------------------------------------------------------------
; FAST8
;
; The fast loop of DrawSlab for black. It needs no pattern and no mask row, because the pattern is
; black and the clip area is a rectangle.
;
; In:    D1.W  the left mask
;        D2.W  the number of words less 1, with its condition codes
;        D3.W  the right mask
;        A1.L  the bitmap
; Out:   the row in the bitmap
; Uses:  D1-D3, A1
; Apple: QuickDraw/Classic/Util.m.a:820-831
;---------------------------------------------------------------------------------------------------
FAST8:
        BEQ.S     FAST8.MERGE8                  ; all pixels are in one word
        OR.W      D1,(A1)+
        SUBQ.W    #2,D2
        BLT.S     FAST8.LAST8                   ; no full word
        MOVEQ     #-1,D1
FAST8.LOOP8:
        MOVE.W    D1,(A1)+
        DBF       D2,FAST8.LOOP8
FAST8.MERGE8:
        AND.W     D1,D3                         ; after the loop, D1 is all ones: no change to D3
FAST8.LAST8:
        OR.W      D3,(A1)+
        RTS

;---------------------------------------------------------------------------------------------------
; FAST10
;
; The fast loop of DrawSlab for XOR with black: it inverts the pixels.
;
; In:    as for FAST8
; Out:   the row in the bitmap
; Uses:  D2, D3, A1
; Apple: QuickDraw/Classic/Util.m.a:834-845
;---------------------------------------------------------------------------------------------------
FAST10:
        BEQ.S     FAST10.MERGE10                ; all pixels are in one word
        EOR.W     D1,(A1)+
        SUBQ.W    #2,D2
        BLT.S     FAST10.LAST10                 ; no full word
FAST10.LOOP10:
        NOT.W     (A1)+
        DBF       D2,FAST10.LOOP10
        BRA.S     FAST10.LAST10
FAST10.MERGE10:
        AND.W     D1,D3                         ; one word: use the two masks
FAST10.LAST10:
        EOR.W     D3,(A1)+
        RTS

;---------------------------------------------------------------------------------------------------
; FAST11
;
; The fast loop of DrawSlab for white.
;
; In:    as for FAST8
; Out:   the row in the bitmap
; Uses:  D1-D3, A1
; Apple: QuickDraw/Classic/Util.m.a:848-861
;---------------------------------------------------------------------------------------------------
FAST11:
        BEQ.S     FAST11.MERGE11                ; all pixels are in one word
        NOT.W     D1
        AND.W     D1,(A1)+
        SUBQ.W    #2,D2
        BLT.S     FAST11.LAST11                 ; no full word
FAST11.LOOP11:
        CLR.W     (A1)+
        DBF       D2,FAST11.LOOP11
        BRA.S     FAST11.LAST11
FAST11.MERGE11:
        AND.W     D1,D3                         ; one word: use the two masks
FAST11.LAST11:
        NOT.W     D3
        AND.W     D3,(A1)+
        RTS

;---------------------------------------------------------------------------------------------------
; FastSlabMode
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
        LEA       FastSlabMode.loops(PC),A4
        MOVE.B    0(A4,D2.W),D2                 ; the distance from the loop to the table
        SUBA.W    D2,A4
        RTS
FastSlabMode.loops:                             ; the distance back to each loop
        DC.B      FastSlabMode.loops-FAST8      ; 0 = black
        DC.B      FastSlabMode.loops-FAST10     ; 1 = XOR
        DC.B      FastSlabMode.loops-FAST11     ; 2 = white
        DC.B      0                             ; no mode 3, this byte makes the length even
