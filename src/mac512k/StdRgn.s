; StdRgn.s
; Regions: frame, paint, and geometry
; $008D18-$00944A
;
; A region handle points at a size word, an eight-byte bounding box and
; the inversion points. Each point is v then h. A rectangle has no points
; and its size is 10. Any other shape lists, for each v where the region
; changes, that v, the horizontal coordinates in pairs, and $7FFF. One
; more $7FFF ends the data. A pixel is inside when an odd number of those
; points have an equal or smaller v and an equal or smaller h.
;
; StdRgn records the verb and draws. A frame goes through FrRgn: a copy
; is inset by the pen size, and the difference is painted. Paint, erase,
; invert and fill go through DrawRgn, which fills the region with RgnBlt.
; While rgnSave is set, a frame also adds its points to rgnBuf. OpenRgn
; allocates that buffer and hides the pen. CloseRgn sorts the points,
; drops pairs of equal points, and packs the rest into the caller's region.
;
; SectRgn, UnionRgn, DiffRgn and XorRgn share DoRgnOp. An easy case copies
; one region, empties the destination, or stores one rectangle. The other
; cases ask RgnOp for the points. InsetRgn runs that operation twice, once
; on each axis, and swaps v with h between the two passes.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a

;---------------------------------------------------------------------------------------------------
; StdRgn                                                                                    $008D18
;
; Records the verb in the picture, then draws. CheckPic returns N or Z
; when the picture records nothing. It leaves the port in A3 and the
; globals in A4. The picture byte is the FrameRgn opcode, $80, plus
; the verb.
;
; Verb 0 is a frame. FrRgn draws the edge. PushVerb has already pushed
; the mode and the pattern. When rgnSave is set, PutRgn also adds this
; region's points to the open region. Any other verb reaches DrawRgn.
;
; In:    $C(A6)  the verb. 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
;        8(A6)   the region
;        (A5)    the globals
; Out:   the verb and the region are removed
; Uses:  D0-D5, A0, A1. D6, D7 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
StdRgn:
        LINK.W    A6,#0
        MOVEM.L   D6-D7/A2-A4,-(SP)
        MOVE.B    $C(A6),D7                     ; 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
        JSR       CheckPic(PC)                  ; the port in A3, the globals in A4
        BLE.W     STDRGN_NOTPIC                 ; the picture records nothing
        MOVE.B    D7,-(SP)                      ; the verb
        JSR       PutPicVerb(PC)
        MOVE.W    #$0080,D0                     ; picture opcode of FrameRgn
        ADD.W     D7,D0                         ; paint, erase, invert and fill follow it
        MOVE.B    D0,-(SP)
        JSR       PutPicByte(PC)
        MOVE.L    8(A6),-(SP)                   ; the region
        JSR       PutPicRgn(PC)
STDRGN_NOTPIC:
        MOVE.L    8(A6),-(SP)                   ; under the mode and the pattern
        JSR       PushVerb(PC)                  ; pnMode and pnPat, or the verb's own pair
        TST.B     D7                            ; frame?
        BNE.S     STDRGN_NOTPIC_NO_2            ; not a frame
        TST.L     rgnSave(A3)                   ; a region is open
        BEQ.S     STDRGN_NOTPIC_NO              ; no open region
        MOVE.L    8(A6),-(SP)                   ; this region
        MOVE.L    rgnBuf(A4),-(SP)              ; the open region's point buffer
        PEA       rgnIndex(A4)                  ; bytes used
        PEA       rgnMax(A4)                    ; bytes allocated
        JSR       PutRgn(PC)
STDRGN_NOTPIC_NO:
        JSR       FrRgn(PC)                     ; the edge
        BRA.S     STDRGN_NOTPIC_CONT
STDRGN_NOTPIC_NO_2:
        JSR       DrawRgn(PC)                   ; paint, erase, invert, fill
STDRGN_NOTPIC_CONT:
        MOVEM.L   (SP)+,D6-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; the verb and the region
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CallRgn                                                                                   $008D82
;
; Pushes the verb and the region and calls rgnProc. A nil grafProcs
; selects StdRgn. The verb is a byte, so pushing it takes a word.
;
; In:    D0     the verb
;        4(SP)  the region
; Out:   StdRgn removes the verb and the region
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
CallRgn:
        MOVEA.L   (SP)+,A0                      ; the trap's return
        MOVEA.L   (SP)+,A1                      ; the region
        MOVE.B    D0,-(SP)                      ; the verb, in a word
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)                      ; StdRgn returns to the caller
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    grafProcs(A0),D0              ; grafProcs, or nil
        LEA       StdRgn(PC),A0
        BEQ.S     CALLRGN_USESTD                ; no proc record: StdRgn
        MOVEA.L   D0,A0                         ; the proc record
        MOVEA.L   rgnProc(A0),A0                ; the port's rgnProc
CALLRGN_USESTD:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrameRgn                                                                                  $008DA2
;
; Verb 0, frame.
;
; In:    4(SP)  the region
; Out:   StdRgn removes the verb and the region
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
FrameRgn:
        MOVEQ     #0,D0                         ; frame
        JMP       CallRgn(PC)

;---------------------------------------------------------------------------------------------------
; PaintRgn                                                                                  $008DA8
;
; Verb 1, paint.
;
; In:    4(SP)  the region
; Out:   StdRgn removes the verb and the region
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
PaintRgn:
        MOVEQ     #1,D0                         ; paint
        JMP       CallRgn(PC)

;---------------------------------------------------------------------------------------------------
; EraseRgn                                                                                  $008DAE
;
; Verb 2, erase.
;
; In:    4(SP)  the region
; Out:   StdRgn removes the verb and the region
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
EraseRgn:
        MOVEQ     #2,D0                         ; erase
        JMP       CallRgn(PC)

;---------------------------------------------------------------------------------------------------
; InverRgn                                                                                  $008DB4
;
; Verb 3, invert. Inside Macintosh spells this InvertRgn.
;
; In:    4(SP)  the region
; Out:   StdRgn removes the verb and the region
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
InverRgn:
        MOVEQ     #3,D0                         ; invert
        JMP       CallRgn(PC)

;---------------------------------------------------------------------------------------------------
; FillRgn                                                                                   $008DBA
;
; Copies eight bytes over the port's fillPat, then draws with verb 4.
; The pattern is the argument nearest the return.
;
; In:    4(SP)  the pattern
;        8(SP)  the region
; Out:   fillPat is replaced. StdRgn consumes the region
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
FillRgn:
        MOVEA.L   (SP)+,A0                      ; the return
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)                      ; the return, above the region
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+                   ; four bytes of the pattern
        MOVE.L    (A1)+,(A0)+                   ; the other four
        MOVEQ     #4,D0                         ; fill
        JMP       CallRgn(PC)

;---------------------------------------------------------------------------------------------------
; DrawRgn                                                                                   $008DD2
;
; Fills a region in the current port. A negative pnVis draws nothing.
; Source and destination are both portBits, and both rectangles are
; the bitmap bounds. RgnBlt clips to clipRgn, visRgn and this region.
;
; In:    $E(A6)  the region
;        $C(A6)  the transfer mode
;        8(A6)   the pattern
;        (A5)    the globals
; Out:   the three arguments are removed
; Uses:  A0
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
DrawRgn:
        LINK.W    A6,#0
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0                       ; the port
        TST.W     pnVis(A0)
        BMI.S     DRAWRGN_EXIT_2                ; the pen is hidden
        PEA       portBits(A0)                  ; source bitmap: portBits
        MOVE.L    (SP),-(SP)                    ; destination bitmap, the same
        PEA       portBits+bounds(A0)           ; source rectangle: the bitmap bounds
        MOVE.L    (SP),-(SP)                    ; destination rectangle, the same
        MOVE.W    $C(A6),-(SP)                  ; the mode from PushVerb
        MOVE.L    8(A6),-(SP)                   ; the pattern from PushVerb
        MOVE.L    clipRgn(A0),-(SP)             ; clipRgn
        MOVE.L    visRgn(A0),-(SP)              ; visRgn
        MOVE.L    $E(A6),-(SP)                  ; the region to draw
        JSR       RgnBlt(PC)
DRAWRGN_EXIT_2:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP                     ; the region, the mode and the pattern
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrRgn                                                                                     $008E0E
;
; Draws the edge of a region. A rectangular region goes to FrRect.
; Any other shape is copied, inset by the pen size, and the original
; minus that copy is what DrawRgn paints. A hidden pen returns at once.
;
; In:    $E(A6)  the region
;        $C(A6)  the transfer mode
;        8(A6)   the pattern
;        (A5)    the globals
; Out:   the three arguments are removed. A full heap makes NewHandle
;        or SetHSize stop with system error 25
; Uses:  D0-D6, A0-A2. D7, A3 and A4 are restored
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
FrRgn:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4                       ; the globals
        MOVEA.L   (A4),A3                       ; the port
        TST.W     pnVis(A3)                     ; negative while the pen is hidden
        BMI.W     FRRGN_CONT                    ; hidden pen: nothing to draw
        MOVEA.L   $E(A6),A0                     ; the region
        MOVEA.L   (A0),A0                       ; the region data
        CMPI.W    #rgnData,rgnSize(A0)          ; 10 bytes: one rectangle
        BNE.S     FRRGN_NOTRECT
        PEA       rgnBBox(A0)                   ; its bounds
        JSR       FrRect(PC)
        BRA.S     FRRGN_CONT
FRRGN_NOTRECT:
        CLR.L     -(SP)                         ; space for a temporary region
        JSR       NewRgn(PC)
        MOVE.L    (SP)+,D7
        MOVE.L    $E(A6),-(SP)                  ; copy the region into it
        MOVE.L    D7,-(SP)
        JSR       CopyRgn(PC)
        MOVE.L    D7,-(SP)
        MOVE.L    pnSize(A3),-(SP)              ; pen height and width, dv then dh
        JSR       InsetRgn(PC)
        MOVE.L    $E(A6),-(SP)
        MOVE.L    D7,-(SP)
        MOVE.L    D7,-(SP)                      ; temporary = region minus the inset copy
        JSR       DiffRgn(PC)
        MOVE.L    D7,-(SP)
        MOVE.W    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       DrawRgn(PC)                   ; paint that edge
        MOVE.L    D7,-(SP)
        JSR       DisposRgn(PC)                 ; free the temporary region
FRRGN_CONT:
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP                     ; the region, the mode and the pattern
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; NewRgn                                                                                    $008E82
;
; Allocates an empty region: 10 bytes, the size and a box of zeros.
; D3 and A2 are kept across NewHandle.
;
; In:    4(SP)  space for the result, already pushed by the caller
; Out:   4(SP)  the new region. A full heap stops with system error 25
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
NewRgn:
        MOVEM.L   D3/A2,-(SP)
        CLR.L     -(SP)                         ; space for the handle
        MOVE.W    #rgnData,-(SP)                ; 10 bytes: size and an empty box
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A0
        MOVEM.L   (SP)+,D3/A2
        MOVE.L    A0,4(SP)                      ; NewRgn's result, above the return
        MOVEA.L   (A0),A0                       ; the region data
        MOVE.W    #rgnData,(A0)+                ; rgnSize
        CLR.L     (A0)+                         ; top and left are 0
        CLR.L     (A0)+                         ; bottom and right are 0
        RTS

;---------------------------------------------------------------------------------------------------
; DisposRgn                                                                                 $008EA6
;
; Frees a region. The body is the same DisposHandle that frees a picture.
; D3 and A2 are kept across it.
;
; In:    4(SP)  the region
; Out:   the argument is removed
; Uses:  D0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
DisposRgn:
        MOVEA.L   (SP)+,A0                      ; the return
        MOVEA.L   (SP)+,A1                      ; the region
        MOVEM.L   D3/A0/A2,-(SP)
        MOVE.L    A1,-(SP)
        JSR       KILLPICTURE_BODY(PC)          ; DisposHandle
        MOVEM.L   (SP)+,D3/A0/A2
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; OpenRgn                                                                                   $008EBA
;
; Starts an open region. rgnSave becomes 1, rgnBuf is a new 256-byte
; handle, and rgnIndex is 0. HidePen makes the following framed shapes
; record inversion points instead of drawing. CloseRgn packs them.
;
; In:    (A5)  the globals
; Out:   rgnSave, rgnBuf, rgnIndex and rgnMax. A full heap stops with
;        system error 25
; Uses:  D0, A0, A1. D3 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
OpenRgn:
        MOVEM.L   D3/A2-A4,-(SP)
        MOVEA.L   (A5),A4                       ; the globals
        MOVEA.L   (A4),A0                       ; the port
        MOVE.L    #$1,rgnSave(A0)               ; 1: a region is open
        CLR.W     rgnIndex(A4)                  ; no points yet
        CLR.L     -(SP)
        MOVE.W    #$0100,-(SP)                  ; 256 bytes, room for 64 points
        MOVE.W    (SP),rgnMax(A4)               ; rgnMax is that size
        JSR       NewHandle_Inline(PC)
        MOVE.L    (SP)+,rgnBuf(A4)              ; rgnBuf
        JSR       HidePen(PC)                   ; framed shapes record points instead of drawing
        MOVEM.L   (SP)+,D3/A2-A4
        RTS

;---------------------------------------------------------------------------------------------------
; CloseRgn                                                                                  $008EEA
;
; Ends the open region. The points in rgnBuf are sorted, pairs of equal
; points are removed, and PackRgn writes the caller's region. With no
; region open, the argument is removed and nothing else changes.
;
; In:    8(A6)  the region that receives the result
;        (A5)   the globals
; Out:   the region is replaced. rgnSave is cleared and rgnBuf is freed.
;        A full heap stops with system error 25
; Uses:  D0-D2, A0, A1. D3 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
CloseRgn:
        LINK.W    A6,#-2
        MOVEM.L   D3/A2-A4,-(SP)
        MOVEA.L   (A5),A4                       ; the globals
        MOVEA.L   (A4),A0                       ; the port
        TST.L     rgnSave(A0)
        BEQ.S     CLOSERGN_EXIT                 ; no region is open
        CLR.L     rgnSave(A0)                   ; the region is closed
        JSR       ShowPen(PC)                   ; undo HidePen
        MOVE.W    rgnIndex(A4),D0
        LSR.W     #2,D0                         ; rgnIndex is a byte count. This is the number of points
        MOVE.W    D0,-2(A6)
        MOVEA.L   rgnBuf(A4),A3
        MOVE.L    (A3),-(SP)                    ; the points
        MOVE.W    D0,-(SP)
        JSR       SortPoints(PC)                ; sorted by v, then by h
        MOVE.L    (A3),-(SP)
        PEA       -2(A6)
        JSR       CullPoints(PC)                ; equal points cancel, and the count is updated
        MOVE.L    A3,-(SP)
        MOVE.W    -2(A6),-(SP)                  ; points left after the cull
        MOVE.L    8(A6),-(SP)                   ; the caller's region
        JSR       PackRgn(PC)                   ; back into the region
        MOVE.L    A3,-(SP)
        JSR       KILLPICTURE_BODY(PC)          ; free rgnBuf. The handle in rgnBuf stays
CLOSERGN_EXIT:
        MOVEM.L   (SP)+,D3/A2-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; the region argument
        RTS

;---------------------------------------------------------------------------------------------------
; CopyRgn                                                                                   $008F42
;
; Copies one region's data into another. The destination handle is
; resized when the sizes differ. The same handle is left alone.
;
; The copy counts long words. Carry from the shift means the size is
; 2 more than a multiple of 4, and that word is copied first. DBF then
; copies one long word for each remaining count.
;
; In:    $C(A6)  the source region
;        8(A6)   the destination region
; Out:   the destination holds the source data. Both arguments are
;        removed. A full heap stops with system error 25
; Uses:  D0, A0, A1. D3 and A2 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
CopyRgn:
        LINK.W    A6,#0
        MOVEA.L   $C(A6),A0
        MOVEA.L   8(A6),A1
        CMPA.L    A0,A1
        BEQ.S     COPYRGN_EXIT                  ; the same handle
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
        MOVE.W    rgnSize(A0),D0                ; the source size
        CMP.W     rgnSize(A1),D0
        BEQ.S     COPYRGN_OK                    ; the destination is already this size
        MOVEM.L   D0/D3/A2,-(SP)
        MOVE.L    8(A6),-(SP)
        MOVE.W    D0,-(SP)
        JSR       SetHSize(PC)                  ; SetHSize can move either block
        MOVEM.L   (SP)+,D0/D3/A2
        MOVEA.L   $C(A6),A0                     ; both addresses again
        MOVEA.L   8(A6),A1
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
COPYRGN_OK:
        LSR.W     #2,D0                         ; long words. Carry set: one word remains
        BCC.S     COPYRGN_OK_2
        MOVE.W    (A0)+,(A1)+                   ; the odd word
        BRA.S     COPYRGN_OK_2
COPYRGN_LOOP:
        MOVE.L    (A0)+,(A1)+
COPYRGN_OK_2:
        DBF       D0,COPYRGN_LOOP
COPYRGN_EXIT:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; both regions
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SetEmptyRgn                                                                               $008F90
;
; Makes a region empty by continuing in SetRecRgn with the rectangle
; (0, 0, 0, 0). SetRecRgn returns to this routine's caller.
;
; In:    4(SP)  the region
; Out:   the region is an empty rectangle
; Uses:  D0, A0, A1. D3 and A2 are restored by SetRecRgn
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
SetEmptyRgn:
        MOVEA.L   (SP)+,A0                      ; the return
        CLR.L     -(SP)                         ; top and left, 0
        CLR.L     -(SP)                         ; bottom and right, 0
        MOVE.L    A0,-(SP)
        JMP       SetRecRgn(PC)

;---------------------------------------------------------------------------------------------------
; SetRecRgn                                                                                 $008F9C
;
; Makes a region a rectangle. Inside Macintosh spells this SetRectRgn.
; A box with no area becomes (0, 0, 0, 0). The handle grows or shrinks
; to 10 bytes when it holds point data.
;
; In:    $10(A6)  the region
;        $E(A6)   left
;        $C(A6)   top
;        $A(A6)   right
;        8(A6)    bottom
; Out:   the arguments are removed. A full heap stops with system error 25
; Uses:  D0, A0, A1. D3 and A2 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
SetRecRgn:
        LINK.W    A6,#0
        MOVEM.L   D3/A2,-(SP)
        MOVEA.L   $10(A6),A0                    ; the region
        MOVEA.L   (A0),A1
        CMPI.W    #rgnData,rgnSize(A1)          ; 10 bytes: a rectangle has no point data
        BEQ.S     SETRECTRGN_OK
        MOVE.L    A0,-(SP)
        MOVE.W    #rgnData,-(SP)
        JSR       SetHSize(PC)                  ; shrink or grow to 10 bytes
        MOVEA.L   $10(A6),A0                    ; SetHSize can move the block
        MOVEA.L   (A0),A1
        MOVE.W    #rgnData,rgnSize(A1)          ; rgnSize
SETRECTRGN_OK:
        MOVE.L    $C(A6),rgnBBox(A1)            ; top and left. The last argument sits at the lowest address
        MOVE.L    8(A6),rgnBBox+botRight(A1)    ; bottom and right
        MOVE.W    rgnBBox+left(A1),D0
        CMP.W     rgnBBox+right(A1),D0
        BGE.S     SETRECTRGN_EMPTY              ; left is not left of right
        MOVE.W    rgnBBox+top(A1),D0
        CMP.W     rgnBBox+bottom(A1),D0
        BLT.S     SETRECTRGN_DONE               ; top is above bottom
SETRECTRGN_EMPTY:
        CLR.L     rgnBBox(A1)                   ; an empty box is (0, 0, 0, 0)
        CLR.L     rgnBBox+botRight(A1)
SETRECTRGN_DONE:
        MOVEM.L   (SP)+,D3/A2
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP                     ; the region, left, top, right and bottom
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; RectRgn                                                                                   $008FFA
;
; Turns a Rect into a region. The two longs of the rectangle are pushed
; under the region handle, and SetRecRgn returns to this routine's caller.
;
; In:    8(SP)  the rectangle
;        4(SP)  the region
; Out:   SetRecRgn removes the region and the four coordinates
; Uses:  A0, A1, and what SetRecRgn uses
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
RectRgn:
        MOVEA.L   (SP)+,A0                      ; the return
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.L    (A1)+,-(SP)                   ; top and left
        MOVE.L    (A1)+,-(SP)                   ; bottom and right
        MOVE.L    A0,-(SP)
        JMP       SetRecRgn(PC)

;---------------------------------------------------------------------------------------------------
; OfsetRgn                                                                                  $009008
;
; Moves a region by dh and dv. Inside Macintosh spells this OffsetRgn.
; The box moves, and so does every v and h in the point data. A
; rectangular region stops after the box.
;
; In:    8(SP)  the region
;        6(SP)  dh
;        4(SP)  dv
; Out:   the arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
OfsetRgn:
        MOVEA.L   (SP)+,A1                      ; the return
        MOVE.W    (SP)+,D1                      ; dv. OffsetRgn pushes dh, then dv
        MOVE.W    (SP)+,D0                      ; dh
        MOVEA.L   (SP)+,A0                      ; the region
        MOVEA.L   (A0),A0
        ADDQ.W    #2,A0                         ; the bounding box
        ADD.W     D1,(A0)+                      ; top
        ADD.W     D0,(A0)+                      ; left
        ADD.W     D1,(A0)+                      ; bottom
        ADD.W     D0,(A0)+                      ; right
        CMPI.W    #rgnData,rgnSize-rgnData(A0)  ; 10 bytes: a rectangle has no points
        BEQ.S     OFFSETRGN_NXTHOR_DONE
OFFSETRGN_LOOP:
        ADD.W     D1,(A0)+                      ; v of this row
OFFSETRGN_NXTHOR:
        ADD.W     D0,(A0)+                      ; h where this row starts to differ
        ADD.W     D0,(A0)+                      ; h where that run ends
        CMPI.W    #$7FFF,(A0)                   ; end of the row
        BNE.S     OFFSETRGN_NXTHOR
        ADDQ.W    #2,A0                         ; skip the row's $7FFF
        CMPI.W    #$7FFF,(A0)                   ; a second $7FFF ends the region
        BNE.S     OFFSETRGN_LOOP
OFFSETRGN_NXTHOR_DONE:
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; InsetRgn                                                                                  $00903A
;
; Insets a region by dh on the left and right and by dv on the top and
; bottom. A negative distance grows the region. Zero for both returns.
; A rectangle is inset with InsetRect, and a box with no area is cleared.
;
; Any other shape uses HINSET twice. RgnOp only moves vertical edges,
; so the first pass uses dh and then swaps v with h. The second pass
; uses dv, and the swap puts the coordinates back.
;
; In:    $C(A6)  the region
;        $A(A6)  dh
;        8(A6)   dv
; Out:   the arguments are removed. A full heap stops with system error 25
; Uses:  D0-D2, D5, A0, A1. D3-D7 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
InsetRgn:
        LINK.W    A6,#0
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.L    8(A6),D6                      ; dv in the high word, dh in the low word
        BEQ.W     SWAP2_CONT                    ; both are 0
        MOVEA.L   $C(A6),A4                     ; the region
        MOVEA.L   (A4),A3                       ; the region data
        MOVE.W    (A3)+,D7                      ; rgnSize. A3 now points at the box
        CMPI.W    #rgnData,D7                   ; a rectangle
        BNE.S     INSETRGN_NOTRECT              ; not a rectangle
        MOVE.L    A3,-(SP)                      ; the box
        MOVE.L    D6,-(SP)                      ; dh, with dv nearest InsetRect
        JSR       InsetRect(PC)
        MOVE.W    left(A3),D0
        CMP.W     right(A3),D0
        BGE.S     INSETRGN_EMPTY                ; no width
        MOVE.W    top(A3),D0
        CMP.W     bottom(A3),D0
        BLT.W     SWAP2_CONT                    ; the box still has area
INSETRGN_EMPTY:
        CLR.L     (A3)+                         ; top and left
        CLR.L     (A3)+                         ; bottom and right
        BRA.W     SWAP2_CONT
INSETRGN_NOTRECT:
        ADD.W     D7,D7                         ; the point buffer is twice the region
        CLR.L     -(SP)                         ; space for the handle
        MOVE.W    D7,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A3
        BSR.S     HINSET                        ; dh: move the vertical edges, then swap v and h
        SWAP      D6                            ; dv into the low word
        BSR.S     HINSET                        ; dv moves those edges, and the swap restores v and h
        BRA.W     INSETRGN_FINISH

;---------------------------------------------------------------------------------------------------
; HINSET                                                                                    $009092
;
; Moves the vertical edges of a region by D6.W and swaps v with h in
; every resulting point. InsetRgn calls it once for each axis. The
; points are sorted and packed back into the same region.
;
; In:    A3     handle of the point buffer
;        A4     the region, source and destination
;        D6.W   the distance
;        D7.W   the buffer size in bytes, before RgnOp grows it
; Out:   the region is replaced, with v and h exchanged
; Uses:  D0, D1, D5, A0
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
HINSET:
        CLR.W     -(SP)                         ; space for the number of points
        MOVE.L    A4,-(SP)                      ; rgnA
        MOVE.L    A4,-(SP)                      ; rgnB. The inset operation leaves it unread
        MOVE.L    A3,-(SP)                      ; the point buffer
        MOVE.W    D7,-(SP)                      ; its size
        MOVE.W    #8,-(SP)                      ; operation 8, inset
        MOVE.W    D6,-(SP)                      ; the distance. Positive makes the region smaller
        ST.B      -(SP)                         ; the buffer may grow
        JSR       RgnOp(PC)
        MOVE.W    (SP)+,D5                      ; the number of points
        MOVEA.L   (A3),A0
        MOVE.W    D5,D1
        BRA.S     SWAP2
SWAPLP:
        MOVE.L    (A0),D0
        SWAP      D0                            ; v and h trade places. The new v is the old h
        MOVE.L    D0,(A0)+
SWAP2:
        DBF       D1,SWAPLP
        MOVE.L    (A3),-(SP)                    ; the points
        MOVE.W    D5,-(SP)
        JSR       SortPoints(PC)                ; sorted on the swapped coordinate
        MOVE.L    A3,-(SP)
        MOVE.W    D5,-(SP)
        MOVE.L    A4,-(SP)
        JSR       PackRgn(PC)                   ; back into the region
        RTS
INSETRGN_FINISH:
        MOVE.L    A3,-(SP)
        JSR       KILLPICTURE_BODY(PC)          ; free the point buffer
SWAP2_CONT:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; the region, dh and dv
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; EmptyRgn                                                                                  $0090E0
;
; Reports whether a region is empty. The region's box replaces the
; handle, and EmptyRect returns to this routine's caller.
;
; In:    4(SP)  the region
; Out:   the boolean above the argument is TRUE when the box has no area
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
EmptyRgn:
        MOVEA.L   (SP)+,A0                      ; the return
        MOVEA.L   (SP)+,A1                      ; the region
        MOVEA.L   (A1),A1
        PEA       rgnBBox(A1)                   ; EmptyRect tests the box
        MOVE.L    A0,-(SP)
        JMP       EmptyRect(PC)

;---------------------------------------------------------------------------------------------------
; EqualRgn                                                                                  $0090F0
;
; Compares two regions. The same handle is equal. Otherwise the bytes
; of the two blocks are compared, long words first and then whatever
; the size leaves over.
;
; In:    8(SP)  one region
;        4(SP)  the other
; Out:   $C(SP)  1 when they are equal, 0 otherwise. The handles are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
EqualRgn:
        MOVEA.L   4(SP),A0                      ; one region
        MOVEA.L   8(SP),A1                      ; the other
        CMPA.L    A0,A1
        BEQ.S     EQUALRGN_LOOP2_OK             ; the same handle
        MOVEA.L   (A0),A0
        MOVEA.L   (A1),A1
        MOVE.W    rgnSize(A0),D0                ; the size
        MOVE.W    D0,D1
        LSR.W     #2,D1
        SUBQ.W    #1,D1                         ; long words, minus 1 for DBF
EQUALRGN_LOOP:
        CMPM.L    (A0)+,(A1)+
        DBNE      D1,EQUALRGN_LOOP
        BNE.S     EQUALRGN_LOOP2_CONT           ; a long word differed
        ANDI.W    #3,D0                         ; bytes left after the long words
        BEQ.S     EQUALRGN_LOOP2_OK             ; none left: the regions are equal
EQUALRGN_LOOP2:
        CMPM.B    (A0)+,(A1)+
        BNE.S     EQUALRGN_LOOP2_CONT
        SUBQ.W    #1,D0
        BNE.S     EQUALRGN_LOOP2
EQUALRGN_LOOP2_OK:
        MOVE.B    #1,$C(SP)                     ; TRUE
        BRA.S     EQUALRGN_DONE
EQUALRGN_LOOP2_CONT:
        CLR.B     $C(SP)                        ; FALSE
EQUALRGN_DONE:
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; both regions
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SectRgn                                                                                   $009130
;
; The intersection of two regions: pixels that are in both. DoRgnOp
; does the work. Operation 0.
;
; In:    12(SP)  source A
;        8(SP)   source B
;        4(SP)   the destination. It may be either source
; Out:   DoRgnOp removes the three regions
; Uses:  D0-D2, A0, A1. D3-D7 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
SectRgn:
        MOVEQ     #0,D0                         ; intersection
        JMP       DoRgnOp(PC)

;---------------------------------------------------------------------------------------------------
; UnionRgn                                                                                  $009136
;
; The union of two regions: pixels that are in either. Operation 4.
;
; In:    the same arguments as SectRgn
; Out:   DoRgnOp removes the three regions
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
UnionRgn:
        MOVEQ     #4,D0                         ; union
        JMP       DoRgnOp(PC)

;---------------------------------------------------------------------------------------------------
; DiffRgn                                                                                   $00913C
;
; The difference of two regions: pixels that are in A and not in B.
; Operation 2.
;
; In:    the same arguments as SectRgn
; Out:   DoRgnOp removes the three regions
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
DiffRgn:
        MOVEQ     #2,D0                         ; A minus B
        JMP       DoRgnOp(PC)

;---------------------------------------------------------------------------------------------------
; XorRgn                                                                                    $009142
;
; The exclusive or of two regions: pixels that are in one region and
; not in both. XOrRgn is the same entry. Operation 6.
;
; In:    the same arguments as SectRgn
; Out:   DoRgnOp removes the three regions
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
XorRgn:
XOrRgn:
        MOVEQ     #6,D0                         ; exclusive or
        JMP       DoRgnOp(PC)

;---------------------------------------------------------------------------------------------------
; DoRgnOp                                                                                   $009148
;
; Calculates an intersection, difference, union or exclusive or.
; Equal regions copy A, or become empty when the operation is a
; difference or an exclusive or. An empty region drops out of a union
; or an exclusive or. Disjoint boxes make an intersection empty and
; leave a difference equal to A. The intersection of two rectangles
; is stored with RectRgn. Every other case builds the points in RgnOp
; and packs them into the destination.
;
; In:    D0.W    0 intersection, 2 A minus B, 4 union, 6 exclusive or
;        $10(A6) source A
;        $C(A6)  source B
;        8(A6)   destination
; Out:   the three arguments are removed. -8(A6) holds a box when the
;        rectangles or the bounds are intersected. A full heap stops
;        with system error 25
; Uses:  D0-D2, A0, A1. D3-D7 and A2-A4 are restored
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
DoRgnOp:
        LINK.W    A6,#-8
        MOVEM.L   D3-D7/A2-A4,-(SP)
        MOVE.W    D0,D5                         ; 0 sect, 2 diff, 4 union, 6 xor
        MOVEA.L   $10(A6),A2                    ; source A
        MOVEA.L   $C(A6),A3                     ; source B
        MOVEA.L   8(A6),A4                      ; destination
        CLR.B     -(SP)                         ; space for EqualRgn's boolean
        MOVE.L    A2,-(SP)                      ; one region
        MOVE.L    A3,-(SP)                      ; the other
        JSR       EqualRgn(PC)
        TST.B     (SP)+
        BEQ.S     XORRGN_NOTSAME                ; the regions differ
        ANDI.W    #2,D5                         ; bit 1 is set for difference and exclusive or
        BNE.S     XORRGN_ZERO                   ; those two are empty when A and B are the same
XORRGN_COPY:
        MOVE.L    A2,-(SP)
        MOVE.L    A4,-(SP)
        JSR       CopyRgn(PC)                   ; intersection or union of a region with itself
        BRA.W     JDONE_DONE
XORRGN_ZERO:
        MOVE.L    A4,-(SP)
        JSR       SetEmptyRgn(PC)               ; difference or exclusive or of a region with itself
        BRA.W     JDONE_DONE
XORRGN_NOTSAME:
        MOVEA.L   (A2),A0
        MOVEA.L   (A3),A1
        CMPI.W    #2,D5
        BGT.S     UNIXOR
        BLT.S     BBOXES
        MOVE.W    rgnBBox+left(A1),D0           ; left of B
        CMP.W     rgnBBox+right(A1),D0          ; right of B
        BGE.S     XORRGN_COPY                   ; B is empty, so A minus B is A
BBOXES:
        PEA       rgnBBox(A0)                   ; the box of A
        PEA       rgnBBox(A1)                   ; the box of B
        MOVE.W    #2,-(SP)                      ; two rectangles
        PEA       -8(A6)                        ; where RSect writes the intersection
        JSR       RSect(PC)
        BNE.S     BBOXES_EMPTY                  ; the boxes meet
        TST.W     D5                            ; operation 0?
        BEQ.S     XORRGN_ZERO                   ; disjoint boxes: the intersection is empty
        BRA.S     XORRGN_COPY                   ; disjoint boxes: the difference is A
BBOXES_EMPTY:
        MOVEA.L   (A2),A0
        MOVEA.L   (A3),A1
        TST.W     D5
        BNE.S     JDONE_NO_2
        CMPI.W    #rgnData,rgnSize(A0)          ; A is one rectangle
        BNE.S     JDONE_NO_2
        CMPI.W    #rgnData,rgnSize(A1)          ; B is one rectangle
        BNE.S     JDONE_NO_2
        MOVE.L    A4,-(SP)                      ; the destination
        PEA       -8(A6)                        ; the intersection RSect left at -8(A6)
        JSR       RectRgn(PC)
        BRA.W     JDONE_DONE
UNIXOR:
        MOVE.W    rgnBBox+left(A1),D0           ; left of B
        CMP.W     rgnBBox+right(A1),D0          ; right of B
        BGE.S     XORRGN_COPY                   ; B is empty, so the union or exclusive or is A
        MOVE.W    rgnBBox+left(A0),D0           ; left of A
        CMP.W     rgnBBox+right(A0),D0          ; right of A
        BLT.S     JDONE_NO_2                    ; A has area
        MOVEA.L   A3,A2
        BRA.W     XORRGN_COPY                   ; A is empty: copy B
JDONE_NO_2:
        MOVE.W    rgnSize(A0),D4
        ADD.W     rgnSize(A1),D4
        ADD.W     D4,D4                         ; twice the two sizes
        CLR.L     -(SP)                         ; space for the handle
        MOVE.W    D4,-(SP)
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A3                      ; the point buffer
        CLR.W     -(SP)                         ; space for the number of points
        MOVE.L    $10(A6),-(SP)                 ; source A
        MOVE.L    $C(A6),-(SP)                  ; source B
        MOVE.L    A3,-(SP)                      ; the point buffer
        MOVE.W    D4,-(SP)                      ; its size
        MOVE.W    D5,-(SP)                      ; the operation
        CLR.W     -(SP)                         ; distance 0. Only an inset uses it
        ST.B      -(SP)                         ; the buffer may grow
        JSR       RgnOp(PC)
        MOVE.W    (SP)+,D6                      ; the number of points
        MOVE.L    A3,-(SP)
        MOVE.W    D6,-(SP)
        MOVE.L    A4,-(SP)                      ; the destination region
        JSR       PackRgn(PC)                   ; back into the region
        MOVE.L    A3,-(SP)
        JSR       KILLPICTURE_BODY(PC)          ; free the point buffer
JDONE_DONE:
        MOVEM.L   (SP)+,D3-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP                     ; both sources and the destination
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PtInRgn                                                                                   $00923E
;
; Reports whether a pixel is in a region. A pixel outside the box is
; outside. A rectangular region contains every pixel of its box.
; Otherwise each inversion point on this row or above it, at this h
; or to its left, flips the answer. An odd number means inside.
;
; In:    $C(A6)  the point, v then h
;        8(A6)   the region
; Out:   $10(A6)  1 inside, 0 outside. The point and the region are removed
; Uses:  D0-D2, A0. D3 is restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
PtInRgn:
        LINK.W    A6,#0
        MOVE.L    D3,-(SP)
        MOVE.W    $E(A6),D1                     ; h of the point
        MOVE.W    $C(A6),D2                     ; v of the point
        CLR.W     D3                            ; 0 outside, -1 inside, until the byte result
        MOVEA.L   8(A6),A0                      ; the region
        MOVEA.L   (A0),A0                       ; the region data
        CMP.W     rgnBBox+left(A0),D1           ; left of the box
        BLT.S     NEXTHOR_EXIT                  ; h is left of the box
        CMP.W     rgnBBox+right(A0),D1          ; right of the box
        BGE.S     NEXTHOR_EXIT                  ; h is not left of the right edge
        CMP.W     rgnBBox+top(A0),D2            ; top of the box
        BLT.S     NEXTHOR_EXIT                  ; v is above the box
        CMP.W     rgnBBox+bottom(A0),D2
        BGE.S     NEXTHOR_EXIT                  ; v is not above the bottom edge
        CMPI.W    #rgnData,rgnSize(A0)          ; a rectangle: the box test is enough
        BNE.S     PTINRGN_NO                    ; not a rectangle
        NOT.W     D3                            ; inside
        BRA.S     NEXTHOR_EXIT
PTINRGN_NO:
        LEA       rgnData(A0),A0                ; the first v
PTINRGN_NEXT:
        CMP.W     (A0)+,D2
        BLT.S     NEXTHOR_EXIT                  ; this row is below the point
NEXTHOR:
        MOVE.W    (A0)+,D0                      ; h
        CMPI.W    #$7FFF,D0                     ; end of the row
        BEQ.S     PTINRGN_NEXT
        CMP.W     D1,D0
        BGT.S     NEXTHOR                       ; this h is to the right of the point
        NOT.W     D3                            ; one more point at or left of the pixel
        BRA.S     NEXTHOR
NEXTHOR_EXIT:
        NEG.B     D3                            ; -1 becomes 1, Pascal TRUE. 0 stays FALSE
        MOVE.B    D3,$10(A6)                    ; the boolean, above the point and the region
        MOVE.L    (SP)+,D3
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; the point and the region
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; RectInRgn                                                                                 $00929E
;
; Reports whether a rectangle touches a region. The rectangle is
; intersected with the region's box. An empty intersection is outside.
; A rectangular region that meets the rectangle is inside. Any other
; shape is scanned a row at a time over that intersection.
;
; The state record sits at -$24(A6). -$C(A6) remembers SP so the scan
; buffer InitRgn pushes can be dropped. The intersection is the rect
; at -8(A6). The long-word count is the right edge divided by 32.
;
; In:    $C(A6)  the rectangle
;        8(A6)   the region
; Out:   $10(A6)  1 when a pixel of the rectangle is inside. The
;        arguments are removed
; Uses:  A0. D0-D7 and A1-A5 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
RectInRgn:
        LINK.W    A6,#-$24
        MOVEM.L   D0-D7/A1-A5,-(SP)
        MOVE.L    SP,-$C(A6)                    ; SP after the saved registers, so the scan buffer can be dropped
        CLR.B     $10(A6)                       ; FALSE until a pixel is inside
        MOVEA.L   8(A6),A1                      ; the region
        MOVEA.L   (A1),A1                       ; the region data
        MOVE.L    $C(A6),-(SP)                  ; the rectangle
        PEA       rgnBBox(A1)                   ; the region's box
        MOVE.W    #2,-(SP)                      ; two rectangles
        PEA       -8(A6)                        ; their intersection
        JSR       RSect(PC)                     ; Z when the rectangles miss
        BEQ.W     TRUE_EXIT                     ; the rectangle misses the box
        CMPI.W    #rgnData,rgnSize(A1)
        BEQ.W     TRUE                          ; a rectangular region meets the rectangle
        MOVEA.L   A1,A0
        LEA       -$24(A6),A1                   ; the state record, 24 bytes
        MOVE.W    -6(A6),D0                     ; minH: left of the intersection
        MOVE.W    -2(A6),D1                     ; maxH: right of the intersection
        MOVE.W    D0,D2                         ; leftH: the first bit is that left edge
        JSR       InitRgn(PC)
        MOVE.W    maxH(A1),D5                   ; the right edge, still absolute
        LSR.W     #5,D5                         ; long words from horizontal 0, minus 1
        MOVE.W    -8(A6),D0                     ; top of the intersection
        JSR       SeekRgn(PC)                   ; the row at that v
        MOVE.W    -4(A6),D6                     ; bottom of the intersection
TESTBUF:
        MOVEA.L   scanBuf(A1),A0                ; the row InitRgn left on the stack
        MOVE.W    D5,D0                         ; longs to test, minus 1
NXTLONG:
        TST.L     (A0)+
        DBNE      D0,NXTLONG
        BNE.S     TRUE                          ; a long word is not 0
        MOVE.W    nextV(A1),D0                  ; the next v where the region changes
        CMP.W     D0,D6
        BLE.S     TRUE_EXIT                     ; that v is not above the bottom
        JSR       SeekRgn(PC)
        BRA.S     TESTBUF
TRUE:
        ADDQ.B    #1,$10(A6)                    ; TRUE
TRUE_EXIT:
        MOVEA.L   -$C(A6),SP                    ; drop the scan buffer
        MOVEM.L   (SP)+,D0-D7/A1-A5
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; the rectangle and the region
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; TrimRect                                                                                  $00932A
;
; Tells whether the part of a region inside a rectangle is itself a
; rectangle, and writes that rectangle back. Drawing code uses this
; to skip the mask for a rectangular clip. The region and the point
; buffer are both built on the stack, each behind a pointer that
; RgnOp uses as a handle. The buffer holds six points and cannot grow.
;
; A rectangle's points are four: top left, top right, bottom left,
; bottom right. More than four leaves the boolean clear and leaves
; dstRect alone. Four points copy the first and the fourth. Fewer
; than four clears dstRect. Either rectangular result sets the boolean.
;
; In:    $C(A6)  the region
;        8(A6)   dstRect, the rectangle and the place the result is written
; Out:   $10(A6)  1 when the intersection is a rectangle. The arguments
;        are removed
; Uses:  A0. D0-D7 and A1-A4 are restored
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
TrimRect:
        LINK.W    A6,#-$2A
        MOVEM.L   D0-D7/A1-A4,-(SP)
        CLR.B     $10(A6)                       ; FALSE until the intersection is a rectangle
        LEA       -$18(A6),A0
        MOVE.L    A0,-$1C(A6)                   ; a pointer standing in for the point-buffer handle
        LEA       -$26(A6),A1
        MOVE.L    A1,-$2A(A6)                   ; a pointer standing in for the region handle
        MOVE.W    #rgnData,(A1)+                ; rgnSize of a rectangle
        MOVEA.L   8(A6),A0                      ; dstRect, also the rectangle to intersect with
        MOVE.L    (A0)+,(A1)+                   ; top and left
        MOVE.L    (A0)+,(A1)+                   ; bottom and right
        CLR.W     -(SP)                         ; space for the number of points
        MOVE.L    $C(A6),-(SP)                  ; source region
        PEA       -$2A(A6)                      ; the rectangle, as a region
        PEA       -$1C(A6)                      ; the point buffer, six points
        MOVE.W    #$0018,-(SP)                  ; 24 bytes
        CLR.L     -(SP)                         ; operation 0, intersection, and distance 0
        CLR.B     -(SP)                         ; the buffer must not grow
        JSR       RgnOp(PC)
        MOVEA.L   8(A6),A0
        CMPI.W    #4,(SP)+                      ; RgnOp's point count
        BGT.S     TRIMRECT_RETURN               ; more than four points: not a rectangle
        BLT.S     TRIMRECT_CLR                  ; fewer than four: the intersection is empty
        MOVE.L    -$18(A6),(A0)+                ; the first point, top and left
        MOVE.L    -$C(A6),(A0)+                 ; the fourth point, bottom and right
        BRA.S     TRIMRECT_SET
TRIMRECT_CLR:
        CLR.L     (A0)+                         ; an empty rectangle
        CLR.L     (A0)+
TRIMRECT_SET:
        ADDQ.B    #1,$10(A6)                    ; TRUE: a rectangle, empty or not
TRIMRECT_RETURN:
        MOVEM.L   (SP)+,D0-D7/A1-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; both arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; MapRgn                                                                                    $009396
;
; Maps a region from one rectangle's coordinates to another's. Equal
; rectangles leave the region alone. A rectangular region maps its
; box with MapRect. Any other shape is expanded to points, each point
; is mapped, and the points are sorted, culled and packed again.
;
; In:    $10(A6)  the region
;        $C(A6)   fromRect
;        8(A6)    toRect
; Out:   the arguments are removed. A full heap stops with system error 25
; Uses:  D0-D2, A0, A1. D3, D6, D7 and A2-A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Regions
; Apple: QuickDraw/Classic/Regions.m.a
;---------------------------------------------------------------------------------------------------
MapRgn:
        LINK.W    A6,#-6
        MOVEM.L   D3/D6-D7/A2-A4,-(SP)
        MOVEA.L   $C(A6),A0                     ; fromRect
        MOVEA.L   8(A6),A1                      ; toRect
        CMPM.L    (A0)+,(A1)+                   ; top and left
        BNE.S     MAPRGN_NO
        CMPM.L    (A0)+,(A1)+                   ; bottom and right agree too
        BEQ.W     PLUS_5_CONT
MAPRGN_NO:
        MOVEA.L   $10(A6),A4                    ; the region
        MOVEA.L   (A4),A0
        CMPI.W    #rgnData,rgnSize(A0)          ; a rectangle
        BNE.S     MAPRGN_NO_2
        PEA       rgnBBox(A0)                   ; map the box alone
        MOVE.L    $C(A6),-(SP)
        MOVE.L    8(A6),-(SP)
        JSR       MapRect(PC)
        BRA.S     PLUS_5_CONT
MAPRGN_NO_2:
        CLR.L     -(SP)
        MOVE.W    #$0100,-(SP)                  ; 256 bytes, 64 points
        JSR       NewHandle_Inline(PC)
        MOVEA.L   (SP)+,A3
        CLR.W     -2(A6)                        ; no points yet
        MOVE.W    #$0100,-4(A6)                 ; the buffer's size
        MOVE.L    A4,-(SP)                      ; the region
        MOVE.L    A3,-(SP)                      ; the point buffer
        PEA       -2(A6)                        ; bytes used
        PEA       -4(A6)                        ; bytes allocated
        JSR       PutRgn(PC)
        MOVE.W    -2(A6),D7
        LSR.W     #2,D7                         ; four bytes a point
        MOVE.W    D7,D6
        MOVEA.L   (A3),A2
        BRA.S     MAPRGN_LOOP_2                 ; the first point
MAPRGN_LOOP:
        MOVE.L    A2,-(SP)                      ; this point
        MOVE.L    $C(A6),-(SP)                  ; fromRect
        MOVE.L    8(A6),-(SP)                   ; toRect
        JSR       MapPt(PC)
        ADDQ.L    #4,A2                         ; the next point
MAPRGN_LOOP_2:
        DBF       D6,MAPRGN_LOOP
        MOVE.L    (A3),-(SP)
        MOVE.W    D7,-(SP)
        JSR       SortPoints(PC)                ; mapping can reorder points and pile them up
        MOVE.L    (A3),-(SP)
        MOVE.W    D7,-6(A6)
        PEA       -6(A6)                        ; the count, updated by the cull
        JSR       CullPoints(PC)                ; drop pairs of equal points
        MOVE.L    A3,-(SP)
        MOVE.W    -6(A6),-(SP)
        MOVE.L    A4,-(SP)
        JSR       PackRgn(PC)                   ; back into the region
        MOVE.L    A3,-(SP)
        JSR       KILLPICTURE_BODY(PC)          ; free the point buffer
PLUS_5_CONT:
        MOVEM.L   (SP)+,D3/D6-D7/A2-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP                     ; the region and both rectangles
        JMP       (A0)
