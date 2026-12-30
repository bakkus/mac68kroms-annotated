; ScrollRect.s
; Moves the dots of a rectangle in the current port, and gives the area that the application must
; draw again
; $024D22-$024E5C
;
; The start of StdBits.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; ScrollRect                                                                                $024D22
;
; Moves the dots of a rectangle in the current port, and gives the area that the application must
; draw again. The routine fills that area with the background pattern of the port. Only dots in
; visRgn and clipRgn change.
;
; The routine moves the pixels with CopyBits, from the port to the port. Thus it also works if the
; rectangle is on more than one screen. During the copy the colors of the port are black and white,
; because other colors change the pixels. The open picture does not record the copy.
;
; There is a fault in a GrafPort with greenColor. After the copy, its value is blackColor
; (RGB2OLD). If it is the background color, the empty area becomes black too.
;
; PROCEDURE ScrollRect(r: Rect; dh, dv: INTEGER; updateRgn: RgnHandle)
;
; In:    12(SP).L  address of the rectangle
;        10(SP).W  distance to the right
;        8(SP).W   distance down
;        4(SP).L   region that gets the area to draw again, or NIL: then the routine does not fill
;                  it
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/BitMaps.a:2057-2284. Later: screens with different color tables
;---------------------------------------------------------------------------------------------------
ScrollRect:
        LINK.W    A6,#-srMoved
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4                       ; A4 = the QuickDraw globals
        MOVEA.L   (A4),A3                       ; A3 = thePort
        MOVE.L    picSave(A3),-(SP)             ; no record in the picture
        CLR.L     picSave(A3)
        TST.W     pnVis(A3)
        BLT.W     ScrollRect.ABORT              ; the pen is hidden: no drawing
        TST.L     srDhDv(A6)                    ; dh and dv together
        BEQ.W     ScrollRect.ABORT              ; no distance
        SUBQ.W    #6,SP                         ; space for an RGBColor
        MOVE.L    SP,-(SP)
        JSR       ([$1664.W,ZA0,ZA0.W])         ; _GetForeColor
        MOVE.L    #blackColor,-(SP)
        JSR       ([$F88.W,ZA0,ZA0.W])          ; _ForeColor
        SUBQ.W    #6,SP                         ; space for an RGBColor
        MOVE.L    SP,-(SP)
        JSR       ([$1668.W,ZA0,ZA0.W])         ; _GetBackColor
        MOVE.L    #whiteColor,-(SP)
        JSR       ([$F8C.W,ZA0,ZA0.W])          ; _BackColor
        SUBQ.W    #8,SP                         ; space for the 2 results
        JSR       ([$1160.W,ZA0,ZA0.W])         ; _NewRgn
        MOVE.L    (SP)+,D7                      ; D7 = srcRgn: the area that the user sees
        JSR       ([$1160.W,ZA0,ZA0.W])         ; _NewRgn
        MOVE.L    (SP)+,D6                      ; D6 = dstRgn: this area after the move
        ; srcRgn = the rectangle, but only its part in visRgn and clipRgn.
        MOVE.L    D7,-(SP)
        MOVE.L    srRect(A6),-(SP)
        JSR       ([$117C.W,ZA0,ZA0.W])         ; _RectRgn
        MOVE.L    D7,-(SP)
        MOVE.L    visRgn(A3),-(SP)
        MOVE.L    D7,-(SP)
        JSR       ([$1190.W,ZA0,ZA0.W])         ; _SectRgn
        MOVE.L    D7,-(SP)
        MOVE.L    clipRgn(A3),-(SP)
        MOVE.L    D7,-(SP)
        JSR       ([$1190.W,ZA0,ZA0.W])         ; _SectRgn
        ; dstRgn = srcRgn at its new position.
        MOVE.L    D7,-(SP)
        MOVE.L    D6,-(SP)
        JSR       ([$1170.W,ZA0,ZA0.W])         ; _CopyRgn
        MOVE.L    D6,-(SP)
        MOVE.L    srDhDv(A6),-(SP)              ; dh and dv, as 2 arguments in one long
        JSR       ([$1180.W,ZA0,ZA0.W])         ; _OfsetRgn
        ; The destination rectangle is the rectangle, moved by the distance.
        MOVEA.L   srRect(A6),A0
        MOVE.L    (A0)+,-srMoved(A6)            ; top and left
        MOVE.L    (A0)+,-srMoved+botRight(A6)   ; bottom and right
        MOVE.L    srDhDv(A6),D0
        ADD.W     D0,left-srMoved(A6)           ; dh
        ADD.W     D0,right-srMoved(A6)
        SWAP      D0                            ; dv
        ADD.W     D0,-srMoved(A6)
        ADD.W     D0,bottom-srMoved(A6)
        ; The new position can be partly out of the area that the user sees. dstRgn becomes the part
        ; in it, the region for the copy.
        MOVE.L    D7,-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    D6,-(SP)
        JSR       ([$1190.W,ZA0,ZA0.W])         ; _SectRgn
        ; Copy the pixels in the port.
        PEA       portBits(A3)                  ; source
        MOVE.L    (SP),-(SP)                    ; destination: the same
        MOVE.L    srRect(A6),-(SP)
        PEA       -srMoved(A6)
        CLR.W     -(SP)                         ; srcCopy
        MOVE.L    D6,-(SP)                      ; only in dstRgn
        JSR       ([$11B0.W,ZA0,ZA0.W])         ; _CopyBits
        MOVE.L    SP,-(SP)
        JSR       ([$1654.W,ZA0,ZA0.W])         ; _RGBBackColor
        ADDQ.W    #6,SP
        MOVE.L    SP,-(SP)
        JSR       ([$1650.W,ZA0,ZA0.W])         ; _RGBForeColor
        ADDQ.W    #6,SP
        ; updateRgn = srcRgn minus dstRgn: the pixels that no copy goes to. The first MOVE is the
        ; argument for EraseRgn, the other 3 are for DiffRgn.
        MOVE.L    srUpdateRgn(A6),D0
        BEQ.S     ScrollRect.NOUDR              ; NIL
        MOVE.L    D0,-(SP)                      ; for _EraseRgn
        MOVE.L    D7,-(SP)
        MOVE.L    D6,-(SP)
        MOVE.L    D0,-(SP)
        JSR       ([$1198.W,ZA0,ZA0.W])         ; _DiffRgn
        JSR       ([$1150.W,ZA0,ZA0.W])         ; _EraseRgn
ScrollRect.NOUDR:
        MOVEA.L   D7,A0                         ; release the source region
        _DisposHandle                           ; release the 2 regions
        MOVEA.L   D6,A0
        _DisposHandle
        BRA.S     ScrollRect.DONE
ScrollRect.ABORT:
        MOVE.L    srUpdateRgn(A6),D0            ; nothing to move
        BEQ.S     ScrollRect.DONE               ; NIL
        MOVE.L    D0,-(SP)
        JSR       ([$1174.W,ZA0,ZA0.W])         ; _SetEmptyRgn
ScrollRect.DONE:
        MOVE.L    (SP)+,picSave(A3)
        MOVEM.L   (SP)+,D6-D7/A3-A4
        UNLK      A6
        RTD       #$C
