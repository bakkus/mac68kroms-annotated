; StdPoly.s
; Polygons
; $008A94-$008D18
;
; A polygon handle points at a size word, an eight-byte bounding box and
; the points. A point is v then h. The points start at polyPoints, so an
; empty polygon is 10 bytes. OpenPoly allocates 138 bytes, room for 32
; points, and stores that size in polyMax. DoLine grows the handle when
; the size reaches polyMax. ClosePoly fills in the bounding box and
; shrinks the handle to the size word.
;
; FramePoly draws the edges through FrPoly. Paint, erase, invert and fill
; go through DrawPoly, which records the edges as a region and paints
; that region. polySave in the port is 1 while a polygon is open, and
; the pen is hidden.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, Polygons
; Apple: QuickDraw/Classic/Polygons.m.a

;---------------------------------------------------------------------------------------------------
; StdPoly                                                                                   $008A94
;
; Records the verb in the picture, then draws. CheckPic returns N or Z
; when the picture records nothing. The picture byte is the FramePoly
; opcode, 112, plus the verb.
;
; Verb 0 is a frame, and FrPoly walks the points. Any other verb reaches
; DrawPoly. RSect intersects the polygon bounds with the bounds of
; visRgn and of clipRgn. An empty intersection draws nothing. PushVerb
; then supplies the mode and the pattern, and DrawPoly paints the interior.
;
; In:    stpVerb(A6)  the verb. 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
;        stpPoly(A6)  the polygon
;        (A5)         the globals. CheckPic leaves the port in A3 and the
;                     globals in A4
; Out:   the verb and the polygon are removed
; Uses:  D0, A0. D5-D7 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Polygons
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

StdPoly:
        LINK.W    A6,#-8
        MOVEM.L   D5-D7/A2-A4,-(SP)
        MOVE.B    stpVerb(A6),D7                ; 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
        JSR       CheckPic(PC)                  ; the port in A3, the globals in A4
        BLE.W     STDPOLY_NOTPIC                ; the picture records nothing
        MOVE.B    D7,-(SP)                      ; the verb
        JSR       PutPicVerb(PC)
        MOVEQ     #112,D0                       ; picture opcode of FramePoly
        ADD.W     D7,D0                         ; paint, erase, invert and fill follow it
        MOVE.B    D0,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    stpPoly(A6),-(SP)             ; the polygon
        JSR       PutPicRgn(PC)
STDPOLY_NOTPIC:
        MOVEA.L   stpPoly(A6),A2
        TST.B     D7
        BNE.S     STDPOLY_NOTFR
        MOVE.L    A2,-(SP)                      ; the polygon
        JSR       FrPoly(PC)
        BRA.S     STDRGN_GOHOME
STDPOLY_NOTFR:
        MOVEA.L   (A2),A0                       ; the polygon data
        PEA       polyBBox(A0)                  ; its bounds
        MOVEA.L   visRgn(A3),A0
        MOVEA.L   (A0),A0                       ; the visible region
        PEA       rgnBBox(A0)                   ; its bounds
        MOVEA.L   clipRgn(A3),A0
        MOVEA.L   (A0),A0                       ; the clip region
        PEA       rgnBBox(A0)                   ; its bounds
        MOVE.W    #3,-(SP)                      ; three rectangles
        PEA       -stpMinRect(A6)               ; where the intersection goes
        JSR       RSect(PC)
        BEQ.S     STDRGN_GOHOME                 ; the intersection is empty
        MOVE.L    A2,-(SP)                      ; under the mode and the pattern
        JSR       PushVerb(PC)
        JSR       DrawPoly(PC)
STDRGN_GOHOME:
        MOVEM.L   (SP)+,D5-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; the verb and the polygon
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CallPoly                                                                                  $008B0E
;
; Pushes the verb and the polygon and calls polyProc. A nil grafProcs
; selects StdPoly. The verb is a byte, so pushing it takes a word.
;
; In:    D0     the verb
;        4(SP)  the polygon
; Out:   StdPoly removes both arguments
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

CallPoly:
        MOVEA.L   (SP)+,A0                      ; the trap's return
        MOVEA.L   (SP)+,A1                      ; the polygon
        MOVE.B    D0,-(SP)                      ; the verb, in a word
        MOVE.L    A1,-(SP)                      ; the polygon
        MOVE.L    A0,-(SP)                      ; StdPoly returns to the caller
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    grafProcs(A0),D0
        LEA       StdPoly(PC),A0
        BEQ.S     CALLPOLY_USESTD               ; no proc record: StdPoly
        MOVEA.L   D0,A0                         ; the proc record
        MOVEA.L   polyProc(A0),A0
CALLPOLY_USESTD:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FramePoly                                                                                 $008B2E
;
; Verb 0, frame.
;
; In:    4(SP)  the polygon
; Out:   StdPoly removes the verb and the polygon
; Doc:   Inside Macintosh Vol I, QuickDraw, Polygons
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

FramePoly:
        MOVEQ     #0,D0                         ; frame
        JMP       CallPoly(PC)

;---------------------------------------------------------------------------------------------------
; PaintPoly                                                                                 $008B34
;
; Verb 1, paint.
;
; In:    4(SP)  the polygon
; Out:   StdPoly removes the verb and the polygon
; Doc:   Inside Macintosh Vol I, QuickDraw, Polygons
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

PaintPoly:
        MOVEQ     #1,D0                         ; paint
        JMP       CallPoly(PC)

;---------------------------------------------------------------------------------------------------
; ErasePoly                                                                                 $008B3A
;
; Verb 2, erase.
;
; In:    4(SP)  the polygon
; Out:   StdPoly removes the verb and the polygon
; Doc:   Inside Macintosh Vol I, QuickDraw, Polygons
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

ErasePoly:
        MOVEQ     #2,D0                         ; erase
        JMP       CallPoly(PC)

;---------------------------------------------------------------------------------------------------
; InvertPoly                                                                                $008B40
;
; Verb 3, invert.
;
; In:    4(SP)  the polygon
; Out:   StdPoly removes the verb and the polygon
; Doc:   Inside Macintosh Vol I, QuickDraw, Polygons
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

InvertPoly:
        MOVEQ     #3,D0                         ; invert
        JMP       CallPoly(PC)

;---------------------------------------------------------------------------------------------------
; FillPoly                                                                                  $008B46
;
; Copies eight bytes over the port's fillPat, then draws with verb 4.
; The pattern is the argument nearest the return.
;
; In:    4(SP)  the pattern
;        8(SP)  the polygon
; Out:   fillPat is replaced. StdPoly consumes the polygon
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Polygons
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

FillPoly:
        MOVEA.L   (SP)+,A0                      ; the return
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)                      ; the return, above the polygon
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+                   ; four bytes of the pattern
        MOVE.L    (A1)+,(A0)+                   ; the other four
        MOVEQ     #4,D0                         ; fill
        JMP       CallPoly(PC)

;---------------------------------------------------------------------------------------------------
; OpenPoly                                                                                  $008B5E
;
; Hides the pen, allocates the polygon and makes it the open one.
; polySave becomes 1. The block starts as an empty polygon: a size of
; 10 and a bounding box of zeros. The caller finds the handle in the
; long it reserved under the return.
;
; In:    the result long, under the return
; Out:   (SP).L  the polygon. pnVis has been decreased
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Polygons
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

OpenPoly:
        JSR       HidePen(PC)
        CLR.L     -(SP)                         ; space for the handle
        MOVE.W    #$008A,-(SP)                  ; 138 bytes: the header and 32 points
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A1
        MOVE.L    A1,4(SP)                      ; OpenPoly returns the handle
        MOVEA.L   (A5),A0                       ; the globals
        MOVE.L    A1,thePoly(A0)                ; the open polygon
        MOVE.W    #$008A,polyMax(A0)            ; bytes allocated
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    #$1,polySave(A0)              ; recording is on
        MOVEA.L   (A1),A1                       ; the polygon data
        MOVE.W    #$000A,(A1)+                  ; size of an empty polygon
        CLR.L     (A1)+                         ; top and left of the bounds
        CLR.L     (A1)+                         ; bottom and right
        RTS

;---------------------------------------------------------------------------------------------------
; ClosePoly                                                                                 $008B94
;
; ClosePgon is this same entry. Clears polySave, then walks the points
; for the bounding box. v is the first word of a point and h is the
; second, so the box is the least and greatest of each. SetHSize shrinks
; the handle to the size word, and ShowPen undoes the HidePen from
; OpenPoly. An empty polygon keeps the zero box written at the start
; of the walk.
;
; In:    none. thePoly is the open polygon
; Out:   the bounds and the handle size. pnVis has been increased
; Uses:  D0-D2, A0, A1. D3-D7 and A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Polygons
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

ClosePoly:
ClosePgon:
        MOVEM.L   D3-D7/A4,-(SP)
        MOVEA.L   (A5),A4
        MOVEA.L   (A4),A0                       ; the port
        CLR.L     polySave(A0)                  ; recording is off
        MOVEA.L   thePoly(A4),A4                ; the open polygon
        MOVEA.L   (A4),A0                       ; the polygon data
        MOVE.W    (A0)+,D7                      ; the size
        CLR.L     (A0)+                         ; clear the old bounds
        CLR.L     (A0)+
        MOVE.W    D7,D6
        SUBI.W    #polyPoints,D6                ; drop the header
        LSR.W     #2,D6                         ; the point count
        BEQ.S     EMPTY
        MOVE.W    (A0)+,D1                      ; v of the first point
        MOVE.W    D1,D2                         ; the first bottom
        MOVE.W    (A0)+,D3                      ; h of the first point
        MOVE.W    D3,D4                         ; the first right
        SUBQ.W    #1,D6                         ; this point is already counted
        BRA.S     RIGHTOK
CLOSEPOLY_NEXTPT:
        MOVE.W    (A0)+,D0                      ; v
        CMP.W     D1,D0
        BGE.S     CLOSEPOLY_TOPOK
        MOVE.W    D0,D1                         ; new top
CLOSEPOLY_TOPOK:
        CMP.W     D2,D0
        BLE.S     CLOSEPOLY_BOTOK
        MOVE.W    D0,D2                         ; new bottom
CLOSEPOLY_BOTOK:
        MOVE.W    (A0)+,D0                      ; h
        CMP.W     D3,D0
        BGE.S     CLOSEPOLY_LEFTOK
        MOVE.W    D0,D3                         ; new left
CLOSEPOLY_LEFTOK:
        CMP.W     D4,D0
        BLE.S     RIGHTOK
        MOVE.W    D0,D4                         ; new right
RIGHTOK:
        DBF       D6,CLOSEPOLY_NEXTPT
        MOVEA.L   (A4),A0
        LEA       polyBBox(A0),A0
        MOVE.W    D1,(A0)+                      ; top
        MOVE.W    D3,(A0)+                      ; left
        MOVE.W    D2,(A0)+                      ; bottom
        MOVE.W    D4,(A0)+                      ; right
EMPTY:
        MOVE.L    A4,-(SP)                      ; the polygon
        MOVE.W    D7,-(SP)                      ; its size
        JSR       SetHSize(PC)
        JSR       ShowPen(PC)
        MOVEM.L   (SP)+,D3-D7/A4
        RTS

;---------------------------------------------------------------------------------------------------
; KillPoly                                                                                  $008C02
;
; Frees the polygon. DisposRgn releases the handle.
;
; In:    4(SP)  the polygon
; Out:   the argument is removed
; Doc:   Inside Macintosh Vol I, QuickDraw, Polygons
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

KillPoly:
        JMP       DisposRgn(PC)

;---------------------------------------------------------------------------------------------------
; OffsetPoly                                                                                $008C06
;
; Adds dv to every v and dh to every h. The bounding box is stored as
; top, left, bottom, right, which is the same v, h pairing, so the loop
; moves the box along with the points. The size word is not a coordinate.
;
; In:    4(SP)  dv, the word pushed last
;        6(SP)  dh
;        8(SP)  the polygon
; Out:   the points and the bounds move. The three arguments are removed
; Uses:  D0-D2, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Polygons
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

OffsetPoly:
        MOVEA.L   (SP)+,A0                      ; the return
        MOVE.W    (SP)+,D0                      ; dv, pushed last
        MOVE.W    (SP)+,D1                      ; dh
        MOVEA.L   (SP)+,A1                      ; the polygon
        MOVEA.L   (A1),A1                       ; the polygon data
        MOVE.W    (A1)+,D2                      ; the size
        SUBQ.W    #2,D2                         ; leave the size word
        LSR.W     #2,D2                         ; longs in the bounds and the points
        SUBQ.W    #1,D2
OFFSETPOLY_NEXTPT:
        ADD.W     D0,(A1)+                      ; v, or the top or the bottom
        ADD.W     D1,(A1)+                      ; h, or the left or the right
        DBF       D2,OFFSETPOLY_NEXTPT
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; MapPoly                                                                                   $008C22
;
; Maps the polygon from the source rectangle into the destination
; rectangle. Equal rectangles leave the points where they are. Otherwise
; MapRect maps the bounds and MapPt maps each point.
;
; In:    8(A6)   the destination rectangle
;        $C(A6)  the source rectangle
;        $10(A6) the polygon
; Out:   the bounds and the points. The three arguments are removed
; Uses:  D0, A0. D7 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Polygons
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

MapPoly:
        LINK.W    A6,#0
        MOVEM.L   D7/A2-A4,-(SP)
        MOVEA.L   $C(A6),A2                     ; the source rectangle
        MOVEA.L   8(A6),A3                      ; the destination rectangle
        MOVE.L    (A2),D0
        CMP.L     (A3),D0
        BNE.S     MAPPOLY_CONT                  ; top and left differ
        MOVE.L    4(A2),D0
        CMP.L     4(A3),D0
        BEQ.S     MAPPOLY_NEXTPT_CONT_2         ; the rectangles are equal
MAPPOLY_CONT:
        MOVEA.L   $10(A6),A4                    ; the polygon
        MOVEA.L   (A4),A4                       ; the polygon data
        PEA       polyBBox(A4)                  ; the bounds
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        JSR       MapRect(PC)
        MOVE.W    (A4),D7                       ; the size
        SUBI.W    #polyPoints,D7                ; drop the header
        LSR.W     #2,D7                         ; the point count
        ADDA.W    #polyPoints,A4                ; the first point
        BRA.S     MAPPOLY_NEXTPT_CONT
MAPPOLY_NEXTPT:
        MOVE.L    A4,-(SP)                      ; this point
        MOVE.L    A2,-(SP)
        MOVE.L    A3,-(SP)
        JSR       MapPt(PC)
        ADDQ.W    #4,A4                         ; the next point
MAPPOLY_NEXTPT_CONT:
        DBF       D7,MAPPOLY_NEXTPT
MAPPOLY_NEXTPT_CONT_2:
        MOVEM.L   (SP)+,D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP                     ; polygon, source, destination
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrPoly                                                                                    $008C80
;
; Moves the pen to the first point and draws a line to each point after
; it. The polygon data is loaded again at every point, because DoLine
; can move the block. No points leaves the pen where it was.
;
; In:    8(A6)  the polygon
; Out:   the pen is at the last point, when there is one. The argument
;        is removed
; Uses:  D0, A0. D6, D7 and A4 are restored
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

FrPoly:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A4,-(SP)
        MOVEA.L   8(A6),A4                      ; the polygon
        MOVEA.L   (A4),A0                       ; the polygon data
        MOVE.W    (A0),D7                       ; the size
        SUBI.W    #polyPoints,D7                ; drop the header
        LSR.W     #2,D7                         ; the point count
        BEQ.S     FRPOLY_CONT_2                 ; no points
        MOVE.L    polyPoints(A0),-(SP)          ; the first point
        JSR       MoveTo(PC)
        MOVEQ     #14,D6                        ; the second point
        SUBQ.W    #1,D7                         ; every point after the first
        BRA.S     FRPOLY_CONT
FRPOLY_LOOP:
        MOVEA.L   (A4),A0                       ; the data again. A call can move it
        MOVE.L    0(A0,D6.W),-(SP)              ; the point at this offset
        ADDQ.W    #4,D6                         ; four bytes on
        JSR       DoLine(PC)
FRPOLY_CONT:
        DBF       D7,FRPOLY_LOOP
FRPOLY_CONT_2:
        MOVEM.L   (SP)+,D6-D7/A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; drop the polygon
        RTS

;---------------------------------------------------------------------------------------------------
; DrawPoly                                                                                  $008CC0
;
; Paints the interior. A hidden pen draws nothing. OpenRgn hides the
; pen and starts a region, FrPoly feeds it the edges, and one more line
; returns to the first point so the outline closes. CloseRgn packs that
; region and shows the pen. DrawRgn paints it with the mode and the
; pattern, and DisposRgn frees it.
;
; In:    8(A6)  the pattern
;        $C(A6) the mode
;        $E(A6) the polygon
; Out:   the interior. The pattern, the mode and the polygon are removed
; Uses:  D0, A0. A4 is restored
; Apple: QuickDraw/Classic/Polygons.m.a
;---------------------------------------------------------------------------------------------------

DrawPoly:
        LINK.W    A6,#0
        MOVE.L    A4,-(SP)                      ; A4 comes back
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        TST.W     pnVis(A0)                     ; negative while the pen is hidden
        BMI.S     DRAWPOLY_CONT                 ; draw nothing
        JSR       OpenRgn(PC)                   ; start a region and hide the pen
        MOVE.L    $E(A6),-(SP)                  ; the polygon
        JSR       FrPoly(PC)
        MOVEA.L   $E(A6),A0                     ; the polygon
        MOVEA.L   (A0),A0                       ; the polygon data
        MOVE.L    polyPoints(A0),-(SP)          ; the first point
        JSR       DoLine(PC)                    ; back to the first point
        CLR.L     -(SP)                         ; space for the region
        JSR       NewRgn(PC)
        MOVEA.L   (SP),A4                       ; the region NewRgn left
        JSR       CloseRgn(PC)                  ; pack the region and show the pen
        MOVE.L    A4,-(SP)                      ; the region
        MOVE.W    $C(A6),-(SP)                  ; the mode
        MOVE.L    8(A6),-(SP)                   ; the pattern
        JSR       DrawRgn(PC)
        MOVE.L    A4,-(SP)
        JSR       DisposRgn(PC)
DRAWPOLY_CONT:
        MOVEM.L   (SP)+,A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP                     ; pattern, mode and polygon
        JMP       (A0)
