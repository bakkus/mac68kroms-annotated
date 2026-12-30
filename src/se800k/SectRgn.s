; SectRgn.s
; Operations with 2 regions: SectRgn, UnionRgn, DiffRgn and XorRgn
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SectRgn
;
; Makes the intersection of two regions: the area that is in A and in B. This entry and the 3
; entries after it only set the operation. DoRgnOp does all other work.
;
; PROCEDURE SectRgn(srcRgnA, srcRgnB, dstRgn: RgnHandle)
;
; In:    12(SP).L  srcRgnA
;        8(SP).L   srcRgnB
;        4(SP).L   dstRgn, the region that gets the result. It can be one of the sources.
; Out:   none. If memory is full, NewHandle or SetHSize stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:664-674
;---------------------------------------------------------------------------------------------------
SectRgn:
        MOVEQ     #0,D0                         ; operation: intersection
        BRA.S     DoRgnOp

;---------------------------------------------------------------------------------------------------
; UnionRgn
;
; Makes the union of two regions: the area that is in A, in B, or in both.
;
; PROCEDURE UnionRgn(srcRgnA, srcRgnB, dstRgn: RgnHandle)
;
; In:    the same as SectRgn
; Out:   none. If memory is full, NewHandle or SetHSize stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:678-685
;---------------------------------------------------------------------------------------------------
UnionRgn:
        MOVEQ     #4,D0                         ; operation: union
        BRA.S     DoRgnOp

;---------------------------------------------------------------------------------------------------
; DiffRgn
;
; Makes the difference of two regions: the area that is in A and not in B.
;
; PROCEDURE DiffRgn(srcRgnA, srcRgnB, dstRgn: RgnHandle)
;
; In:    the same as SectRgn
; Out:   none. If memory is full, NewHandle or SetHSize stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:689-695
;---------------------------------------------------------------------------------------------------
DiffRgn:
        MOVEQ     #2,D0                         ; operation: A minus B
        BRA.S     DoRgnOp

;---------------------------------------------------------------------------------------------------
; XorRgn
;
; Makes the exclusive OR of two regions: the area that is in A or in B, but not in both.
;
; PROCEDURE XorRgn(srcRgnA, srcRgnB, dstRgn: RgnHandle)
;
; In:    the same as SectRgn
; Out:   none. If memory is full, NewHandle or SetHSize stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:699-706
;---------------------------------------------------------------------------------------------------
XorRgn:
        MOVEQ     #6,D0                         ; operation: exclusive OR
        ; Apple's source has BRA.S DoRgnOp here. A BRA.S cannot go to the next instruction, thus the
        ; ROM has a NOP.
        NOP

;---------------------------------------------------------------------------------------------------
; DoRgnOp
;
; Calculates the intersection, difference, union or exclusive OR of two regions. First it looks for
; the easy cases, where the result is empty, a rectangle, or a copy of one source. For all other
; cases, RgnOp makes the points of the result and PackRgn makes a region from them.
;
; In:    D0.W      operation: 0 = intersection, 2 = A minus B, 4 = union, 6 = exclusive OR
;        12(SP).L  srcRgnA
;        8(SP).L   srcRgnB
;        4(SP).L   dstRgn
; Out:   none. If memory is full, NewHandle or SetHSize stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:732-854
;---------------------------------------------------------------------------------------------------
DoRgnOp:
        LINK.W    A6,#-8                        ; space for one Rect
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.W    D0,D5                         ; operation
        MOVEA.L   dopRgnA(A6),A2                ; srcRgnA
        MOVEA.L   dopRgnB(A6),A3                ; srcRgnB
        MOVEA.L   dopDstRgn(A6),A4
        MOVEQ     #2,D7                         ; 2 = A minus B, also the bit that the test below needs
        ; Easy case 1: A and B are the same region.
        CLR.B     -(SP)                         ; space for the result
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        JSR       EqualRgn(PC)
        TST.B     (SP)+
        BEQ.S     DoRgnOp.notSame               ; they are different
        ; Bit 1 of the operation is 0 for the intersection and the union: the result is A. It is 1
        ; for the difference and the exclusive OR: the result is empty.
        AND.W     D7,D5
        BNE.S     DoRgnOp.ZERO
DoRgnOp.COPY:
        MOVE.L    A2,-(SP)                      ; srcRgnA
        MOVE.L    A4,-(SP)                      ; dstRgn
        JSR       CopyRgn(PC)
        BRA.S     DoRgnOp.JDONE
DoRgnOp.ZERO:
        MOVE.L    A4,-(SP)                      ; make the result empty
        JSR       SetEmptyRgn(PC)
        BRA.S     DoRgnOp.JDONE
        ; Easy case 2: A minus B, where B is empty. The result is A.
DoRgnOp.notSame:
        MOVEA.L   (A2),A0                       ; A0 = data of A
        MOVEA.L   (A3),A1                       ; A1 = data of B
        CMP.W     D7,D5
        BGT.S     DoRgnOp.UNIXOR                ; union or exclusive OR
        BLT.S     DoRgnOp.BBOXES                ; intersection
        MOVE.W    rgnBBox+left(A1),D0
        CMP.W     rgnBBox+right(A1),D0
        BGE.S     DoRgnOp.COPY                  ; B is empty
        ; Easy case 3: intersection or difference, and the bounds do not touch. The intersection is
        ; empty, the difference is A.
DoRgnOp.BBOXES:
        PEA       rgnBBox(A0)
        PEA       rgnBBox(A1)
        MOVE.W    D7,-(SP)                      ; 2 rectangles
        PEA       -dopMinRect(A6)               ; the intersection of the bounds
        JSR       RSect(PC)
        BNE.S     DoRgnOp.NOTEMPTY              ; the bounds touch
        TST.W     D5                            ; intersection?
        BEQ.S     DoRgnOp.ZERO
        BRA.S     DoRgnOp.COPY
        ; Easy case 4: the intersection of 2 rectangles. RSect calculated it above.
DoRgnOp.NOTEMPTY:
        MOVEA.L   (A2),A0
        MOVEA.L   (A3),A1
        TST.W     D5
        BNE.S     DoRgnOp.NOTEASY               ; A minus B
        MOVEQ     #rgnData,D0
        CMP.W     (A0),D0                       ; rgnSize of A
        BNE.S     DoRgnOp.NOTEASY
        CMP.W     (A1),D0                       ; rgnSize of B
        BNE.S     DoRgnOp.NOTEASY
        MOVE.L    A4,-(SP)                      ; dstRgn
        PEA       -dopMinRect(A6)
        JSR       RectRgn(PC)
DoRgnOp.JDONE:
        BRA.S     DoRgnOp.DONE                  ; the exit is too far for the short branches above
        ; Easy case 5: union or exclusive OR, and one region is empty. The result is the other
        ; region.
DoRgnOp.UNIXOR:
        MOVE.W    rgnBBox+left(A1),D0
        CMP.W     rgnBBox+right(A1),D0
        BGE.S     DoRgnOp.COPY                  ; B is empty
        MOVE.W    rgnBBox+left(A0),D0
        CMP.W     rgnBBox+right(A0),D0
        BLT.S     DoRgnOp.NOTEASY               ; A is not empty
        MOVEA.L   A3,A2                         ; copy B in place of A
        BRA.S     DoRgnOp.COPY
        ; The general case. The buffer for the points has 2 times the size of the 2 regions. RgnOp
        ; makes it larger if necessary.
DoRgnOp.NOTEASY:
        MOVE.W    (A0),D4                       ; rgnSize of A
        ADD.W     (A1),D4                       ; rgnSize of B
        ADD.W     D4,D4
        CLR.L     -(SP)                         ; space for the result
        MOVE.W    D4,-(SP)
        JSR       NewHandle(PC)
        MOVEA.L   (SP)+,A3                      ; buffer for the points
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    dopRgnA(A6),-(SP)             ; srcRgnA
        MOVE.L    dopRgnB(A6),-(SP)             ; srcRgnB
        MOVE.L    A3,-(SP)
        MOVE.W    D4,-(SP)                      ; size of the buffer
        MOVE.W    D5,-(SP)                      ; operation
        CLR.W     -(SP)                         ; distance, only for the inset operation
        ST        -(SP)                         ; the buffer can grow
        JSR       RgnOp(PC)
        MOVE.W    (SP)+,D6                      ; number of points
        MOVE.L    A3,-(SP)
        MOVE.W    D6,-(SP)
        MOVE.L    A4,-(SP)
        JSR       PackRgn(PC)                   ; make dstRgn from the points
        MOVEA.L   A3,A0
        _DisposHandle
DoRgnOp.DONE:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$C,SP                        ; remove the arguments
        JMP       (A0)
