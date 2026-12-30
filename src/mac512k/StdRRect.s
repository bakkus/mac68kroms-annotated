; StdRRect.s
; Round rectangles
; $007C8A-$007D76
;
; StdRRect draws one round rectangle for all five verbs. FrameRoundRect,
; PaintRoundRect, EraseRoundRect, InverRoundRect and FillRoundRect each
; choose a verb, and CallRRect calls grafProcs.rRectProc, or StdRRect when
; the port has no proc record. A round rectangle is recorded as itself, and
; it is drawn as an arc of 360 degrees. DrawArc does the drawing.
;
; The corner size is an oval width and height. The picture keeps the last
; one it wrote, and opcode $0B, OvSize, is recorded only when this one
; differs. The shape opcodes are $40 through $44, FrameRRect plus the verb.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, Rounded-Corner Rectangles
; Apple: QuickDraw 1984: RRects.a

;---------------------------------------------------------------------------------------------------
; StdRRect                                                                                  $007C8A
;
; The verb in D7 is 0 frame, 1 paint, 2 erase, 3 invert, 4 fill. CheckPic
; returns N or Z when nothing goes into the picture. It leaves the port in
; A3 and the globals in A4.
;
; A frame whose port has rgnSave set is added to the open region by PutOval.
; Frame is a hollow arc. The other verbs are solid. PushVerb supplies the
; mode and the pattern.
;
; In:    srrVerb(A6)    the verb
;        srrRect(A6)    the rectangle
;        srrOvSize(A6)  height and width of the corner ovals
; Out:   the three arguments are removed
; Uses:  D0, A0. D7, A3 and A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Rounded-Corner Rectangles
; Apple: QuickDraw 1984: RRects.a
;---------------------------------------------------------------------------------------------------
StdRRect:
        LINK.W    A6,#0
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.B    srrVerb(A6),D7
        JSR       CheckPic(PC)
        BLE.W     STDRRECT_NOTPIC               ; no picture, or pnVis is less than -1
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; the pen and the patterns this verb uses
        MOVEA.L   picSave(A3),A0
        MOVEA.L   (A0),A0                       ; the picture state
        MOVE.L    srrOvSize(A6),D0
        CMP.L     $4C(A0),D0                    ; the oval size last recorded
        BEQ.S     OVALOK
        MOVE.L    D0,$4C(A0)
        MOVE.L    D0,-(SP)
        MOVE.B    #$0B,-(SP)                    ; opcode OvSize
        JSR       PutPicByte(PC)
        JSR       PutPicLong(PC)
OVALOK:
        MOVEQ     #64,D0                        ; opcode $40, FrameRRect
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        MOVE.L    srrRect(A6),-(SP)
        JSR       PutPicRect(PC)
STDRRECT_NOTPIC:
        MOVE.L    srrRect(A6),-(SP)             ; DrawArc's rectangle
        TST.B     D7
        BNE.S     STDRRECT_NOTFRM               ; only a frame joins the open region
        TST.L     rgnSave(A3)
        BEQ.S     STDRRECT_NOTRGN
        MOVE.L    srrRect(A6),-(SP)
        MOVE.L    srrOvSize(A6),-(SP)
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       PutOval(PC)
STDRRECT_NOTRGN:
        MOVE.B    #1,-(SP)                      ; hollow: the arc is a frame
        BRA.S     STDRRECT_DOIT
STDRRECT_NOTFRM:
        CLR.B     -(SP)                         ; paint, erase, invert and fill are solid
STDRRECT_DOIT:
        MOVE.L    srrOvSize(A6),-(SP)           ; the corner ovals
        JSR       PushVerb(PC)
        CLR.W     -(SP)                         ; startAngle
        MOVE.W    #$0168,-(SP)                  ; arcAngle 360
        JSR       DrawArc(PC)
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP                     ; the verb, the rectangle and the oval size
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CallRRect                                                                                 $007D22
;
; Puts the verb under the rectangle and the oval size, then calls rRectProc.
; A nil grafProcs selects StdRRect. The verb is a byte, so pushing it takes
; a word.
;
; In:    D0        the verb
;        4(SP).L   height and width of the corner ovals
;        8(SP).L   the rectangle
; Out:   StdRRect removes the verb, the rectangle and the oval size
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: RRects.a
;---------------------------------------------------------------------------------------------------
CallRRect:
        MOVEA.L   (SP)+,A0                      ; the trap's return
        MOVE.L    (SP)+,D1                      ; the oval size
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    D0,-(SP)                      ; the verb, in a word
        MOVE.L    A1,-(SP)
        MOVE.L    D1,-(SP)
        MOVE.L    A0,-(SP)                      ; StdRRect returns to the trap's caller
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    grafProcs(A0),D0
        LEA       StdRRect(PC),A0
        BEQ.S     CALLRRECT_CONT                ; no proc record
        MOVEA.L   D0,A0
        MOVEA.L   rRectProc(A0),A0
CALLRRECT_CONT:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrameRoundRect                                                                            $007D46
;
; Verb 0, frame.
;
; In:    4(SP).W  oval height
;        6(SP).W  oval width
;        8(SP).L  the rectangle
; Out:   StdRRect removes the arguments
; Doc:   Inside Macintosh Vol I, QuickDraw, Rounded-Corner Rectangles
; Apple: QuickDraw 1984: RRects.a
;---------------------------------------------------------------------------------------------------
FrameRoundRect:
        MOVEQ     #0,D0
        JMP       CallRRect(PC)

;---------------------------------------------------------------------------------------------------
; PaintRoundRect                                                                            $007D4C
;
; Verb 1, paint.
;
; In:    4(SP).W  oval height
;        6(SP).W  oval width
;        8(SP).L  the rectangle
; Out:   StdRRect removes the arguments
; Doc:   Inside Macintosh Vol I, QuickDraw, Rounded-Corner Rectangles
; Apple: QuickDraw 1984: RRects.a
;---------------------------------------------------------------------------------------------------
PaintRoundRect:
        MOVEQ     #1,D0
        JMP       CallRRect(PC)

;---------------------------------------------------------------------------------------------------
; EraseRoundRect                                                                            $007D52
;
; Verb 2, erase.
;
; In:    4(SP).W  oval height
;        6(SP).W  oval width
;        8(SP).L  the rectangle
; Out:   StdRRect removes the arguments
; Doc:   Inside Macintosh Vol I, QuickDraw, Rounded-Corner Rectangles
; Apple: QuickDraw 1984: RRects.a
;---------------------------------------------------------------------------------------------------
EraseRoundRect:
        MOVEQ     #2,D0
        JMP       CallRRect(PC)

;---------------------------------------------------------------------------------------------------
; InverRoundRect                                                                            $007D58
;
; Verb 3, invert.
;
; In:    4(SP).W  oval height
;        6(SP).W  oval width
;        8(SP).L  the rectangle
; Out:   StdRRect removes the arguments
; Doc:   Inside Macintosh Vol I, QuickDraw, Rounded-Corner Rectangles
; Apple: QuickDraw 1984: RRects.a
;---------------------------------------------------------------------------------------------------
InverRoundRect:
        MOVEQ     #3,D0
        JMP       CallRRect(PC)

;---------------------------------------------------------------------------------------------------
; FillRoundRect                                                                             $007D5E
;
; Copies eight bytes over the port's fillPat, then draws with verb 4.
; The pattern is the argument nearest the return.
;
; In:    4(SP).L  the pattern
;        8(SP).W  oval height
;        $A(SP).W oval width
;        $C(SP).L the rectangle
; Out:   fillPat is replaced. StdRRect removes the rectangle and the oval size
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Rounded-Corner Rectangles
; Apple: QuickDraw 1984: RRects.a
;---------------------------------------------------------------------------------------------------
FillRoundRect:
        MOVEA.L   (SP)+,A0                      ; the return
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+                   ; the first four bytes
        MOVE.L    (A1)+,(A0)+                   ; the other four
        MOVEQ     #4,D0
        JMP       CallRRect(PC)
