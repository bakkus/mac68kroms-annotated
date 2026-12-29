; SectRgn.s
; Operations with 2 regions: SectRgn, UnionRgn, DiffRgn and XorRgn
; $023AE8-$023BE6
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SectRgn                                                                                   $023AE8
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
; UnionRgn                                                                                  $023AEC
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
; DiffRgn                                                                                   $023AF0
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
; XorRgn                                                                                    $023AF4
;
; Makes the exclusive OR of two regions: the area that is in A or in B, but not in both.
;
; PROCEDURE XorRgn(srcRgnA, srcRgnB, dstRgn: RgnHandle)
;
; In:    the same as SectRgn
; Out:   none. If memory is full, NewHandle or SetHSize stops with system error 25.
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:699-854 (XorRgn and DoRgnOp)
;---------------------------------------------------------------------------------------------------
XorRgn:
        MOVEQ     #6,D0                         ; operation: exclusive OR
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
        JSR       ([$118C.W,ZA0,ZA0.W])         ; _EqualRgn
        TST.B     (SP)+
        BEQ.S     XorRgn.notSame                ; they are different
        ; Bit 1 of the operation is 0 for the intersection and the union: the result is A. It is 1
        ; for the difference and the exclusive OR: the result is empty.
        AND.W     D7,D5
        BNE.S     XorRgn.setEmpty
XorRgn.copyA:
        MOVE.L    A2,-(SP)                      ; srcRgnA
        MOVE.L    A4,-(SP)                      ; dstRgn
        JSR       ([$1170.W,ZA0,ZA0.W])         ; _CopyRgn
        BRA.S     XorRgn.toExit
XorRgn.setEmpty:
        MOVE.L    A4,-(SP)
        JSR       ([$1174.W,ZA0,ZA0.W])         ; _SetEmptyRgn
        BRA.S     XorRgn.toExit
        ; Easy case 2: A minus B, where B is empty. The result is A.
XorRgn.notSame:
        MOVEA.L   (A2),A0                       ; A0 = data of A
        MOVEA.L   (A3),A1                       ; A1 = data of B
        CMP.W     D7,D5
        BGT.S     XorRgn.unionOrXor             ; union or exclusive OR
        BLT.S     XorRgn.trySect                ; intersection
        MOVE.W    rgnBBox+left(A1),D0
        CMP.W     rgnBBox+right(A1),D0
        BGE.S     XorRgn.copyA                  ; B is empty
        ; Easy case 3: intersection or difference, and the bounds do not touch. The intersection is
        ; empty, the difference is A.
XorRgn.trySect:
        PEA       rgnBBox(A0)
        PEA       rgnBBox(A1)
        MOVE.W    D7,-(SP)                      ; 2 rectangles
        PEA       -dopMinRect(A6)               ; the intersection of the bounds
        JSR       ([$1A84.W,ZA0,ZA0.W])         ; trap $AB21: RSect
        BNE.S     XorRgn.touch                  ; the bounds touch
        TST.W     D5                            ; intersection?
        BEQ.S     XorRgn.setEmpty
        BRA.S     XorRgn.copyA
        ; Easy case 4: the intersection of 2 rectangles. RSect calculated it above.
XorRgn.touch:
        MOVEA.L   (A2),A0
        MOVEA.L   (A3),A1
        TST.W     D5
        BNE.S     XorRgn.general                ; A minus B
        MOVEQ     #rgnData,D0
        CMP.W     (A0),D0                       ; rgnSize of A
        BNE.S     XorRgn.general
        CMP.W     (A1),D0                       ; rgnSize of B
        BNE.S     XorRgn.general
        MOVE.L    A4,-(SP)                      ; dstRgn
        PEA       -dopMinRect(A6)
        JSR       ([$117C.W,ZA0,ZA0.W])         ; _RectRgn
XorRgn.toExit:
        BRA.S     XorRgn.exit                   ; the exit is too far for the short branches above
        ; Easy case 5: union or exclusive OR, and one region is empty. The result is the other
        ; region.
XorRgn.unionOrXor:
        MOVE.W    rgnBBox+left(A1),D0
        CMP.W     rgnBBox+right(A1),D0
        BGE.S     XorRgn.copyA                  ; B is empty
        MOVE.W    rgnBBox+left(A0),D0
        CMP.W     rgnBBox+right(A0),D0
        BLT.S     XorRgn.general                ; A is not empty
        MOVEA.L   A3,A2                         ; copy B in place of A
        BRA.S     XorRgn.copyA
        ; The general case. The buffer for the points has 2 times the size of the 2 regions. RgnOp
        ; makes it larger if necessary.
XorRgn.general:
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
        JSR       ([$1A80.W,ZA0,ZA0.W])         ; trap $AB20: RgnOp
        MOVE.W    (SP)+,D6
        MOVE.L    A3,-(SP)
        MOVE.W    D6,-(SP)
        MOVE.L    A4,-(SP)
        JSR       ([$1A48.W,ZA0,ZA0.W])         ; trap $AB12: PackRgn
        MOVEA.L   A3,A0
        _DisposHandle
XorRgn.exit:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        RTD       #$C
