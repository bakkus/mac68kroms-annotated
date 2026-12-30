; StdLine.s
; StdLine
; $006710-$0068FE
;
; Lines and the pen. StdLine records a line in an open picture and then draws
; it. Line and LineTo build the point StdLine sees. Move and MoveTo change the
; pen without drawing. DoLine keeps an open polygon or an open region up to
; date and draws the segment.
;
; The picture opcode is $20, Line. It becomes $21, LineFrom, when the start is
; the line pen saved at offset $2A of the picture state, and $22 or $23 when
; both deltas fit in a signed byte.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, Line
; Apple: QuickDraw/Classic/Lines.m.a

;---------------------------------------------------------------------------------------------------
; StdLine                                                                                   $006710
;
; Records one line in the open picture, then draws it through DoLine.
; CheckPic returns N or Z when picSave is nil or pnVis is below -1.
; BLE then skips the recording and the line is drawn.
;
; The opcode in D7 starts at $20, Line. Bit 0 makes it $21, LineFrom,
; when pnLoc is the line pen saved at offset $2A of the picture state.
; Bit 1 makes it $22, ShortLine, or $23, ShortLineFrom, when both dh
; and dv fit in a signed byte. A signed byte matches its own EXT.W.
;
; In:    8(A6)   the new point, v then h
; Out:   The point is removed. DoLine updates the pen
; Uses:  D5-D7, A3-A4, restored
; Doc:   Inside Macintosh Vol I, QuickDraw, StdLine
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
StdLine:
        LINK.W    A6,#0                         ; the point stays at 8(A6)
        MOVEM.L   D5-D7/A3-A4,-(SP)
        JSR       CheckPic(PC)                  ; record into the open picture, when there is one
        BLE.W     STDLINE_NOTPIC                ; N or Z: CheckPic found nothing to record
        CLR.B     -(SP)                         ; verb 0, frame
        JSR       PutPicVerb(PC)
        MOVEQ     #32,D7                        ; opcode $20, Line
        MOVEA.L   picSave(A3),A4                ; picSave
        MOVEA.L   (A4),A4                       ; the picture state
        MOVE.L    pnLoc(A3),D0                  ; the pen
        CMP.L     $2A(A4),D0                    ; the line pen saved at offset $2A
        BNE.S     STDLINE_NO                    ; the start has moved
        ADDQ.W    #1,D7                         ; opcode $21, LineFrom. The start is that saved pen
STDLINE_NO:
        MOVE.W    $A(A6),D6                     ; the new h
        SUB.W     D0,D6                         ; dh. The low word of the pen is h
        MOVE.W    D6,D0
        EXT.W     D0                            ; sign-extend the low byte of dh
        CMP.W     D6,D0                         ; equal when dh is a signed byte
        BNE.S     PUTOP                         ; dh needs a full point
        MOVE.W    8(A6),D5                      ; the new v
        SUB.W     pnLoc(A3),D5                  ; dv
        MOVE.W    D5,D0
        EXT.W     D0                            ; sign-extend the low byte of dv
        CMP.W     D5,D0                         ; equal when dv is a signed byte
        BNE.S     PUTOP                         ; dv needs a full point
        ADDQ.W    #2,D7                         ; opcode $22 ShortLine, or $23 ShortLineFrom
PUTOP:
        MOVE.B    D7,-(SP)                      ; the opcode
        JSR       PutPicByte(PC)
        BTST.B    #0,D7                         ; bit 0: LineFrom, so the start is already recorded
        BNE.S     STDLINE_STARTOK
        MOVE.L    pnLoc(A3),-(SP)               ; the start point
        JSR       PutPicLong(PC)
STDLINE_STARTOK:
        BTST.B    #1,D7                         ; bit 1: dh and dv are signed bytes
        BNE.S     DHDV
        MOVE.L    8(A6),-(SP)                   ; the end point
        JSR       PutPicLong(PC)
        BRA.S     STDLINE_UPDATE
DHDV:
        MOVE.B    D6,-(SP)                      ; dh
        JSR       PutPicByte(PC)
        MOVE.B    D5,-(SP)                      ; dv
        JSR       PutPicByte(PC)
STDLINE_UPDATE:
        MOVEA.L   picSave(A3),A4                ; lock picSave again
        MOVEA.L   (A4),A4
        MOVE.L    8(A6),$2A(A4)                 ; this end becomes the saved line pen
STDLINE_NOTPIC:
        MOVE.L    8(A6),-(SP)                   ; draw the line and move the pen
        JSR       DoLine(PC)
        MOVEM.L   (SP)+,D5-D7/A3-A4
        UNLK      A6
        MOVE.L    (SP)+,(SP)                    ; drop the point
        RTS

;---------------------------------------------------------------------------------------------------
; LineTo                                                                                    $0067A8
;
; Jumps to the port's lineProc. A nil grafProcs selects StdLine.
;
; In:    4(SP)   the point, under the return
; Out:   StdLine or lineProc removes the point
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, LineTo
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
LineTo:
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    grafProcs(A0),D0              ; grafProcs
        LEA       StdLine(PC),A0                ; StdLine when grafProcs is nil
        BEQ.S     LINETO_USESTD
        MOVEA.L   D0,A0
        MOVEA.L   lineProc(A0),A0               ; lineProc
LINETO_USESTD:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; Line                                                                                      $0067BE
;
; Adds the pen to dh and dv, so the two words become an absolute
; point, and jumps to LineTo. dv was pushed last, so it is at 4(SP).
;
; In:    4(SP)   dv
;        6(SP)   dh
; Out:   those words are the absolute point LineTo draws to
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, Line
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
Line:
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        MOVE.W    pnLoc+h(A0),D0                ; pnLoc.h
        ADD.W     D0,6(SP)                      ; added to dh, the word pushed first
        MOVE.W    pnLoc(A0),D0                  ; pnLoc.v
        ADD.W     D0,4(SP)                      ; added to dv
        JMP       LineTo(PC)

;---------------------------------------------------------------------------------------------------
; MoveTo                                                                                    $0067D6
;
; Pops the return, stores the point in pnLoc, and returns.
;
; In:    the point is the long under the return
; Out:   pnLoc is that point. The point is removed
; Uses:  A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, MoveTo
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
MoveTo:
        MOVEA.L   (SP)+,A0                      ; the return
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1
        MOVE.L    (SP)+,pnLoc(A1)               ; the point replaces pnLoc
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; Move                                                                                      $0067E2
;
; Pops dv and dh and adds them to the pen. dv was pushed last.
;
; In:    dv under the return, then dh
; Out:   pnLoc moves by dh and dv. Both words are removed
; Uses:  D0, D1, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Move
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
Move:
        MOVEA.L   (SP)+,A0                      ; the return
        MOVE.W    (SP)+,D0                      ; dv, the word pushed last
        MOVE.W    (SP)+,D1                      ; dh
        MOVEA.L   (A5),A1
        MOVEA.L   (A1),A1
        ADD.W     D0,pnLoc(A1)                  ; add dv to pnLoc.v
        ADD.W     D1,pnLoc+h(A1)                ; add dh to pnLoc.h
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; DoLine                                                                                    $0067F6
;
; Draws from the current pen to the new point and then stores that
; point in pnLoc.
;
; An open polygon receives the points. A polygon whose size is still
; 10 bytes holds a size word and an empty bounding box, so the start
; is stored before the end. When the size reaches polyMax, polyMax
; grows by 256 bytes and SetHSize follows.
;
; An open region receives the same segment through PutLine. DrawLine
; runs for both, and for a port that is saving neither.
;
; In:    the new point is the long under the return
; Out:   pnLoc is the new point. The point is removed
; Uses:  D6, D7, A3, A4, restored. A4 is the globals, A3 the port
; Doc:   Inside Macintosh Vol I, QuickDraw, Line
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
DoLine:
        MOVEM.L   D6-D7/A3-A4,-(SP)
        MOVEA.L   (A5),A4                       ; the globals
        MOVEA.L   (A4),A3                       ; the port
        MOVE.L    $14(SP),D7                    ; the new point, past the saved registers and the return
        MOVE.L    pnLoc(A3),D6                  ; the pen at the start of the line
        TST.L     polySave(A3)                  ; polySave
        BEQ.S     NOTPOLY
        MOVEA.L   thePoly(A4),A1                ; thePoly
        MOVEA.L   (A1),A0                       ; the polygon data
        MOVE.W    (A0),D0                       ; the size word
        CMPI.W    #$000A,D0                     ; 10 bytes is a size word plus an empty bounding box
        BNE.S     DOLINE_CONT
        MOVE.L    D6,0(A0,D0.W)                 ; the start point, where the point data begins
        ADDQ.W    #4,D0
DOLINE_CONT:
        MOVE.L    D7,0(A0,D0.W)                 ; the end point
        ADDQ.W    #4,D0
        MOVE.W    D0,(A0)                       ; the new size
        CMP.W     polyMax(A4),D0                ; polyMax
        BLT.S     SIZEOK
        ADDI.W    #$0100,polyMax(A4)            ; 256 more bytes, which is 64 points
        MOVE.L    A1,-(SP)                      ; the polygon handle
        MOVE.W    polyMax(A4),-(SP)
        JSR       SetHSize(PC)
SIZEOK:
        BRA.S     DOLINE_NOTRGN                 ; the polygon path joins the drawing below
NOTPOLY:
        TST.L     rgnSave(A3)                   ; rgnSave
        BEQ.S     DOLINE_NOTRGN
        MOVE.L    D6,-(SP)                      ; the start
        MOVE.L    D7,-(SP)                      ; the end
        MOVE.L    rgnBuf(A4),-(SP)              ; rgnBuf
        PEA       rgnIndex(A4)                  ; rgnIndex
        PEA       rgnMax(A4)                    ; rgnMax
        JSR       PutLine(PC)
DOLINE_NOTRGN:
        MOVE.L    D6,-(SP)                      ; the old pen
        MOVE.L    D7,-(SP)                      ; the new point
        JSR       DrawLine(PC)
        MOVE.L    D7,pnLoc(A3)                  ; the pen follows the line
        MOVEM.L   (SP)+,D6-D7/A3-A4
        MOVE.L    (SP)+,(SP)                    ; drop the point
        RTS

;---------------------------------------------------------------------------------------------------
; HidePen                                                                                   $00686E
;
; Decreases pnVis by one. A negative pnVis hides drawing.
;
; In:    none
; Out:   pnVis
; Uses:  A0
; Doc:   Inside Macintosh Vol I, QuickDraw, HidePen
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
HidePen:
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        SUBQ.W    #1,pnVis(A0)                  ; pnVis
        RTS

;---------------------------------------------------------------------------------------------------
; ShowPen                                                                                   $006878
;
; Increases pnVis by one.
;
; In:    none
; Out:   pnVis
; Uses:  A0
; Doc:   Inside Macintosh Vol I, QuickDraw, ShowPen
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
ShowPen:
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        ADDQ.W    #1,pnVis(A0)                  ; pnVis
        RTS

;---------------------------------------------------------------------------------------------------
; GetPenState                                                                               $006882
;
; Sets D0 and falls into the copy, so the port is the source.
; The 18 bytes at pnLoc are pnLoc, pnSize, pnMode and pnPat.
;
; In:    4(SP)   pointer to a PenState
; Out:   the caller's PenState is filled. The pointer is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, GetPenState
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
GetPenState:
        MOVEQ     #1,D0                         ; copy the port out to the caller
        BRA.S     SETPENSTATE_CONT

;---------------------------------------------------------------------------------------------------
; SetPenState                                                                               $006886
;
; Clears D0, and the copy exchanges its pointers, so the port is
; the destination. The record is the same 18 bytes GetPenState reads.
;
; In:    4(SP)   pointer to a PenState
; Out:   the port's pen state is replaced. The pointer is removed
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, SetPenState
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
SetPenState:
        CLR.W     D0                            ; copy the caller into the port
SETPENSTATE_CONT:
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        LEA       pnLoc(A0),A0                  ; pnLoc, pnSize, pnMode and pnPat
        MOVEA.L   4(SP),A1                      ; the caller's PenState
        TST.W     D0
        BNE.S     NOTSET                        ; D0 set: the port is the source
        EXG       A0,A1                         ; D0 clear: the caller is the source
NOTSET:
        MOVE.L    (A0)+,(A1)+                   ; 18 bytes
        MOVE.L    (A0)+,(A1)+
        MOVE.W    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (A0)+,(A1)+
        MOVE.L    (SP)+,(SP)                    ; drop the pointer
        RTS

;---------------------------------------------------------------------------------------------------
; GetPen                                                                                    $0068A8
;
; Copies pnLoc to the caller's point.
;
; In:    4(SP)   pointer to a Point
; Out:   that point is pnLoc. The pointer is removed
; Uses:  A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, GetPen
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
GetPen:
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        MOVEA.L   4(SP),A1                      ; the caller's point
        MOVE.L    pnLoc(A0),(A1)                ; pnLoc
        MOVE.L    (SP)+,(SP)                    ; drop the pointer
        RTS

;---------------------------------------------------------------------------------------------------
; PenSize                                                                                   $0068B8
;
; Stores one long in pnSize. Height was pushed last, so it is the
; high word and width is the low word.
;
; In:    4(SP)   height then width, as one long
; Out:   pnSize. The long is removed
; Uses:  A0
; Doc:   Inside Macintosh Vol I, QuickDraw, PenSize
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
PenSize:
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    4(SP),pnSize(A0)              ; height is the high word, width the low word
        MOVE.L    (SP)+,(SP)                    ; drop the size
        RTS

;---------------------------------------------------------------------------------------------------
; PenMode                                                                                   $0068C6
;
; Loads 56, the offset of pnMode, and jumps to L_mPortWord, which
; stores the argument word at that offset of the port.
;
; In:    the mode word is the argument of L_mPortWord
; Out:   pnMode
; Uses:  D0
; Doc:   Inside Macintosh Vol I, QuickDraw, PenMode
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
PenMode:
        MOVEQ     #56,D0                        ; 56 is the offset of pnMode
        JMP       L_mPortWord(PC)               ; L_mPortWord stores the word at that offset

;---------------------------------------------------------------------------------------------------
; PenPat                                                                                    $0068CC
;
; Copies eight bytes to pnPat.
;
; In:    4(SP)   pointer to a Pattern
; Out:   pnPat. The pointer is removed
; Uses:  A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, PenPat
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
PenPat:
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        LEA       pnPat(A0),A0                  ; pnPat
        MOVEA.L   4(SP),A1                      ; the caller's pattern
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (A1)+,(A0)+
        MOVE.L    (SP)+,(SP)                    ; drop the pointer
        RTS

;---------------------------------------------------------------------------------------------------
; PenNormal                                                                                 $0068E0
;
; Sets the pen to a 1 by 1 black pen in patCopy.
;
; In:    none
; Out:   pnSize is $00010001, pnMode is patCopy, pnPat is black
; Uses:  D0, A0
; Doc:   Inside Macintosh Vol I, QuickDraw, PenNormal
; Apple: QuickDraw/Classic/Lines.m.a
;---------------------------------------------------------------------------------------------------
PenNormal:
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    #$10001,pnSize(A0)            ; height 1 and width 1
        MOVE.W    #8,pnMode(A0)                 ; 8 is patCopy
        MOVEQ     #-1,D0
        MOVE.L    D0,pnPat(A0)                  ; black
        MOVE.L    D0,pnPat+4(A0)                ; pnPat is eight bytes
        RTS
