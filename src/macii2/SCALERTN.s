; SCALERTN.s
; QuickDraw: gives a row of pixels a different depth or color table (QuickDraw/Stretch.a)
; $023516-$023548
;
; The start of StretchBits.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; SCALERTN                                                                                  $023516
;
; Changes a row of pixels into a row with a different depth, or into the pixel values for a
; different color table. It reads the new value of each pixel from the table that MAKESCALETBL made.
;
; In:    A0.L  source row
;        A1.L  destination row
;        A2.L  end of the destination row
;        A4.L  the table: a word for each source pixel value
;        D3.W  bits for each source pixel
;        D4.W  bits for each destination pixel
; Out:   none
; Uses:  D0-D2, D5, A0, A1
; Map:   SCALERTN
; Apple: QuickDraw/Stretch.a:7870-7905 (ScaleIndexedToIndexed)
;---------------------------------------------------------------------------------------------------
SCALERTN:
        MOVEM.L   D6-D7,-(SP)
        MOVEQ     #0,D1                         ; D1 = bit offset in the source long word
        MOVEQ     #0,D2                         ; D2 = bit offset in the destination long word
        MOVEQ     #$1F,D7                       ; the mask for an offset
SCALERTN.NXTSLNG:
        MOVE.L    (A0)+,D5                      ; the next long of the source
SCALERTN.NXTSPXL:
        BFEXTU    D5{D1:D3},D0                  ; a source pixel
        MOVE.W    0(A4,D0.W*2),D0               ; its new value
        BFINS     D0,D6{D2:D4}                  ; D6 = the destination long word
        ADD.W     D4,D2
        AND.W     D7,D2
        BNE.S     SCALERTN.NXTDPXL              ; more pixels in this long word
        MOVE.L    D6,(A1)+
        CMPA.L    A2,A1
        BCC.S     SCALERTN.DONESCL
SCALERTN.NXTDPXL:
        ADD.W     D3,D1                         ; the next source pixel
        AND.W     D7,D1
        BEQ.S     SCALERTN.NXTSLNG
        BRA.S     SCALERTN.NXTSPXL
SCALERTN.DONESCL:
        MOVEM.L   (SP)+,D6-D7                   ; the row is complete
        RTS
