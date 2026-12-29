; CopyRgn.s
; Copies the data of a region into a different region
; $023908-$023954
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; CopyRgn                                                                                   $023908
;
; Copies the data of a region into a different region. It changes the size of the destination block
; if necessary.
;
; PROCEDURE CopyRgn(srcRgn, dstRgn: RgnHandle)
;
; In:    8(SP).L  srcRgn
;        4(SP).L  dstRgn
; Out:   none. If memory is full, SetHSize stops with system error 25.
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a:348-387
;---------------------------------------------------------------------------------------------------
CopyRgn:
        LINK.W    A6,#0
        MOVEA.L   cpgSrcRgn(A6),A0
        MOVEA.L   cpgDstRgn(A6),A1
        CMPA.L    A0,A1
        BEQ.S     CopyRgn.exit                  ; the same handle: no copy
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
        MOVE.W    (A0),D0                       ; rgnSize
        CMP.W     (A1),D0
        BEQ.S     CopyRgn.copy                  ; the same size: no change of the block
        MOVEM.L   D0/D3/A2,-(SP)
        MOVE.L    cpgDstRgn(A6),-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D0/D3/A2                ; D0 = rgnSize again
        ; SetHSize can move memory, thus get the 2 addresses from the handles again.
        MOVEA.L   cpgSrcRgn(A6),A0
        MOVEA.L   cpgDstRgn(A6),A1
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
CopyRgn.copy:
        LSR.W     #2,D0                         ; number of longs, C flag = 1 more word
        BCC.S     CopyRgn.count
        MOVE.W    (A0)+,(A1)+
        BRA.S     CopyRgn.count
CopyRgn.nextLong:
        MOVE.L    (A0)+,(A1)+
CopyRgn.count:
        DBF       D0,CopyRgn.nextLong
CopyRgn.exit:
        UNLK      A6
        RTD       #8
