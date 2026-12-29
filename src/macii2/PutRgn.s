; PutRgn.s
; Adds the inversion points of a region to a buffer
; $02520E-$02528C
;
; The start of DrawArc.s also tells about this file.
;
; FAULTS. PutRgn has a fault.

;---------------------------------------------------------------------------------------------------
; PutRgn                                                                                    $02520E
;
; Adds the inversion points of a region to a buffer. It makes the buffer larger if necessary. StdRgn
; uses it when a region is open, and MapRgn uses it to get the points of a region.
;
; PROCEDURE PutRgn(rgn: RgnHandle; bufHandle: Handle; VAR index, size: INTEGER)
;
; In:    16(SP).L  the region
;        12(SP).L  handle of the buffer
;        8(SP).L   address of the index: number of bytes in use, a word
;        4(SP).L   address of the size of the buffer, a word
; Out:   index     the new number of bytes in use
;        size      the new size, if the buffer is larger now
;        If memory is full, SetHSize stops with system error 25.
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw/Classic/PutRgn.m.a:19-99
;---------------------------------------------------------------------------------------------------
PutRgn:
        LINK.W    A6,#0
        MOVEM.L   D7/A2-A4,-(SP)
        MOVEA.L   prgBuf(A6),A4                 ; A4 = buffer
        MOVEA.L   prgRgn(A6),A3                 ; A3 = region
        MOVEA.L   prgIndex(A6),A2               ; A2 = address of the index
        ; The points need not more than 2 times the size of the region.
        MOVEA.L   (A3),A0
        MOVE.W    (A0),D7                       ; rgnSize
        ADD.W     D7,D7
        ADD.W     (A2),D7                       ; plus the bytes in use
        MOVEA.L   prgSize(A6),A1                ; address of the size
        ; A fault: BLE compares signed words. If only the necessary size is $8000 or more, it looks
        ;          negative, and the routine does not make the buffer larger. It then writes the
        ;          points over the memory after the buffer. A region of 16384 bytes is sufficient
        ;          for this. A later version calculates with long words (QuickDraw/PutRgn.a:51-64).
        CMP.W     (A1),D7
        BLE.S     PutRgn.spaceOk                ; there is space
        ADDI.W    #$100,D7                      ; 256 bytes more than necessary
        MOVE.W    D7,(A1)                       ; new size
        MOVE.L    A4,-(SP)
        MOVE.W    D7,-(SP)
        JSR       SetHSize(PC)
        MOVEA.L   (A3),A0                       ; SetHSize can move the region
        MOVEA.L   prgIndex(A6),A2
PutRgn.spaceOk:
        MOVEA.L   (A4),A1
        ADDA.W    (A2),A1                       ; address for the first new point
        CMPI.W    #rgnData,(A0)                 ; rgnSize
        BNE.S     PutRgn.notRect                ; not a rectangle
        ; A rectangle: write its 4 corners.
        ADDQ.W    #rgnBBox,A0
        MOVE.L    (A0),(A1)+                    ; top, left
        MOVE.W    (A0)+,(A1)+                   ; top
        MOVE.W    (A0)+,D0                      ; left
        MOVE.L    (A0),D1                       ; bottom and right
        MOVE.W    D1,(A1)+                      ; right
        MOVE.W    (A0),(A1)+                    ; bottom
        MOVE.W    D0,(A1)+                      ; left
        MOVE.L    D1,(A1)+                      ; bottom, right
        BRA.S     PutRgn.done
        ; Not a rectangle: put the v of the row in front of each h.
PutRgn.notRect:
        LEA       rgnData(A0),A0
PutRgn.nextRow:
        MOVE.L    (A0)+,D7                      ; v and the first h
PutRgn.nextPair:
        MOVE.L    D7,(A1)+                      ; left point
        MOVE.W    (A0)+,D7                      ; right h
        MOVE.L    D7,(A1)+                      ; right point
        MOVE.W    (A0)+,D7                      ; left h of the next pair
        CMPI.W    #$7FFF,D7                     ; end mark of the row
        BNE.S     PutRgn.nextPair
        CMPI.W    #$7FFF,(A0)                   ; end mark of the region
        BNE.S     PutRgn.nextRow
PutRgn.done:
        SUBA.L    (A4),A1                       ; number of bytes in use
        MOVE.W    A1,(A2)
        MOVEM.L   (SP)+,D7/A2-A4
        UNLK      A6
        RTD       #$10
