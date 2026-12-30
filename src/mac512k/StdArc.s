; StdArc.s
; Arcs
; $007F86-$00805C
;
; StdArc draws one arc or wedge for all five verbs. FrameArc, PaintArc,
; EraseArc, InvertArc and FillArc each choose a verb, and CallArc calls
; grafProcs.arcProc, or StdArc when the port has no proc record. The shape
; is recorded as itself, and DrawArc draws it. The open region is left
; alone.
;
; Frame draws the curve. Paint, erase, invert and fill draw the wedge. The
; oval is as wide and as tall as the rectangle. The picture opcodes are $60
; through $64, FrameArc plus the verb, and the two angles follow the
; rectangle.
;
; Doc:   Inside Macintosh Vol I, QuickDraw, Arcs and Wedges
; Apple: QuickDraw 1984: Arcs.a

;---------------------------------------------------------------------------------------------------
; StdArc                                                                                    $007F86
;
; The verb in D7 is 0 frame, 1 paint, 2 erase, 3 invert, 4 fill. CheckPic
; returns N or Z when nothing goes into the picture. It leaves the port in
; A3 and the globals in A4.
;
; The oval width and height are the width and height of the rectangle.
; Frame is a hollow curve. The other verbs are solid wedges. PushVerb
; supplies the mode and the pattern. D4 is preserved and unused.
;
; In:    sacVerb(A6)   the verb
;        sacRect(A6)   the rectangle around the oval
;        sacStart(A6)  startAngle, in degrees. 0 is straight up
;        sacArc(A6)    arcAngle, in degrees. Positive runs clockwise
; Out:   the verb, the rectangle and the angles are removed
; Uses:  D0, A0. D4, D7, A3 and A4 are restored
; Doc:   Inside Macintosh Vol I, QuickDraw, Arcs and Wedges
; Apple: QuickDraw 1984: Arcs.a
;---------------------------------------------------------------------------------------------------
StdArc:
        LINK.W    A6,#-4                        ; height at -4(A6), width at -2(A6)
        MOVEM.L   D4/D7/A3-A4,-(SP)             ; D4 is preserved and unused
        MOVE.B    sacVerb(A6),D7
        JSR       CheckPic(PC)
        BLE.W     STDARC_NOTPIC                 ; no picture, or pnVis is less than -1
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; the pen and the patterns this verb uses
        MOVEQ     #96,D0                        ; opcode $60, FrameArc
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        MOVE.L    sacRect(A6),-(SP)
        JSR       PutPicRect(PC)
        MOVE.W    sacStart(A6),-(SP)            ; startAngle
        JSR       PutPicWord(PC)
        MOVE.W    sacArc(A6),-(SP)              ; arcAngle
        JSR       PutPicWord(PC)
STDARC_NOTPIC:
        MOVEA.L   sacRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,h-sacSize(A6)              ; width of the rectangle
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0                       ; the top
        MOVE.W    D0,-sacSize(A6)               ; height of the rectangle
        MOVE.L    A0,-(SP)                      ; DrawArc's rectangle
        TST.B     D7
        BNE.S     STDARC_NOTFR                  ; frame is the hollow curve
        MOVE.B    #1,-(SP)                      ; hollow: frame draws the curve
        BRA.S     DOIT
STDARC_NOTFR:
        CLR.B     -(SP)                         ; paint, erase, invert and fill are wedges
DOIT:
        MOVE.L    -sacSize(A6),-(SP)            ; the oval
        JSR       PushVerb(PC)
        MOVE.W    sacStart(A6),-(SP)            ; startAngle
        MOVE.W    sacArc(A6),-(SP)              ; arcAngle
        JSR       DrawArc(PC)
        MOVEM.L   (SP)+,D4/D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$000A,SP                     ; the verb, the rectangle and the angles
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; CallArc                                                                                   $008008
;
; Puts the verb under the rectangle and the angles, then calls arcProc.
; A nil grafProcs selects StdArc. The verb is a byte, so pushing it takes
; a word.
;
; In:    D0       the verb
;        4(SP).W  arcAngle
;        6(SP).W  startAngle
;        8(SP).L  the rectangle
; Out:   StdArc removes the verb, the rectangle and the angles
; Uses:  D0, D1, A0, A1
; Apple: QuickDraw 1984: Arcs.a
;---------------------------------------------------------------------------------------------------
CallArc:
        MOVEA.L   (SP)+,A0                      ; the trap's return
        MOVE.L    (SP)+,D1                      ; the two angles
        MOVEA.L   (SP)+,A1                      ; the rectangle
        MOVE.B    D0,-(SP)                      ; the verb, in a word
        MOVE.L    A1,-(SP)
        MOVE.L    D1,-(SP)
        MOVE.L    A0,-(SP)                      ; StdArc returns to the trap's caller
        MOVEA.L   (A5),A0                       ; the globals
        MOVEA.L   (A0),A0                       ; the port
        MOVE.L    grafProcs(A0),D0
        LEA       StdArc(PC),A0
        BEQ.S     CALLARC_USESTD                ; no proc record
        MOVEA.L   D0,A0
        MOVEA.L   arcProc(A0),A0
CALLARC_USESTD:
        JMP       (A0)

;---------------------------------------------------------------------------------------------------
; FrameArc                                                                                  $00802C
;
; Verb 0, frame.
;
; In:    4(SP).W  arcAngle
;        6(SP).W  startAngle
;        8(SP).L  the rectangle
; Out:   StdArc removes the arguments
; Doc:   Inside Macintosh Vol I, QuickDraw, Arcs and Wedges
; Apple: QuickDraw 1984: Arcs.a
;---------------------------------------------------------------------------------------------------
FrameArc:
        MOVEQ     #0,D0
        JMP       CallArc(PC)

;---------------------------------------------------------------------------------------------------
; PaintArc                                                                                  $008032
;
; Verb 1, paint.
;
; In:    4(SP).W  arcAngle
;        6(SP).W  startAngle
;        8(SP).L  the rectangle
; Out:   StdArc removes the arguments
; Doc:   Inside Macintosh Vol I, QuickDraw, Arcs and Wedges
; Apple: QuickDraw 1984: Arcs.a
;---------------------------------------------------------------------------------------------------
PaintArc:
        MOVEQ     #1,D0
        JMP       CallArc(PC)

;---------------------------------------------------------------------------------------------------
; EraseArc                                                                                  $008038
;
; Verb 2, erase.
;
; In:    4(SP).W  arcAngle
;        6(SP).W  startAngle
;        8(SP).L  the rectangle
; Out:   StdArc removes the arguments
; Doc:   Inside Macintosh Vol I, QuickDraw, Arcs and Wedges
; Apple: QuickDraw 1984: Arcs.a
;---------------------------------------------------------------------------------------------------
EraseArc:
        MOVEQ     #2,D0
        JMP       CallArc(PC)

;---------------------------------------------------------------------------------------------------
; InvertArc                                                                                 $00803E
;
; Verb 3, invert.
;
; In:    4(SP).W  arcAngle
;        6(SP).W  startAngle
;        8(SP).L  the rectangle
; Out:   StdArc removes the arguments
; Doc:   Inside Macintosh Vol I, QuickDraw, Arcs and Wedges
; Apple: QuickDraw 1984: Arcs.a
;---------------------------------------------------------------------------------------------------
InvertArc:
        MOVEQ     #3,D0
        JMP       CallArc(PC)

;---------------------------------------------------------------------------------------------------
; FillArc                                                                                   $008044
;
; Copies eight bytes over the port's fillPat, then draws with verb 4.
; The pattern is the argument nearest the return.
;
; In:    4(SP).L   the pattern
;        8(SP).W   arcAngle
;        $A(SP).W  startAngle
;        $C(SP).L  the rectangle
; Out:   fillPat is replaced. StdArc removes the rectangle and the angles
; Uses:  D0, A0, A1
; Doc:   Inside Macintosh Vol I, QuickDraw, Arcs and Wedges
; Apple: QuickDraw 1984: Arcs.a
;---------------------------------------------------------------------------------------------------
FillArc:
        MOVEA.L   (SP)+,A0                      ; the return
        MOVEA.L   (SP)+,A1                      ; the pattern
        MOVE.L    A0,-(SP)
        MOVEA.L   (A5),A0
        MOVEA.L   (A0),A0
        LEA       fillPat(A0),A0
        MOVE.L    (A1)+,(A0)+                   ; the first four bytes
        MOVE.L    (A1)+,(A0)+                   ; the other four
        MOVEQ     #4,D0
        JMP       CallArc(PC)
