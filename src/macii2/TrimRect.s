; TrimRect.s
; Tells if the intersection of a region and a rectangle is a rectangle, and gives this rectangle
; $023CCE-$023D2E
;
; The start of StdPoly.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; TrimRect                                                                                  $023CCE
;
; Tells if the intersection of a region and a rectangle is a rectangle, and gives this rectangle.
; The drawing routines then can use a fast loop, with no mask.
;
; The routine uses no memory in the heap. It makes a region and a buffer on the stack, each
; with a pointer that has the function of a handle. Then it calls RgnOp with a limit of 6 points and
; tells it not to make the buffer larger.
;
; FUNCTION TrimRect(rgn: RgnHandle; VAR dstRect: Rect), result in the condition codes
;
; In:    8(SP).L  the region
;        4(SP).L  address of dstRect: the rectangle, and the result
; Out:   flags    EQ = the result is a rectangle and is in dstRect
;                 LT = the result is empty, dstRect does not change
;                 GT = the result has a different shape, dstRect does not change
; Uses:  A0
; Apple: QuickDraw/Regions.a:1108-1175, OldTrimRect. Later: a new routine that does not call RgnOp
;---------------------------------------------------------------------------------------------------
TrimRect:
        LINK.W    A6,#-trimRgnMaster
        MOVEM.L   D0-D2/A1,-(SP)
        LEA       -trimPoints(A6),A0
        MOVE.L    A0,-trimPtMaster(A6)
        LEA       -trimRgn(A6),A1
        MOVE.L    A1,-trimRgnMaster(A6)
        MOVE.W    #rgnData,(A1)+                ; rgnSize
        MOVEA.L   trimDstRect(A6),A0
        MOVE.L    (A0)+,(A1)+                   ; top and left
        MOVE.L    (A0)+,(A1)+                   ; bottom and right
        CLR.W     -(SP)                         ; space for the result
        MOVE.L    trimSrcRgn(A6),-(SP)          ; rgnA = the region
        PEA       -trimRgnMaster(A6)            ; rgnB = the rectangle
        PEA       -trimPtMaster(A6)             ; buffer for the points
        MOVE.W    #$18,-(SP)                    ; size of the buffer, 6 points
        CLR.L     -(SP)                         ; operation 0 = intersection, distance 0
        CLR.B     -(SP)                         ; the buffer cannot grow
        JSR       ([$1A80.W,ZA0,ZA0.W])         ; trap $AB20: RgnOp
        MOVEA.L   trimDstRect(A6),A0
        ; A rectangle has 4 points: top left, top right, bottom left, bottom right. All other shapes
        ; have more.
        CMPI.W    #4,(SP)+                      ; number of points
        BNE.S     TrimRect.exit                 ; not a rectangle: keep the flags of this compare
        MOVE.L    -trimPoints(A6),(A0)+         ; first point: top left
        MOVE.L    12-trimPoints(A6),(A0)+       ; fourth point: bottom right
        SUB.W     D0,D0                         ; set the EQ flag again
        ; None of the instructions from here to the end changes the flags.
TrimRect.exit:
        MOVEM.L   (SP)+,D0-D2/A1
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; remove the arguments
        JMP       (A0)
