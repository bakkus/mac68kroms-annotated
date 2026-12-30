; PutRgn.s
; Appends a region's inversion points to a buffer
; $0099A8-$009A1E
;
; PutRgn adds the points of one region to a buffer of points. StdRgn
; calls it when a frame is recorded into an open region. MapRgn calls
; it to turn a region that is not a rectangle into points.
;
; Ten bytes is a rectangle. The routine copies the top left and then
; the bottom right. Any other region is read by rows. The v of the row
; is paired with each h in that row. $7FFF ends the row, and a second
; $7FFF ends the region.
;
; The buffer grows when twice the region, added to the bytes already
; in use, is past its size. The new size is 256 bytes past that need.
;
; Apple: QuickDraw/Classic/PutRgn.m.a

;---------------------------------------------------------------------------------------------------
; PutRgn                                                                                    $0099A8
;
; Appends the inversion points of a region. A ten-byte region copies
; its box as two points. A larger region walks the short form and
; writes v with every h. The index becomes the new number of bytes
; in use.
;
; CMP.W reads the need and the size as signed. A need from 32768 bytes
; up looks smaller than the buffer, and the buffer is not grown.
;
; In:    prgRgn(A6)    the region
;        prgBuf(A6)    handle of the buffer
;        prgIndex(A6)  address of the bytes in use, a word
;        prgSize(A6)   address of the buffer size, a word
; Out:   the index, and the size if the buffer grew. The arguments are
;        removed. A full heap stops with system error 25
; Uses:  D0, A0, A1. D7 and A2-A4 are restored
; Apple: QuickDraw/Classic/PutRgn.m.a
;---------------------------------------------------------------------------------------------------
PutRgn:
        LINK.W    A6,#0
        MOVEM.L   D7/A2-A4,-(SP)
        MOVEA.L   prgBuf(A6),A4                 ; the buffer
        MOVEA.L   prgRgn(A6),A3                 ; the region
        MOVEA.L   prgIndex(A6),A2               ; where the byte count lives
        MOVEA.L   (A3),A0
        MOVE.W    rgnSize(A0),D7
        ADD.W     D7,D7                         ; twice the region
        ADD.W     (A2),D7                       ; plus the bytes already stored
        MOVEA.L   prgSize(A6),A1                ; where the size lives
        CMP.W     (A1),D7
        BLE.S     NOGROW                        ; signed: the buffer can hold them
        ADDI.W    #$0100,D7                     ; 256 bytes past the need
        MOVE.W    D7,(A1)
        MOVE.L    A4,-(SP)
        MOVE.W    D7,-(SP)
        JSR       SetHSize(PC)                  ; a full heap stops with system error 25
        MOVEA.L   (A3),A0                       ; the region again. SetHSize can move it
        MOVEA.L   prgIndex(A6),A2
NOGROW:
        MOVEA.L   (A4),A1
        ADDA.W    (A2),A1                       ; the first free byte
        CMPI.W    #rgnData,rgnSize(A0)
        BNE.S     PUTRGN_NOTRECT                ; not a rectangle
        ADDQ.W    #rgnBBox,A0                   ; the box follows the size
        MOVE.L    (A0)+,(A1)+                   ; top left
        MOVE.L    (A0)+,(A1)+                   ; bottom right
        BRA.S     PUTRGN_DONE
PUTRGN_NOTRECT:
        LEA       rgnData(A0),A0                ; the first row, past the box
PUTRGN_NXTVERT:
        MOVE.L    (A0)+,D7                      ; v of this row, and its first h
NXTHOR:
        MOVE.L    D7,(A1)+                      ; one point, v then h
        MOVE.W    (A0)+,D7                      ; the next h. v stays in the high half
        MOVE.L    D7,(A1)+
        MOVE.W    (A0)+,D7                      ; the h after that, or $7FFF
        CMPI.W    #$7FFF,D7
        BNE.S     NXTHOR                        ; the row has another h
        CMPI.W    #$7FFF,(A0)
        BNE.S     PUTRGN_NXTVERT                ; a further row. $7FFF ends the region
PUTRGN_DONE:
        SUBA.L    (A4),A1                       ; bytes from the start of the buffer
        MOVE.W    A1,(A2)                       ; the index
        MOVEM.L   (SP)+,D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0010,SP                     ; region, buffer, index and size
        JMP       (A0)
