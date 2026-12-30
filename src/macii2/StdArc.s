; StdArc.s
; The standard routine for arcs and wedges
; $025048-$0250E6
;
; The start of DrawArc.s also tells about this file.

;---------------------------------------------------------------------------------------------------
; StdArc                                                                                    $025048
;
; The standard routine for arcs and wedges, for all 5 verbs. CallArc uses it if the port has no
; grafProcs. It records the arc in an open picture. Then STDDEVLOOP draws it on each screen that it
; touches. A frame is only the curve, the other verbs draw the full wedge. This routine does not
; look for an open region, thus arcs do not become part of a region.
;
; In:    4(SP).W  arcAngle in degrees, positive = clockwise
;        6(SP).W  startAngle in degrees, 0 = up
;        8(SP).L  address of the rectangle around the full oval
;        $C(SP).B verb: 0 frame, 1 paint, 2 erase, 3 invert, 4 fill
; Out:   none
; Uses:  D0-D2, A0, A1, and what the grafProcs of the port change
; Apple: QuickDraw/Arcs.a:36-83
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
        PEA       StdDraw_StdArc(PC)            ; the routine that draws
        PEA       GetRect_StdArc(PC)            ; the routine that gives the rectangle
        JSR       ([$1AA0.W,ZA0,ZA0.W])         ; trap $AB28: STDDEVLOOP
        MOVEM.L   (SP)+,D4/D7/A3-A4
        UNLK      A6
        RTD       #$A

;---------------------------------------------------------------------------------------------------
; GetRect_StdArc                                                                            $025096
;
; Gives STDDEVLOOP the rectangle around the full oval. STDDEVLOOP calls it with A6 at the frame of
; StdArc.
;
; At StdDraw_StdArc is the second routine for STDDEVLOOP, with the same A6. It draws the arc on the
; current device.
;
; In:    4(SP).L  address for the result
;        A6.L  frame of StdArc
; Out:   the rectangle
; Uses:  D0, A0, A1
; Name:  Apple, Arcs.a:92 (GetRect)
; Apple: QuickDraw/Arcs.a:92-132
;---------------------------------------------------------------------------------------------------
GetRect_StdArc:
        MOVE.L    (SP)+,D0                      ; return address
        MOVEA.L   (SP)+,A1                      ; the result
        MOVEA.L   sacRect(A6),A0
        MOVE.L    (A0)+,(A1)+                   ; top and left
        MOVE.L    (A0),(A1)                     ; bottom and right
        MOVEA.L   D0,A0
        JMP       (A0)
StdDraw_StdArc:
        ; In QuickDraw 1984 this is NOTPIC (Arcs.a:55).
        ; In: D7.B the verb, A3 the port, A4 the globals, A6 the frame of StdArc. It changes D0-D2,
        ;     A0 and A1.
        MOVEA.L   sacRect(A6),A0
        MOVE.W    right(A0),D0
        SUB.W     left(A0),D0
        MOVE.W    D0,h-sacSize(A6)              ; oval width = width of the rectangle
        MOVE.W    bottom(A0),D0
        SUB.W     (A0),D0
        MOVE.W    D0,-sacSize(A6)               ; oval height = height of the rectangle
        MOVE.L    A0,-(SP)                      ; for DrawArc: the rectangle
        CLR.B     -(SP)                         ; the full wedge
        TST.B     D7
        BNE.S     GetRect_StdArc.DOIT           ; not frame
        MOVE.B    #1,(SP)                       ; frame: only the curve
GetRect_StdArc.DOIT:
        MOVE.L    -sacSize(A6),-(SP)            ; width and height together
        JSR       ([$1A60.W,ZA0,ZA0.W])         ; trap $AB18: PushVerb
        MOVE.W    sacStart(A6),-(SP)
        MOVE.W    sacArc(A6),-(SP)
        JSR       ([$1A24.W,ZA0,ZA0.W])         ; trap $AB09: DrawArc
        RTS
