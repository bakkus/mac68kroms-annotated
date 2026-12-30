; StdRect.s
; Rectangles, ovals' frames, and round-rect setup
; $006F1C-$007342
;
; StdRect draws or frames one rectangle. FrameRect, PaintRect, EraseRect,
; InverRect and FillRect each choose a verb, and CallRect calls
; grafProcs.rectProc, or StdRect when the port has no proc record. The other
; routines here are the rectangle calculations, and PutRect, which appends
; the four corners of a rectangle to an open region.
;
; Doc:   Inside Macintosh Vol I, QuickDraw
; Apple: QuickDraw/Classic/Rects.m.a

;---------------------------------------------------------------------------------------------------
; StdRect                                                                                   $006F1C
;
; The verb is the byte at strVerb: 0 frame, 1 paint, 2 erase, 3 invert,
; 4 fill. CheckPic returns N or Z when nothing goes into the picture. It
; leaves the port in A3 and the globals in A4.
;
; The picture opcode is 48, FrameRect, plus the verb. A frame whose port
; has rgnSave set is added to the open region, then drawn by FrRect. Every
; other verb takes its mode and pattern from PushVerb and is one DrawRect.
;
; In:    strVerb(A6)  the verb
;        strRect(A6)  the rectangle
; Out:   both arguments are removed
; Uses:  D0, A0. D7, A3 and A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Rectangles
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
StdRect:
        LINK.W    A6,#0                         ; no locals
        MOVEM.L   D7/A3-A4,-(SP)                ; D7, A3 and A4 come back
        MOVE.B    strVerb(A6),D7                ; 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
        JSR       CheckPic(PC)                  ; N or Z when the picture records nothing
        BLE.W     STDRECT_NOTPIC                ; skip the picture
        MOVE.B    D7,-(SP)                      ; the verb
        JSR       PutPicVerb(PC)
        MOVEQ     #48,D0                        ; the FrameRect opcode
        ADD.W     D7,D0                         ; paint, erase, invert and fill follow it
        MOVE.B    D0,-(SP)
        MOVE.L    strRect(A6),-(SP)             ; the rectangle
        JSR       PutPicRect(PC)
STDRECT_NOTPIC:
        MOVE.L    strRect(A6),-(SP)             ; FrRect and DrawRect both take the rectangle
        TST.B     D7
        BNE.S     STDRECT_NOTFR                 ; only a frame joins the open region
        TST.L     rgnSave(A3)                   ; an open region
        BEQ.S     STDRECT_NOTRGN                ; no open region
        MOVE.L    strRect(A6),-(SP)
        MOVE.L    rgnBuf(A4),-(SP)              ; the points
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       PutRect(PC)
STDRECT_NOTRGN:
        JSR       FrRect(PC)
        BRA.S     STDRECT_GOHOME
STDRECT_NOTFR:
        JSR       PushVerb(PC)                  ; the mode and the pattern
        JSR       DrawRect(PC)
STDRECT_GOHOME:
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; the verb and the rectangle
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PushVerb                                                                                  $006F80
;
; Pushes the mode and the pattern DrawRect uses. Frame and paint push
; pnMode and pnPat. Erase pushes patCopy and bkPat. Invert pushes patXor
; and black. Fill, and any verb above it, pushes patCopy and fillPat.
;
; In:    D7  the verb. A3 the port. A4 the globals
; Out:   a mode word and a pattern address, pushed
; Uses:  A0
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
PushVerb:
        MOVEA.L   (SP)+,A0                      ; back to StdRect
        CMPI.B    #1,D7
        BLE.S     PUSHVERB_PAINT1               ; frame or paint
        CMPI.B    #3,D7
        BLT.S     PUSHVERB_ERASE1               ; erase
        BEQ.S     PUSHVERB_ERASE1_CONT          ; invert
        MOVE.W    #8,-(SP)                      ; fill: patCopy
        PEA       fillPat(A3)                   ; fillPat
        BRA.S     PUSHVERB_DONE
PUSHVERB_ERASE1:
        MOVE.W    #8,-(SP)                      ; patCopy
        PEA       bkPat(A3)                     ; bkPat
        BRA.S     PUSHVERB_DONE
PUSHVERB_ERASE1_CONT:
        MOVE.W    #$000A,-(SP)                  ; patXor
        PEA       black(A4)                     ; black
        BRA.S     PUSHVERB_DONE
PUSHVERB_PAINT1:
        MOVE.W    pnMode(A3),-(SP)
        PEA       pnPat(A3)
PUSHVERB_DONE:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CallRect                                                                                  $006FB8
;
; Pushes the verb and the rectangle and calls rectProc. A nil grafProcs
; selects StdRect. The verb is a byte, so pushing it takes a word.
;
; In:    D0     the verb
;        4(SP)  the rectangle
; Out:   StdRect removes both arguments
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
CallRect:
        MOVEA.L   (SP)+,A0                      ; the trap's return
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    D0,-(SP)                      ; the verb, in a word
        MOVE.L    A1,-(SP)                      ; the rectangle
        MOVE.L    A0,-(SP)                      ; StdRect returns to the trap's caller
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    grafProcs(A0),D0
        LEA       StdRect(PC),A0
        BEQ.S     CALLRECT_CONT                 ; no proc record: StdRect
        MOVEA.L   D0,A0
        MOVEA.L   rectProc(A0),A0
CALLRECT_CONT:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrameRect                                                                                 $006FD8
;
; Verb 0, frame.
;
; In:    4(SP)  the rectangle
; Out:   StdRect removes the rectangle
; Doc:   Inside Macintosh Vol I, QuickDraw, Rectangles
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
FrameRect:
        MOVEQ     #0,D0                         ; frame
        JMP       CallRect(PC)

;---------------------------------------------------------------------------------------------------
; PaintRect                                                                                 $006FDE
;
; Verb 1, paint.
;
; In:    4(SP)  the rectangle
; Out:   StdRect removes the rectangle
; Doc:   Inside Macintosh Vol I, QuickDraw, Rectangles
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
PaintRect:
        MOVEQ     #1,D0                         ; paint
        JMP       CallRect(PC)

;---------------------------------------------------------------------------------------------------
; EraseRect                                                                                 $006FE4
;
; Verb 2, erase.
;
; In:    4(SP)  the rectangle
; Out:   StdRect removes the rectangle
; Doc:   Inside Macintosh Vol I, QuickDraw, Rectangles
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
EraseRect:
        MOVEQ     #2,D0                         ; erase
        JMP       CallRect(PC)

;---------------------------------------------------------------------------------------------------
; InverRect                                                                                 $006FEA
;
; Verb 3, invert.
;
; In:    4(SP)  the rectangle
; Out:   StdRect removes the rectangle
; Doc:   Inside Macintosh Vol I, QuickDraw, Rectangles
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
InverRect:
        MOVEQ     #3,D0                         ; invert
        JMP       CallRect(PC)

;---------------------------------------------------------------------------------------------------
; FillRect                                                                                  $006FF0
;
; Copies eight bytes over the port's fillPat, then draws with verb 4.
; The pattern is the argument nearest the return.
;
; In:    4(SP)  the pattern
;        8(SP)  the rectangle
; Out:   fillPat is replaced. CallRect consumes the rectangle
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Rectangles
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
FillRect:
        MOVEA.L   (SP)+,A0                      ; the return
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+                   ; the first four bytes
        MOVE.L    (A1)+,(A0)+                   ; the other four
        MOVEQ     #4,D0                         ; fill
        JMP       CallRect(PC)

;---------------------------------------------------------------------------------------------------
; DrawRect                                                                                  $007008
;
; Blts one rectangle in the mode and pattern pushed above it. Nothing is
; drawn when pnVis is negative. Source and destination are both the port
; bitmap and both this rectangle. wideOpen is the third region, so the
; clip is clipRgn and visRgn.
;
; In:    drtPat(A6)   the pattern
;        drtMode(A6)  the mode
;        drtRect(A6)  the rectangle
; Out:   the three arguments, 10 bytes, are removed
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
DrawRect:
        LINK.W    A6,#0
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A1                       ; the port
        TST.W     pnVis(A1)
        BLT.S     DRAWRECT_EXIT_2               ; pnVis negative: draw nothing
        PEA       portBits(A1)                  ; source bitmap
        MOVE.L    (SP),-(SP)                    ; destination bitmap, the same
        MOVE.L    drtRect(A6),-(SP)             ; source rectangle
        MOVE.L    (SP),-(SP)                    ; destination rectangle, the same
        MOVE.W    drtMode(A6),-(SP)
        MOVE.L    drtPat(A6),-(SP)
        MOVE.L    clipRgn(A1),-(SP)
        MOVE.L    visRgn(A1),-(SP)
        MOVE.L    wideOpen(A0),-(SP)            ; wideOpen adds no further clip
        JSR       RgnBlt(PC)
DRAWRECT_EXIT_2:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP                     ; the pattern, the mode and the rectangle
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrRect                                                                                    $007044
;
; Draws the frame inside the rectangle, in the pen size. H1 and H4 are the
; left and the right, H2 and H3 are those edges inset by the pen width, and
; V1 through V4 are the same for the top, the pen height and the bottom.
; When H2 meets H3, or V2 meets V3, the strokes cover the whole rectangle
; and it is drawn once. Otherwise the frame is four pieces that share edges
; and do not overlap.
;
; In:    frmRect(A6)  the rectangle
; Out:   the rectangle is removed
; Uses:  D0-D2, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
FrRect:
        LINK.W    A6,#-$1C
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        TST.W     pnVis(A0)
        BLT.W     DORECT_SKIP                   ; pnVis negative: draw nothing
        MOVEA.L   frmRect(A6),A1
        MOVE.L    (A1)+,topLeft-frmPart(A6)     ; top and left
        MOVE.L    (A1)+,botRight-frmPart(A6)    ; bottom and right
        LEA       -frmPart(A6),A1               ; the copy
        MOVE.W    pnSize+h(A0),D2               ; the pen width
        MOVE.W    left(A1),D0
        MOVE.W    D0,-frmH1(A6)                 ; H1, the left
        ADD.W     D2,D0
        MOVE.W    D0,-frmH2(A6)                 ; H2, the left plus the width
        MOVE.W    right(A1),D1
        MOVE.W    D1,-frmH4(A6)                 ; H4, the right
        SUB.W     D2,D1
        MOVE.W    D1,-frmH3(A6)                 ; H3, the right minus the width
        CMP.W     D1,D0
        BGE.W     DORECT_CONT                   ; the vertical strokes meet
        MOVE.W    pnSize(A0),D2                 ; the pen height
        MOVE.W    (A1),D0                       ; the top
        MOVE.W    D0,-frmV1(A6)                 ; V1
        ADD.W     D2,D0
        MOVE.W    D0,-frmV2(A6)                 ; V2, the top plus the height
        MOVE.W    bottom(A1),D1
        MOVE.W    D1,-frmV4(A6)                 ; V4, the bottom
        SUB.W     D2,D1
        MOVE.W    D1,-frmV3(A6)                 ; V3, the bottom minus the height
        CMP.W     D1,D0
        BGE.W     DORECT_CONT                   ; the horizontal strokes meet
        MOVE.W    -frmH1(A6),left-frmPart(A6)   ; the top piece
        MOVE.W    -frmH3(A6),right-frmPart(A6)
        MOVE.W    -frmV1(A6),top-frmPart(A6)
        MOVE.W    -frmV2(A6),bottom-frmPart(A6)
        BSR.S     DORECT
        MOVE.W    -frmH3(A6),left-frmPart(A6)   ; the right piece. Its top is still V1
        MOVE.W    -frmH4(A6),right-frmPart(A6)
        MOVE.W    -frmV3(A6),bottom-frmPart(A6)
        BSR.S     DORECT
        MOVE.W    -frmH2(A6),left-frmPart(A6)   ; the bottom piece. Its right is still H4
        MOVE.W    -frmV3(A6),top-frmPart(A6)
        MOVE.W    -frmV4(A6),bottom-frmPart(A6)
        BSR.S     DORECT
        MOVE.W    -frmH1(A6),left-frmPart(A6)   ; the left piece. Its bottom is still V4
        MOVE.W    -frmH2(A6),right-frmPart(A6)
        MOVE.W    -frmV2(A6),top-frmPart(A6)
        BSR.S     DORECT
        BRA.S     DORECT_SKIP                   ; the four pieces are drawn

;---------------------------------------------------------------------------------------------------
; DORECT                                                                                    $007106
;
; Blts the piece in frmPart. Source and destination are the port bitmap,
; the mode and the pattern are the pen's, and wideOpen adds no clip.
;
; In:    A6  FrRect's frame
; Out:   the piece is drawn
; Uses:  A0, A1
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
DORECT:
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A1                       ; the port
        PEA       portBits(A1)                  ; source bitmap
        MOVE.L    (SP),-(SP)                    ; destination bitmap, the same
        PEA       -frmPart(A6)                  ; the piece
        MOVE.L    (SP),-(SP)                    ; destination rectangle, the same
        MOVE.W    pnMode(A1),-(SP)
        PEA       pnPat(A1)
        MOVE.L    clipRgn(A1),-(SP)
        MOVE.L    visRgn(A1),-(SP)
        MOVE.L    wideOpen(A0),-(SP)            ; wideOpen adds no further clip
        JSR       RgnBlt(PC)
        RTS
DORECT_CONT:
        BSR.S     DORECT                        ; the original rectangle
DORECT_SKIP:
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; drop the rectangle, keep the return
        RTS

;---------------------------------------------------------------------------------------------------
; SetRect                                                                                   $007138
;
; Bottom was pushed last, so the long in D1 is bottom then right. The long
; in D0 is top then left.
;
; In:    the rectangle, left, top, right, bottom
; Out:   the rectangle is filled. The arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculational Routines
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
SetRect:
        MOVEA.L   (SP)+,A0                      ; the return
        MOVE.L    (SP)+,D1                      ; bottom and right
        MOVE.L    (SP)+,D0                      ; top and left
        MOVEA.L   (SP)+,A1
        MOVE.L    D0,(A1)+                      ; top, left
        MOVE.L    D1,(A1)+                      ; bottom, right
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; EqualRect                                                                                 $007146
;
; Compares the two rectangles as two longs. The byte under the arguments
; becomes 1 when they match and 0 when they differ.
;
; In:    the second rectangle, then the first, under the return
; Out:   that byte. The pointers are removed
; Uses:  A0, A1. D0 holds the return address
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculational Routines
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
EqualRect:
        MOVE.L    (SP)+,D0
        MOVEA.L   (SP)+,A1                      ; the second rectangle
        MOVEA.L   (SP)+,A0                      ; the first rectangle
        CMPM.L    (A0)+,(A1)+                   ; top and left
        BNE.S     SETRECT_EXIT                  ; they differ
        CMPM.L    (A0)+,(A1)+                   ; bottom and right
        BNE.S     SETRECT_EXIT
        MOVE.B    #1,(SP)                       ; the same
        BRA.S     EQUALRECT_EXIT
SETRECT_EXIT:
        CLR.B     (SP)                          ; not the same
EQUALRECT_EXIT:
        MOVE.L    D0,-(SP)
        RTS

;---------------------------------------------------------------------------------------------------
; EmptyRect                                                                                 $007160
;
; Returns 1 when the bottom is less than or equal to the top, or the right
; is less than or equal to the left. Otherwise returns 0.
;
; In:    the rectangle, under the return
; Out:   the byte under the pointer
; Uses:  D0, D1, A0. A1 holds the return address
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculational Routines
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
EmptyRect:
        MOVEA.L   (SP)+,A1
        MOVEA.L   (SP)+,A0
        MOVE.W    (A0)+,D0                      ; top
        MOVE.W    (A0)+,D1                      ; left
        CMP.W     (A0)+,D0
        BGE.S     EMPTYRECT_EXIT                ; the bottom is less than or equal to the top
        CMP.W     (A0)+,D1
        BGE.S     EMPTYRECT_EXIT                ; the right is less than or equal to the left
        CLR.B     (SP)                          ; it has an inside
        BRA.S     EMPTYRECT_RETURN
EMPTYRECT_EXIT:
        MOVE.B    #1,(SP)                       ; empty
EMPTYRECT_RETURN:
        JMP       (A1)

;---------------------------------------------------------------------------------------------------
; OffsetRect                                                                                $00717A
;
; Adds dv to the top and the bottom, and dh to the left and the right.
; dv is the argument nearest the return.
;
; In:    the rectangle, dh, dv
; Out:   the rectangle is moved. The arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculational Routines
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
OffsetRect:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1                      ; dv
        MOVE.W    (SP)+,D0                      ; dh
        MOVEA.L   (SP)+,A1
        ADD.W     D1,(A1)+                      ; top
        ADD.W     D0,(A1)+                      ; left
        ADD.W     D1,(A1)+                      ; bottom
        ADD.W     D0,(A1)+                      ; right
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; InsetRect                                                                                 $00718C
;
; Adds dh and dv to the top and the left, and subtracts them from the
; bottom and the right. A positive pair shrinks the rectangle.
;
; In:    the rectangle, dh, dv
; Out:   the rectangle is inset. The arguments are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculational Routines
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
InsetRect:
        MOVEA.L   (SP)+,A0
        MOVE.W    (SP)+,D1                      ; dv
        MOVE.W    (SP)+,D0                      ; dh
        MOVEA.L   (SP)+,A1
        ADD.W     D1,(A1)+                      ; the top moves down
        ADD.W     D0,(A1)+                      ; the left moves right
        SUB.W     D1,(A1)+                      ; the bottom moves up
        SUB.W     D0,(A1)+                      ; the right moves left
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; SectRect                                                                                  $00719E
;
; Intersects the two sources into the destination. RSect sets Z when the
; intersection is empty. SNE writes 0 or $FF, and NEG.B makes that 0 or 1.
;
; In:    srtSrc1(A6), srtSrc2(A6), srtDstRect(A6)
;        srtResult(A6)  the result byte
; Out:   the destination and that byte. Three longs are removed
; Uses:  A0
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculational Routines
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
SectRect:
        LINK.W    A6,#0
        MOVE.L    srtSrc1(A6),-(SP)
        MOVE.L    srtSrc2(A6),-(SP)
        MOVE.W    #2,-(SP)                      ; two rectangles
        MOVE.L    srtDstRect(A6),-(SP)
        BSR.W     RSect                         ; Z means the intersection is empty
        SNE.B     srtResult(A6)                 ; 0, or $FF when the intersection exists
        NEG.B     srtResult(A6)                 ; $FF becomes 1
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP                     ; both sources and the destination
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; RSect                                                                                     $0071C8
;
; Intersects the rectangles whose addresses follow the count. The result
; starts as the first rectangle. Each later one keeps the greater top and
; left, and the lesser bottom and right. An empty result is stored as four
; zero words. The compare after the store sets Z when the bottom equals
; the top.
;
; In:    rstDstRect(A6)  the destination
;        rstCount(A6)    the count, then that many addresses
; Out:   the intersection. Z when it is empty. The destination, the count
;        and one long per rectangle are removed
; Uses:  D0, A0. D1-D4 and A1 are restored
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
RSect:
        LINK.W    A6,#0
        MOVEM.L   D1-D4/A1,-(SP)                ; D1-D4 and A1 come back
        LEA       rstCount(A6),A1
        MOVE.W    (A1)+,D0                      ; how many rectangles
        BLE.S     SECTRECT_EMPTY                ; none
        MOVEA.L   (A1)+,A0
        MOVEM.W   (A0)+,D1-D4                   ; top, left, bottom and right
        SUBQ.W    #1,D0
        BRA.S     RSECT_TEST_EMPTY              ; the first rectangle can be empty
RSECT_LOOP:
        MOVEA.L   (A1)+,A0
        CMP.W     (A0)+,D1                      ; keep the greater top
        BGE.S     RSECT_TOP_OK
        MOVE.W    -2(A0),D1                     ; this top is greater
RSECT_TOP_OK:
        CMP.W     (A0)+,D2                      ; keep the greater left
        BGE.S     RSECT_LEFT_OK
        MOVE.W    -2(A0),D2                     ; this left is greater
RSECT_LEFT_OK:
        CMP.W     (A0)+,D3                      ; keep the lesser bottom
        BLE.S     RSECT_BOT_OK
        MOVE.W    -2(A0),D3                     ; this bottom is lesser
RSECT_BOT_OK:
        CMP.W     (A0)+,D4                      ; keep the lesser right
        BLE.S     RSECT_TEST_EMPTY
        MOVE.W    -2(A0),D4                     ; this right is lesser
RSECT_TEST_EMPTY:
        CMP.W     D1,D3                         ; no height left
        BLE.S     SECTRECT_EMPTY
        CMP.W     D2,D4                         ; no width left
        BLE.S     SECTRECT_EMPTY
        DBF       D0,RSECT_LOOP
        BRA.S     SECTRECT_DONE
SECTRECT_EMPTY:
        CLR.W     D1                            ; an empty rectangle
        CLR.W     D2
        CLR.W     D3
        CLR.W     D4
SECTRECT_DONE:
        MOVEA.L   rstDstRect(A6),A0
        MOVE.W    D1,(A0)+                      ; top
        MOVE.W    D2,(A0)+                      ; left
        MOVE.W    D3,(A0)+                      ; bottom
        MOVE.W    D4,(A0)+                      ; right
        MOVE.W    rstCount(A6),D0
        LSL.W     #2,D0                         ; four bytes for each rectangle
        ADDQ.W    #6,D0                         ; the destination and the count
        CMP.W     D1,D3                         ; Z when the result is empty
        MOVEM.L   (SP)+,D1-D4/A1
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    D0,SP                         ; those arguments
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; UnionRect                                                                                 $00723C
;
; The top and the left are the lesser ones. The bottom and the right are
; the greater ones. An empty rectangle's coordinates still take part.
; There is no LINK, so the return sits at (SP).
;
; In:    4(SP) the destination, 8(SP) the second, $C(SP) the first
; Out:   the destination. Three longs are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculational Routines
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
UnionRect:
        MOVEA.L   $C(SP),A0                     ; the first rectangle
        MOVEA.L   8(SP),A1                      ; the second rectangle
        MOVE.W    (A0)+,D0
        CMP.W     (A1)+,D0
        BLE.S     UNIONRECT_TOPOK               ; this top is the lesser
        MOVE.W    -2(A1),D0                     ; the other top
UNIONRECT_TOPOK:
        SWAP      D0                            ; the top waits in the high word
        MOVE.W    (A0)+,D0
        CMP.W     (A1)+,D0
        BLE.S     UNIONRECT_LEFTOK              ; this left is the lesser
        MOVE.W    -2(A1),D0
UNIONRECT_LEFTOK:
        MOVE.W    (A0)+,D1
        CMP.W     (A1)+,D1
        BGE.S     UNIONRECT_BOTOK               ; this bottom is the greater
        MOVE.W    -2(A1),D1
UNIONRECT_BOTOK:
        SWAP      D1                            ; the bottom waits in the high word
        MOVE.W    (A0)+,D1
        CMP.W     (A1)+,D1
        BGE.S     UNIONRECT_RIGHTOK             ; this right is the greater
        MOVE.W    -2(A1),D1
UNIONRECT_RIGHTOK:
        MOVEA.L   4(SP),A0                      ; the destination
        MOVE.L    D0,(A0)+                      ; the lesser top and left
        MOVE.L    D1,(A0)+                      ; the greater bottom and right
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP                     ; three rectangles
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; Pt2Rect                                                                                   $007280
;
; Sorts the two horizontal coordinates into left and right, and the two
; vertical coordinates into top and bottom.
;
; In:    4(SP) the destination, 8(SP) the second point, $C(SP) the first
; Out:   the destination. The destination and both points are removed
; Uses:  D0, D1, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculational Routines
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
Pt2Rect:
        MOVEA.L   4(SP),A0                      ; the destination
        MOVE.W    $E(SP),D0                     ; h of the first point
        MOVE.W    $A(SP),D1                     ; h of the second point
        CMP.W     D0,D1
        BGE.S     HOK                           ; the second h is already on the right
        EXG       D0,D1
HOK:
        MOVE.W    D0,left(A0)
        MOVE.W    D1,right(A0)
        MOVE.W    $C(SP),D0                     ; v of the first point
        MOVE.W    8(SP),D1                      ; v of the second point
        CMP.W     D0,D1
        BGE.S     HOK_NO                        ; the second v is already the bottom
        EXG       D0,D1
HOK_NO:
        MOVE.W    D0,(A0)                       ; top
        MOVE.W    D1,bottom(A0)
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000C,SP                     ; the destination and both points
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PtInRect                                                                                  $0072B6
;
; The point is inside when its v is at or below the top and above the
; bottom, and its h is at or right of the left and left of the right.
; The bottom edge and the right edge are outside. The result starts at 0.
;
; In:    pirRect(A6)    the rectangle
;        pirPoint(A6)   the point, v then h
;        pirResult(A6)  the result byte
; Out:   1 inside, 0 outside. The point and the rectangle are removed
; Uses:  D0, D1, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, Calculational Routines
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
PtInRect:
        LINK.W    A6,#0
        MOVEA.L   pirRect(A6),A0
        MOVE.W    pirPoint+h(A6),D0             ; h
        MOVE.W    pirPoint(A6),D1               ; v
        CLR.B     pirResult(A6)                 ; not inside yet
        CMP.W     (A0)+,D1
        BLT.S     PTINRECT_EXIT                 ; above the top
        CMP.W     (A0)+,D0
        BLT.S     PTINRECT_EXIT                 ; outside the left edge
        CMP.W     (A0)+,D1
        BGE.S     PTINRECT_EXIT                 ; the bottom edge is outside
        CMP.W     (A0)+,D0
        BGE.S     PTINRECT_EXIT                 ; the right edge is outside
        ADDQ.B    #1,pirResult(A6)              ; inside
PTINRECT_EXIT:
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #8,SP                         ; the point and the rectangle
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; PutRect                                                                                   $0072E6
;
; Appends the four corners: top-left, top-right, bottom-left, bottom-right.
; That is 16 bytes. CMP.W reads the index and the size as signed. When the
; block is too small it grows once, by 1024 bytes. D3 and A2 are kept
; across SetHSize.
;
; In:    prtSize(A6)   address of the size of the block
;        prtIndex(A6)  address of the bytes in use
;        prtBuf(A6)    handle of the points
;        prtRect(A6)   the rectangle
; Out:   the points and the index. 16 bytes of arguments are removed
; Uses:  D0, A0, A1
; Apple: QuickDraw/Classic/Rects.m.a
;---------------------------------------------------------------------------------------------------
PutRect:
        LINK.W    A6,#0
        MOVEA.L   prtIndex(A6),A0               ; where the byte count lives
        MOVEA.L   prtSize(A6),A1                ; where the size lives
        MOVEQ     #16,D0                        ; four corners
        ADD.W     (A0),D0                       ; added to the bytes already in use
        CMP.W     (A1),D0
        BLE.S     PUTRECT_SIZEOK                ; the block can hold them
        ADDI.W    #$0400,(A1)                   ; 1024 more bytes
        MOVEM.L   D3/A2,-(SP)                   ; kept across SetHSize
        MOVE.L    prtBuf(A6),-(SP)
        MOVE.W    (A1),-(SP)                    ; the new size
        JSR       SetHSize(PC)
        MOVEM.L   (SP)+,D3/A2
        MOVEA.L   prtIndex(A6),A0               ; the index again. A0 was not kept
PUTRECT_SIZEOK:
        MOVEA.L   prtBuf(A6),A1
        MOVEA.L   (A1),A1                       ; the block may have moved
        ADDA.W    (A0),A1                       ; the first free byte
        ADDI.W    #$0010,(A0)                   ; sixteen more bytes in use
        MOVEA.L   prtRect(A6),A0
        MOVE.L    (A0),(A1)+                    ; top-left
        MOVE.W    (A0),(A1)+                    ; top
        MOVE.W    right(A0),(A1)+               ; right
        MOVE.W    bottom(A0),(A1)+              ; bottom
        MOVE.W    left(A0),(A1)+                ; left
        MOVE.L    botRight(A0),(A1)+            ; bottom-right
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$0010,SP                     ; the rectangle, the handle, the index and the size
        JMP       (A0)
