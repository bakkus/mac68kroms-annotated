; SeekRgn.s
; Region scan
; $00944A-$00954E
;
; InitRgn and SeekRgn share a 24-byte state record. It holds the region,
; the next inversion point, and one row of the region as bits on the stack.
; Bit 0 of that row is leftH. A set bit is inside the region. InitRgn pushes
; the row and leaves it there for the caller to drop.
;
; The row is valid from thisV up to, but not including, nextV. SeekRgn
; returns at once when the wanted v is in that range. A greater v xors in
; each later run. A smaller v clears the row and starts again at the top
; of the region. A run is two horizontal coordinates, the first included
; and the second excluded, and $7FFF ends the runs of one v.
;
; Apple: QuickDraw/Classic/SeekRgn.m.a

;---------------------------------------------------------------------------------------------------
; InitRgn                                                                                   $00944A
;
; Fills the state record and pushes the scan buffer. The buffer is one
; long word longer than the width in long words, and scanSize is that
; length minus 1 so a DBF can clear it. thisV starts at $8001, before
; the first row, and nextV is the top of the bounding box.
;
; In:    A0     the region data, not the handle
;        A1     the state record
;        D0.W   minH, the left edge of the window
;        D1.W   maxH, the right edge of the window
;        D2.W   leftH, the horizontal coordinate of bit 0
; Out:   the buffer stays on the stack and scanBuf points at it
; Uses:  D1, A0
; Apple: QuickDraw/Classic/SeekRgn.m.a
;---------------------------------------------------------------------------------------------------
InitRgn:
        MOVE.W    D0,minH(A1)
        MOVE.W    D1,maxH(A1)
        MOVE.W    D2,leftH(A1)
        MOVE.L    A0,(A1)                       ; the region
        MOVE.W    #$8001,thisV(A1)              ; before the first row
        MOVE.W    rgnBBox+top(A0),nextV(A1)     ; the top of the box
        LEA       rgnData(A0),A0
        MOVE.L    A0,dataPtr(A1)
        MOVEA.L   (SP)+,A0                      ; the return stays in A0
        SUB.W     D2,D1                         ; the width
        LSR.W     #5,D1                         ; long words, minus 1
        MOVE.W    D1,scanSize(A1)
INITRGN_CLRLOOP:
        CLR.L     -(SP)
        DBF       D1,INITRGN_CLRLOOP            ; one long more than scanSize
        MOVE.L    SP,scanBuf(A1)
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SeekRgn                                                                                   $009482
;
; Makes the scan buffer match the row at one v. From thisV to nextV the
; row does not change, and D1 comes back 0. A greater v walks forward,
; xoring each run into the buffer. A smaller v clears the buffer and
; walks forward from the top. Either rebuild returns D1 = 1. BitMask and
; LeftMask supply the partial words at the two ends of a run.
;
; In:    D0.W  the vertical coordinate
;        A1    the state record from InitRgn
; Out:   D1.W  0 when the buffer already held the row, 1 when it was rebuilt
; Uses:  A0. D0, D2-D6 and A2-A3 are restored
; Apple: QuickDraw/Classic/SeekRgn.m.a
;---------------------------------------------------------------------------------------------------
SeekRgn:
        CMP.W     nextV(A1),D0
        BGE.S     SEEKRGN_CLRLP_CONT            ; this v has reached nextV
        CMP.W     thisV(A1),D0
        BLT.S     SEEKRGN_CONT                  ; this v is above the buffered row
        CLR.W     D1                            ; the buffer already matches
        RTS
SEEKRGN_CONT:
        MOVEA.L   scanBuf(A1),A0
        MOVE.W    scanSize(A1),D1
SEEKRGN_CLRLP:
        CLR.L     (A0)+
        DBF       D1,SEEKRGN_CLRLP
        MOVEA.L   (A1),A0
        MOVE.W    rgnBBox+top(A0),nextV(A1)
        MOVE.W    #$8001,thisV(A1)
        LEA       rgnData(A0),A0
        MOVE.L    A0,dataPtr(A1)                ; back to the top of the region
        CMP.W     nextV(A1),D0
        BLT.W     SEEKRGN_DONE                  ; above the region: the empty row is right
SEEKRGN_CLRLP_CONT:
        MOVEM.L   D0-D6/A2-A3,-(SP)
        MOVE.W    D0,D2                         ; the v to reach
        MOVEA.L   dataPtr(A1),A2
SEEKRGN_CLRLP_CONT_2:
        MOVE.W    (A2)+,thisV(A1)               ; v of the row being merged
SEEKRGN_NEXTHOR:
        MOVE.W    (A2)+,D3                      ; h, or $7FFF
        CMPI.W    #$7FFF,D3
        BEQ.S     DONE1                         ; end of the row
        MOVE.W    (A2)+,D4                      ; the first h not in the run
        CMP.W     minH(A1),D4
        BLE.S     SEEKRGN_NEXTHOR               ; the run is left of the window
        CMP.W     maxH(A1),D3
        BGE.S     SEEKRGN_NEXTHOR               ; the run is right of the window
        CMP.W     minH(A1),D3
        BGE.S     SEEKRGN_NEXTHOR_CONT
        MOVE.W    minH(A1),D3                   ; clip the left edge
SEEKRGN_NEXTHOR_CONT:
        CMP.W     maxH(A1),D4
        BLE.S     SEEKRGN_NEXTHOR_CONT_2
        MOVE.W    maxH(A1),D4                   ; clip the right edge
SEEKRGN_NEXTHOR_CONT_2:
        SUB.W     leftH(A1),D3
        SUB.W     leftH(A1),D4                  ; bit 0 is leftH
        MOVE.W    D3,D0
        JSR       BitMask(PC)                   ; bits from this pixel through the word
        MOVE.W    D0,D5
        MOVE.W    D4,D0
        JSR       LeftMask(PC)                  ; bits strictly before this pixel
        MOVE.W    D0,D6
        LSR.W     #4,D3                         ; word of the left edge
        MOVEA.L   scanBuf(A1),A3
        ADDA.W    D3,A3
        ADDA.W    D3,A3                         ; byte offset of that word
        LSR.W     #4,D4
        SUB.W     D3,D4                         ; words from the left word to the right word
        BGT.S     NOTIN1                        ; more than one word
        AND.W     D5,D6
        EOR.W     D6,(A3)                       ; both edges share the word
        BRA.S     SEEKRGN_NEXTHOR
NOTIN1:
        EOR.W     D5,(A3)+                      ; the partial first word
        BRA.S     INVLONG_CONT
INVLONG:
        NOT.L     (A3)+                         ; two whole words
INVLONG_CONT:
        SUBQ.W    #2,D4
        BGT.S     INVLONG
        BLT.S     ENDWORD
        NOT.W     (A3)+                         ; one whole word between the edges
ENDWORD:
        EOR.W     D6,(A3)                       ; the partial last word
        BRA.S     SEEKRGN_NEXTHOR
DONE1:
        MOVE.L    A2,dataPtr(A1)
        MOVE.W    (A2),nextV(A1)                ; v of the next row
        CMP.W     nextV(A1),D2
        BGE.S     SEEKRGN_CLRLP_CONT_2          ; the wanted v is still past it
        MOVEM.L   (SP)+,D0-D6/A2-A3
SEEKRGN_DONE:
        MOVE.W    #1,D1                         ; the buffer was rebuilt
        RTS
