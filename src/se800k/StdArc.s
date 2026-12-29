; StdArc.s
; The standard routine for arcs and wedges
;
; The start of FrameRoundRect.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; StdArc
;
; The standard routine for arcs and wedges, for all 5 verbs. CallArc uses it if the port has no
; grafProcs. It records the arc in an open picture and draws it. A frame is only the curve, the
; other verbs draw the full wedge. This routine does not look for an open region, thus arcs do not
; become part of a region.
;
; In:    4(SP).W  arcAngle in degrees, positive = clockwise
;        6(SP).W  startAngle in degrees, 0 = up
;        8(SP).L  address of the rectangle around the full oval
;        $C(SP).B verb: 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw 1984: Arcs.a:17-81
;---------------------------------------------------------------------------------------------------
StdArc:
        LINK.W    A6,#-4                        ; 2 words: the oval width at -2(A6), the height at -4(A6)
        MOVEM.L   D4/D7/A3-A4,-(SP)             ; StdArc does not use D4
        MOVE.B    sacVerb(A6),D7
        JSR       CheckPic(PC)                  ; A3 = port, A4 = QuickDraw globals
        BLE.S     StdArc.NOTPIC                 ; no open picture, or pnVis is less than -1
        MOVE.B    D7,-(SP)
        JSR       PutPicVerb(PC)                ; pen and patterns that the verb uses, if they changed
        MOVEQ     #$60,D0                       ; opcodes $60-$64: arc, plus the verb
        ADD.W     D7,D0
        MOVE.B    D0,-(SP)
        MOVE.L    sacRect(A6),-(SP)
        JSR       PutPicRect(PC)
        MOVE.W    sacStart(A6),-(SP)            ; startAngle
        JSR       PutPicWord(PC)
        MOVE.W    sacArc(A6),-(SP)              ; arcAngle
        JSR       PutPicWord(PC)
StdArc.NOTPIC:
        MOVEA.L   sacRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,h-sacSize(A6)              ; oval width = width of the rectangle
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,-sacSize(A6)               ; oval height = height of the rectangle
        MOVE.L    A0,-(SP)                      ; for DrawArc: the rectangle
        CLR.B     -(SP)                         ; hollow = false
        TST.B     D7
        BNE.S     StdArc.DOIT                   ; not frame: the full wedge
        MOVE.B    #1,(SP)                       ; hollow = true
StdArc.DOIT:
        MOVE.L    -sacSize(A6),-(SP)            ; width and height together
        JSR       PushVerb(PC)                  ; mode and pattern for the verb in D7
        MOVE.W    sacStart(A6),-(SP)            ; startAngle
        MOVE.W    sacArc(A6),-(SP)              ; arcAngle
        JSR       DrawArc(PC)
        MOVEM.L   (SP)+,D4/D7/A3-A4
        UNLK      A6
        MOVEA.L   (SP)+,A0
        ADDA.W    #$A,SP
        JMP       (A0)
