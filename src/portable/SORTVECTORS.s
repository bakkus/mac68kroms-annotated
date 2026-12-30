; SORTVECTORS.s
; Sorts the lines of a polygon for PAINTVECTOR: from top to bottom, and from left to right for the
; same top
; $022D56-$022DF8
;
; This introduction is about the 3 files SORTVECTORS.s, PAINTVECTOR.s and DrawPoly.s. That of
; StdPoly.s is about polygons and regions.
;
; HOW A POLYGON IS FILLED. A frame is a sequence of lines (FrPoly). The other verbs do not make a
; region from the polygon. DrawPoly makes a list of the lines that are not horizontal, and
; SORTVECTORS sorts it from top to bottom. PAINTVECTOR draws row by row. For each row, it keeps a
; list of the lines there, from left to right. It draws from line 1 to line 2, from line 3 to line
; 4, and so on. Thus an area that the polygon goes around 2 times stays empty. A polygon of 4
; horizontal or vertical lines goes to DrawRect.

;---------------------------------------------------------------------------------------------------
; SORTVECTORS                                                                               $022D56
;
; Sorts the lines of a polygon for PAINTVECTOR: from top to bottom, and from left to right for the
; same top. It is the quicksort of SortPoints, for records of 8 bytes. It uses no recursion: the
; parts to do later are on the stack.
;
; Each record has the upper point of a line, v first, and then the height and the width.
;
; PROCEDURE SortVectors(vectors: Ptr; count: INTEGER)
;
; In:    6(SP).L  address of the list
;        4(SP).W  number of lines. 0 or a negative number: no work
; Out:   the list is in the correct order
; Uses:  D0-D2, A0, A1
; Map:   SORTVECTORS
; Apple: QuickDraw/Classic/Polygons.m.a:448-546
;---------------------------------------------------------------------------------------------------
SORTVECTORS:
        LINK.W    A6,#0
        MOVEM.L   D3-D4/A2-A4,-(SP)
        MOVEA.L   svVectors(A6),A3              ; A3 = the first line
        MOVE.W    A3,D3
        ANDI.W    #7,D3                         ; D3 = the low 3 bits of the address
        MOVEQ     #0,D0
        MOVE.W    svCount(A6),D0
        BLE.S     SORTVECTORS.GoHome
        LSL.L     #3,D0                         ; 8 bytes for each line
        MOVEA.L   A3,A4
        ADDA.L    D0,A4
        SUBQ.L    #8,A4                         ; A4 = the last line
        MOVE.L    SP,D4                         ; D4 marks the end of the parts on the stack
        MOVEM.L   A3-A4,-(SP)                   ; the first part is the full list
SORTVECTORS.RePartition:
        MOVEM.L   (SP)+,A3-A4                   ; A3 = first line, A4 = last line of a part
SORTVECTORS.split:
        MOVEA.L   A3,A1
        MOVEA.L   A4,A2
        ; Get the line in the middle. ROXR brings back the bit that the addition moves out of the
        ; long. The lines are 8 bytes apart, but not necessarily at a multiple of 8, thus the
        ; routine puts the low bits from D3 back.
        MOVE.L    A3,D0
        ADD.L     A4,D0
        ROXR.L    #1,D0
        ANDI.W    #$FFF8,D0
        OR.W      D3,D0
        MOVEA.L   D0,A0
        MOVE.W    h(A0),D1                      ; D1 = h of the middle line
        MOVE.W    (A0),D2                       ; D2 = v of the middle line
        ; Go up with A1 to a line that is not smaller than the middle line.
        BRA.S     SORTVECTORS.IScan
SORTVECTORS.NextIPtr:
        ADDQ.L    #8,A1
SORTVECTORS.IScan:
        CMP.W     (A1),D2
        BGT.S     SORTVECTORS.NextIPtr
        BLT.S     SORTVECTORS.JScan             ; larger
        CMP.W     h(A1),D1                      ; the same v: compare h
        BGT.S     SORTVECTORS.NextIPtr
        ; Go down with A2 to a line that is not larger than the middle line.
        BRA.S     SORTVECTORS.JScan
SORTVECTORS.NextJPtr:
        SUBQ.L    #8,A2
SORTVECTORS.JScan:
        CMP.W     (A2),D2
        BLT.S     SORTVECTORS.NextJPtr
        BGT.S     SORTVECTORS.EndScan           ; smaller
        CMP.W     h(A2),D1                      ; the same v: compare h
        BLT.S     SORTVECTORS.NextJPtr
        ; Interchange the two lines and go on, until A1 is above A2.
SORTVECTORS.EndScan:
        CMPA.L    A2,A1
        BGT.S     SORTVECTORS.NoSwap
        MOVE.L    (A1),D0                       ; the point
        MOVE.L    (A2),(A1)
        MOVE.L    D0,(A2)
        MOVE.L    vecDelta(A1),D0               ; the height and the width
        MOVE.L    vecDelta(A2),vecDelta(A1)
        MOVE.L    D0,vecDelta(A2)
        ADDQ.L    #8,A1
        SUBQ.L    #8,A2
SORTVECTORS.NoSwap:
        CMPA.L    A2,A1
        BLS.S     SORTVECTORS.IScan
        ; Keep the upper part for later if it has 2 lines or more. Continue with the lower part.
        CMPA.L    A4,A1
        BCC.S     SORTVECTORS.RightOkay         ; less than 2 lines
        MOVEM.L   A1/A4,-(SP)
SORTVECTORS.RightOkay:
        MOVEA.L   A2,A4                         ; new last line
        CMPA.L    A4,A3
        BCS.S     SORTVECTORS.split             ; 2 lines or more: split this part
        CMPA.L    D4,SP
        BNE.S     SORTVECTORS.RePartition       ; more parts are on the stack
SORTVECTORS.GoHome:
        MOVEM.L   (SP)+,D3-D4/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; remove the arguments
        JMP       (A0)
