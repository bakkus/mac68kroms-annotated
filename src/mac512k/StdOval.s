; StdOval.s
; Ovals
; $007D76-$007E50
;
; StdOval draws one oval for all five verbs. FrameOval, PaintOval, EraseOval,
; InvertOval and FillOval each choose a verb, and CallOval calls
; grafProcs.ovalProc, or StdOval when the port has no proc record. An oval
; is recorded as itself, and it is drawn as an arc of 360 degrees. The oval
; is as wide and as tall as the rectangle. DrawArc does the drawing.
;
; The picture opcodes are $50 through $54, FrameOval plus the verb.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, Ovals
; Apple: QuickDraw 1984: Ovals.a

;---------------------------------------------------------------------------------------------------
; StdOval                                                                                   $007D76
;
; The verb in D7 is 0 frame, 1 paint, 2 erase, 3 invert, 4 fill. CheckPic
; returns N or Z when nothing goes into the picture. It leaves the port in
; A3 and the globals in A4.
;
; A frame whose port has rgnSave set is added to the open region by PutOval.
; The oval width and height are the width and height of the rectangle.
; Frame is a hollow arc. The other verbs are solid. PushVerb supplies the
; mode and the pattern.
;
; In:    sovVerb(A6)  the verb
;        sovRect(A6)  the rectangle
; Out:   the verb and the rectangle are removed
; Uses:  D0, A0. D7, A3 and A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Ovals
; Apple: QuickDraw 1984: Ovals.a
;---------------------------------------------------------------------------------------------------
StdOval:
        LINK.W    A6,#-4                        ; height at -4(A6), width at -2(A6)
        MOVEM.L   D7/A3-A4,-(SP)
        MOVE.B    sovVerb(A6),D7
        JSR       CheckPic(PC)
        BLE.W     STDOVAL_NOTPIC                ; no picture, or pnVis is less than -1
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; the pen and the patterns this verb uses
        MOVEQ     #80,D0                        ; opcode $50, FrameOval
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        MOVE.L    sovRect(A6),-(SP)
        JSR       PutPicRect(PC)
STDOVAL_NOTPIC:
        MOVEA.L   sovRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,h-sovSize(A6)              ; width of the rectangle
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0                       ; the top
        MOVE.W    D0,-sovSize(A6)               ; height of the rectangle
        MOVE.L    A0,-(SP)                      ; DrawArc's rectangle
        TST.B     D7
        BNE.S     NOTFR                         ; only a frame joins the open region
        TST.L     rgnSave(A3)
        BEQ.S     STDOVAL_NOTRGN
        MOVE.L    A0,-(SP)
        MOVE.L    -sovSize(A6),-(SP)            ; the oval, the same size as the rectangle
        MOVE.L    rgnBuf(A4),-(SP)
        PEA       rgnIndex(A4)
        PEA       rgnMax(A4)
        JSR       PutOval(PC)
STDOVAL_NOTRGN:
        MOVE.B    #1,-(SP)                      ; hollow: the arc is a frame
        BRA.S     STDOVAL_DOIT
NOTFR:
        CLR.B     -(SP)                         ; paint, erase, invert and fill are solid
STDOVAL_DOIT:
        MOVE.L    -sovSize(A6),-(SP)            ; the oval
        JSR       PushVerb(PC)
        CLR.W     -(SP)                         ; startAngle
        MOVE.W    #$0168,-(SP)                  ; arcAngle 360
        JSR       DrawArc(PC)
        MOVEM.L   (SP)+,D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDQ.W    #6,SP                         ; the verb and the rectangle
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CallOval                                                                                  $007E00
;
; Puts the verb under the rectangle, then calls ovalProc. A nil grafProcs
; selects StdOval. The verb is a byte, so pushing it takes a word.
;
; In:    D0       the verb
;        4(SP).L  the rectangle
; Out:   StdOval removes the verb and the rectangle
; Uses:  D0, A0, A1
; Apple: QuickDraw 1984: Ovals.a
;---------------------------------------------------------------------------------------------------
CallOval:
        MOVEA.L   (SP)+,A0                      ; the trap's return
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    D0,-(SP)                      ; the verb, in a word
        MOVE.L    A1,-(SP)
        MOVE.L    A0,-(SP)                      ; StdOval returns to the trap's caller
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    grafProcs(A0),D0
        LEA       StdOval(PC),A0
        BEQ.S     CALLOVAL_USESTD               ; no proc record
        MOVEA.L   D0,A0
        MOVEA.L   ovalProc(A0),A0
CALLOVAL_USESTD:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrameOval                                                                                 $007E20
;
; Verb 0, frame.
;
; In:    4(SP).L  the rectangle
; Out:   StdOval removes the arguments
; Doc:   Inside Macintosh Vol I, QuickDraw, Ovals
; Apple: QuickDraw 1984: Ovals.a
;---------------------------------------------------------------------------------------------------
FrameOval:
        MOVEQ     #0,D0
        JMP       CallOval(PC)

;---------------------------------------------------------------------------------------------------
; PaintOval                                                                                 $007E26
;
; Verb 1, paint.
;
; In:    4(SP).L  the rectangle
; Out:   StdOval removes the arguments
; Doc:   Inside Macintosh Vol I, QuickDraw, Ovals
; Apple: QuickDraw 1984: Ovals.a
;---------------------------------------------------------------------------------------------------
PaintOval:
        MOVEQ     #1,D0
        JMP       CallOval(PC)

;---------------------------------------------------------------------------------------------------
; EraseOval                                                                                 $007E2C
;
; Verb 2, erase.
;
; In:    4(SP).L  the rectangle
; Out:   StdOval removes the arguments
; Doc:   Inside Macintosh Vol I, QuickDraw, Ovals
; Apple: QuickDraw 1984: Ovals.a
;---------------------------------------------------------------------------------------------------
EraseOval:
        MOVEQ     #2,D0
        JMP       CallOval(PC)

;---------------------------------------------------------------------------------------------------
; InvertOval                                                                                $007E32
;
; Verb 3, invert.
;
; In:    4(SP).L  the rectangle
; Out:   StdOval removes the arguments
; Doc:   Inside Macintosh Vol I, QuickDraw, Ovals
; Apple: QuickDraw 1984: Ovals.a
;---------------------------------------------------------------------------------------------------
InvertOval:
        MOVEQ     #3,D0
        JMP       CallOval(PC)

;---------------------------------------------------------------------------------------------------
; FillOval                                                                                  $007E38
;
; Copies eight bytes over the port's fillPat, then draws with verb 4.
; The pattern is the argument nearest the return.
;
; In:    4(SP).L  the pattern
;        8(SP).L  the rectangle
; Out:   fillPat is replaced. StdOval removes the rectangle
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Ovals
; Apple: QuickDraw 1984: Ovals.a
;---------------------------------------------------------------------------------------------------
FillOval:
        MOVEA.L   (SP)+,A0                      ; the return
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+                   ; the first four bytes
        MOVE.L    (A1)+,(A0)+                   ; the other four
        MOVEQ     #4,D0
        JMP       CallOval(PC)
