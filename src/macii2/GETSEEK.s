; GETSEEK.s
; Selects the routine that makes the mask for a row of a drawing
; $023DE4-$024320
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; GETSEEK                                                                                   $023DE4
;
; Selects the routine that makes the mask for a row of a drawing. All loops that draw through
; regions use such a mask: StretchBits, RgnBlt, DrawLine and DrawArc.
;
; The mask is the intersection of the clip regions for one row, and also of the mask of a source if
; there is one. It has 1 bit for each pixel, and the drawing loop needs it as deep as the
; destination. Thus there are two parts, and GETSEEK selects both:
;
;     qfSeekMask  the routine for the regions that are not rectangles. The drawing loop calls it for
;     each row.
;     qfExpand    the routine for the depth, or 0 if the bits go into the mask as they are
;
; If all regions are rectangles and there is no source mask, the mask stays the same for all rows.
; The caller already made it, and the routine is only an RTS.
;
;     qfRectFlag   no expansion   with expansion or source mask
;     0            RTS            .RECTMASK with a source mask, else RTS
;     2   A        .A             .AX
;     4   B        .seekB         .seekBX
;     6   A, B     .AB            .AB
;     8   C        .seekC         .seekCX
;     10  A, C     .seekAC        .seekAC
;     12  B, C     .seekBC        .seekBC
;     14  A, B, C  .ABC           .ABC
;
; A routine in the table gets A6 with the frame of the drawing routine, and the row in qfVert. It
; changes D0, D1 and A0-A3. If the row has the same mask as the row before, it does no work and
; returns. With a source mask it always makes the mask again.
;
; In:    4(SP).W  the depth of the destination as a shift: 0 for 1 bit, 5 for 32 bits
;        A6.L  frame of the drawing routine: qfRectFlag, qfDstMaskBuf
; Out:   qfSeekMask, qfExpand
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/SeekMask.a:302-376, the end of GETSEEK. Later: it also makes the buffers and the
;        state records
;---------------------------------------------------------------------------------------------------
GETSEEK:
        SUBA.L    A0,A0                         ; no expansion yet
        MOVEA.L   (SP)+,A1                      ; return address
        MOVE.W    -qfRectFlag(A6),D1            ; an even number
        MOVE.W    (SP)+,D0                      ; depth as a shift
        BNE.S     GETSEEK.deep                  ; more than 1 bit
        TST.L     -qfDstMaskBuf(A6)
        BNE.S     GETSEEK.odd                   ; a source mask: it uses the code with an expansion
        BRA.S     GETSEEK.GOTXRTN               ; 1 bit and no source mask
GETSEEK.deep:
        TST.L     -qfDstMaskBuf(A6)
        BNE.S     GETSEEK.odd                   ; a source mask
        TST.W     D1
        BEQ.S     GETSEEK.setExpand             ; only rectangles: the mask is complete
GETSEEK.odd:
        ADDQ.W    #1,D1                         ; the second routine for these regions
GETSEEK.setExpand:
        LEA       SINGLE(PC),A0
        ADDA.W    GETSEEK.gsExpTbl(PC,D0.W*2),A0 ; add the offset for this depth
GETSEEK.GOTXRTN:
        MOVE.L    A0,-qfExpand(A6)
        LEA       GETSEEK.gsSeekTbl(PC),A0
        ADDA.W    GETSEEK.gsSeekTbl(PC,D1.W*2),A0
        MOVE.L    A0,-qfSeekMask(A6)
        JMP       (A1)
GETSEEK.gsExpTbl:
        DC.W    SINGLE-SINGLE                   ; 1 bit
        DC.W      ExpMask2-SINGLE               ; 2 bits
        DC.W      ExpMask4-SINGLE               ; 4 bits
        DC.W      ExpMask8-SINGLE               ; 8 bits
        DC.W      ExpMask16-SINGLE              ; 16 bits
        DC.W      ExpMask32-SINGLE              ; 32 bits
GETSEEK.gsSeekTbl:
        DC.W    GETSEEK.noChange-GETSEEK.gsSeekTbl ; 0: only rectangles, no source mask
        DC.W      GETSEEK.RECTMASK-GETSEEK.gsSeekTbl ; 1: only rectangles, with a source mask
        DC.W      GETSEEK.A-GETSEEK.gsSeekTbl   ; 2
        DC.W      GETSEEK.AX-GETSEEK.gsSeekTbl  ; 3
        DC.W      GETSEEK.seekB-GETSEEK.gsSeekTbl ; 4
        DC.W      GETSEEK.seekBX-GETSEEK.gsSeekTbl ; 5
        DC.W      GETSEEK.AB-GETSEEK.gsSeekTbl  ; 6
        DC.W      GETSEEK.AB-GETSEEK.gsSeekTbl  ; 7
        DC.W      GETSEEK.seekC-GETSEEK.gsSeekTbl ; 8
        DC.W      GETSEEK.seekCX-GETSEEK.gsSeekTbl ; 9
        DC.W      GETSEEK.seekAC-GETSEEK.gsSeekTbl ; 10
        DC.W      GETSEEK.seekAC-GETSEEK.gsSeekTbl ; 11
        DC.W      GETSEEK.seekBC-GETSEEK.gsSeekTbl ; 12
        DC.W      GETSEEK.seekBC-GETSEEK.gsSeekTbl ; 13
        DC.W      GETSEEK.ABC-GETSEEK.gsSeekTbl ; 14
        DC.W      GETSEEK.ABC-GETSEEK.gsSeekTbl ; 15
        ; Only rectangles, but with a source mask. The caller drew the rectangle into the buffer of
        ; A. Combine it with the source mask.
GETSEEK.RECTMASK:
        MOVEM.L   D2-D5/A4-A6,-(SP)
        MOVEA.L   scanBuf-qfStateA(A6),A1       ; the rectangle
        MOVE.L    -qfDstMaskBuf(A6),D0
        MOVE.W    scanSize-qfStateA(A6),D1      ; long words - 1
        MOVE.L    -qfMaskAlign(A6),D5
        MOVEA.L   -qfRgnBuf(A6),A0              ; the result
        MOVEA.L   -qfExpand(A6),A4
        LEA       GETSEEK.RETRECTM(PC),A5       ; the expansion returns here
        MOVEA.L   D0,A6                         ; A6 is now in the source mask, no more the frame
        MOVEQ     #0,D2                         ; the expansion needs D2 = 0
GETSEEK.RECTMLOOP:
        BFEXTU    (A6){D5:32},D0                ; 32 bits of the source mask, from bit D5
        ADDQ.W    #4,A6
        AND.L     (A1)+,D0                      ; only in the rectangle
        JMP       (A4)                          ; it writes 32 pixels at A0
GETSEEK.RETRECTM:
        DBF       D1,GETSEEK.RECTMLOOP          ; the next long word
        MOVEM.L   (SP)+,D2-D5/A4-A6
GETSEEK.RDONE:
        RTS                                     ; the mask is still good
        ; Only A is not a rectangle, and the depth is 1. The caller set scanBuf of A to the mask
        ; itself, thus SeekRgn makes the mask.
GETSEEK.A:
        LEA       -qfStateA(A6),A1
        MOVE.W    -qfVert(A6),D0
        JMP       SeekRgn(PC)
        ; Only A is not a rectangle, with an expansion or a source mask. The code does the tests of
        ; SeekRgn itself, to save a call for each row.
GETSEEK.AX:
        MOVE.W    -qfVert(A6),D0
        CMP.W     nextV-qfStateA(A6),D0
        BGE.S     GETSEEK.AXDOWN                ; the region changes at this row or above it
        CMP.W     thisV-qfStateA(A6),D0
        BLT.S     GETSEEK.AXUP                  ; the row is above the buffer
        TST.L     -qfDstMaskBuf(A6)
        BEQ.S     GETSEEK.RDONE                 ; the same row of the region, no source mask: no work
GETSEEK.AXCHG:
        MOVEA.L   scanBuf-qfStateA(A6),A1       ; copy the row of region A
        MOVE.W    scanSize-qfStateA(A6),D1
        BRA.S     GETSEEK.CPY1BUF
GETSEEK.AXDOWN:
        LEA       -qfStateA(A6),A1              ; the row is below the buffer
        JSR       SEEKDOWN(PC)
        BRA.S     GETSEEK.AXCHG
GETSEEK.AXUP:
        LEA       -qfStateA(A6),A1              ; the row is above the buffer
        JSR       SEEKUP(PC)
        BRA.S     GETSEEK.AXCHG
        ; The same two routines for B.
GETSEEK.seekB:
        LEA       -qfStateB(A6),A1
        MOVE.W    -qfVert(A6),D0
        JMP       SeekRgn(PC)
GETSEEK.seekBX:
        MOVE.W    -qfVert(A6),D0
        CMP.W     nextV-qfStateB(A6),D0
        BGE.S     GETSEEK.downB
        CMP.W     thisV-qfStateB(A6),D0
        BLT.S     GETSEEK.upB
        TST.L     -qfDstMaskBuf(A6)
        BEQ.S     GETSEEK.noChange              ; no change, no source mask
GETSEEK.newB:
        MOVEA.L   scanBuf-qfStateB(A6),A1
        MOVE.W    scanSize-qfStateB(A6),D1
        BRA.S     GETSEEK.CPY1BUF
GETSEEK.downB:
        LEA       -qfStateB(A6),A1
        JSR       SEEKDOWN(PC)
        BRA.S     GETSEEK.newB
GETSEEK.upB:
        LEA       -qfStateB(A6),A1
        JSR       SEEKUP(PC)
        BRA.S     GETSEEK.newB
        ; The same two routines for C.
GETSEEK.seekC:
        LEA       -qfStateC(A6),A1
        MOVE.W    -qfVert(A6),D0
        JMP       SeekRgn(PC)
GETSEEK.seekCX:
        MOVE.W    -qfVert(A6),D0
        CMP.W     nextV-qfStateC(A6),D0
        BGE.S     GETSEEK.downC
        CMP.W     thisV-qfStateC(A6),D0
        BLT.S     GETSEEK.upC
        TST.L     -qfDstMaskBuf(A6)
        BEQ.S     GETSEEK.noChange              ; no change, no source mask
GETSEEK.newC:
        MOVEA.L   scanBuf-qfStateC(A6),A1
        MOVE.W    scanSize-qfStateC(A6),D1
        ; Expand one region. A1 = its buffer, D1.W = long words - 1.
GETSEEK.CPY1BUF:
        MOVE.L    -qfDstMaskBuf(A6),D0
        BNE.S     GETSEEK.CPY1MASK              ; also a source mask
        MOVEM.L   D2-D4/A4-A5,-(SP)
        MOVEA.L   -qfRgnBuf(A6),A0              ; the result
        MOVEA.L   -qfExpand(A6),A4
        LEA       GETSEEK.RETAX(PC),A5          ; the expansion returns here
        MOVEQ     #0,D2                         ; the expansion needs D2 = 0
GETSEEK.AXLOOP:
        MOVE.L    (A1)+,D0                      ; 32 bits of the region
        JMP       (A4)                          ; it writes 32 pixels at A0
GETSEEK.RETAX:
        DBF       D1,GETSEEK.AXLOOP             ; the next long word
        MOVEM.L   (SP)+,D2-D4/A4-A5
GETSEEK.noChange:
        RTS
        ; One region and the source mask.
GETSEEK.CPY1MASK:
        MOVEM.L   D2-D5/A4-A6,-(SP)
        MOVEA.L   -qfRgnBuf(A6),A0
        MOVEA.L   -qfExpand(A6),A4
        LEA       GETSEEK.RETAXM(PC),A5
        MOVE.L    -qfMaskAlign(A6),D5
        MOVEA.L   D0,A6                         ; A6 is now in the source mask
        MOVEQ     #0,D2
GETSEEK.AXMLOOP:
        BFEXTU    (A6){D5:32},D0                ; 32 bits of the source mask
        ADDQ.W    #4,A6
        AND.L     (A1)+,D0
        JMP       (A4)
GETSEEK.RETAXM:
        DBF       D1,GETSEEK.AXMLOOP            ; the next long word
        MOVEM.L   (SP)+,D2-D5/A4-A6
        RTS
GETSEEK.downC:
        LEA       -qfStateC(A6),A1
        JSR       SEEKDOWN(PC)
        BRA.S     GETSEEK.newC
GETSEEK.upC:
        LEA       -qfStateC(A6),A1
        JSR       SEEKUP(PC)
        BRA.S     GETSEEK.newC
        ; A and B are not rectangles. Move each to the row. D1 tells if its buffer changed, and
        ; SEEKDOWN and SEEKUP return D1 = 1.
GETSEEK.AB:
        MOVE.W    -qfVert(A6),D0
        CMP.W     nextV-qfStateA(A6),D0
        BGE.S     GETSEEK.abDownA
        CMP.W     thisV-qfStateA(A6),D0
        BLT.S     GETSEEK.abUpA
        CLR.W     D1                            ; A has no change
GETSEEK.abA:
        MOVE.W    D1,-(SP)
        CMP.W     nextV-qfStateB(A6),D0
        BGE.S     GETSEEK.abDownB
        CMP.W     thisV-qfStateB(A6),D0
        BLT.S     GETSEEK.abUpB
        CLR.W     D1                            ; B has no change
GETSEEK.abB:
        OR.W      (SP)+,D1
        BNE.S     GETSEEK.ABCHG                 ; one of them changed
        TST.L     -qfDstMaskBuf(A6)
        BEQ.S     GETSEEK.noChange              ; no change, no source mask
GETSEEK.ABCHG:
        MOVEA.L   scanBuf-qfStateA(A6),A2
        MOVEA.L   scanBuf-qfStateB(A6),A1
        MOVE.W    scanSize-qfStateA(A6),D1
        BRA.W     GETSEEK.CPY2BUF
GETSEEK.abDownA:
        LEA       -qfStateA(A6),A1
        JSR       SEEKDOWN(PC)
        BRA.S     GETSEEK.abA
GETSEEK.abUpA:
        LEA       -qfStateA(A6),A1
        JSR       SEEKUP(PC)
        BRA.S     GETSEEK.abA
GETSEEK.abDownB:
        LEA       -qfStateB(A6),A1
        JSR       SEEKDOWN(PC)
        BRA.S     GETSEEK.abB
GETSEEK.abUpB:
        LEA       -qfStateB(A6),A1
        JSR       SEEKUP(PC)
        BRA.S     GETSEEK.abB
        ; The same for A and C.
GETSEEK.seekAC:
        MOVE.W    -qfVert(A6),D0
        CMP.W     nextV-qfStateA(A6),D0
        BGE.S     GETSEEK.acDownA
        CMP.W     thisV-qfStateA(A6),D0
        BLT.S     GETSEEK.acUpA
        CLR.W     D1                            ; A has no change
GETSEEK.acA:
        MOVE.W    D1,-(SP)
        CMP.W     nextV-qfStateC(A6),D0
        BGE.S     GETSEEK.acDownC
        CMP.W     thisV-qfStateC(A6),D0
        BLT.S     GETSEEK.acUpC
        CLR.W     D1                            ; C has no change
GETSEEK.acC:
        OR.W      (SP)+,D1
        BNE.S     GETSEEK.acNew                 ; one of them changed
        TST.L     -qfDstMaskBuf(A6)
        BEQ.W     GETSEEK.ABDONE                ; no change, no source mask
GETSEEK.acNew:
        MOVEA.L   scanBuf-qfStateA(A6),A2
        MOVEA.L   scanBuf-qfStateC(A6),A1
        MOVE.W    scanSize-qfStateA(A6),D1
        BRA.S     GETSEEK.CPY2BUF
GETSEEK.acDownA:
        LEA       -qfStateA(A6),A1
        JSR       SEEKDOWN(PC)
        BRA.S     GETSEEK.acA
GETSEEK.acUpA:
        LEA       -qfStateA(A6),A1
        JSR       SEEKUP(PC)
        BRA.S     GETSEEK.acA
GETSEEK.acDownC:
        LEA       -qfStateC(A6),A1
        JSR       SEEKDOWN(PC)
        BRA.S     GETSEEK.acC
GETSEEK.acUpC:
        LEA       -qfStateC(A6),A1
        JSR       SEEKUP(PC)
        BRA.S     GETSEEK.acC
        ; The same for B and C.
GETSEEK.seekBC:
        MOVE.W    -qfVert(A6),D0
        CMP.W     nextV-qfStateB(A6),D0
        BGE.W     GETSEEK.bcDownB
        CMP.W     thisV-qfStateB(A6),D0
        BLT.W     GETSEEK.bcUpB
        CLR.W     D1                            ; B has no change
GETSEEK.bcB:
        MOVE.W    D1,-(SP)
        CMP.W     nextV-qfStateC(A6),D0
        BGE.W     GETSEEK.bcDownC
        CMP.W     thisV-qfStateC(A6),D0
        BLT.W     GETSEEK.bcUpC
        CLR.W     D1                            ; C has no change
GETSEEK.bcC:
        OR.W      (SP)+,D1
        BNE.S     GETSEEK.bcNew                 ; one of them changed
        TST.L     -qfDstMaskBuf(A6)
        BEQ.S     GETSEEK.ABDONE                ; no change, no source mask
GETSEEK.bcNew:
        MOVEA.L   scanBuf-qfStateB(A6),A2
        MOVEA.L   scanBuf-qfStateC(A6),A1
        MOVE.W    scanSize-qfStateC(A6),D1
        ; The intersection of two regions. A1 and A2 = their buffers, D1.W = long words - 1.
GETSEEK.CPY2BUF:
        MOVEA.L   -qfRgnBuf(A6),A0              ; the result
        MOVE.L    -qfExpand(A6),D0
        BNE.S     GETSEEK.ABX                   ; with an expansion
        ; No expansion, thus the depth is 1 and there is no source mask. The test of the source mask
        ; is in the loop, but its result is always 0.
GETSEEK.ABLOOP:
        MOVE.L    -qfDstMaskBuf(A6),D0
        BNE.S     GETSEEK.ABM                   ; never: GETSEEK selects an expansion for each source mask
        MOVE.L    (A2)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A0)+
        DBF       D1,GETSEEK.ABLOOP
GETSEEK.ABDONE:
        RTS                                     ; the row is complete
GETSEEK.ABM:
        MOVEM.L   D5/A6,-(SP)                   ; 2 regions and the source mask
        MOVE.L    -qfMaskAlign(A6),D5
        MOVEA.L   D0,A6                         ; A6 is now in the source mask
GETSEEK.ABMLOOP:
        BFEXTU    (A6){D5:32},D0
        ADDQ.W    #4,A6
        AND.L     (A2)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A0)+
        DBF       D1,GETSEEK.ABMLOOP
        MOVEM.L   (SP)+,D5/A6
        RTS
GETSEEK.ABX:
        MOVEM.L   D2-D5/A4-A6,-(SP)             ; 2 regions, with expansion
        MOVE.L    -qfDstMaskBuf(A6),D2
        BNE.S     GETSEEK.ABXM                  ; also a source mask
        MOVEA.L   D0,A4                         ; the expansion
        LEA       GETSEEK.RETABX(PC),A5         ; it returns here
        MOVEQ     #0,D2                         ; the expansion needs D2 = 0. It is 0 already.
GETSEEK.ABXLOOP:
        MOVE.L    (A2)+,D0
        AND.L     (A1)+,D0
        JMP       (A4)
GETSEEK.RETABX:
        DBF       D1,GETSEEK.ABXLOOP
        MOVEM.L   (SP)+,D2-D5/A4-A6
        RTS
GETSEEK.ABXM:
        MOVEA.L   D0,A4                         ; the expansion
        LEA       GETSEEK.RETABXM(PC),A5        ; it returns here
        MOVE.L    -qfMaskAlign(A6),D5
        MOVEA.L   D2,A6                         ; A6 is now in the source mask
        MOVEQ     #0,D2                         ; the expansion needs D2 = 0
GETSEEK.ABXMLOOP:
        BFEXTU    (A6){D5:32},D0                ; 32 bits of the source mask
        ADDQ.W    #4,A6
        AND.L     (A2)+,D0
        AND.L     (A1)+,D0
        JMP       (A4)
GETSEEK.RETABXM:
        DBF       D1,GETSEEK.ABXMLOOP
        MOVEM.L   (SP)+,D2-D5/A4-A6
        RTS
GETSEEK.bcDownB:
        LEA       -qfStateB(A6),A1
        JSR       SEEKDOWN(PC)
        BRA.W     GETSEEK.bcB
GETSEEK.bcUpB:
        LEA       -qfStateB(A6),A1
        JSR       SEEKUP(PC)
        BRA.W     GETSEEK.bcB
GETSEEK.bcDownC:
        LEA       -qfStateC(A6),A1
        JSR       SEEKDOWN(PC)
        BRA.W     GETSEEK.bcC
GETSEEK.bcUpC:
        LEA       -qfStateC(A6),A1
        JSR       SEEKUP(PC)
        BRA.W     GETSEEK.bcC
        ; No region is a rectangle. This routine calls SeekRgn, and does not do the tests itself.
GETSEEK.ABC:
        LEA       -qfStateA(A6),A1
        MOVE.W    -qfVert(A6),D0
        JSR       SeekRgn(PC)
        MOVE.W    D1,-(SP)                      ; 1 = A changed
        LEA       -qfStateB(A6),A1
        JSR       SeekRgn(PC)
        OR.W      D1,(SP)
        LEA       -qfStateC(A6),A1
        JSR       SeekRgn(PC)
        OR.W      (SP)+,D1
        BNE.S     GETSEEK.ABCCHG                ; one of them changed
        TST.L     -qfDstMaskBuf(A6)
        BEQ.S     GETSEEK.abcExit               ; no change, no source mask
GETSEEK.ABCCHG:
        MOVEA.L   scanBuf-qfStateA(A6),A3       ; copy the rows of the 3 regions
        MOVEA.L   scanBuf-qfStateB(A6),A2
        MOVEA.L   scanBuf-qfStateC(A6),A1
        MOVEA.L   -qfRgnBuf(A6),A0              ; the result
        MOVE.W    scanSize-qfStateC(A6),D1
        MOVE.L    -qfExpand(A6),D0
        BNE.S     GETSEEK.ABCX                  ; with an expansion
        MOVE.L    -qfDstMaskBuf(A6),D0
        BNE.S     GETSEEK.ABCM                  ; never: GETSEEK selects an expansion for each source mask
GETSEEK.abcLoop:
        MOVE.L    (A3)+,D0
        AND.L     (A2)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A0)+
        DBF       D1,GETSEEK.abcLoop
GETSEEK.abcExit:
        RTS
GETSEEK.ABCM:
        MOVEM.L   D5/A6,-(SP)                   ; 3 regions and the source mask
        MOVE.L    -qfMaskAlign(A6),D5
        MOVEA.L   D0,A6
GETSEEK.ABCMLOOP:
        BFEXTU    (A6){D5:32},D0
        ADDQ.W    #4,A6
        AND.L     (A3)+,D0
        AND.L     (A2)+,D0
        AND.L     (A1)+,D0
        MOVE.L    D0,(A0)+
        DBF       D1,GETSEEK.ABCMLOOP
        MOVEM.L   (SP)+,D5/A6
        RTS
GETSEEK.ABCX:
        MOVEM.L   D2-D5/A4-A6,-(SP)             ; 3 regions, with expansion
        MOVE.L    -qfDstMaskBuf(A6),D2
        BNE.S     GETSEEK.ABCXM                 ; also a source mask
        MOVEA.L   D0,A4                         ; the expansion
        LEA       GETSEEK.RETABCX(PC),A5        ; it returns here
        MOVEQ     #0,D2
GETSEEK.ABCXLOOP:
        MOVE.L    (A3)+,D0
        AND.L     (A2)+,D0
        AND.L     (A1)+,D0
        JMP       (A4)
GETSEEK.RETABCX:
        DBF       D1,GETSEEK.ABCXLOOP
        MOVEM.L   (SP)+,D2-D5/A4-A6
        RTS
GETSEEK.ABCXM:
        MOVEA.L   D0,A4                         ; the expansion
        LEA       GETSEEK.RETABCXM(PC),A5       ; it returns here
        MOVE.L    -qfMaskAlign(A6),D5
        MOVEA.L   D2,A6                         ; A6 is now in the source mask
        MOVEQ     #0,D2                         ; the expansion needs D2 = 0
GETSEEK.ABCXMLOOP:
        BFEXTU    (A6){D5:32},D0                ; 32 bits of the source mask
        ADDQ.W    #4,A6
        AND.L     (A3)+,D0
        AND.L     (A2)+,D0
        AND.L     (A1)+,D0
        JMP       (A4)
GETSEEK.RETABCXM:
        DBF       D1,GETSEEK.ABCXMLOOP
        MOVEM.L   (SP)+,D2-D5/A4-A6
        RTS

;---------------------------------------------------------------------------------------------------
; SINGLE                                                                                    $024210
;
; Writes 32 bits of a mask into the mask for the row. This version is for a destination of 1 bit for
; each pixel. After it come the versions for 2, 4, 8, 16 and 32 bits, which repeat each bit 2 to 32
; times.
;
; There is no stack frame and no JSR: the loops of GETSEEK jump here, and the routine jumps back
; through A5.
;
; In:    D0.L  32 bits, 1 = draw
;        D2.L  0, for the versions 2 to 8, which change only its low byte
;        A0.L  where the result goes
;        A5.L  address to return to
; Out:   A0.L  the end of the result
; Uses:  D0, D2-D4, A0
; Name:  Apple, SeekMask.a:724
; Apple: QuickDraw/SeekMask.a:724-833
;---------------------------------------------------------------------------------------------------
SINGLE:
        MOVE.L    D0,(A0)+
        JMP       (A5)
        ; 2 bits for each pixel. A table gives a byte for each 4 bits (DOUBLE of Apple).
ExpMask2: MOVEQ     #3,D3                       ; 4 bytes
SINGLE.next2:
        ROL.L     #8,D0                         ; the next byte, from the left
        MOVE.B    D0,D2
        LSR.W     #4,D2                         ; its high 4 bits
        MOVE.B    (SINGLE.tab2.W,PC,D2.W),D4    ; 4 bits as a byte
        LSL.W     #8,D4
        MOVE.B    D0,D2
        ANDI.W    #$F,D2                        ; its low 4 bits
        MOVE.B    (SINGLE.tab2.W,PC,D2.W),D4
        MOVE.W    D4,(A0)+
        DBF       D3,SINGLE.next2
        JMP       (A5)
        ; Row n has the bits of the number n, each 2 times.
SINGLE.tab2:
        DC.B      $00,$03,$0C,$0F               ; 0 to 3
        DC.B      $30,$33,$3C,$3F               ; 4 to 7
        DC.B      $C0,$C3,$CC,$CF               ; 8 to 11
        DC.B      $F0,$F3,$FC,$FF               ; 12 to 15
        ; 4 bits for each pixel. A table gives a word for each 4 bits (QUAD of Apple).
ExpMask4: MOVEQ     #3,D3                       ; 4 bytes
SINGLE.DOQUAD:
        ROL.L     #8,D0                         ; the next byte, from the left
        MOVE.B    D0,D2
        LSR.W     #4,D2                         ; its high 4 bits
        MOVE.W    (SINGLE.tab4.W,PC,D2.W*2),D4
        SWAP      D4
        MOVE.B    D0,D2
        ANDI.W    #$F,D2                        ; its low 4 bits
        MOVE.W    (SINGLE.tab4.W,PC,D2.W*2),D4
        MOVE.L    D4,(A0)+
        DBF       D3,SINGLE.DOQUAD
        JMP       (A5)
SINGLE.tab4:
        DC.W      $0000,$000F,$00F0,$00FF,$0F00,$0F0F,$0FF0,$0FFF ; the word for 0 to 7
        DC.W      $F000,$F00F,$F0F0,$F0FF,$FF00,$FF0F,$FFF0,$FFFF ; the word for 8 to 15
        ; 8 bits for each pixel. A table gives a long word for each 4 bits (EIGHT of Apple).
ExpMask8: MOVEQ     #3,D3                       ; 4 bytes
SINGLE.DOEIGHT:
        ROL.L     #8,D0                         ; the next byte, from the left
        MOVE.B    D0,D2
        ANDI.W    #$F0,D2                       ; its high 4 bits
        LSR.W     #2,D2                         ; times 4: the size of a row in the table
        MOVE.L    (SINGLE.TABLE8.W,PC,D2.W),(A0)+
        MOVE.B    D0,D2
        ANDI.W    #$F,D2                        ; its low 4 bits
        MOVE.L    (SINGLE.TABLE8.W,PC,D2.W*4),(A0)+
        DBF       D3,SINGLE.DOEIGHT
        JMP       (A5)
SINGLE.TABLE8:
        DC.W      $0000,$0000,$0000,$00FF,$0000,$FF00,$0000,$FFFF ; the long word for 0 to 3
        DC.W      $00FF,$0000,$00FF,$00FF,$00FF,$FF00,$00FF,$FFFF ; for 4 to 7
        DC.W      $FF00,$0000,$FF00,$00FF,$FF00,$FF00,$FF00,$FFFF ; for 8 to 11
        DC.W      $FFFF,$0000,$FFFF,$00FF,$FFFF,$FF00,$FFFF,$FFFF ; for 12 to 15
        ; 16 bits for each pixel: one bit after another (SIXTEEN of Apple).
ExpMask16: MOVEQ     #-1,D2                     ; a pixel to draw
        MOVEQ     #$1F,D3                       ; 32 pixels
SINGLE.next16:
        ADD.L     D0,D0                         ; the next bit goes to the carry flag
        BCS.S     SINGLE.draw16                 ; draw this pixel
        CLR.W     (A0)+                         ; do not draw it
        DBF       D3,SINGLE.next16
        JMP       (A5)
SINGLE.draw16:
        MOVE.W    D2,(A0)+
        DBF       D3,SINGLE.next16
        JMP       (A5)
        ; 32 bits for each pixel: one bit after another (THRTWO of Apple).
ExpMask32: MOVEQ     #-1,D2                     ; a pixel to draw
        MOVEQ     #$1F,D3                       ; 32 pixels
SINGLE.next32:
        ADD.L     D0,D0
        BCS.S     SINGLE.draw32                 ; draw this pixel
        CLR.L     (A0)+                         ; do not draw it
        DBF       D3,SINGLE.next32
        JMP       (A5)
SINGLE.draw32:
        MOVE.L    D2,(A0)+
        DBF       D3,SINGLE.next32
        JMP       (A5)
