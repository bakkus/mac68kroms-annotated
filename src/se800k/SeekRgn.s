; SeekRgn.s
; Puts one row of a region into the buffer as bits
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SeekRgn
;
; Puts one row of a region into the buffer as bits. The state record keeps the v of the buffer, thus
; the next call can continue from there.
;
; The inversion points of one v tell where the row is different from the row above. Thus the routine
; inverts the bits between each pair of points. After all points down to the necessary v, the buffer
; has the correct row.
;
; In:    D0.W  the v that the caller wants
;        A1    the state record from InitRgn
; Out:   D1.W  0 = the buffer had this row already, 1 = the buffer is new
; Uses:  D1, A0
; Apple: QuickDraw/Classic/SeekRgn.m.a:58-201
;---------------------------------------------------------------------------------------------------
SeekRgn:
        CMP.W     nextV(A1),D0
        BGE.S     SeekRgn.down                  ; the row is below the buffer: go down
        CMP.W     thisV(A1),D0
        BLT.S     SeekRgn.UP                    ; the row is above the buffer: start again at the top
        CLR.W     D1                            ; from thisV to nextV - 1 the rows are the same
        RTS
        ; The data only goes down. To go up, clear the buffer and start at the first row.
SeekRgn.UP:
        MOVEA.L   scanBuf(A1),A0
        MOVE.W    scanSize(A1),D1
SeekRgn.CLRLP:
        CLR.L     (A0)+
        DBF       D1,SeekRgn.CLRLP
        MOVEA.L   (A1),A0
        MOVE.W    rgnBBox+top(A0),nextV(A1)
        MOVE.W    #-$7FFF,thisV(A1)
        LEA       rgnData(A0),A0
        MOVE.L    A0,dataPtr(A1)
        CMP.W     nextV(A1),D0
        BLT.W     SeekRgn.DONE                  ; above the region: the empty buffer is correct
SeekRgn.down:
        MOVEM.L   D0-D6/A2-A3,-(SP)
        MOVE.W    D0,D2                         ; D2 = the v that the caller wants
        MOVEA.L   dataPtr(A1),A2
SeekRgn.DOWN1:
        MOVE.W    (A2)+,thisV(A1)               ; v of this row
        ; Get a pair of points and cut it to the limits.
SeekRgn.NEXTHOR:
        MOVE.W    (A2)+,D3                      ; left
        CMPI.W    #$7FFF,D3                     ; end mark of the row
        BEQ.S     SeekRgn.DONE1
        MOVE.W    (A2)+,D4                      ; right
        CMP.W     minH(A1),D4
        BLE.S     SeekRgn.NEXTHOR               ; fully to the left of the limits
        CMP.W     maxH(A1),D3
        BGE.S     SeekRgn.NEXTHOR               ; fully to the right of the limits
        CMP.W     minH(A1),D3
        BGE.S     SeekRgn.LOK
        MOVE.W    minH(A1),D3
SeekRgn.LOK:
        CMP.W     maxH(A1),D4                   ; the same for the right side
        BLE.S     SeekRgn.ROK
        MOVE.W    maxH(A1),D4
        ; Invert the bits from left to right - 1. MASKTAB has 16 words: word n has n bits set, from
        ; the left.
SeekRgn.ROK:
        SUB.W     leftH(A1),D3                  ; h as a bit number in the buffer
        SUB.W     leftH(A1),D4
        LEA       MASKTAB(PC),A0
        MOVEQ     #$F,D0
        MOVE.W    D3,D5                         ; bit number in the word
        AND.W     D0,D5
        ADD.W     D5,D5                         ; word offset
        MOVE.W    0(A0,D5.W),D5
        NOT.W     D5                            ; D5 = mask for the first word
        MOVE.W    D4,D6
        AND.W     D0,D6
        ADD.W     D6,D6
        MOVE.W    0(A0,D6.W),D6                 ; D6 = mask for the last word
        LSR.W     #4,D3                         ; word number of left
        MOVEA.L   scanBuf(A1),A3
        ADDA.W    D3,A3
        ADDA.W    D3,A3
        LSR.W     #4,D4                         ; word number of right
        SUB.W     D3,D4                         ; number of words from the first to the last
        BGT.S     SeekRgn.NOTIN1                ; more than one word
        AND.W     D5,D6
        EOR.W     D6,(A3)                       ; first and last word are the same
        BRA.S     SeekRgn.NEXTHOR
SeekRgn.NOTIN1:
        EOR.W     D5,(A3)+                      ; first word
        BRA.S     SeekRgn.TEST
SeekRgn.INVLONG:
        NOT.L     (A3)+                         ; 2 words between the first and the last
        ; D4 counts words, but the loop inverts longs. If the number of words between is odd, D4 is
        ; 0 at the end and one more word is necessary.
SeekRgn.TEST:
        SUBQ.W    #2,D4
        BGT.S     SeekRgn.INVLONG
        BLT.S     SeekRgn.ENDWORD               ; no word remains
        NOT.W     (A3)+                         ; the odd word
SeekRgn.ENDWORD:
        EOR.W     D6,(A3)                       ; last word
        BRA.S     SeekRgn.NEXTHOR
SeekRgn.DONE1:
        MOVE.L    A2,dataPtr(A1)                ; the end of the row
        MOVE.W    (A2),nextV(A1)
        CMP.W     nextV(A1),D2
        BGE.W     SeekRgn.DOWN1                 ; the v that the caller wants is not above nextV: go down one more row
        MOVEM.L   (SP)+,D0-D6/A2-A3
SeekRgn.DONE:
        MOVEQ     #1,D1                         ; the mask changed
        RTS
