; SeekRgn.s
; Puts one row of a region into the buffer as bits
; $023582-$0236AC
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SeekRgn                                                                                   $023582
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
        BGE.S     SEEKDOWN                      ; the row is below the buffer: go down
        CMP.W     thisV(A1),D0
        BLT.S     SEEKUP                        ; the row is above the buffer: go up
        CLR.W     D1                            ; from thisV to nextV - 1 the rows are the same
        RTS
UP_SeekRgn:
        ; For a row above the region: no row there has a bit. Clear the buffer and start again at
        ; the first row.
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
        BLT.S     DONE_SeekRgn                  ; above the region: the empty buffer is correct

;---------------------------------------------------------------------------------------------------
; SEEKDOWN                                                                                  $0235BC
;
; Moves the buffer of a region down to a row. It reads the data of the region from the current place
; and inverts the bits between the two points of each pair. After the last v that is not below the
; necessary row, the buffer is correct.
;
; In:    D0.W  the v that the caller wants, nextV or more
;        A1    the state record from InitRgn
; Out:   D1.W  1 = the buffer is new
;        the state record: thisV, nextV and dataPtr
; Uses:  D1
; Apple: QuickDraw/SeekRgn.a:155-183. Later: D2 also gets the number of rows until the next change
;---------------------------------------------------------------------------------------------------
SEEKDOWN:
        MOVEM.L   D0-D7/A2-A4,-(SP)
        MOVE.W    D0,D2                         ; the v that the caller wants
        MOVEA.L   dataPtr(A1),A2                ; the v of the next change
        LEA       SEEKDOWN.NEXTHOR(PC),A4       ; INVPAIR returns here
        MOVE.W    minH(A1),D6
        MOVE.W    maxH(A1),D7
SEEKDOWN.DOWN1:
        MOVE.W    (A2)+,thisV(A1)               ; the buffer becomes that of this v
SEEKDOWN.NEXTHOR:
        MOVE.W    (A2)+,D3                      ; left h
        CMPI.W    #$7FFF,D3
        BEQ.S     SEEKDOWN.DONE1                ; end mark of the row
        MOVE.W    (A2)+,D4                      ; right h
        BRA.S     INVPAIR                       ; a jump: it comes back through A4
SEEKDOWN.DONE1:
        CMP.W     (A2),D2                       ; the end of the row
        BGE.S     SEEKDOWN.DOWN1                ; the next change is not below the row: do it too
        MOVE.W    (A2),nextV(A1)
        MOVE.L    A2,dataPtr(A1)
        MOVEM.L   (SP)+,D0-D7/A2-A4
DONE_SeekRgn:
        MOVEQ     #1,D1                         ; the buffer is new
        RTS

;---------------------------------------------------------------------------------------------------
; SEEKUP                                                                                    $0235F6
;
; Moves the buffer of a region up to a row. An inversion that is done a second time removes itself.
; Thus the routine reads the data backward, and inverts the pairs of each row again until the buffer
; has the necessary row.
;
; A row above the region has no bits. For it, the routine clears the buffer and starts again at the
; first row, with the code at UP_SeekRgn.
;
; In:    D0.W  the v that the caller wants, less than thisV
;        A1    the state record from InitRgn
; Out:   D1.W  1 = the buffer is new
;        the state record: thisV, nextV and dataPtr
; Uses:  D1, A0
; Apple: QuickDraw/SeekRgn.a:190-319. Later: D2 also gets the number of rows until the next change
;---------------------------------------------------------------------------------------------------
SEEKUP:
        MOVEA.L   (A1),A0
        MOVE.W    rgnBBox+top(A0),D1
        CMP.W     D1,D0
        BLT.S     UP_SeekRgn                    ; above the region: clear the buffer
        MOVEM.L   D0-D7/A2-A5,-(SP)
        MOVE.W    D0,D2                         ; the v that the caller wants
        LEA       rgnData(A0),A5                ; start of the data
        LEA       SEEKUP.NEXTH1(PC),A4          ; INVPAIR returns here
        MOVE.W    minH(A1),D6
        MOVE.W    maxH(A1),D7
        ; Remove the row before dataPtr. The word before that v is the end mark of the row above it.
SEEKUP.NEXTH:
        MOVEA.L   dataPtr(A1),A2
        SUBQ.W    #2,A2                         ; the end mark
        ; The words come in pairs: right and left h, or the v of this row and the end mark of the
        ; row above. The first row has no such end mark, but it stays: the test at the start keeps
        ; out all rows above it.
SEEKUP.NEXTH1:
        MOVE.W    -(A2),D4                      ; right h, or v
        MOVE.W    -(A2),D3                      ; left h, or the end mark
        CMPI.W    #$7FFF,D3
        BEQ.S     SEEKUP.DONEH1                 ; the row is complete
        BRA.S     INVPAIR                       ; a jump: it comes back through A4
SEEKUP.DONEH1:
        MOVE.L    A2,D0                         ; the end of the row
        ADDQ.L    #2,D0                         ; the v of the row that is gone
        MOVE.L    D0,dataPtr(A1)
        MOVE.W    D4,nextV(A1)                  ; this row is now the next change
        ; Find the v of the row above. The buffer now has that row.
SEEKUP.NEXTH2:
        MOVE.W    -(A2),D4                      ; right h, or v
        CMPA.L    A5,A2
        BLE.S     SEEKUP.DONEH2                 ; first row of the region: D4 = its v
        MOVE.W    -(A2),D3
        CMPI.W    #$7FFF,D3
        BNE.S     SEEKUP.NEXTH2                 ; a pair, not the end mark
SEEKUP.DONEH2:
        MOVE.W    D4,thisV(A1)                  ; D4 = the v of this row
        CMP.W     D4,D2
        BLT.S     SEEKUP.NEXTH                  ; still below the necessary row
        MOVEM.L   (SP)+,D0-D7/A2-A5
        MOVEQ     #1,D1
        RTS
INVPAIR:
        ; SEEKDOWN and SEEKUP jump here with a pair of h values. The code inverts the bits from the
        ; left h to the right h, and returns with JMP (A4). It has no stack frame, for speed.
        ; In: D3.W the left h, D4.W the right h, D6.W minH, D7.W maxH, A1 the state record, A4 the
        ;     address to return to. It changes D0, D1, D3-D5 and A3.
        ; Apple: INVPAIR, QuickDraw/SeekRgn.a:240-319.
        CMP.W     D6,D4
        BLE.S     SEEKUP.IDONE                  ; fully to the left of the buffer
        CMP.W     D7,D3
        BGE.S     SEEKUP.IDONE                  ; fully to the right of it
        CMP.W     D6,D3
        BGE.S     SEEKUP.LOK
        MOVE.W    D6,D3                         ; only the part from minH
SEEKUP.LOK:
        CMP.W     D7,D4                         ; the left side is not before minH
        BLE.S     SEEKUP.ROK
        MOVE.W    D7,D4                         ; only the part up to maxH
SEEKUP.ROK:
        SUB.W     leftH(A1),D3                  ; relative to the first bit of the buffer
        SUB.W     leftH(A1),D4
        MOVEQ     #$1F,D0                       ; 32 bits in a long
        MOVE.W    D3,D1
        AND.W     D0,D1                         ; bit in the first long
        MOVEQ     #-1,D5
        LSR.L     D1,D5                         ; D5 = mask, ones from the left h to the end of the long
        AND.W     D4,D0                         ; bit in the last long
        MOVEQ     #-1,D1
        LSR.L     D0,D1
        NOT.L     D1                            ; D1 = mask, ones from the start of the long to the right h
        LSR.W     #5,D3                         ; first long
        MOVEA.L   scanBuf(A1),A3
        MOVE.W    D3,D0
        LSL.W     #2,D0                         ; as bytes
        ADDA.W    D0,A3
        LSR.W     #5,D4                         ; last long
        SUB.W     D3,D4
        BGT.S     SEEKUP.NOTIN1                 ; the pair is in more than one long
        AND.L     D5,D1                         ; the bits that are in the two masks
        EOR.L     D1,(A3)
SEEKUP.IDONE:
        JMP       (A4)
SEEKUP.NOTIN1:
        EOR.L     D5,(A3)+                      ; first long
        BRA.S     SEEKUP.TEST
SEEKUP.DO2LONG:
        NOT.L     (A3)+                         ; full longs, 2 for each pass
        NOT.L     (A3)+
SEEKUP.TEST:
        SUBQ.W    #2,D4                         ; 2 long words less
        BGT.S     SEEKUP.DO2LONG                ; 2 or more remain
        BLT.S     SEEKUP.ENDLONG                ; none remains
        NOT.L     (A3)+
        ; If the right h minus leftH is a multiple of 32, the mask is 0. The EOR then changes
        ; nothing, but it can access the long after the buffer.
SEEKUP.ENDLONG:
        EOR.L     D1,(A3)
        JMP       (A4)
