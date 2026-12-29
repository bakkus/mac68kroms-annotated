; RgnOp.s
; The center of all region operations
; $026178-$0263AA
;
; The start of StdPoly.s also tells about this file.
;
; FAULTS. RgnOp, UPDATEA and Expand have faults.

;---------------------------------------------------------------------------------------------------
; RgnOp                                                                                     $026178
;
; The center of all region operations. It calculates the intersection, difference, union or
; exclusive OR of two regions, or moves the left and right edges of one region. The result is a
; sorted list of inversion points, which PackRgn can make into a region.
;
; The routine goes down through the rows of A and B together. A row is a sorted list of h values,
; where the state changes between "in" and "not in", with $7FFF at the end. The data of a region
; only has the differences from row to row, thus XorScan adds them to the row before. At each v
; where A or B changes, the routine calculates the row of the result from the rows of A and B. The
; differences from the last row of the result are the new inversion points.
;
; FUNCTION RgnOp(rgnA, rgnB: RgnHandle; bufHandle: Handle; maxBytes, op, dh: INTEGER; okGrow:
; BOOLEAN): INTEGER
;
; In:    20(SP).L  rgnA
;        16(SP).L  rgnB
;        12(SP).L  handle of the buffer for the points
;        10(SP).W  size of the buffer in bytes
;        8(SP).W   operation: 0 = intersection, 2 = A minus B, 4 = union, 6 = exclusive OR, 8 =
;                  inset of A
;        6(SP).W   distance for the inset
;        4(SP).B   TRUE = the buffer can become larger. FALSE = stop when the buffer is full.
; Out:   24(SP).W  number of points. If memory is full, SetHSize stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/RgnOp.a:43-340. Later: the size of the buffer without a sign
;---------------------------------------------------------------------------------------------------
RgnOp:
        LINK.W    A6,#-ropSaveSP
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.L    SP,-ropSaveSP(A6)
        ; Get the data of A and B. For a rectangle, Expand makes the data that a different region
        ; has.
        LEA       -ropFake(A6),A2
        LEA       ropRgnA(A6),A0
        BSR.W     Expand
        MOVEA.L   A0,A3                         ; A3 = data of A
        LEA       ropRgnB(A6),A0
        BSR.W     Expand
        MOVEA.L   A0,A4                         ; A4 = data of B
        ; Select the routine for the operation.
        LEA       SectScan(PC),A0
        MOVE.W    ropOp(A6),D0
        BEQ.S     RgnOp.haveProc                ; 0: intersection
        LEA       DiffScan(PC),A0
        SUBQ.W    #2,D0
        BEQ.S     RgnOp.haveProc                ; 2: A minus B
        LEA       UnionScan(PC),A0
        SUBQ.W    #2,D0
        BEQ.S     RgnOp.haveProc                ; 4: union
        LEA       XorScan(PC),A0
        SUBQ.W    #2,D0
        BEQ.S     RgnOp.haveProc                ; 6: exclusive OR
        LEA       InsetScan(PC),A0              ; 8: inset
RgnOp.haveProc:
        MOVE.L    A0,-ropScanProc(A6)
        ; Make 5 buffers of the same size on the stack, one for each row. They get the free space of
        ; the stack without 1024 bytes. The JSR goes directly to the routine, not through the trap
        ; dispatcher.
        MOVEA.L   OSTable+4*$65,A0              ; _StackSpace ($A065)
        JSR       (A0)
        SUBI.L    #$400,D0                      ; D0 = free bytes of the stack, minus 1024
        CMPI.L    #$C8,D0                       ; 200 bytes or more are free
        BGE.S     RgnOp.STKOK1
        MOVE.W    #$28,D0                       ; too small: 40 bytes for each buffer, with no more checks
        BRA.S     RgnOp.ALLOC
RgnOp.STKOK1:
        DIVS.W    #5,D0
        BVC.S     RgnOp.STKOK2                  ; no overflow: the result fits into a word
        MOVE.W    #$7530,D0                     ; the result is above 32767: 30000 bytes for each buffer
RgnOp.STKOK2:
        BCLR      #0,D0                         ; an even number of bytes
RgnOp.ALLOC:
        SUBA.W    D0,SP
        MOVE.L    SP,-ropScan1(A6)
        SUBA.W    D0,SP
        MOVE.L    SP,-ropScan2(A6)
        SUBA.W    D0,SP
        MOVE.L    SP,-ropScan3(A6)
        SUBA.W    D0,SP
        MOVE.L    SP,-ropScan4(A6)
        SUBA.W    D0,SP
        MOVE.L    SP,-ropScan5(A6)
        MOVEA.L   ropBuffer(A6),A0
        MOVEA.L   (A0),A0
        MOVE.L    A0,-ropBufPtr(A6)
        ANDI.W    #$FFF8,ropMaxBytes(A6)        ; the loop below writes 2 points at a time
        ; A fault: ADDA.W extends the sign of the word. If the size is $8000 or more, the limit is
        ;          below the start of the buffer, and each pair of points calls SetHSize. The size
        ;          goes up by 256 each time, and SetHSize gets only its low word. After $FFFF the
        ;          block gets less than 256 bytes, too small for the points in it. DoRgnOp gives
        ;          such a size for 2 regions with 16384 bytes together. A later version has a
        ;          correction, with the date 1987-11-22 (QuickDraw/RgnOp.a:17-18). A patch of the
        ;          system also corrects this: when _StackSpace returns to this routine, the patch
        ;          does this part in its place (QuickDraw/Patches/QuickDrawPatches.a:257-276).
        ADDA.W    ropMaxBytes(A6),A0
        MOVE.L    A0,-ropBufLimit(A6)
        ; D4 = the row of A, D5 = the row of B, D6 = the row of the result, D7 = a free buffer. All
        ; rows are empty at the start.
        MOVEA.L   -ropScan1(A6),A0
        MOVE.L    A0,D4
        MOVE.W    #$7FFF,D0                     ; end mark
        MOVE.W    D0,(A0)
        MOVEA.L   -ropScan2(A6),A0
        MOVE.L    A0,D5
        MOVE.W    D0,(A0)
        MOVEA.L   -ropScan3(A6),A0
        MOVE.L    A0,D6
        MOVE.W    D0,(A0)
        MOVEA.L   -ropScan4(A6),A0
        MOVE.L    A0,D7
        MOVE.W    (A3)+,-ropNextA(A6)           ; first v of A
        MOVE.W    (A4)+,-ropNextB(A6)           ; first v of B
        CMPI.W    #8,ropOp(A6)
        BNE.S     RgnOpNextV                    ; not the inset
        MOVE.W    D0,-ropNextB(A6)              ; the inset does not use B: B is at its end
RgnOpNextV:
        ; The main loop. Go to the next v where A or B changes.
        MOVE.W    -ropNextA(A6),D0
        CMP.W     -ropNextB(A6),D0
        BEQ.S     RgnOpBoth                     ; A and B change at this v
        BGT.S     RgnOpStepB                    ; only B changes
        BSR.S     UPDATEA                       ; only A changes
        BRA.S     RgnOpCalc

;---------------------------------------------------------------------------------------------------
; UPDATEA                                                                                   $02626A
;
; Gets the next row of region A for RgnOp. It adds the changes of this row to the row before.
; Because XorScan cannot write into its own source, the result goes into the free buffer, and the
; two buffers change their functions.
;
; In:    A3  data of A, after the v of the new row
;        D4  buffer with the row of A
;        D7  free buffer
;        A6  frame of RgnOp
; Out:   A3  data of A, after the v of the subsequent row
;        D4  buffer with the new row of A
;        D7  free buffer
;        ropVert, ropNextA  v of the new row and of the subsequent row
; Uses:  D0, D1, D4, D7, A0-A3
; Apple: QuickDraw/Classic/RgnOp.m.a:187-280
;---------------------------------------------------------------------------------------------------
UPDATEA:
        MOVE.W    -ropNextA(A6),-ropVert(A6)
        MOVEA.L   A3,A0                         ; changes
        MOVEA.L   D4,A1                         ; the row before
        MOVEA.L   D7,A2                         ; destination
        JSR       XorScan(PC)
        MOVEA.L   A0,A3                         ; after the end mark
        MOVE.W    (A3)+,-ropNextA(A6)
        EXG       D4,D7                         ; the new row is in D4
        RTS
RgnOpBoth:
        ; RgnOp continues here. A and B change at the same v, or A and B are at their end.
        CMPI.W    #$7FFF,D0
        BEQ.W     RgnOpDone                     ; the two regions are at their end: ready
        BSR.S     UPDATEA
RgnOpStepB:
        ; In QuickDraw 1984 this is UPDATEB (RgnOp.a:174).
        ; Get the next row of B, as UPDATEA does it for A.
        MOVE.W    -ropNextB(A6),-ropVert(A6)
        MOVEA.L   A4,A0
        MOVEA.L   D5,A1
        MOVEA.L   D7,A2
        JSR       XorScan(PC)
        MOVEA.L   A0,A4                         ; after the end mark
        MOVE.W    (A4)+,-ropNextB(A6)
        EXG       D7,D5                         ; the new row is in D5
RgnOpCalc:
        ; Calculate the row of the result from the rows of A and B. RTS jumps to the routine of the
        ; operation, and this routine returns to the PEA address.
        MOVEA.L   D4,A0                         ; row of A
        MOVEA.L   D5,A1                         ; row of B
        MOVEA.L   D7,A2                         ; destination
        MOVE.W    ropInset(A6),D2               ; only for the inset
        PEA       UPDATEA.changes(PC)
        MOVE.L    -ropScanProc(A6),-(SP)
        RTS
        ; Find the differences from the last row of the result. They are the inversion points of
        ; this v.
UPDATEA.changes:
        MOVEA.L   D7,A0                         ; new row of the result
        MOVEA.L   D6,A1                         ; last row of the result
        MOVEA.L   -ropScan5(A6),A2
        JSR       XorScan(PC)
        EXG       D7,D6                         ; the new row is in D6
        ; Write the points. D0 has v in its high word, and each h comes into its low word.
        MOVEA.L   -ropScan5(A6),A0
        MOVEA.L   -ropBufPtr(A6),A1
        MOVEA.L   -ropBufLimit(A6),A2
        MOVE.L    -ropVert(A6),D0
        BRA.S     UPDATEA.OUTTEST
UPDATEA.nextPair:
        MOVE.W    (A0)+,D0                      ; left h
        MOVE.L    D0,(A1)+
        MOVE.W    (A0)+,D0                      ; right h
        MOVE.L    D0,(A1)+
UPDATEA.OUTTEST:
        CMPA.L    A2,A1                         ; is there space in the buffer?
        BCS.S     UPDATEA.spaceOk               ; there is space for 2 more points
        TST.B     ropCanGrow(A6)
        BEQ.W     RgnOpFull                     ; not permitted: stop with the points that are there
        ; The buffer is full. Make it 256 bytes larger. SetHSize can move memory, thus change the 4
        ; addresses into offsets first, and back after the call.
        MOVE.L    A0,D1                         ; keep the address in the row buffer, which is on the stack
        MOVEA.L   ropRgnA(A6),A0
        SUBA.L    (A0),A3
        MOVEA.L   ropRgnB(A6),A0
        SUBA.L    (A0),A4
        MOVEA.L   ropBuffer(A6),A0
        SUBA.L    (A0),A1
        SUBA.L    (A0),A2                       ; size of the buffer
        ADDA.W    #$100,A2
        MOVEM.L   D0-D2/A0-A2,-(SP)
        MOVE.L    A0,-(SP)                      ; handle of the buffer
        MOVE.W    A2,-(SP)                      ; the low word of the new size. $10000 becomes 0, and the block is then too small
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D0-D2/A0-A2
        MOVEA.L   ropRgnA(A6),A0
        ADDA.L    (A0),A3
        MOVEA.L   ropRgnB(A6),A0
        ADDA.L    (A0),A4
        MOVEA.L   ropBuffer(A6),A0
        ADDA.L    (A0),A1
        ADDA.L    (A0),A2
        MOVE.L    A2,-ropBufLimit(A6)
        MOVEA.L   D1,A0
UPDATEA.spaceOk:
        CMPI.W    #$7FFF,(A0)                   ; end mark of the row
        BNE.S     UPDATEA.nextPair
        MOVE.L    A1,-ropBufPtr(A6)
        BRA.W     RgnOpNextV

;---------------------------------------------------------------------------------------------------
; Expand                                                                                    $026340
;
; Gives the address of the data of a region. A rectangular region has no data, thus the routine
; makes the data for it: 2 rows with the same 2 points. It also puts the address of a pointer to
; this copy in place of the handle, because RgnOp uses the handle again when the buffer moves.
;
; $7FFF is the end mark, thus it cannot be a coordinate in this data. If the right side or the
; bottom is $7FFF, the routine writes $7FFE in its place. In row 2 the right side stays $7FFF.
;
; In:    A0  address of the argument with the region
;        A2  free area in the frame of RgnOp, 22 bytes
; Out:   A0  address of the data, the first v
;        A2  22 higher if the region is a rectangle
; Uses:  D0, A0-A2
; Apple: QuickDraw/RgnOp.a:300-329
;---------------------------------------------------------------------------------------------------
Expand:
        MOVEA.L   (A0),A1
        MOVEA.L   (A1),A1                       ; data of the region
        CMPI.W    #rgnData,(A1)                 ; rgnSize
        BNE.S     Expand.hasData                ; not a rectangle: it has data
        MOVE.L    A2,(A0)                       ; the new handle
        ; The copy has no size and no bounds. Its pointer is 6 bytes below the handle, so that
        ; rgnData (10) gives the first word after the handle.
        LEA       4-rgnData(A2),A0
        MOVE.L    A0,(A2)+
        MOVE.L    rgnBBox(A1),(A2)+             ; v = top, h = left
        MOVE.W    rgnBBox+right(A1),(A2)        ; h = right
        MOVE.W    #$7FFF,D0                     ; the end mark
        CMP.W     (A2)+,D0
        BNE.S     Expand.endRow1                ; it is not the end mark
        SUBQ.W    #1,-2(A2)                     ; $7FFE
Expand.endRow1:
        MOVE.W    D0,(A2)+                      ; end mark of the row
        MOVE.W    rgnBBox+bottom(A1),(A2)       ; v = bottom
        CMP.W     (A2)+,D0
        BNE.S     Expand.row2                   ; it is not the end mark
        SUBQ.W    #1,-2(A2)                     ; $7FFE
Expand.row2:
        MOVE.W    rgnBBox+left(A1),(A2)+
        MOVE.W    rgnBBox+right(A1),(A2)+
        MOVE.W    D0,(A2)+                      ; end mark of the row
        MOVE.W    D0,(A2)+                      ; end mark of the region
        MOVEA.L   A0,A1
Expand.hasData:
        LEA       rgnData(A1),A0
        RTS
RgnOpFull:
        ; The end of RgnOp. It comes here if the buffer is full and cannot become larger.
        MOVE.L    A1,-ropBufPtr(A6)
RgnOpDone:
        ; RgnOp comes here at the end of the two regions.
        MOVE.L    -ropBufPtr(A6),D0
        MOVEA.L   ropBuffer(A6),A0
        SUB.L     (A0),D0                       ; number of bytes in the buffer
        LSR.W     #2,D0                         ; 4 bytes for each point
        MOVE.W    D0,ropResult(A6)
        MOVEA.L   -ropSaveSP(A6),SP             ; removes the row buffers
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        RTD       #$14
