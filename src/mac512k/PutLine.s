; PutLine.s
; PutLine
; $006E1C-$006F1C
;
; Turns one line into inversion points and appends them to the points of an
; open region. An inversion point is where a row starts to differ from the
; row above it. Only a horizontal step has those points, so a slanted line
; becomes a staircase and a vertical line adds nothing.
;
; DoLine pushes the old pen, the new point, the handle in rgnBuf, and the
; addresses of rgnIndex and rgnMax.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, Line
; Apple: QuickDraw/Classic/PutLine.m.a

;---------------------------------------------------------------------------------------------------
; PutLine                                                                                   $006E1C
;
; The number of steps is at most the smaller of the width and the height,
; plus one. Each step is two points, eight bytes. The block grows by 512
; bytes past that when rgnMax is too small.
;
; CMP.W and ADDA.W treat the index and the size as signed. Past 32767 the
; compare sees a small index, and the points are written before the block.
;
; In:    $18(A6)  one end, v then h
;        $14(A6)  the other end, v then h
;        $10(A6)  handle of the points
;        $C(A6)   address of the bytes in use
;        8(A6)    address of the size of the block
; Out:   the points, the index and the size. The five arguments are removed
; Uses:  D0-D2, A0, A1. D3-D7 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Line
; Apple: QuickDraw/Classic/PutLine.m.a
;---------------------------------------------------------------------------------------------------

PutLine:
        LINK.W    A6,#-4                        ; the running horizontal coordinate, a Fixed
        MOVEM.L   D3-D7/A2-A4,-(SP)             ; D3-D7 and A2-A4 come back
        MOVE.W    $1A(A6),D2                    ; h of the first end
        MOVE.W    $16(A6),D4                    ; h of the second end
        CMP.W     D2,D4
        BEQ.W     PUTLINE_GOHOME                ; the same h: a vertical line has no points
        MOVE.W    D2,D0
        SUB.W     D4,D0
        BPL.W     VSET_LOOP_END                 ; already positive
        NEG.W     D0                            ; the absolute horizontal distance
VSET_LOOP_END:
        MOVE.W    $18(A6),D1                    ; v of the first end
        SUB.W     $14(A6),D1                    ; minus v of the second end
        BPL.W     VSET_CONT_3
        NEG.W     D1                            ; the absolute vertical distance
VSET_CONT_3:
        CMP.W     D1,D0
        BLE.S     DVPOS_OK                      ; keep the smaller distance
        MOVE.W    D1,D0
DVPOS_OK:
        ADDQ.W    #1,D0                         ; one more step than the distance
        LSL.W     #3,D0                         ; two points, eight bytes, for each step
        MOVEA.L   $10(A6),A3                    ; the handle of the points
        MOVEA.L   $C(A6),A4                     ; the word that holds how many bytes are in use
        ADD.W     (A4),D0                       ; the index the new points would reach
        MOVEA.L   8(A6),A0                      ; the word that holds the size of the block
        CMP.W     (A0),D0
        BLE.S     DVPOS_NO                      ; the block is large enough
        ADDI.W    #$0200,D0                     ; 512 bytes more than the line needs
        MOVE.W    D0,(A0)
        MOVE.L    A3,-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)                  ; SetHSize uses D2, so the h is loaded again
        MOVE.W    $1A(A6),D2
DVPOS_NO:
        MOVEA.L   (A3),A3                       ; the point buffer
        ADDA.W    (A4),A3                       ; the first free byte
        MOVE.W    $18(A6),D1                    ; v of the first end
        MOVE.W    $14(A6),D3                    ; v of the second end
        CMP.W     D1,D3
        BNE.S     PUTLINE_SLANTED               ; the ends have different v: slanted
        MOVE.W    D1,(A3)+                      ; v of both ends
        MOVE.W    D2,(A3)+                      ; h of the first end
        MOVE.W    D3,(A3)+                      ; v again
        MOVE.W    D4,(A3)+                      ; h of the second end
        BRA.W     NOCHNG_EXIT
PUTLINE_SLANTED:
        BGT.S     NOSWAP                        ; the second end is already below
        EXG       D1,D3                         ; the upper end goes into D1 and D2
        EXG       D2,D4
NOSWAP:
        MOVE.W    D1,D6                         ; the row
        CLR.L     -(SP)                         ; space for the slope
        MOVE.W    D4,-(SP)
        SUB.W     D2,(SP)                       ; dh
        MOVE.W    D3,-(SP)
        SUB.W     D1,(SP)                       ; dv
        JSR       FixRatio(PC)                  ; slope = dh / dv, a Fixed number
        MOVE.L    (SP)+,D7
        MOVE.W    D2,-4(A6)                     ; the integer starts at the upper h
        MOVE.W    #$8000,-2(A6)                 ; the fraction one half
        MOVE.L    D7,D0
        ASR.L     #$1,D0                        ; half the slope
        ADD.L     D0,-4(A6)                     ; the center of the row
        TST.L     D7
        BMI.S     NOSWAP_OK                     ; the line goes to the left
        CMPI.L    #$10000,D7                    ; 1.0
        BGE.S     NOSWAP_NO
        ADD.L     D7,-4(A6)                     ; steep: add the slope
        BRA.S     NOSWAP_NO
NOSWAP_OK:
        CMPI.L    #$FFFF0000,D7                 ; -1.0
        BGE.S     NOSWAP_NO
        ADDQ.W    #1,-4(A6)                     ; flat: one more pixel
NOSWAP_NO:
        MOVE.W    D2,D5                         ; the h of the last point
LOOP:
        CMP.W     -4(A6),D5                     ; the integer part of the running h
        BEQ.S     NOCHNG                        ; this row did not step
        MOVE.W    D6,(A3)+                      ; the row
        MOVE.W    D5,(A3)+                      ; the h of the previous step
        MOVE.W    -4(A6),D5                     ; the new integer h
        MOVE.W    D6,(A3)+                      ; the same row
        MOVE.W    D5,(A3)+                      ; the new h
NOCHNG:
        ADDQ.W    #1,D6                         ; the next row
        ADD.L     D7,-4(A6)
        CMP.W     D6,D3                         ; stop before the bottom row
        BNE.S     LOOP
        CMP.W     D4,D5                         ; the last step already ends on the true h
        BEQ.S     NOCHNG_EXIT
        MOVE.W    D6,(A3)+
        MOVE.W    D5,(A3)+
        MOVE.W    D6,(A3)+                      ; close the outline on the true end
        MOVE.W    D4,(A3)+
NOCHNG_EXIT:
        MOVEA.L   $10(A6),A0                    ; the handle
        SUBA.L    (A0),A3                       ; bytes from the start of the buffer
        MOVE.W    A3,(A4)                       ; the new number of bytes in use
PUTLINE_GOHOME:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0014,SP                     ; five arguments, 20 bytes
        JMP       (A0)
