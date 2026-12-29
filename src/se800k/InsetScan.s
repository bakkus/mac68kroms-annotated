; InsetScan.s
; Operations with rows: InsetScan and XorScan
;
; The start of StdPoly.s also tells about this file.
;
; FAULTS. InsetScan has faults.

;---------------------------------------------------------------------------------------------------
; InsetScan
;
; Moves the edges of each part of a row. With a positive distance each part becomes smaller, and a
; part with no width goes away. With a negative distance each part becomes larger, and two parts
; that touch become one. The additions have no check for overflow: a side above 32767 becomes
; negative, and a side below -32768 becomes positive. The region is then incorrect. There is a fault
; if the first left side of a row becomes -32767 or -32768. The code then finds that it touches a
; part before it, but there is none. The row starts one word before its buffer, and its first part
; is not in the result. There is one more fault if a right side becomes 32767. This value is the end
; mark of a row. RgnOp can then write incorrect points, and the region can be without this side.
;
; In:    A0    row: sorted h values with $7FFF at the end
;        A2    destination
;        D2.W  distance
; Out:   A2    after the end mark of the result
; Uses:  D0, D1, A0-A2
; Apple: QuickDraw/Classic/RgnOp.m.a:379-437
;---------------------------------------------------------------------------------------------------
InsetScan:
        TST.W     D2
        BLT.S     InsetScan.OUTSET              ; negative: larger
InsetScan.INSET:
        CMPI.W    #$7FFF,(A0)                   ; each part becomes smaller
        BEQ.S     InsetScan.end
        MOVE.W    (A0)+,D0                      ; left
        MOVE.W    (A0)+,D1                      ; right
        ADD.W     D2,D0
        SUB.W     D2,D1
        CMP.W     D1,D0
        BGE.S     InsetScan.INSET               ; no width: this part goes away
        MOVE.W    D0,(A2)+
        MOVE.W    D1,(A2)+
        BRA.S     InsetScan.INSET
InsetScan.OUTSET:
        MOVEA.W   #-$7FFF,A1                    ; A1 = right side of the last part
        BRA.S     InsetScan.check
InsetScan.OUTLOOP:
        MOVE.W    (A0)+,D0                      ; left
        MOVE.W    (A0)+,D1                      ; right
        ADD.W     D2,D0                         ; D2 is negative: left goes to the left
        SUB.W     D2,D1                         ; right goes to the right
        CMP.W     A1,D0
        BGT.S     InsetScan.OUTOK               ; a space remains between the last part and this part
        SUBQ.W    #2,A2                         ; they touch: write over the last right side
        BRA.S     InsetScan.OUTOK2
InsetScan.OUTOK:
        MOVE.W    D0,(A2)+                      ; a new part
InsetScan.OUTOK2:
        MOVE.W    D1,(A2)+                      ; its right side
        MOVEA.W   D1,A1
InsetScan.check:
        CMPI.W    #$7FFF,(A0)
        BNE.S     InsetScan.OUTLOOP
InsetScan.end:
        MOVE.W    #$7FFF,(A2)+                  ; end mark
        RTS
XorScanSame:
        ; In QuickDraw 1984 this is EQUAL (RgnOp.a:429).
        ; A part of XorScan: two equal h values cancel each other. If they are the end marks, the
        ; end is above.
        CMPI.W    #$7FFF,D0
        BEQ.S     InsetScan.end

;---------------------------------------------------------------------------------------------------
; XorScan
;
; Calculates the exclusive OR of two rows. It merges the two sorted lists into one and removes the
; values that are in the two lists. RgnOp uses it to add the changes to a row, and to find the
; changes between two rows.
;
; In:    A0  row: sorted h values with $7FFF at the end
;        A1  second row
;        A2  destination
; Out:   A0  after the end mark of the first row
;        A1  after the end mark of the second row
;        A2  after the end mark of the result
; Uses:  D0, D1, A0-A2
; Apple: QuickDraw/Classic/RgnOp.m.a:440-468
;---------------------------------------------------------------------------------------------------
XorScan:
        MOVE.W    (A0)+,D0
        MOVE.W    (A1)+,D1
XorScan.compare:
        CMP.W     D1,D0
        BEQ.S     XorScanSame                   ; equal: ignore the two values
        BLT.S     XorScan.putFirst
        MOVE.W    D1,(A2)+                      ; the value of A1 is smaller
        MOVE.W    (A1)+,D1
        BRA.S     XorScan.compare
XorScan.putFirst:
        MOVE.W    D0,(A2)+                      ; the value of A0 is smaller
        MOVE.W    (A0)+,D0
        BRA.S     XorScan.compare
